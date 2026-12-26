// The original Canelo feather, corneal and horn models all see the same
// physical daylight or moonlight. Replace the earlier city probe volume
// with the surveyed roof aperture, Thames wake field and lamp atlas.
var<private> airCover:f32;
var<private> pinionCover:f32;
var<private> mantleLight:vec2f;
var<private> canalImage:vec4f;
var<private> canalShare:f32;
var<private> enclosed:f32;
var<private> roofGap:f32;
var<private> facingSky:f32;
var<private> riverPupil:vec3f;
fn sunColor()->vec3f{return f.beam.rgb*f.params.y;}
fn featherIrradiance(n:vec3f)->vec3f{
  let upper=dusk(vec3f(.554,.627,.705),vec3f(.037,.061,.105));
  let lower=dusk(vec3f(.237,.195,.161),vec3f(.0047,.0041,.0041));
  let wall=dusk(vec3f(.267,.228,.197),vec3f(.012,.010,.0103));
  let incident=mix(lower,upper,.5+.5*n.y);
  let w=saturate(.784*enclosed+.47*(1.-roofGap));
  // The lit horizon remains visible along the axis of an arch. Return
  // a little of that low light to the upper web in the shelter, keeping
  // the spaces between the down and the darker underside of the wing.
  let normalWeight=saturate(.458+.542*n.y+.631*dot(n.xz,riverPupil.xy));
  let side=canalShare*(1.-roofGap)*mix(facingSky*(.54+.46*n.y),riverPupil.z*normalWeight,hour());
  let across=dusk(vec3f(.11,.092,.076),vec3f(.023,.036,.058))*side;
  return (mix(incident,wall*(.862+.08*n.y),w)+across)*f.params.z;
}
fn riverGlow(n:vec3f)->vec3f{
  let down=saturate(.443-.39*n.y);
  let open=.45+.55*roofGap;
  return dusk(vec3f(.131,.177,.201),vec3f(.0074,.011,.0171))*(down*open*canalShare);
}
fn tideAtWing(p:vec2f)->vec4f{
  let offset=p-f.lake.xy;
  if(f.lake.w<.5||any(abs(offset)>vec2f(46.))){return vec4f(.0);}
  return textureSampleLevel(wingWake,envFilter,.5+offset/96.,0,0.);
}
fn waterLevelAt(p:vec2f)->f32{
  return deepWave(p,.057).z+tideAtWing(p).z;
}
// Positive quadratic angular filter across the two measured openings.
// For opposite, equally bright mouths the linear term vanishes but the
// bearing is still visible in reflection on the wet flight feathers.
fn portalLobe(ray:vec2f)->f32{
  let probe=incidentLamp[2];
  let pair=vec2f(ray.x*ray.x-ray.y*ray.y,2.*ray.x*ray.y);
  return saturate(probe.z+(4.*dot(probe.xy,ray)+2.*dot(incidentLamp[3].xy,pair))/3.);
}
fn castOnWeb(p:vec3f,n:vec3f){
  let light=eagleSun();
  // Offset toward the light just beyond the longest spread primary for
  // building and mast visibility. The close view handles all self overlap.
  airCover=visibility(p+light*1.268,n);
  let q=plane((f.shadow[3]*vec4f(p,1.)).xyz);
  let dx=1./f32(textureDimensions(wingShadows).x);
  let bias=(.000247+dx*.116)*(1.+.66*(1.-abs(dot(n,light))));
  let uv=q.xy;
  let a=vec2f(.733,.319)*dx;
  let b=vec2f(-a.y,a.x);
  let z=q.z-bias;
  var screen=textureSampleCompareLevel(wingShadows,shadeSampler,uv,z)*.317;
  screen+=textureSampleCompareLevel(wingShadows,shadeSampler,uv+a,z)*.171;
  screen+=textureSampleCompareLevel(wingShadows,shadeSampler,uv-a,z)*.171;
  screen+=textureSampleCompareLevel(wingShadows,shadeSampler,uv+b,z)*.171;
  screen+=textureSampleCompareLevel(wingShadows,shadeSampler,uv-b,z)*.17;
  pinionCover=screen;
  // Penetration through a second and third layer at metric optical depths.
  // The projection's light-space extent is eight metres.
  mantleLight=vec2f(textureSampleCompareLevel(wingShadows,shadeSampler,uv,z-.012/8.),
                    textureSampleCompareLevel(wingShadows,shadeSampler,uv,z-.037/8.));
  roofGap=vault(p,n);
  canalShare=f.nearby.x;
  // Under an arch the overhead stone may hide the sky while the low
  // opening is still brilliant across the shoulders and leading edges.
  var horizon=roofGap;
  riverPupil=vec3f(.0,.0,roofGap);
  if(canalShare>.01){
    let axis=unit(vec3f(light.x,.169,light.z));
    horizon=.47*headroom(p+axis*5.18)+.35*headroom(p+axis*11.6)+.18*headroom(p+axis*21.4);
    if(dark()&&roofGap<.999){
      let arc=incidentLamp[2];
      riverPupil=vec3f(arc.xy*2.,arc.w);
      let east=portalLobe(axis.xz);
      horizon=mix(horizon,.634*east+.366*arc.w,1.-roofGap);
    }
  }
  // The sharp disk and the broad patch of bright atmosphere around
  // it have different apparent diameters above the river. At a bridge
  // allow the bright patch to disappear smoothly over the entrance.
  facingSky=mix(roofGap,horizon,canalShare);
  let returnLight=canalShare*(1.-roofGap)*horizon;
  enclosed=saturate(.864*f.weather.y+.756*(1.-roofGap)-.508*returnLight);
  canalImage=vec4f(.0);
  if(canalShare>.001){
    let ray=vec3f(light.x,-light.y,light.z);
    let hit=p+ray*max(.02,p.y)/max(.15,light.y);
    let glint=visibility(hit,vec3f(0.,1.,0.))*solarDimmer(hit);
    let energy=glint*canalShare*(.021+.47*pow5(1.-light.y));
    canalImage=vec4f(ray,energy);
  }
}
// Axes and wetting travel with a primary. Bare skin, eyes and tufts
// have no continuous comb of hooks and use the ordinary lamp response.
struct VaneCoat {
  web:vec3f, barb:vec3f, hook:vec3f, edge:f32, wear:f32,
  film:f32, comb:f32, shaft:f32, cover:f32,
}
fn litWeb(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,thin:f32)->vec3f{
  return gasWeb(p,n,v,diff,rough,thin,VaneCoat());
}
// A warm rim requires a visible flame. Filter glossy and transmitted light
// together with the same carrier shadow and the same metric attenuation.
fn gasWeb(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,thin:f32,coat:VaneCoat)->vec3f{
  if(!dark()||gasCount()==0u){return vec3f(0.);}
  let tile=vec2i(floor((p.xz-f.lightField.xy)*f.lightField.z));
  if(any(tile<vec2i(0))||any(tile>=vec2i(i32(f.lightField.w)))){return vec3f(0.);}
  let cell=u32(tile.x)+u32(f.lightField.w)*u32(tile.y);
  let end=lightBins[cell+1u];
  var total=vec3f(0.);
  let edge=1.-saturate(dot(n,v));
  for(var i=lightBins[cell];i<end;i++){
    let g=gas[lightBins[i]];
    let u=g.p.xyz-p;let d2=dot(u,u);
    if(d2>g.energy.w){continue;}
    let l=u*inverseSqrt(d2+.000001);
    let nl=dot(n,l);
    let face=select(n,-n,coat.cover>.0&&nl<.0);
    let path=lampPath(p,face,u,g.p.w,g.tile,g.orientation);
    let beam=screenedLight(g.sector,-u.xz)*square(1.-d2/g.energy.w)*path/(d2+g.p.w*g.p.w);
    let gloss=distribution(n,v,l,clamp(rough+g.p.w*.137,.193,.92),vec3f(.041));
    let through=thin*(.023+.647*saturate(-nl)+.495*pow5(saturate(-dot(l,v)))+.283*(1.-abs(nl)));
    let warm=vec3f(1.,.607,.373)*through*(.014+.164*edge*edge);
    var scattering=vec3f(.814*gloss)+warm;
    if(coat.cover>.0&&beam>.0&&path>.043){
      // The globe subtends an appreciable angle at a close pass. Let
      // the broad isotropic return carry some of this energy. Farther
      // away a pin of light travels out along the curved flight feather.
      let aperture=square(g.p.w)/(d2+square(g.p.w));
      let sharp=.94/(1.+12.*aperture);
      let access=smoothstep(.043,.63,path);
      let directed=wetFlightFeather(l,v,unit(l+v),coat.web,coat.barb,coat.hook,
          coat.edge,coat.wear,coat.film,coat.comb,coat.shaft,coat.cover);
      let share=access*sharp*(.22+.78*coat.film);
      scattering=mix(scattering,directed+warm,share);
    }
    total+=g.energy.rgb*beam*(diff*(saturate(nl)+.071)/PI+scattering);
  }
  return total*(.88+.29*thin)/(1.+1.82*total);
}

// The corneal UVs measure transverse distance from the optical axis.
// Recover the axis from the two *curved* surface tangents. Trace a ray
// through the tear film and aqueous humour to the plane of the iris.
fn cornealAxis(n:vec3f,t:vec3f,b:vec3f,uv:vec2f)->vec3f{
  let xy=uv*(9.54/15.1);
  let z=sqrt(max(.061,1.-dot(xy,xy)));
  let tx=t*sqrt(1.-square(xy.y));
  let by=b*sqrt(1.-square(xy.x));
  return unit(n*z-tx*xy.x-by*xy.y);
}
fn raptorEye(p:vec3f,n:vec3f,eye:vec3f,t:vec3f,b:vec3f,uv:vec2f,pixel:f32,cover:f32,skyLight:vec3f)->vec3f{
  let xy=uv*(9.54/15.1);
  let z=sqrt(max(.061,1.-dot(xy,xy)));
  let tx=t*sqrt(1.-square(xy.y));
  let by=b*sqrt(1.-square(xy.x));
  let pole=unit(n*z-tx*xy.x-by*xy.y);
  let forward=unit(tx+pole*xy.x);
  let up=unit(by+pole*xy.y);
  let into=refract(-eye,n,.747);
  let depth=max(.0,(z-.749)*1.583)/max(.27,-dot(into,pole));
  let disk=uv+depth*vec2f(dot(into,forward),dot(into,up))+vec2f(-.012,.022);
  let radius=length(disk);
  let q=disk/max(.12,radius);
  let light=f.sun.xyz;
  let facing=saturate(dot(pole,light));
  let filterWidth=clamp(pixel,.004,.165);

  // Continuous polar noise in the stroma avoids a seam across the iris.
  // Irregular dark crypts cut through the two layers of radial fibres.
  let cloud=noise(8.13*disk+3.5*q);
  let stripe=noise(16.3*q+4.27*disk+cloud);
  let fleck=noise(55.23*q+9.2*disk+1.24*stripe);
  let grain=mix(.5,fleck,1.-smoothstep(.007,.037,pixel));
  let cords=(stripe*.44+grain*.56);
  let fringe=radius+.021*(grain-.5);
  let pupilSize=.447+.019*sin(2.37*f.eye.w)+.029*(1.-facing);
  let ring=radius-pupilSize+.032*(cloud-.5);
  let crypts=smoothstep(.53,.812,stripe*.46+cloud*.54)*(1.-smoothstep(.041,.242,abs(ring-.15)));
  let collar=smoothstep(.039,.107,ring)*(1.-smoothstep(.13,.237,ring));
  let lip=1.-smoothstep(.011,.061,abs(ring-.136+.063*stripe));
  let border=smoothstep(.831,.989,radius+.039*stripe);
  let stain=saturate(.709*cords+.32*cloud+.081*collar-.239*crypts);
  var iris=mix(vec3f(.035,.013,.006),vec3f(.411,.182,.058),stain*stain);
  iris+=vec3f(.147,.087,.033)*(lip*.43+smoothstep(.62,.949,cords)*.51);
  iris=mix(iris,vec3f(.012,.006,.003),.971*border);
  iris*=smoothstep(pupilSize-.017-filterWidth,pupilSize+.019+filterWidth,fringe);
  let hood=disk.y+.246*disk.x;
  let shelf=1.-smoothstep(-.354,.613,hood);
  let aperture=roofGap;
  let indirect=featherIrradiance(pole);
  let reflected=reflect(-eye,n);
  let surf=foamReturn(p,pole,reflected,aperture);
  let fill=mix(indirect,skyLight,.627)+riverGlow(pole)+.88*surf.rgb;
  // Return through the translucent stroma opposite the opening of
  // the lid. This narrow crescent travels with the incident light.
  let face=vec2f(dot(light,forward),dot(light,up));
  let crescent=smoothstep(.281,.797,-dot(face,disk))*(1.-border);
  let irisSun=sunColor()*cover*facing*(.187+.318*crescent);
  let pigment=iris*(fill+irisSun)*(.191+.932*shelf);

  // The membrane sweeps from the medial canthus, pauses briefly, then
  // draws back. The two passages occupy a fraction of a second. The
  // intervals follow simulation time and lengthen between sweeps.
  let clock=f.eye.w;
  let epoch=floor(clock/5.781);
  let jitter=hash(vec2f(epoch,11.777));
  let phase=clock-5.781*epoch-1.156-3.671*jitter;
  let blink=smoothstep(0.,.087,phase)*(1.-smoothstep(.106,.243,phase));
  // The translucent third eyelid protects the cornea while immersed.
  // On the way up it leaves a clear view as the head lifts.
  let water=(1.-smoothstep(.009,.457,p.y))*smoothstep(.417,.953,f.dive.x);
  let close=max(blink,water);
  let edge=uv.x+.239*uv.y+.253*square(uv.y+.37)-mix(1.67,-1.41,close);
  let veil=smoothstep(-filterWidth,.031+filterWidth,edge);
  let moisture=1.-smoothstep(.009,.046+filterWidth,abs(edge));
  let membrane=vec3f(.128,.191,.223)*(.77+.23*cloud)*(.377+.713*shelf);
  let tissue=mix(pigment*.349+membrane,pigment*.853+.101*membrane,smoothstep(.0,.54,water));
  let base=mix(pigment,tissue,veil)+vec3f(.038,.047,.05)*moisture;

  // The environment moves over the cornea as the head stabilises in
  // a turn. The highlight depends on the sun, lid, and tear film.
  let film=unit(n+(.058*moisture-.011*veil)*forward);
  let mirror=reflect(-eye,film);
  let view=saturate(dot(eye,film));
  let fresnel=.0229+.86*pow5(1.-view);
  let strip=smoothstep(-.048,.118,mirror.y);
  // An oblique glimpse under the brow. Resolve the bright sky
  // in this part of the cornea even when the iris is in shade.
  let through=smoothstep(.093,.783,mirror.y);
  // Convolve the broad sky with the footprint of the curved tear
  // film. The solar disc is resolved once, in sparkle below.
  let overhead=filteredSky(mirror,.037+filterWidth*1.7);
  let daylight=min(vec3f(2.17),overhead)*(.51+.49*aperture);
  let upper=mix(daylight,overhead*aperture,.593*through);
  let skyGap=smoothstep(.166,.369,mirror.y)*(1.-smoothstep(.437,.698,mirror.y));
  let clearSky=skyGap*mix(1.,.082,hour())*mix(.237,1.,aperture)*smoothstep(-.173,.567,dot(pole,mirror));
  let lower=featherIrradiance(vec3f(0.,-1.,0.))+riverGlow(n);
  let reflectedWater=canalImage.w*sunColor()*exp(-square(length(mirror-canalImage.xyz)/(.213+filterWidth)));
  let sky=mix(lower,upper,strip)+clearSky*vec3f(.618,.786,1.073);
  let lid=1.-smoothstep(.451,.791,uv.y+.226*uv.x+.37*square(uv.x));
  let focus=length(mirror-light);
  let cone=.028+filterWidth*.933;
  let core=exp(-square(focus/cone))*.00247/(cone*cone);
  let halo=.041*exp(-square(focus/.105));
  let sparkle=(core+halo)*sunColor()*cover;
  // Account for the angular area of a pixel on the tear film. The
  // narrow strip of sky grows fainter as it becomes less resolved.
  let width=.157+1.14*filterWidth;
  let gleam=smoothstep(-.072,.23,mirror.y)*exp(-square((mirror.y-.283)/width));
  let gap=clearSky*gleam*vec3f(.219,.312,.383)*(.168/width);
  let globe=dusk(vec3f(.379,.547,.663),vec3f(.021,.035,.047))*surf.w*(.711+airCover);
  return base+.00041+lid*((sky+globe)*fresnel+sparkle+moisture*.073+gap+.144*reflectedWater);
}

// Face UVs are in millimetres. X increases along the growth direction
// of the bill, y is measured around it. A different strip represents
// the two rims of the gape and the pleated skin surrounding the eye.
// Output tangent slopes, relative diffuse reflectance, roughness.
fn rhamphotheca(st:vec2f,pixel:f32,color:vec3f)->vec4f{
  let top=st.x<143.;
  let corner=st.x>363.;
  let ring=st.x>261.&&!corner;
  let skin=ring||corner;
  let wax=select(smoothstep(.049,.273,color.r-color.b),1.,skin);
  let hard=1.-wax;
  let worn=select(0.,smoothstep(88.,112.,st.x),top);
  let polish=hard*(.773+.227*worn);
  let wet=select(0.,1.-smoothstep(.116,.692,st.y),ring);
  let fine=1.-smoothstep(.077,.317,pixel);
  let mid=1.-smoothstep(.414,1.71,pixel);
  var slope=vec2f(0.);
  var colorScale=1.;
  let smoothness=.564-.206*polish-.284*wet;
  var roughness=smoothness;
  if(mid>.0&&st.x>8.){
    // A few worn facets remain visible when the fine scuffes
    // are already below the footprint of a pixel.
    let mark=noise(st*vec2f(.183,.572));
    let grain=noise(st*vec2f(.388,.79)+mark);
    let scuff=smoothstep(.69,.914,grain+.239*(mark-.51))*mid*hard;
    let scaleMark=(.189*grain+.26*mark-.21)*mid;
    colorScale+=scaleMark+.584*scuff;
    slope+=vec2f(scaleMark*.126,.086*scuff-.012*scaleMark);
    roughness+=.078*scuff+.126*scaleMark;
    let q=st+vec2f(.217,-.451)*noise(st*.125);
    let fold=noise(q*vec2f(1.3,.327));
    let vein=noise(q*vec2f(.131,.963)+fold*.079)-.5;
    let scale=vec2f(.818,.566);
    let cell=noise(q*scale)-.5;
    let pore=noise(q*scale+.518)-.5;
    let ripple=noise(q*vec2f(1.819,.314)+.034*vein)-.5;
    slope+=mid*mix(vec2f(.022*cell+.037*ripple,.086*vein),.163*vec2f(pore+.31*ripple,cell),wax);
    colorScale+=mid*(mix(.206*vein+.179*cell+.162*ripple,.216*pore+.181*cell+.084*(fold-.5),wax));
    roughness+=mid*(.104*cell+.062*vein);
    if(fine>.0){
      // Longitudinal scratches and interrupted cross-grain growth.
      let groove=noise(q*vec2f(.373,3.99)+.096*fold);
      let scratch=smoothstep(.649,.894,groove)*smoothstep(.33,.712,fold);
      let lines=noise(q*vec2f(1.338,7.39)+.471*vein)-.5;
      let pebble=q*3.87+cell*.264;
      let a=noise(pebble)-.5;
      let c=noise(pebble+.631)-.5;
      let seam=smoothstep(.184,.491,a);
      let pits=1.-smoothstep(-.461,-.289,c);
      let raised=mix(vec2f(.062*c,.083*lines+.054*(groove-.5)),vec2f(.26*c,.237*a),wax);
      slope+=fine*raised;
      let keratin=.477*scratch+.164*(groove-.5)+.216*lines;
      colorScale+=fine*(mix(keratin,.195*seam-.228*pits+.091*a,wax));
      roughness+=fine*(.108*c+.063*lines+.052*scratch);
    }
  }
  return vec4f(slope,colorScale,clamp(roughness,.259,.689));
}

// Non-iridescent pennaceous vanes. Two tilted elliptical specular
// distributions, pigment from the cortex and diffuse medulla, and warm
// transmission through the open web. The feather frame follows the
// deformed UV gradients, including the independent terminal primaries.
// At portrait distances one texel of a long vane covers several barbs.
// Continue the web down to the scale of interlocked fibres. Both bands
// are attached to the shaft. Attenuate each against its actual footprint
// in the final view, including grazing angles and a tapering feather.
fn vaneRidges(uv:vec2f,dx:vec2f,dy:vec2f)->vec3f{
  let uv8=uv*vec2f(8.,4.);
  let sheet=floor(uv8);
  let st=fract(uv8);
  let u=(st.x-.5)*2.066116;
  let v=(st.y-.009)*1.01833;
  let side=sign(u);
  let largeVane=sheet.x<3.;
  let cap=select(6.1,13.6,sheet.x==1.||sheet.x==2.);
  let radius=sqrt(max(.00013,1.-pow(max(0.,v),cap)));
  let fan=select(.303,.163,largeVane);
  let chord=fan*radius;
  let reach=abs(u)*(1.+.071*abs(u));
  let slope=chord*reach;
  let curve=v-slope;
  let dv=1.+reach*fan*cap*.5*(1.-radius*radius)/(radius*max(.021,v));
  let normal=vec2f(-side*chord*16.53*(1.+.142*abs(u)),dv*4.07332);
  let pixel=length(vec2f(dot(dx,normal),dot(dy,normal)));
  let clusters=select(83.,169.,largeVane);
  let size=pixel*clusters;
  if(size>1.19){return vec3f(0.);}
  let tag=dot(sheet,vec2f(31.74,9.37))+side*47.29;
  let offset=(noise(vec2f(v*18.3+tag,2.77*u))-.5)*.023*abs(u)*radius;
  let pos=(curve+offset)*clusters;
  let band=1.-smoothstep(.419,1.19,size);
  let groups=vec2f(pos+tag,3.41*u+tag);
  let ridge=noise(groups)-.5;
  let curl=noise(groups+vec2f(.857,0.))-.5;
  let fine=1.-smoothstep(.159,.574,size);
  var filament=.0;
  if(fine>.001){
    let small=vec2f(3.11*pos+tag+ridge*.46,4.13*reach);
    let shaft=noise(small)-.5;
    let lip=noise(small+vec2f(.88,0.))-.5;
    filament=fine*(shaft-.79*lip);
  }
  let strength=smoothstep(.0,.063,reach);
  let groove=(.174*ridge-.136*curl)*band+.368*filament;
  let sheen=(.216*ridge-.165*curl)*band+.331*filament;
  return strength*vec3f(side*groove,-groove*.617,sheen);
}
fn vaneLobe(v:vec3f,l:vec3f,h:vec3f,n:vec3f,axis:vec3f,ax:f32,ay:f32)->f32{
  let nl=dot(n,l);
  let nv=dot(n,v);
  let nh=dot(n,h);
  if(min(nl,min(nv,nh))<.0001){return 0.;}
  let y=unit(cross(n,axis));
  let x=cross(y,n);
  let ht=vec3f(dot(h,x)/ax,dot(h,y)/ay,nh);
  let d=1./(PI*ax*ay*square(dot(ht,ht)));
  let vStretch=vec3f(dot(v,x)*ax,dot(v,y)*ay,nv);
  let lStretch=vec3f(dot(l,x)*ax,dot(l,y)*ay,nl);
  let masking=.5/(nl*length(vStretch)+nv*length(lStretch));
  let vh=saturate(dot(h,v));
  let f0=mix(.041,.85,pow5(1.-vh));
  return min(1.7,d*masking*f0*nl);
}
// A rain-darkened flight feather has two lobes in a small, hard source.
// A thin film carries an elongated highlight along the interlocked web.
// The rounded, exposed barbs scatter light around a cone even as the
// broad web turns away. Resolve the cone longitudinally about the barb
// and a wider, weaker cone about the little crossing hooks.
fn wetFlightFeather(l:vec3f,v:vec3f,h:vec3f,normal:vec3f,barb:vec3f,hook:vec3f,
    webEdge:f32,worn:f32,film:f32,comb:f32,shaft:f32,visible:f32)->vec3f{
  let facing=saturate(dot(v,normal));
  let side=abs(dot(l,normal));
  let tangent=dot(barb,l+v);
  let tilted=dot(hook,l+v);
  let narrow=exp(-square(tangent)*mix(5.14,12.65,film));
  let wide=exp(-square(tilted)*3.87);
  let coat=vaneLobe(v,l,h,normal,barb,mix(.32,.186,film),mix(.437,.337,film));
  let fibres=(.711*narrow+.289*wide)*(.26+.74*comb);
  // Frayed margins present their ends to a grazing lamp. Down at the
  // sheath the same ray is absorbed. The shafts interrupt the wet comb.
  let grazing=1.-smoothstep(.052,.642,side);
  let forward=smoothstep(-.18,.72,-dot(l,v));
  let spread=(.074+.926*forward)*(.12+.88*grazing);
  let fray=saturate(.065+webEdge+.66*worn+.30*pow5(1.-facing));
  let gaps=(.21+.79*comb)*(1.-.936*shaft);
  let passing=fray*(.26*gaps+1.3*fibres)*spread;
  let tint=mix(vec3f(.665,.322,.102),vec3f(.986,.694,.349),fray);
  let spec=coat*(.325+.61*film)*(.28+.72*comb);
  return visible*(vec3f(spec)+tint*passing);
}
fn featherSky(r:vec3f,rough:f32)->vec3f{
  let ground=featherIrradiance(vec3f(0.,-1.,0.));
  return mix(ground,filteredSky(r,rough*rough),smoothstep(-.43,.17,r.y));
}
// The barbs part around tracks of water. Keep the groups, the footprint
// of the contact lens and the crest of the beads attached to the web.
fn soakedVane(uv:vec2f,tuft:bool,v:vec3f,n:vec3f,x:vec3f,y:vec3f,film:f32,
              pixel:f32,cover:f32,white:vec3f,base:vec3f)->vec3f{
  let mm=uv*select(vec2f(583.,1129.),vec2f(182.,225.),tuft);
  let width=select(1.17,.76,tuft);
  let groups=mm.x*.551+5.8*noise(mm*vec2f(.024,.0111))-.114*mm.y;
  let detail=1.-smoothstep(1.36,4.81,pixel);
  // Under a long lens the nearest barbs can part around a drop. In a
  // chase view keep only the integral of unresolved gaps to avoid
  // crawling, especially where the flight feathers point at the eye.
  let ridge=mix(noise(vec2f(groups*.263,mm.y*.019)),.5,smoothstep(2.8,8.6,pixel));
  let groove=mix(ridge,noise(vec2f(groups,mm.y*.038)),.84*detail);
  let split=(1.-smoothstep(.184,.397,groove))*(1.-smoothstep(.72,2.94,pixel));
  let cool=base*(1.-.429*split);
  let bend=(groove-.48)*.263;
  let axis=unit(n+x*bend);
  let r=reflect(-v,axis);
  let angle=saturate(dot(v,axis));
  let edge=.021+.407*pow5(1.-angle);
  let sky=white*edge*(.243+.936*groove)*(.362+.638*smoothstep(-.46,.52,r.y));
  let halo=1.+.64*smoothstep(2.47,8.31,pixel);
  let beam=sunColor()*cover*pow(saturate(dot(r,f.sun.xyz)),276./halo)*(.114/halo);
  var liquid=cool*(.841+.168*ridge)+sky+beam;
  if(pixel<5.27){
    let q=mm*vec2f(.114,.091)/width;
    let cell=floor(q);
    let radius=.081+.229*pow(hash(cell+31.),2.03)*film;
    let uvLocal=fract(q)-.5-.341*(vec2f(hash(cell-92.),hash(cell.yx+17.))-.5);
    let xy=uvLocal/radius;
    let d=dot(xy,xy);
    let filterRadius=clamp(.094*pixel/(radius*width),.13,1.48);
    let coverage=(1.-smoothstep(1.-filterRadius,1.+filterRadius,sqrt(d)))*
      smoothstep(.213,.682,hash(cell))*(1.-smoothstep(.97,5.27,pixel));
    if(coverage>.001){
      let cap=unit(n*sqrt(max(.091,1.-.83*d))+.91*(x*xy.x+y*xy.y));
      let reflection=reflect(-v,cap);
      let spec=pow(saturate(dot(reflection,f.sun.xyz)),57.)*cover;
      let rim=1.-saturate(dot(v,cap));
      let light=mix(vec3f(.036,.031,.022),white,smoothstep(-.53,.239,reflection.y));
      let front=smoothstep(-.071,.411,xy.y);
      let drop=cool*(.417+.983*front)+light*(.063+.263*rim)+sunColor()*spec*.196;
      liquid=mix(liquid,drop,coverage);
    }
  }
  return mix(base,liquid,film);
}
fn webAxes(n:vec3f,forward:vec3f,side:vec3f,uv:vec2f,tuft:bool)->mat2x3f{
  let tip=fract(uv.y*select(4.,3.,tuft));
  // The rectangular UV grid contracts to a point. Estimate the axis
  // from the local chord as the ellipse closes, to keep the sunlight
  // from breaking into triangles at the ends of the long primaries.
  let shaftAxis=unit(cross(n,side));
  let parallel=shaftAxis*sign(dot(shaftAxis,forward));
  let strand=unit(mix(forward-n*dot(n,forward),parallel,smoothstep(.631,.976,tip)*.927));
  let ortho=unit(cross(n,strand));
  let transverse=ortho*sign(dot(ortho,side));
  return mat2x3f(strand,transverse);
}
// A short-lived source absent from the static probes. Estimate the
// projected solid angle of the aerated water under either shoulder.
// Its albedo, unlike the unbroken surface, is high at all angles.
fn foamReturn(p:vec3f,n:vec3f,r:vec3f,access:f32)->vec4f{
  if(p.y<-.09||canalShare<.004){return vec4f(.0);}
  let wake=tideAtWing(p.xz);
  let bubbles=saturate(wake.w);
  let energy=bubbles*canalShare/(1.+.428*square(p.y));
  let nd=saturate(.27-.59*n.y);
  let solar=sunColor()*(f.sun.y/PI)*airCover;
  let incident=solar+featherIrradiance(vec3f(0.,1.,0.))*(.34+.66*access);
  let light=incident*vec3f(.497,.462,.401)*energy;
  let gloss=smoothstep(-.117,.991,-r.y);
  return vec4f(light*nd,gloss*energy);
}
// The horn, cere, gape and toe scales face the same pool of
// aerated water as the feathers. The ordinary material response
// already includes the sky, local occlusion and non-foaming water.
fn keratinBounce(p:vec3f,n:vec3f,v:vec3f,base:vec3f,rough:f32,ao:f32,id:u32,uv:vec2f)->vec3f{
  let shell=id==37u;
  if(!shell&&canalShare<=0.){return vec3f(0.);}
  let r=reflect(-v,n);
  let access=roofGap;
  let foam=foamReturn(p,n,r,access);
  let wet=smoothstep(.14,.971,f.dive.z);
  let cavity=.263+.737*ao;
  let facing=saturate(dot(n,v));
  let reflection=.021+.527*pow5(1.-facing);
  let broad=dusk(vec3f(.379,.547,.663),vec3f(.021,.035,.047))*foam.a*(.711+airCover);
  // Use the live reflected sun from the same column through the lake.
  let spread=.207+.418*rough*rough;
  let halo=exp(-square(length(r-canalImage.xyz)/spread))*canalImage.w*sunColor();
  let gloss=(broad*reflection+.321*halo)*wet;
  let bounced=base*foam.rgb*(.233+.132*wet);
  var transmitted=vec3f(0.);
  if(shell){
    // The yellow wax and the softer edge of the gape scatter
    // sunlight across a short path even when the jaw shades itself.
    let yellow=smoothstep(.051,.197,base.r-base.b);
    let soft=select(.041,.071,uv.x>363.);
    let edge=.417+.583*pow(1.-facing,1.87);
    let through=saturate(-dot(f.sun.xyz,n));
    let wrap=yellow*(soft*through*edge+.008);
    transmitted=base*vec3f(.951,.673,.212)*wrap*sunColor()*airCover;
  }
  let lower=shell&&uv.x>129.&&uv.x<260.;
  // Occlusion under the hooked upper mandible, and fine transverse
  // relief of the softer wax continuing into the cornified edge.
  let lip=smoothstep(164.,217.,uv.x);
  let wax=1.-smoothstep(6.7,17.4,abs(uv.y));
  let bill=select(.951,.409+.389*lip+.158*(1.-wax),lower);
  let irregular=select(1.,.863+.247*noise(uv*vec2f(.171,.297)),shell);
  return (bounced+gloss+transmitted)*cavity*bill*irregular;
}
// Water bridges neighbouring barbs before it fills the deeper gaps.
// A broad patch of the actual sky travels down the cambered web. Resolve
// its principal direction on the bundle, keeping the fine dry grooves
// in the pigment lobe. Rough masking limits the grazing reflection.
fn webWater(p:vec3f,v:vec3f,web:vec3f,barb:vec3f,rake:f32,rough:f32,
    film:f32,uncovered:f32,sky:vec3f,back:vec3f,down:bool)->vec3f{
  let cosine=saturate(dot(web,v));
  let reflected=reflect(-v,web);
  let tilt=square(dot(barb,v));
  let spread=mix(.115,.296,rough)*(.76+.61*tilt);
  let distanceFromPlane=sqrt(square(cosine)+square(spread)*(1.-square(cosine)));
  let mask=2.*cosine/max(.0001,cosine+distanceFromPlane);
  let fresnel=.0204+.9796*pow5(1.-cosine);
  // Bias the mean ray toward the middle of the visible lobe as the
  // grazing side falls below the feather. Cloud lighting has no disc.
  let bundle=unit(reflected+spread*(1.-cosine)*web);
  let aperture=smoothstep(-.28,.395,bundle.y);
  let slit=1.-enclosed*(1.-smoothstep(.046,.85,bundle.y))*.78;
  let mouth=saturate(riverPupil.z+.88*dot(bundle.xz,riverPupil.xy));
  let access=roofGap*slit+(1.-roofGap)*canalShare*mouth*(1.-.78*aperture);
  let ambient=wetSky(p,bundle,.174+.292*rough);
  let opening=mix(.56*sky+.44*back,ambient,aperture*access);
  let strength=film/(.165+.91*film);
  let panel=uncovered*strength*select(1.,.628,down);
  let silver=opening*(fresnel*mask)*(.524+.758*rake);
  // A second pass through neighbouring barbules filters the same
  // hemisphere through the feather. Keep the unexposed side dark.
  let facing=saturate(.4+.6*web.y);
  let veil=(.69*sky+.31*opening)*(.15+.85*facing)*(.377+.623*rake);
  // The cosine integral is small under an arch, but a wet barb can
  // still see light from a low opening. Use that directional aperture
  // for the narrow lobe and its solid angle for the neighbouring barbs.
  // The ground return is the same light seen over a rough water path.
  let low=(1.-roofGap)*canalShare;
  let horizontal=1.-smoothstep(.086,.71,abs(bundle.y));
  let crossing=horizontal*(.419+.581*aperture);
  let hinge=saturate(riverPupil.z+.718*dot(web.xz,riverPupil.xy));
  let bent=(.254+.746*facing)*(.453+.547*rake);
  let narrowReturn=mouth*crossing*(.153+.85*fresnel*mask);
  let transmitted=hinge*(.337+.512*spread);
  let arch=horizon(bundle)*low*bent*(narrowReturn+transmitted);
  // In lane light the barbs spread a narrow slit of overhead sky across
  // their convex upper faces. It fades into the open hemispherical case.
  let court=(1.-canalShare)*f.weather.y*roofGap;
  let rainSky=ambient*(.093+.286*aperture)*bent*court;
  return panel*(silver+veil*mix(.036,.174,hour())+hour()*(arch+rainSky));
}
// Wet fibres present cylindrical faces to the opposing openings. The
// vane blocks low sky behind it, and the hooked barbs receive a broad
// lobe across their tangent. Do not fill an unlit shoulder uniformly.
fn archSheen(web:vec3f,ray:vec3f,v:vec3f,barb:vec3f,fibre:f32,
             film:f32,cortex:f32,lie:f32,edge:f32)->vec3f{
  let arch=canalShare*(1.-roofGap);
  if(!dark()||arch<=.001){return vec3f(.0);}
  let axial=portalLobe(ray.xz);
  let hook=portalLobe(-v.xz);
  // riverAperture integrates all elevations. A specular fibre views
  // a much narrower band near the horizon. Integrate a normalised
  // Cauchy lobe over the available strip separately for water and
  // barbs. A slit can fill the narrow lobe but still illuminate only
  // a fraction of the surrounding feather. A sealed vault stays dark.
  let arc=.794*axial+.206*hook;
  let width=mix(.038,.013,film);
  let strip=atan(arc/width)/atan(1./width);
  let spread=atan(arc/.128)/atan(1./.128);
  let sky=vec3f(.045,.068,.109);
  let height=1.-smoothstep(.073,.749,abs(ray.y));
  let crossBarb=square(1.-square(dot(barb,v)));
  let high=pow5(1.-saturate(dot(web,v)));
  let coat=(.172+.828*high)*(.172+.828*height);
  let curl=(.139+.861*lie)*(.413+.727*crossBarb);
  let stack=saturate(.469+.531*web.y)*fibre*(1.-.59*cortex);
  let area=arch*(1.19-.19*arch);
  let sheen=strip*(.579+1.438*coat)*curl;
  let scatter=spread*(.367+.695*edge*crossBarb)*(.342+.658*lie);
  return sky*area*stack*(sheen+scatter);
}
// The wet web of a primary has a broad return from cylindrical barbs
// as well as a narrow specular streak along its polished edge. The
// former peaks where light and eye project to opposite angles along
// a barb. Keep the four irradiance moments separate so that a lamp
// behind the shoulders never cancels one ahead beyond the arch.
fn crossingSheen(web:vec3f,v:vec3f,barb:vec3f,tint:vec3f,film:f32,
                 fibre:f32,loose:f32,edge:f32,thinning:f32)->vec3f{
  if(!dark()||canalShare<=.0){return vec3f(.0);}
  let across=1.-square(dot(v,barb));
  let facing=saturate(dot(v,web));
  let bevel=.18+.82*pow5(1.-facing);
  var sum=vec3f(.0);
  for(var i=4u;i<12u;i+=2u){
    let received=incidentLamp[i];
    if(received.w<.0000001){continue;}
    let mean=incidentLamp[i+1u].xyz/received.w;
    let agree=saturate(length(mean));
    let l=unit(mean);
    let nl=dot(l,web);
    let halfWay=unit(l+v);
    let longitudinal=dot(barb,halfWay);
    let width=.109+.098*(1.-film)+.47*(1.-agree);
    let strand=square(width*width/(width*width+square(longitudinal)));
    let crest=pow(saturate(dot(halfWay,web)),9.);
    let dielectric=.04+.63*pow5(1.-saturate(dot(l,halfWay)));
    let silk=agree*(.36+.64*film)*(.253+.747*across)*(.11+.89*smoothstep(-.54,.34,nl));
    let specular=silk*(strand*(.415+1.45*bevel)+crest*dielectric*3.58);
    let ahead=pow5(saturate(-dot(v,l)));
    let through=(.116+.551*thinning)*(.145+.226*edge+.48*ahead+.41*saturate(-nl));
    let lamp=tint*(.104+.462*saturate(nl))+vec3f(.992,.799,.46)*through;
    let wet=specular+(.026+.113*bevel)*silk;
    sum+=received.rgb*(lamp+wet);
  }
  return sum/(1.+2.8*sum)*fibre*(.41+.59*loose);
}
fn featherBSDF(p:vec3f,n:vec3f,ng:vec3f,v:vec3f,pigment:vec3f,rough:f32,occlusion:f32,
      strand:vec3f,transverse:vec3f,uv:vec2f,measure:vec4f,tuft:bool,retained:f32,shade:f32,sky:vec3f,head:f32)->vec3f{
  if(birdLevel()>.5){return nightPlumage(p,n,ng,v,pigment,rough,occlusion,strand,transverse,uv,measure,tuft,retained,shade,sky,head);} // night-steam
  let l=eagleSun();
  let h=unit(l+v);
  let st=fract(uv*select(vec2f(8.,4.),vec2f(6.,3.),tuft));
  let tile=select(floor(uv.x*8.),6.,tuft);
  let u=2.*st.x-1.;
  let a=abs(u);
  let tip=st.y;
  let major=tile<3.;
  let shaft=1.-smoothstep(.002,.025+.027*(1.-tip),a);
  let edge=max(smoothstep(.725,1.,a),smoothstep(.864,1.,tip));
  let ind=smoothstep(-.064,.064,u)*2.-1.;
  let spread=select(.341,.559,major)-.217*tip*tip+.128*rough;
  let barb=unit(strand+transverse*(ind*spread));
  let hook=unit(transverse*.904-strand*(ind*.681));
  let nl=dot(n,l);
  let nv=saturate(dot(n,v));
  let through=saturate(dot(v,-l));
  let along=dot(ng,l);
  let saturation=max(retained,f.dive.z*select(.91,.84,tuft));
  var cling=1.;
  if(saturation>.006){cling=.72+.52*noise(uv*vec2f(47.48,31.6));}
  let film=saturate(saturation*cling*(1.212-.39*measure.w-.217*shaft));
  // The dry primaries show a cooler moving stripe of reflected sky
  // above warm umber. The cortex is more translucent near a worn edge.
  let wear=smoothstep(.41,.927,tip)*smoothstep(.018,.46,1.-measure.w);
  // Light crossing a wet web travels further through the underlying
  // pigment before it can escape. Absorption varies from dark primaries
  // to the tawny mantle. Only the transmitted component takes this tint.
  let grainTint=mix(vec3f(1.172,1.017,.891),vec3f(1.415,1.156,.996),wear);
  let absorption=select(vec3f(.096,.319,.643),vec3f(.314,.502,.678),major);
  let base=pigment*select(1.184,.955,major)*grainTint*exp(-film*absorption);
  let tone=saturate(7.53*dot(base,luminance));
  let ao=saturate((occlusion-.269)*1.368);
  let other=riverGlow(n);
  // Evaluate both sides of the feather using the same doorway, bank
  // or arch. Light from the opposite hemisphere filters through a worn
  // web. The thicker mantle receives the warm second bounce from below.
  let across=featherIrradiance(-n)+riverGlow(-n);
  let aperture=roofGap;
  let featherTint=sqrt(clamp(base,vec3f(.0),vec3f(.768)));
  let reserve=(1.-ao)*(.146+.37*ao)*featherTint;
  let foam=foamReturn(p,n,reflect(-v,n),aperture);
  let mutual=(sky+other+foam.rgb+.533*across)*reserve;
  let fill=(sky+other+foam.rgb)*(ao*.827+.173)+mutual;
  // The dark primary tips reflect a cool moving strip of sky. Broader
  // lobes on the downy tracts soften the reflection on the nape.
  let reflected=reflect(-v,n);
  // Let dark feathers reflect the ground under the wing. At a bank the
  // same highlight can see the warm wall and the sky on successive vanes.
  let opening=featherSky(reflected,rough);
  let oblique=smoothstep(-.424,.463,reflected.y);
  let cover=enclosed*mix(.916-.721*aperture*oblique,.967-.106*aperture*oblique,enclosed);
  let land=mix(opening,featherIrradiance(reflected)*(1.041+.421*rough),cover);
  // The broad lower lobe sees a moving patch of open water. The
  // static probes include its diffuse return, while the air / water
  // interface reflects a much brighter sky at a grazing angle.
  let waterAngle=saturate(-reflected.y);
  let lakeF=.021+.847*pow5(1.-waterAngle);
  let above=sky+.652*across;
  let green=dusk(vec3f(.116,.194,.237),vec3f(.009,.014,.021))*(.279+.721*aperture);
  let image=mix(green,above*1.266,lakeF);
  let nearLake=canalShare*smoothstep(-.147,.273,-reflected.y);
  let window=mix(land,max(land,image),nearLake);
  // The aperture and the cosine lobe already include occlusion.
  // Applying the whole normal-facing term again crushed the ventral
  // primaries when the reflection saw the bright mouth of an arch.
  let facingLight=dot(sky+.662*other+foam.rgb,luminance);
  let skyShare=mix(.681,1.,saturate(facingLight*2.78));
  let fresnel=.041+.278*pow5(1.-nv);
  let tilt=dot(reflected,barb);
  // A broad lobe in the shafts, a narrower one in the flatter
  // beard. The optical axis is local to each half of the folded vane.
  let line=dot(barb,v);
  let ribbon=square(1.-square(line));
  let sheen=.624+.214*tilt*tilt+.713*ribbon;
  let gloss=f.plumage.y*select(select(.363,.437,tuft),.519,major)*(1.+1.02*film);
  let reflectedFoam=dusk(vec3f(.36,.51,.612),vec3f(.021,.035,.047))+sunColor()*f.sun.y*airCover*.141;
  let liquidWindow=mix(window,reflectedFoam,foam.a);
  let white=mix(liquidWindow,vec3f(dot(liquidWindow,luminance)),.31);
  let reflectedTint=select(vec3f(.851,.911,1.074),vec3f(.959,.887,.791),tuft);
  let visibleFibres=ao*(1.348-.348*ao);
  // Interlocked hooks have a much wider normal distribution than the
  // glossy face of a barb. Put the remaining part of the dielectric
  // response into a low broad stripe about the crossing fibres. Tint
  // only the part that has already encountered pigmented cortex.
  let hookCos=dot(hook,v);
  let lie=square(1.-square(hookCos));
  let turn=saturate(.137+.612*lie+.298*ribbon);
  let source=sky+other+foam.rgb+.334*across+mutual;
  let filteredLight=mix(source,white,.317);
  let coatTint=clamp(.716+1.614*featherTint,vec3f(.773),vec3f(1.249));
  let enamel=mix(coatTint,vec3f(.873,.976,1.032),.314*film);
  let uncovered=saturate(1.-.837*gloss);
  let budget=.039*uncovered+.011*film;
  let fuzz=visibleFibres*budget*(.217+.917*turn)*select(.967,1.244,tuft);
  let softReturn=filteredLight*enamel*fuzz;
  let skySpec=softReturn+white*mix(reflectedTint,vec3f(.87,1.,1.16),film)*(fresnel*sheen*skyShare*gloss*visibleFibres*(1.-.293*rough));
  let bend=.113*ind-.055*ind*tip;
  let crest=unit(n+.079*strand+bend*transverse);
  let grain=unit(n-.102*strand-bend*.27*transverse);
  let width=max(.117,rough*rough*(1.-.472*film));
  let lobe=vaneLobe(v,l,h,crest,barb,width*.833+.052,width*2.21+.093);
  let haze=vaneLobe(v,l,h,grain,hook,width*.761+.133,width*1.433+.129);
  let surface=pow(saturate(1.-square(dot(barb,h))),28.)*pow(saturate(dot(n,h)),6.);
  let reflectedDirect=(.551*lobe+.211*haze+.023*surface)*gloss;
  // Masking between fibres increases towards grazing angles.
  let angle=saturate(dot(ng,l)*2.921+.481);
  let polish=mix(vec3f(.889,.877,.867),vec3f(1.,.846,.738),tone);
  let rim=pow(1.-nv,2.37);
  let glint=smoothstep(.676,.99,through)*rim;
  let screen=shade*(.257+.743*ao)*angle;
  var specular=polish*sunColor()*screen*reflectedDirect;
  if(canalImage.w>.0004){
    // Trace the reflected sun through the same anisotropic cortex.
    // Capillary slopes within the cell broaden the incident lobe.
    let ray=canalImage.xyz;
    let spread=vaneLobe(v,ray,unit(v+ray),crest,barb,width*.834+.153,width*1.88+.171);
    let lit=saturate(dot(ng,ray)*2.327+.463);
    specular+=polish*sunColor()*(spread*canalImage.w*lit*visibleFibres*gloss*.812);
  }
  // An unpigmented sliver transmits more light. Very little direct
  // light makes it through a stack of overlapping, dark webs.
  let web=clamp(1.-measure.w,.0,1.);
  let thickness=saturate(.061+.618*web+.12*edge+.16*tone)*(1.-.81*shaft)*(1.-.318*film);
  let forwardLobe=pow(through,7.)*(.031+.123*rim+.048*edge);
  // Absorb more in the dark central panel and the wet rachis.
  let thinEdge=.729+.161*edge+.287*tone;
  let trans=(.048*saturate(-nl)+forwardLobe+glint*.123)*thickness*thinEdge;
  let sunlight=sunColor()*airCover;
  let passage=dot(mantleLight,vec2f(.729,.271));
  let penetrates=(.004+.459*pinionCover+.537*passage)*(.251+.749*occlusion);
  // A worn translucent web passes skylight as well as the solar
  // disk. The optical depth is much higher over the central shaft
  // and where a second layer closes a gap. Keep the medulla warmer
  // than the reflection on the outer keratin.
  let thinning=(.062+.82*thickness)*(.279+.721*ao)*select(.734,.367,tuft);
  let transmitted=across*(.089*featherTint+.612*base)*thinning;
  // Light escaping the flanks of a stack is diffuse and reddish.
  // Subtract the directly lit fraction. Exclude thick body depths.
  let overlap=max(.0,mantleLight.y-pinionCover);
  let amber=overlap*(.013+.039*web)*(.423+.577*ao)*(.57+.43*tip);
  let internal=amber*sunlight*featherTint*vec3f(.473,.262,.164);
  let filtered=(sunlight*vec3f(1.,.617,.357)*penetrates*trans+transmitted+internal)*f.plumage.z;
  let diff=saturate(mix(along,nl,.67)*.934+.093);
  let scatter=sqrt(max(base,vec3f(0.)))*through*rim*(.013+.012*tip);
  let velvet=base*(.916/PI)*diff+scatter;
  // A diffuse floor was estimated for the free sky. A measured
  // interior already includes even the long paths below the bird.
  let diffuse=(fill+dusk(vec3f(.019,.017,.016),vec3f(.0013,.0018,.0023))*(1.-.814*enclosed))*base;
  // At a low bank the long open strip on the opposite side of
  // the canal subtends a larger angle than the water under the
  // shoulder. Scatter that shallow return along the outer fibres.
  // The struck face, roots and underwater surfaces stay occluded.
  let wakeSky=canalShare*(1.-enclosed)*(.36+.64*aperture);
  let horizon=(1.-.69*abs(ng.y))*(.43+.57*ribbon);
  let wetEdge=(.26+.34*tip+.87*edge+.42*shaft)*(.82+.37*film);
  let reflectedBank=dusk(vec3f(.093,.124,.144),vec3f(.009,.014,.023))+.327*source+.153*above;
  let lowLight=reflectedBank*(.462*wakeSky*horizon*wetEdge*visibleFibres);
  // When flying into the sun the overlapping vanes screen the
  // skylight reaching the mantle. Resolve the layer thickness once,
  // preserving direct rim light and the transmission of the thin tips.
  let back=smoothstep(.394,.939,through)*(1.-smoothstep(.214,.603,f.sun.y));
  let stacked=(1.-.667*thickness)*(.784+.216*overlap);
  let mantle=saturate(back*stacked*(1.-.446*screen));
  // Golden down on the nape scatters through the pigment before
  // escaping a second barb. Use the artist's warm pattern and the
  // actual sky, ground and opposite hemisphere at this feather.
  let cinnamon=select(.0,smoothstep(.014,.085,base.r-base.b)*smoothstep(.034,.768,head),tuft);
  let cortex=cinnamon*(.26+.74*ao)*(1.-.851*film)*mix(0.12,1.065,hour());
  let stray=base*vec3f(2.786, 1.556, 0.386)*(.68*fill+.32*across)*cortex;
  let bodyReturn=(diffuse+stray)*(1.-.334*mantle);
  let barbReflection=skySpec*(1.-.237*mantle)*(1.-.794*cortex);
  let rimReturn=filtered*(1.+.307*aperture+.941*back*edge*thickness);
  // A spread of differently oriented barbs shares the reflection of a
  // cloud. The smooth vane normal sets its direction, with a smaller
  // perturbation from individual barbs than in the sharp specular lobe.
  let webNormal=unit(mix(ng,n,.289));
  let webRay=reflect(-v,webNormal);
  let webUp=smoothstep(-.226,.866,ng.y);
  let webCos=saturate(dot(v,webNormal));
  let webGlance=pow(1.-webCos,2.1);
  let openVane=smoothstep(-.54,.655,webRay.y);
  let loose=visibleFibres*(.273+.727*webUp)*mix(1.,ao,0.84);
  let throughStack=.057+.481*pinionCover+.462*passage;
  let visibleWeb=loose*mix(1.,throughStack,0.81);
  let cloudCone=pow(saturate(dot(webRay,l)),3.)*openVane;
  let broad=cloudCone*airCover*visibleWeb*(.347+.653*ribbon)*(.152+.848*saturate(dot(ng,l)*2.3+.49));
  let cloudTint=dusk(vec3f(.819,.878,.981),vec3f(.816,.942,1.065));
  let cloud=cloudTint*(.51*sky+.49*white)*(.473+.527*openVane);
  let coat=cloud*(.132+.422*webGlance)*(.312+.433*lie+.442*ribbon);
  let hood=canalShare*(1.-facingSky)*(.43+.57*(1.-airCover));
  let higher=saturate(roofGap*.696+facingSky*.304)*(1.-.437*enclosed)*(1.-.655*hood);
  // Re-open the bright cut of sky running between two facades. Its
  // image crosses the shoulders in a narrow band. The broader, warmer
  // return scatters through worn tips and the downy nape instead.
  let slit=roofGap*f.weather.y*(1.-canalShare)*(.959-.594*airCover);
  let balance=slit*visibleFibres*(1.-.64*film)*f.params.z*mix(1.,.162,hour());
  let strip=smoothstep(-.157,.892,webRay.y);
  let overhead=.142+.776*webUp+.161*thickness;
  let split=pow(saturate(.435+.548*dot(ng,v)+.24*webUp),.68);
  let silver=vec3f(.892,.953,1.)*(.215+.785*strip)*(.11+.89*webGlance)*(.61+.47*lie)*(.49+.51*ribbon);
  let porous=(.081+.522*thickness+.194*edge+.626*tip*webGlance+.71*cinnamon);
  let ochre=vec3f(1.396,.946,.602)*featherTint*(.376+.624*split)*porous;
  let warmScattering=base*vec3f(1.036,.962,.845)*(.477+.323*edge+.319*cinnamon)*overhead;
  let roofLight=balance*(.168*silver+.122*ochre+1.248*warmScattering);
  // Distant firelight arrives across the moving ship and street lamp
  // field. Split its broad return through the quill from the narrower
  // satin gleam along the actual direction of the barbs.
  let arrived=incidentLamp[0].rgb;
  let bearing=incidentLamp[1];
  let meanLight=bearing.xyz/max(.000001,bearing.w);
  let direction=meanLight*inverseSqrt(max(.002,dot(meanLight,meanLight)));
  let confidence=saturate(length(meanLight));
  let transmittedGlow=(.195+.724*saturate(-dot(ng,direction)))*(.24+.76*webGlance);
  let grazing=pow(saturate(dot(webRay,direction)),5.);
  // Compress the long angular penumbra separately from the near lamp.
  // Keep the residual monotone so far lights cannot rise in brightness
  // as the pilot banks away. Saturation protects the silhouette when
  // passing a shop or a bright landing in close company with a lamp.
  let observed=.0476*arrived/(.000503+bearing.w);
  let opposite=.36+.442*dot(ng,meanLight);
  let silk=vec3f(.974,.826,.631)*(.048+.304*grazing*confidence)*(.431+.619*ribbon);
  let honey=vec3f(1.,.662,.289)*transmittedGlow*(.096+.189*thinning);
  let pigmentReturn=base*vec3f(1.28,1.02,.826)*max(.061,opposite)/PI;
  let room=observed*(silk+honey+pigmentReturn)*visibleFibres*(.438+.562*visibleWeb);
  let bronze=smoothstep(.00008,.00167,arrived.r)*(.57+.177*webGlance);
  // The broadest skylight reaches a vane from directions the narrow
  // sun shadow cannot describe. Retain local cover in the feathers and
  // the measured opening above, especially in the shadow of a cloud.
  let highLight=loose*higher*(.17+.83*openVane)*(.31+.69*lie);
  let diffuseVane=mix(visibleWeb,loose,.72);
  // In the plane of the forward and reverse solar lobes, transmission
  // and the specular term already account for the brighter reflection.
  // The lunar aureole through smoke is much broader, so even a vane
  // just beyond the opposition lobe catches a strip of open sky.
  let sideLight=smoothstep(mix(.316,.084,hour()),mix(.799,.461,hour()),1.-square(dot(v,l)));
  // An upward-facing vane still sees the lunar aureole as its
  // underside sees the Thames. Occlude the dropping primaries and
  // wet film separately, using the bird's real bend through the stroke.
  let exposed=hour()*smoothstep(.637,.964,ng.y)*(1.-smoothstep(.31,.95,film))*(.31+.69*roofGap);
  let cleanSky=(1.-.82*canalShare*(1.-exposed))*(1.-.55*f.weather.y);
  let sight=sideLight*cleanSky*(1.-.50*airCover)*(.212+.788*webUp);
  let soft=sight*(.392*highLight+.56*diffuseVane*higher);
  let warmVane=vec3f(.957,.808,.665)+featherTint*vec3f(1.621,1.01,.54);
  let colour=warmVane*(.851+.223*tip+.184*edge+.383*cinnamon);
  let warmSky=vec3f(1.)+exposed*canalShare*vec3f(.781,.173,-.51);
  // The overcast lobe shares the visible exit pupil with the
  // direct reflector. At night the cloud deck cannot act as a second
  // unoccluded source. Keep a narrow return on the outer barbs.
  let diffuseRim=warmSky*mix(1.,1.23*(1.-.39*canalShare*(1.-exposed)),hour());
  let cloudResponse=vec3f(visibleWeb*higher*mix(.38,.61,hour()))+colour*soft*diffuseRim;
  // The rougher base of a vane and the down at its root filter more
  // of the same incident light through the warmer feather pigment.
  let rootSpread=(.298+.44*(1.-tip)+.257*lie+.368*cinnamon)*(1.-.783*film);
  let cortexScatter=vec3f(1.146,.847,.598)*(.417*featherTint+.685*base);
  let cloudScatter=mix(cloud,sky,.54)*cortexScatter*rootSpread*sight*loose*higher*diffuseRim;
  let reflectedCloud=cloudScatter+coat*cloudResponse*(1.-.752*cortex)*(vec3f(1.)-vec3f(.108,.456,.735)*bronze);
  let pearl=dusk(vec3f(.718,.712,.688),vec3f(.848,.931,1.096));
  let disc=pearl*sunColor()*broad*mix(0.138,0.126,hour());
  let downShadow=1.-.49*(1.-smoothstep(.158,.891,ao));
  // Transmission through translucent coverts is largest with the bright
  // river mouth behind the shoulder. Calculate a second, broader patch
  // on the visible edge of the vane from the measured roof opening.
  let shadowCanal=(1.-roofGap)*canalShare;
  let lowKey=saturate(.222+.778*max(facingSky,canalImage.w*3.0));
  let breast=(.11+.89*webGlance)*(.34+.66*lie);
  let gold=(.172+.241*cinnamon+.57*thickness+.19*tip);
  let notFilm=1.-.897*film;
  let volume=visibleFibres*(.23+.77*ao)*(.186+.814*webUp)*notFilm;
  let roomVolume=roomAir(p);
  let skylight=roomVolume*(.394+.606*roofGap);
  let apertureLight=shadowCanal*lowKey;
  let cloudStrip=(.536*skylight+.717*apertureLight)*(.484+.516*openVane);
  let dayRim=vec3f(.913,.769,.613)*cloudStrip*breast*(.103+.095*ribbon);
  let dayCore=vec3f(1.12,.768,.411)*(.522*skylight+.863*apertureLight)*gold;
  let lampTint=smoothstep(.00004,.0018,arrived.r);
  let nightRim=mix(vec3f(.024,.031,.050),vec3f(.048,.03,.014),lampTint)*cloudStrip*breast*(.487+.357*ribbon);
  let nightCore=vec3f(.084,.051,.028)*gold*(.679*skylight+.823*apertureLight);
  let warmEdge=volume*dusk(dayRim+dayCore*(base+.094*featherTint),nightRim+nightCore*(base+.068*featherTint));
  // When the moon lies behind the observer the barbs screen their
  // own fine shadows. The shoulder catches a broad return from their
  // curved faces. Match each feather's pigment, orientation and cover.
  let opposition=square(saturate(dot(v,l)));
  let hookLight=saturate(dot(webNormal,l)*1.54+.141);
  let ribs=.351+.42*webGlance+.273*tip+.424*edge+.241*shaft;
  let comb=(.285+.733*ribbon+.259*lie)*ribs;
  let returning=(.084+.916*opposition)*hookLight*shade;
  let remige=(.182+.818*webUp)*(.36+.64*webGlance)*higher;
  let moonShade=vec3f(.858,.676,.491)+vec3f(1.39,1.083,.786)*featherTint
        +cinnamon*vec3f(.478,.142,-.089);
  // Moist outer webs reflect the crescent round a droplet into
  // a broader angle than the night sky reflected in a dry barb.
  // Retain the solid-angle response of the wet edge at grazing angles.
  let droplets=film*wetEdge*(.137+.863*webGlance);
  let lunarSheen=moonShade*sunColor()*hour()*.177*comb*visibleFibres*(notFilm+.734*droplets)
        *(returning+.342*remige*(.254+.746*opposition));
  // Skylight, moon and measured individual lamps have separate
  // apertures. The street is lit from below. Pigment absorbs diffuse
  // return on the back while the exposed vanes retain a grazing edge.
  let coverts=saturate(.61*edge+.37*tip+.28*shaft);
  let rimAccess=.18+.82*webGlance*coverts;
  let aboveWater=canalShare*(1.-enclosed);
  let skyAccess=saturate(.81*roofGap+.19*facingSky);
  // The diffuse response already includes both the roof and mantle.
  // Only the sharper reflection depends strongly on the viewing angle.
  // Under an arch mix in the low opening visible across the Thames.
  let gapLight=riverPupil.z+.61*dot(webRay.xz,riverPupil.xy);
  let pupil=saturate(.67*roofGap+.33*facingSky+
      mix(.45*apertureLight,.626*shadowCanal*saturate(gapLight),hour()));
  let skyBudget=mix(1.-.15*enclosed,.49+.35*pupil+.081*aboveWater,hour());
  // The hemisphere has already lost the obscured sky. Preserve its
  // angular variation in the webs instead of screening the whole bird
  // again for passage under a roof. Direct lamps keep their own rays.
  // Resolve the two sides of the vane in the broad overcast reflection.
  // The convex side sees the bright strip overhead while the other sees
  // a stack of absorbing webs. A band about the shaft is burnished by
  // rain. Keep the narrower mirror lobe of water on the surface neutral.
  let skyOpen=higher*(1.-.84*canalShare)*(1.-.68*f.weather.y);
  let curvature=ind*dot(webRay,transverse);
  let crestSide=smoothstep(-.096,.78,curvature+.47*openVane);
  let worn=shaft*.54+edge*.35+tip*.21;
  let bevel=saturate(.071+.594*crestSide+.295*lie*openVane+.693*worn);
  let slopeReturn=select(.38,.18,major)+bevel*select(.567,.647,major);
  let outer=visibleFibres*skyOpen*(.178+.822*ao);
  let brush=mix(1.,slopeReturn,skyOpen);
  let amberPigment=select(vec3f(1.31,.754,.318),vec3f(.683,.404,.281),major);
  let pigmentSky=fill*featherTint*amberPigment*(.379+.754*cinnamon+.352*worn);
  let scatterSky=outer*pigmentSky*(.378+.622*webUp)*(.733+.267*lie)*
      mix(.516,1.294,hour())*(1.-.49*film);
  // The bright cloud bank in the hemisphere above a vane is much wider
  // than the direct source. Revolve a narrow elliptical lobe around the
  // shaft. The angular integral is nearly constant over a broad overcast.
  let crown=unit(webNormal+ind*.246*transverse-.112*strand);
  let clean=reflect(-v,crown);
  let extent=smoothstep(-.117,.643,clean.y);
  let band=pow(1.-saturate(abs(dot(v,barb))),2.);
  let spine=pow(1.-saturate(abs(dot(v,hook))),2.);
  let interlock=saturate(.127+.616*band+.441*spine+.174*tip);
  let skyRidge=outer*(.078+.922*extent)*(.074+.926*interlock)*(.38+.62*webUp);
  let shoulder=select(.59,1.,tuft)*(.183+.817*ao);
  let reflection=(.368+.529*webGlance+.841*worn+.303*film)*skyRidge;
  // The nape returns light through its lighter barbs too. Retain the
  // cool front-surface reflection on dark tips and wet flight feathers.
  let nape=shoulder*(.293+1.01*cinnamon)*(.294+.706*webUp);
  let mercury=mix(cloud,white,.41)*dusk(vec3f(.061,.057,.053),vec3f(.547,.526,.496));
  let groom=featherTint*vec3f(1.39,.824,.346)*(fill+across*.31)*nape;
  let ridgeSky=mercury*reflection+groom*outer*mix(.181,1.188,hour());
  // In rainy daylight the broad upper sky is also in the cloud lobe.
  // Partition its return between the smooth cortex and the tightly
  // stacked hooks. Do not illuminate a single web twice. Worn shafts,
  // down and the sun scattered through the tip keep their own response.
  let filmShare=saturate(.496+.784*film-.422*thickness);
  let webDepth=saturate(.398*(1.-ao)+.227*(1.-bevel)+.431*filmShare+.339*(1.-tone));
  let softHook=select(1.,.44,tuft);
  let filterDepth=skyOpen*mix(.98,.162,hour())*softHook;
  let pigmentShare=exp(-filterDepth*webDepth*.682);
  let stackShare=exp(-filterDepth*(.36+.581*webDepth));
  let broadReturn=(bodyReturn*pigmentShare+barbReflection*(brush*stackShare)+
      lowLight*(1.-.37*mantle)+scatterSky*pigmentShare+ridgeSky)*downShadow;
  let moonReturn=sunColor()*shade*velvet+rimReturn+specular+disc+lunarSheen;
  let coating=VaneCoat(webNormal,barb,hook,edge,wear,film,comb,shaft,select(visibleFibres,.0,tuft));
  let individualLamp=gasWeb(p,n,v,base,rough,(.414+thinning)*visibleFibres,coating);
  var gasReturn=room*(.32+.337*rimAccess)+individualLamp*(.813+.18*rimAccess);
  // Response of the drying rachis and the wet, overlapping vanes to
  // the station lamps. Look up each barb in the same light projection
  // as the train. Bias towards the incident side when transmitting.
  let lamps=shedSpan(p);
  for(var burner=lamps.x;burner<lamps.y;burner++){
    let i=shedSlot(burner,lamps);
    let l=unit(f.arc[i].pos.xyz-p);
    let nl=dot(n,l);
    let light=arcPower(p,select(-ng,ng,dot(ng,l)>.0),i,wardShadows,shadeSampler,smog);
    if(light.r<=.0){continue;}
    let h=unit(v+l);
    let alignment=exp(-square(dot(barb,h))*(7.9+15.8*film));
    let s=distribution(n,v,l,clamp(rough+.071,.247,.776),vec3f(.032));
    let waterFilm=s*(.33+.67*alignment)*(.69+.64*film)*(.437+.563*comb);
    let exposed=(.051+.311*tip+.623*edge+.396*webGlance)*thinning*visibleFibres;
    let transmission=(.048+.613*saturate(-nl)+.571*pow5(saturate(-dot(l,v))))*exposed;
    let front=base*(.022+.71*saturate(nl))*(.36+.64*ao)/PI;
    var web=front+waterFilm*visibleFibres+vec3f(.914,.628,.416)*transmission;
    if(!tuft){
      let coating=wetFlightFeather(l,v,h,webNormal,barb,hook,edge,wear,film,comb,shaft,visibleFibres);
      let share=select(.236+.701*film,.417+.583*film,i<10u);
      web+=coating*share;
    }
    gasReturn+=light*web/(1.+.83*light*web);
  }
  if(dark()&&p.y>19.){
    // The same streets that illuminate the mist are visible through
    // the thinner tips of a wet vane. Sample in the lower hemisphere
    // of that vane, where a bank exposes a new patch of the city.
    let height=max(13.,p.y-12.);
    let shift=height*webRay.xz*.79;
    let sourceUV=p.xz+shift;
    let red=streetFlux(sourceUV,height*1.508);
    let disk=smoothstep(19.,43.,p.y)*(1.-smoothstep(137.,263.,p.y));
    let oblique=1.-smoothstep(-.417,.317,webRay.y);
    let lower=vec3f(.083,.029,.0074)*red*disk*visibleFibres*(1.-enclosed);
    let diffuse=base*.748+(.121+.536*thinning)*featherTint;
    let edgeLight=(.034+.352*webGlance+.27*film)*oblique*comb;
    gasReturn+=lower*(diffuse+edgeLight)*(.396+.604*webUp);
    // Transmission at the exposed trailing fringe has the hue of the
    // streets. Return the high directional reflection to the water film
    // on each shoulder. The damp v-shaped rows gate the two independently.
    let fringe=(.037+.426*tip+.673*edge)*thinning*visibleFibres;
    gasReturn+=lower*(fringe*(.337+.663*ao))*(.56+featherTint);
    let dew=skyAccess*disk*visibleFibres*film*(.414+.586*webGlance);
    let rim=dew*(.68*edge+.341*shaft+.427*tip+.216*ribbon);
    gasReturn+=sunColor()*rim*comb*(.256+.72*returning)*(.73+.28*ao);
  }
  let edgeShare=mix(.93,.40+.41*rimAccess*skyAccess,hour());
  let cloudAccess=mix(skyBudget,skyBudget*(.724+.53*rimAccess),hour());
  let water=webWater(p,v,webNormal,barb,turn,rough,film,visibleFibres,sky+other,across,tuft);
  let arch=archSheen(webNormal,webRay,v,barb,visibleFibres,film,cortex,lie,edge);
  let crossing=crossingSheen(webNormal,v,barb,featherTint,film,visibleFibres,loose,edge,thinning);
  let cloudEdge=mix(1.,.224+.514*bevel+.591*webGlance*worn,skyOpen)*stackShare;
  let color=broadReturn*skyBudget+moonReturn*mix(1.,.804+.204*rimAccess,hour())
      +reflectedCloud*(cloudAccess*cloudEdge)+roofLight*mix(.25,.362,hour())+gasReturn+warmEdge*edgeShare+water+arch+crossing;
  // The droplets become a connected film just below the wave.
  // Let a cap wet progressively instead of switching at a fixed height.
  if(film>.012&&p.y>-.174){
    let pixel=distance(p,f.eye.xyz)*1000./f.optic.x;
    let layer=select(1.,smoothstep(-.113,.063,p.y-waterLevelAt(p.xz)),p.y<.23);
    return soakedVane(uv,tuft,v,n,transverse,strand,film*layer,pixel,screen,white,color);
  }
  return color;
}
