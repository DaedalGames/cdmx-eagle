// Height, slope, leeward vegetation, alluvial fields and rain streaks are
// sampled in world coordinates. East-facing and shaded mountains retain
// their own sun occlusion beyond the island's near shadow clips.
fn mountain(p:vec3f,ng:vec3f,land:vec2f,biome:vec3f,eye:vec3f)->vec3f{
  let d=distance(p,f.eye.xyz);
  let elevation=land.x;
  let n=select(ng,-ng,ng.y<0.);
  let slope=1.-n.y;
  let uv=p.xz+p.y*vec2f(.257,.463);
  let broad=noise(uv*.00891);
  let grain=noise(spin(uv,.24)*.0456);
  // Water courses cut through the rock rather than running parallel
  // to its bedding. Project both along a flank, sharing its strike,
  // then expose the sunward lip of each runnel and shade its far side.
  let along=normalize(n.xz+vec2f(.00017,-.00003));
  let across=vec2f(along.y,-along.x);
  let faceX=vec2f(p.z,p.y+.318*p.x);
  let faceZ=vec2f(p.x,p.y+.292*p.z);
  let incise=vec2f(.097,.026);
  let change=(broad-.5)*1.736+(grain-.5)*.537;
  let p1=faceX*incise+change;
  let p2=faceZ*incise+change;
  let lip=vec2f(.264,.024);
  let cutX=vec2f(noise(p1-lip),noise(p1+lip));
  let cutZ=vec2f(noise(p2-lip),noise(p2+lip));
  let falloff=1.-smoothstep(2.74,6.81,d/f.optic.x);
  let creases=vec2f(cutZ.y-cutZ.x,cutX.y-cutX.x)*falloff;
  let ravine=dot(abs(creases),abs(across));
  let lod=clamp(log2(max(.25,d*.0121)),0.,7.);
  // Different scales of the same scan for exposed ridges, sparse meadow,
  // and the edge between them. Do not carry one tile across the landscape.
  let shift=vec2f(grain*.047,broad*.173);
  let q1=spin(p.xz,.683)*.00584+shift;
  let qx=spin(p.zy,-.386)*.00989+shift.yx;
  let qz=spin(p.xy,.079)*.00891+shift;
  let q2=spin(p.xz,-.159)*.00321-shift.yx;
  let q3=spin(p.xz,1.17)*.01932+vec2f(.016,-.013)*p.y;
  let sq=n*n*n*n;
  let weight=sq/max(.03,sq.x+sq.y+sq.z);
  let cliffX=textureSampleLevel(atlas,repeatTex,qx,27,lod-.085).rgb;
  let cliffZ=textureSampleLevel(atlas,repeatTex,qz,27,lod-.212).rgb;
  let cliff=textureSampleLevel(atlas,repeatTex,q1,27,lod-.64).rgb*weight.y+cliffX*weight.x+cliffZ*weight.z;
  let meadow=textureSampleLevel(atlas,repeatTex,q2,28,lod-1.076).rgb;
  let brush=textureSampleLevel(atlas,repeatTex,q3,27,lod+.871).rgb;
  let faults=textureSampleLevel(surface,repeatTex,q1,10,lod-1.17);
  let fx=textureSampleLevel(surface,repeatTex,qx,10,lod-.585);
  let fz=textureSampleLevel(surface,repeatTex,qz,10,lod-.714);
  let steppe=textureSampleLevel(surface,repeatTex,q2,11,lod-1.778);
  let dry=textureSampleLevel(atlas,repeatTex,uv*.0114,6,lod).rgb;
  let herbs=textureSampleLevel(atlas,repeatTex,spin(uv,.54)*.0313,7,lod+.859).rgb;
  let facets=textureSampleLevel(atlas,repeatTex,uv*vec2f(.018,.038)+vec2f(.023,-.049)*p.y,8,lod+.602).rgb;
  let fissures=clamp(11.7*dot(facets,luminance)+.55*grain,.37,1.45);
  let windShadow=biome.y+.236*(grain-.5);
  let bank=smoothstep(.031,.722,land.y);
  let wild=mix(vec3f(.121,.094,.041),vec3f(.043,.069,.032),smoothstep(.17,.74,windShadow));
  let under=clamp(10.81*meadow.g,.316,1.68);
  let sedge=wild*mix(vec3f(.93),herbs*vec3f(2.77,4.74,6.46),.34)*(.42+.68*under);
  let season=biome.z;
  let crop=mix(vec3f(.047,.079,.021),vec3f(.15,.124,.049),smoothstep(.19,.736,season));
  let cultivation=smoothstep(.099,.324,season)*smoothstep(.09,.635,bank);
  let lowlands=mix(sedge,crop*(.47+.65*under+.18*grain),cultivation);
  // Forest persists on sheltered ledges. Only the highest or
  // most exposed spurs break through it to bare rock.
  let forestEdge=rampTree(elevation,slope,broad,grain);
  let gully=smoothstep(.237,.812,windShadow*.67+.529*broad+.243*ravine);
  let treeline=mix(forestEdge,1.,gully*.729*(1.-smoothstep(.34,.612,slope))*(1.-smoothstep(3734.,4081.,elevation)));
  let damp=saturate(.48*windShadow+.46*broad+.354*ravine);
  let crowns=smoothstep(.291,.847,.32*broad+.39*grain+.49*herbs.g*4.19);
  let boughs=mix(vec3f(.013,.028,.009),vec3f(.041,.083,.021),crowns);
  let needles=boughs*(.221+.546*under+.29*broad);
  let mixed=mix(lowlands,needles,treeline*(.653+.347*damp));
  let escarpments=clamp(cliff.r*7.31,.1,2.06);
  let bands=noise(vec2f(dot(p.xz,vec2f(.0073,-.0041)),.132*p.y+grain*.92));
  let hue=mix(vec3f(.079,.062,.049),vec3f(.129,.121,.106),smoothstep(.17,.832,bands));
  let strata=hue*(.66+dry.r)*fissures*(.341+.772*escarpments);
  let steep=smoothstep(.161,.429,slope+.158*(grain-.41)+.147*(escarpments-.92)+.104*(.52-bands)-.079*ravine);
  let alpine=smoothstep(3820.,4190.,elevation+276.*(grain-.5));
  let rock=mix(mixed,strata,max(steep*(1.-.671*treeline),alpine));
  let fall=clamp(slope*1.36+max(0.,dot(n,f.sun.xyz))*.17,0.,1.);
  let ice=smoothstep(4028.,4361.,elevation+241.*(broad-.5)+387.*(grain-.45)+262.*(fissures-.93)-fall*582.+ravine*247.);
  let snow=mix(rock,vec3f(.81,.89,.951)*(.816+.17*grain),ice);
  let sediment=mix(vec3f(.061,.048,.031),vec3f(.108,.088,.058),grain);
  let fine=clamp(brush.r*7.6,.19,2.31);
  let albedo=mix(sediment,snow,bank)*(.428+.19*grain+.43*broad+.29*fine);
  let projected=(f.valleySun*vec4f(p+n*1.58+f.sun.xyz*.863,1.)).xyz;
  let vis=valleyVisibility(projected,.651)*sunThroughCloud(p);
  let relief=biome.x;
  let vault=skyIrradiance(p,n);
  let skylight=(.064+vault.xyz*vec3f(.316,.409,.589))*(.44+.56*n.y)*relief;
  let broken=smoothstep(.037,.196,slope+.053*treeline);
  let cr=spin((faults.xy-.5)*vec2f(1.,-1.),-.683);
  let cx=spin((fx.xy-.5)*vec2f(1.,-1.),.386);
  let cz=spin((fz.xy-.5)*vec2f(1.,-1.),-.079);
  let breaks=vec3f(cr.x,0.,cr.y)*weight.y+vec3f(0.,cx.yx)*weight.x+vec3f(cz,0.)*weight.z;
  let cracks=mix(vec3f(steppe.x-.5,.0,.5-steppe.y)*1.26,breaks*1.5,broken);
  let shear=vec3f(creases.x*abs(across.x),0.,creases.y*abs(across.y));
  let ns=unit(n+cracks*(.962+.54*broad)+shear*broken*(1.046-.396*ice));
  let nl=saturate(dot(ns,f.sun.xyz))*saturate(dot(n,f.sun.xyz)*3.1+.35);
  let sun=sunColor()*mix(vec3f(.931,.968,.987),vec3f(1.361,1.118,.963),ice)*(vis*nl/PI);
  let gullies=smoothstep(.294,.947,relief+.26*(bands-.5)-.34*ravine);
  let variation=mix(.383+.713*gullies,1.,.51*ice);
  // A broken canopy occludes adjacent crowns on the shaded slope.
  let masking=mix(1.,.383+.678*saturate(2.7*nl+.32*crowns),treeline*(1.-ice));
  let underside=vec3f(.042,.066,.023)*(1.-abs(n.y))*(.234+.766*vis);
  let color=albedo*(skylight+underside+sun*masking)*variation*(.574+.497*mix(steppe.w,faults.w,broken));
  return uplandAir(p,d,eye,color);
}
fn distant(p:vec3f,n:vec3f,albedo:vec3f,eye:vec3f,d:f32,leaf:bool)->vec3f{
  let canopy=select(.0,1.,leaf);
  let projected=(f.valleySun*vec4f(p+n*.795+f.sun.xyz*1.29,1.)).xyz;
  let vis=valleyVisibility(projected,.57)*sunThroughCloud(p);
  let nl=saturate(dot(n,f.sun.xyz)+.081*canopy);
  let bounced=vec3f(.194,.278,.421)*(.527+.365*n.y);
  let through=(.02+.319*pow(saturate(-dot(eye,f.sun.xyz)),4.))*canopy;
  let sun=sunColor()*((vis*nl+through*(.18+.82*vis))/PI);
  let variation=noise(p.xz*.387+p.y*vec2f(-.51,.41));
  let flecks=noise(p.xz*.875+p.y*vec2f(.438,.396));
  let light=bounced+sun*(.54+.324*variation+.177*flecks);
  let chalk=mix(vec3f(.51,.496,.454),vec3f(.273,.291,.29),smoothstep(.82,.97,n.y));
  let pigment=select(chalk*(.696+.55*variation),vec3f(.626,.657,.712)*(.41+.696*variation+.51*flecks),leaf);
  return uplandAir(p,d,eye,light*albedo*pigment);
}
// Average density of a stratified atmosphere along a sloping path. Use
// the limit for a horizontal ray to avoid an unstable subtraction.
fn columnDepth(base:f32,top:f32,scale:f32)->f32{
  let floorH=min(base,top);
  let span=abs(base-top)*scale;
  let average=select((1.-exp(-span))/max(.0001,span),1.-.5*span,span<.003);
  return exp(-floorH*scale)*average;
}

fn uplandAir(p:vec3f,d:f32,eye:vec3f,color:vec3f)->vec3f{
  let cosine=-dot(eye,f.sun.xyz);
  let mu=saturate(cosine);
  let start=min(d,mix(.0,AIR_END,select(.0,saturate(f.air.y),f.screen.z==1.)));
  if(start>=d){
    let limit=smoothstep(6320.,7234.,length(p.xz))*(1.-smoothstep(0.,.104,-eye.y));
    if(limit>.001){return mix(color,skyColor(-eye),limit);}
    return color;
  }
  // In the planar reflection the entire path is still analytic.
  let path=d-start;
  let origin=f.eye.xyz-eye*start;
  let base=max(0.,origin.y);
  let top=max(0.,p.y);
  let low=columnDepth(base,top,.0237);
  let high=columnDepth(base,top,.00426);
  let beam=pow(mu,5.);
  // The valley is radially compressed. Along long rays the cross
  // section of air represented by the last kilometre is greater than
  // that represented by the first kilometre past the lake.
  let far=smoothstep(874.,6774.,d);
  let highSun=f.sun.y>.6;
  let molecules=vec3f(.000049,.000069,.000101)*path*(.781+.74*far)*select(1.,1.14,highSun);
  let ochre=vec3f(1.,.967,.917)*(.000072+.000213*far)*high*path;
  let weather=vec2f(.77,.47)*f.eye.w;
  let humid=low*path*.000308;
  var coverage=0.;
  var pooling=0.;
  var amount=0.;
  // Sun cut off by an intervening spur lights much less suspended
  // dust than the next sightline through an open gap in the hills.
  // Use the same world shadow as the rocks, sampled at six depths.
  for(var i=0u;i<6u;i++){
    let u=(f32(i)+.5)*.166666667;
    let volumePoint=mix(origin,p,u);
    let q=(f.valleySun*vec4f(volumePoint,1.)).xyz;
    let lit=textureSampleCompareLevel(fixedSun,lightFilter,ndcToUv(q.xy),1,q.z-.00009);
    let w=(volumePoint.xz-weather)*vec2f(.00177,.00337)+volumePoint.y*vec2f(.0064,-.0168);
    let water=noise(w);
    let fleck=noise(w.yx*3.52+water*1.19);
    let moist=smoothstep(.318,.746,.649*water+.351*fleck);
    let h=exp(-max(0.,volumePoint.y)*.0162);
    pooling+=moist*h;
    amount+=h;
    coverage+=(.71+.29*moist)*lit*sunThroughCloud(volumePoint);
  }
  let lit=coverage*.196;
  let moisture=humid*(.258+1.533*pooling/max(.263,amount));
  let blue=vec3f(.24,.404,.677)*(.829+.27*cosine*cosine);
  let pale=select(vec3f(.24,.313,.421),vec3f(.324,.411,.532),highSun)+
    select(vec3f(.907,.553,.313),vec3f(.822,.766,.651),highSun)*(beam*.618+1.192*pow(mu,15.));
  let steam=vec3f(.457,.53,.591)+vec3f(1.,.751,.481)*(.587*beam+1.169*pow(mu,14.));
  let haze=pale*(.621+.382*lit);
  let mist=steam*(.632+.373*lit);
  let extinction=molecules+ochre+vec3f(moisture);
  let emission=blue*molecules+ochre*haze+moisture*mist;
  let trans=exp(-extinction);
  let scatter=emission/max(extinction,vec3f(.00001));
  let light=mix(scatter,color,trans);
  let edge=smoothstep(6320.,7234.,length(p.xz))*(1.-smoothstep(0.,.104,-eye.y));
  if(edge>.001){return mix(light,skyColor(-eye),edge);}
  return light;
}
fn rampTree(elevation:f32,slope:f32,cloud:f32,grain:f32)->f32{
  let e=elevation+421.*(cloud-.38)+172.*(grain-.41);
  return smoothstep(2300.,2800.,e)*(1.-smoothstep(3683.,4107.,e))*(1.-smoothstep(.21,.47,slope));
}
