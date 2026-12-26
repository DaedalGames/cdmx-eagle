// Selected once with the city material package. No per-frame mode changes.
const detailedTide=false;
// A dry pixel has already been covered by the current opaque scene.
// Keep exactly the integer tile edges used by the coverage compute pass.
struct WetCells { levels:array<f32,43520>,wet:array<u32,17> }
@group(2) @binding(5) var<storage,read> cells:WetCells;
@vertex fn wetTile(@builtin(vertex_index) i:u32,@builtin(instance_index) id:u32)->Screen{
  let tile=vec2u(id%32u,id/32u);
  if((cells.wet[tile.y]&(1u<<tile.x))==0u){return Screen(vec4f(0.,0.,-1.,1.),vec2f(0.));}
  let corner=array<vec2u,6>(vec2u(0,0),vec2u(0,1),vec2u(1,1),vec2u(0,0),vec2u(1,1),vec2u(1,0));
  let uv=vec2f((tile+corner[i])*vec2u(f.screen.xy)/vec2u(32,16))/f.screen.xy;
  return Screen(vec4f(uv*vec2f(2.,-2.)-vec2f(1.,-1.),0.,1.),uv);
}
@group(2) @binding(3) var wakeMap:texture_2d<f32>;
fn passage(p:vec2f)->vec4f{
  let delta=p-f.lake.xy;
  let influence=1.-smoothstep(39.,47.5,max(abs(delta.x),abs(delta.y)));
  if(influence<=.0||f.lake.w<.5){return vec4f(0.);}
  return textureSampleLevel(wakeMap,smoothTex,.5+delta/96.,0.)*influence;
}
// The long and short trains come from the same generated Blender spectrum.
// The dock retains its original scalar footprint. On the river project the
// pixel onto the local tangent plane. In XZ its covariance is proportional
// to I + s sᵀ - n nᵀ, where s = n.xz + ray.xz / dot(n,-ray).
var<private> waterCone:vec4f;
var<private> waterFilterRate:f32=.148;
var<private> orbitAndVariance:vec4f;
fn swell(uv:vec2f,a:vec2f,k:f32,h:f32,phase:f32,foot:f32)->vec3f{
  let area=1.+square(dot(a,waterCone.xy))-square(dot(a,waterCone.zw));
  let weight=exp2(-waterFilterRate*square(foot*k)*area);
  let s=dot(a,uv)*k+phase-sqrt(9.81*k)*f.eye.w;
  let drift=h*weight*cos(s)*a;
  let along=saturate(square(dot(a,vec2f(.84186,.53969))));
  let lost=.5*square(h*k)*(1.-square(weight));
  orbitAndVariance+=vec4f(drift,lost*vec2f(along,1.-along));
  return vec3f(k*drift,h*weight*sin(s));
}
@group(2) @binding(4) var slipstream:texture_2d<f32>;
fn chop(p:vec2f,footprint:f32)->vec3f{
  let wind=p*vec2f(.728,1.481);
  let phase=f.eye.w*.486;
  let large=noise(wind*2.298+vec2f(phase*.137,0.));
  let patches=noise(wind*2.59+vec2f(1.41,phase*.177));
  let small=noise(wind*9.161+phase*.066);
  return vec3f((vec2f(large,patches)-.5)*(1.-smoothstep(.07,.44,footprint))+
            vec2f(.3,-.38)*(small-.5)*(1.-smoothstep(.034,.155,footprint)),large);
}
// Gradient of the continuously advected height field. Fade the two
// capillary bands into unresolved slope variance before they can alias.
fn capillary(q:vec2f)->vec2f{
  let i=floor(q);let x=fract(q);let w=x*x*(3.-2.*x);
  let a=hash(i);let b=hash(i+vec2f(1.,0.));
  let c=hash(i+vec2f(0.,1.));let d=hash(i+1.);
  return 6.*x*(1.-x)*vec2f(mix(b-a,d-c,w.y),mix(c-a,d-b,w.x));
}
fn ridge(v:f32)->f32{return 1.-abs(2.*v-1.);}
// Foam behind a screw is a lace of thin walls. The race stretches it, the walls tear, and small cells fill what is left.
// Each scale hands its mean to the next larger one as it falls below a pixel, so distant wake is pale water without a pattern.
fn bubbles(p:vec2f,flow:vec2f,foam:f32,cloud:f32,foot:f32)->f32{
  if(foam<=.0){return .0;}
  let phase=f.eye.w*.486;
  let q=p+flow*.201+vec2f(.074*cos(phase),.067*sin(phase));
  let pull=vec2f(noise(q*1.13+vec2f(phase*.11,3.1)),noise(q*1.13+vec2f(7.7,-phase*.13)))-.5;
  let k=q+.83*pull+.09*vec2f(cloud,-cloud);
  let near=1./(1.+square(foot/.21));
  let mid=1./(1.+square(foot/.088));
  let fine=1./(1.+square(foot/.034));
  let rafts=noise(k*.94+vec2f(1.7,phase*.05));
  let wide=ridge(noise(k*vec2f(2.31,2.67)+.8*pull.yx));
  let lace=ridge(noise(k*5.9+1.7*pull.yx+vec2f(phase*.09,0.)));
  let cells=ridge(noise(k*14.3+vec2f(.0,phase*.21)));
  let grain=noise(q*37.+vec2f(.241,-.107)*phase);
  let web=.52+(.46*(wide-.5)*near+.38*(lace-.5)*mid+.25*(cells-.5)*mid+.16*(grain-.5)*fine);
  // Fresh foam closes over. As it ages only the walls between the holes remain.
  let edge=1.10-.63*foam-.44*(rafts-.5);
  let soft=.13+.34*(1.-mid);
  let cover=smoothstep(edge-soft,edge+soft,web);
  return saturate(foam*(.07+.93*cover*(.70+.30*rafts)));
}
// The reflected sky has no second solar disc. Convolve the finite source
// with the unresolved normal distribution here. At low sun the disc spreads
// across the water much faster than along it. The two principal widths come
// from the half-vector Jacobian and the projected footprint of the eye ray.
fn glitter(n:vec3f,v:vec3f,rough:f32,variance:vec2f,wind:vec2f)->f32{
  let l=f.sun.xyz;
  let nl=dot(n,l);
  let nv=dot(n,v);
  if(nl<=0.||nv<=0.){return .0;}
  let h=unit(l+v);
  // The broad tail runs out over some fifteen degrees. Cut short, it
  // left a sawn edge on the water wherever a wave crossed the limit.
  let within=smoothstep(.866,.976,dot(h,n));
  if(within<=.0){return .0;}
  let axis=normalize(l.xz);
  let lateral=vec2f(-axis.y,axis.x);
  let tilt=h.xz-n.xz;
  let delta=vec2f(dot(tilt,axis),dot(tilt,lateral));
  let incidence=max(.077,dot(l,h));
  // Daylight pierces the broken deck. The moon is behind continuous
  // rainy cloud and reaches the tidal surface through a wider opening.
  let sunVariance=square(mix(.014,.042,hour())*.25);
  let span=vec2f(sunVariance,sunVariance/square(incidence));
  let spread=mix(variance.yx,variance,square(dot(axis,wind)));
  let cone=span+spread+vec2f(.352*square(square(rough)));
  let d2=dot(delta*delta,1./cone);
  let distribution=exp(-.5*d2)/(TAU*sqrt(cone.x*cone.y));
  // A broad tail represents sunlight scattered by high thin cloud.
  let halo=exp(-.023*d2)/(TAU*21.74*sqrt(cone.x*cone.y));
  let mixed=mix(distribution,halo,mix(.027,.078,hour()));
  let reflection=mixed*waterReflectance(incidence)/max(.212,4.*nv);
  // Compress the very rare bright crests smoothly before temporal filtering.
  return within*reflection/(1.+mix(.152,.055,hour())*reflection);
}
// Resolve small light sources in slope space. The mirror contains
// the ship, ironwork and windows but its finite texels can lose the
// mantle of a lantern on a moving stern. The emitter disk spreads
// across a longer strip as its grazing angle decreases. Use the same
// uncompensated wave slope and the same unresolved energy as the sky.
fn tideLight(p:vec3f,n:vec3f,v:vec3f,rough:f32,variance:vec2f,wind:vec2f)->vec3f{
  var sum=vec3f(.0);
  let tile=vec2i(floor((p.xz-f.lightField.xy)/8.));
  if(any(tile<vec2i(0))||any(tile>=vec2i(48))){return sum;}
  let bin=2u*96u*96u+64u*64u+u32(tile.x)+48u*u32(tile.y);
  let end=lightBins[bin+1u];
  let nv=dot(v,n);
  if(nv<=.0){return sum;}
  for(var i=lightBins[bin];i<end;i++){
    let index=lightBins[i];
    let ship=carriedLight(index);
    let u=gas[index].p.xyz-p;
    let d2=dot(u,u);
    let range=select(127.,59.,ship);
    if(d2>range*range||d2<.0001){continue;}
    let l=u*inverseSqrt(d2);
    let nl=dot(n,l);
    if(nl<=.0){continue;}
    let bisect=l+v;
    // The CPU bounds the full support of this lobe, including a metre
    // below datum. A changing tile or camera bank cannot lose a glint.
    let limit=dot(bisect.xz,bisect.xz);
    if(bisect.y<=.0||limit>=square(.72*bisect.y)){continue;}
    let h=unit(bisect);
    let nh=dot(n,h);
    if(nh<.868){continue;}
    let g=gas[index];
    let incidence=max(.028,dot(h,l));
    let axis=select(vec2f(1.,0.),l.xz*inverseSqrt(max(.000001,dot(l.xz,l.xz))),dot(l.xz,l.xz)>=.000001);
    let tilt=h.xz-h.y*n.xz/max(.25,n.y);
    let delta=vec2f(dot(tilt,axis),dot(tilt,crossing(axis)));
    let radius=g.p.w*.524+.022;
    let disc=.0625*radius*radius/(d2+radius*radius);
    let span=vec2f(disc,disc/square(incidence));
    let wave=mix(variance.yx,variance,square(dot(axis,wind)));
    // Convolve raindrop slopes and wake variance with the finite flame.
    // A broader tail models the scattered light from its crown glass.
    let width=wave+span+(.000041+.432*square(square(rough)));
    let q=dot(delta*delta,1./width);
    if(q>62.){continue;}
    let density=(.905*exp(-.5*q)+.01484*exp(-.078125*q))/(TAU*sqrt(width.x*width.y));
    let screen=screenedLight(g.sector,-u.xz);
    if(screen<=.0){continue;}
    let d=sqrt(d2);
    let footprint=1.-smoothstep(.226,.5184,limit/square(bisect.y));
    let open=1.-smoothstep(.64*range,range,d);
    let far=1.-smoothstep(231.,282.,length(g.p.xyz-f.focus.xyz));
    var access=1.;
    if(g.tile.z>.5){
      let extent=select(d,min(d,.962*sqrt(g.energy.w)),ship);
      access=wickVisibility(-l*extent,g.tile,g.orientation);
    }
    if(access<.00001){continue;}
    let smith=smoothstep(.0,.058,nl)*smoothstep(.0,.049,nv);
    let spec=density*waterReflectance(incidence)*smith/max(.216,4.*nv);
    let beam=screen*far*open*footprint*access*exp(-.0025*d);
    // Crown glass scatters part of the light into a dim, broad surface
    // and a brighter core passes through from the wick. Use the area of
    // the actual 208 x 203 mm light in fittings.py for the former. The
    // local flux sets the scale of the unresolved flame, reduced further
    // by the side screens' coloured filters.
    var light=g.energy.rgb;
    if(ship){
      // The ninety-degree stern screen has clear glass. Only a
      // ten-point sidelight has a coloured filter before the wick.
      let side=dot(g.sector.xy,g.sector.zw)>.2;
      let emitting=.208*.203*square(clamp(g.p.w/.18,.65,1.34));
      let nominal=select(1.45,2.5,g.energy.r>1.81);
      let colour=g.energy.rgb/max(.0001,max(g.energy.r,g.energy.g));
      let glass=select(nominal,select(1.337,2.,g.energy.r>g.energy.g)*.392,side);
      let clear=select(.501,.428,side);
      light=mix(colour*glass*emitting,g.energy.rgb,clear);
    }
    let highlight=spec*light*beam/(d2+square(g.p.w));
    sum+=highlight/(1.+.214*dot(highlight,luminance));
  }
  return sum;
}
struct WetFilm{
  @location(0) light:vec4f,@location(1) flow:vec4f,@builtin(frag_depth) depth:f32,
}
@fragment fn thames(v:Screen)->WetFilm{
  let ray=skyRay(v.uv);
  let eye=f.eye.xyz;
  if(ray.y>-.000113||eye.y<.0){discard;}
  var l=-eye.y/ray.y;
  let grad=1./f.optic.x;
  var p=eye+ray*l;
  waterFilterRate=.096;
  waterCone=vec4f(ray.xz/max(.025,-ray.y),.0,.0);
  for(var i=0;i<2;i++){
    // The wake map already carries both partial derivatives. Intersect
    // this tangent instead of jumping to the height of a distant crest.
    // Limit the step on a back face. Beyond five 125 mm wake cells
    // the local gradient can no longer justify an enlarged correction.
    let field=deepWave(p.xz,l*grad)+passage(p.xz).xyz;
    let error=p.y-field.z;
    let bound=.74+.26*smoothstep(-.13*ray.y,-.64*ray.y,abs(error));
    let den=max(-bound*ray.y,dot(field.xy,ray.xz)-ray.y);
    l=max(.001,l+error/den);
    p=eye+ray*l;
  }
  if(l>4200.){discard;}
  let hit=f.clip*vec4f(p,1.);
  let footprint=l*grad*max(1.,.611/max(.034,-ray.y));
  let film=waterPlate(v.h,p,ray,l,footprint,false);
  return WetFilm(film.light,film.flow,hit.z/hit.w);
}
struct PoundPoint{
  @builtin(position) h:vec4f,
  @location(0) p:vec3f,
}
@vertex fn quayCut(m:Mesh)->PoundPoint{
  return PoundPoint(f.clip*vec4f(m.p,1.),m.p);
}
@fragment fn lockDepth(m:PoundPoint)->SurfaceFilm{
  // Only the exposed dock mesh carries this mark until retained()
  // writes the normal water sample at exactly the same depth.
  return printed(vec4f(0.),vec4f(.0,.0,.0,DOCK_UNLIT),vec4u(0u));
}
@fragment fn retained(m:PoundPoint)->Film{
  let d=m.p-f.eye.xyz;
  let l=max(.001,length(d));
  let ray=d/l;
  let footprint=l/f.optic.x*max(1.,.611/max(.034,-ray.y));
  return waterPlate(m.h,m.p,ray,l,footprint,true);
}
// Deterministic dispersive wave trains, stored in the two spare
// channels of the same texture as the independent hull turbulence.
// Project the complete second moment tensor, including the cross-term.
// At grazing angles the foreshortening of the footprint is severe in
// just one direction. Transfer the power lost in each sector to the
// corresponding unresolved slope covariance before evaluating the sky.
fn sectorWaves(p:vec2f,slant:vec3f,scale:f32,xx:vec3f,xz:vec3f,zz:vec3f,a:vec3f,b:vec3f)->vec4f{
  let rate=xx*slant.x+2.*xz*slant.y+zz*slant.z;
  let transfer=exp2(-.096*square(scale)*rate);
  let residual=1.-transfer*transfer;
  var slopes=vec2f(.0);
  if(transfer.x>.002){
    slopes+=transfer.x*textureSampleLevel(slipstream,smoothTex,p/768.,.0).zw;
  }
  if(transfer.y>.002){
    slopes+=transfer.y*textureSampleLevel(slipstream,smoothTex,(p+vec2f(.0,194.))/768.,.0).zw;
  }
  if(transfer.z>.002){
    slopes+=transfer.z*textureSampleLevel(slipstream,smoothTex,(p+vec2f(.0,388.))/768.,.0).zw;
  }
  return vec4f(slopes,dot(residual,a),dot(residual,b));
}
fn windRipple(current:vec2f,chopSlope:vec2f,scale:f32)->vec4f{
  let fetch=vec2f(.84186,.53969);
  let crosswind=vec2f(-fetch.y,fetch.x);
  let local=vec2f(dot(current,fetch),dot(current,crosswind))+.02*chopSlope;
  let s=vec2f(dot(waterCone.xy,fetch),dot(waterCone.xy,crosswind));
  let n=vec2f(dot(waterCone.zw,fetch),dot(waterCone.zw,crosswind));
  let slant=vec3f(1.+s.x*s.x-n.x*n.x,s.x*s.y-n.x*n.y,1.+s.y*s.y-n.y*n.y);
  let gradient=/* WIND_MOMENTS */;
  return vec4f(gradient.x*fetch+gradient.y*crosswind,gradient.zw);
}

fn waterPlate(pixel:vec4f,p:vec3f,ray:vec3f,l:f32,flatFoot:f32,held:bool)->Film{
  var swellBand=vec3f(0.);
  var minorBand=vec3f(0.);
  var broad=vec4f(.0);
  var fine=vec4f(.0);
  var footprint=flatFoot;
  var hull=vec4f(0.);
  var vortex=vec2f(0.);
  var current=p.xz;
  if(held){
    // The shed walls cut off the long fetch at the lock. Pairs of
    // reflected, dispersive wavelets share the wind with the outer
    // reach. There is no tidal advection or imported ship pressure.
    swellBand=swell(current,vec2f(.861,.5087),4.19,.00291,.47,footprint)
             +swell(current,vec2f(-.421,.907),7.73,.00123,1.31,footprint)
             +swell(current,vec2f(.974,-.226),12.37,.00079,2.22,footprint)
             +swell(current,vec2f(.615,.7885),19.72,.00042,3.67,footprint);
    minorBand=swell(current,vec2f(-.169,.9856),31.4,.00082,.21,footprint)
             +swell(current,vec2f(.754,.6569),49.3,.00037,3.02,footprint);
  }else{
    let scale=l/f.optic.x;
    orbitAndVariance=vec4f(.0);
    swellBand=deepWave(p.xz,scale);
    broad=orbitAndVariance;
    hull=passage(p.xz);
    // A wave facing us resolves smaller features than its far flank.
    // Limit magnification near folds and use one footprint for the
    // seven short trains, nine wind sectors and individual rain rings.
    let tilt=swellBand.xy+hull.xy;
    let planeNormal=unit(vec3f(-tilt.x,1.,-tilt.y));
    let dip=max(.025,-ray.y);
    let open=clamp(dot(planeNormal,-ray),max(.025,.49*dip),1.91*dip);
    waterCone=vec4f(planeNormal.xz+ray.xz/open,planeNormal.xz);
    footprint=scale*max(1.,.611*sqrt(1.+dot(waterCone.xy,waterCone.xy)));
    orbitAndVariance=vec4f(.0);
    minorBand=shortWave(p.xz,scale);
    fine=orbitAndVariance;
    let delta=p.xz-f.lake.xy;
    let influence=1.-smoothstep(39.,47.5,max(abs(delta.x),abs(delta.y)));
    vortex=textureSampleLevel(slipstream,smoothTex,.5+delta/96.,0.).xy*influence;
    current-=f.eye.w*vec2f(.68,.14);
  }
  let fresh=detailedTide&&dark()&&!held;
  // The warehouses keep the wind off Queenhithe dock.
  let lee=select(1.,.3+.7*smoothstep(-16.,12.,p.z),p.x>150.&&p.x<199.&&p.z<12.);
  var ripple=vec3f(.0,.0,.5);
  if(!fresh||vortex.x>.004){ripple=chop(current,footprint);}
  let cloud=saturate(vortex.y);
  let airContent=bubbles(current,hull.xy,hull.w,cloud,footprint);
  // Form coherent wind streaks, with the sharpest slope changes confined to
  // the vessel's pressure field and propeller wash. Fine ripples broaden the
  // reflected source as their wavelength approaches the pixel footprint.
  let fetch=vec2f(.84186,.53969);
  let crosswind=vec2f(-fetch.y,fetch.x);
  // A gust pulls out long patches of ripples, while narrow wind lanes
  // are smoothed by the convergence of floating oils and silt.
  let down=vec2f(dot(current,fetch),dot(current,crosswind));
  let roll=noise(down*vec2f(.046,.117)-vec2f(.086*f.eye.w,0.));
  let streak=noise(down*vec2f(.141,.572)+vec2f(-.214*f.eye.w,1.82*roll));
  let gust=smoothstep(.23,.77,.53*roll+.47*streak);
  let disturbance=saturate(1.59*vortex.x+3.66*length(hull.xy));
  // Oblique rays see a compressed strip of the short gravity spectrum.
  // Recover its visible slope progressively below the camera, with the
  // residual variance carried by the finite footprint. The tide and lock
  // retain separate spectra. The two times of day share one surface.
  let strain=smoothstep(.265,.596,-ray.y)*(1.-smoothstep(.055,.158,footprint));
  let resolved=select(strain,0.,held);
  // A wet south bank catches a cross sea from the tide. At night the
  // seven short gravity trains carry more of the light than the much
  // smaller drops. The same factor drives displacement and lost variance.
  let crossSea=select(1.,.84+(.96+.52*gust)*lee,fresh);
  let minor=crossSea*select(mix(.29+.394*gust+.241*disturbance,.43+.39*gust+.21*disturbance,resolved),
        .135+.208*streak+.231*disturbance,held);
  // The resolved long wave and pressure normals now match the geometry.
  // Only the enclosed dock damps the long train.
  var slope=swellBand.xy*select(1.,.826,held)+minorBand.xy*minor+
      hull.xy+ripple.xy*(select(0.0145,.009,held)+.403*saturate(vortex.x));
  var residual=vec2f(.0);
  if(!held){
    // Ride the orbital displacement of these exact gravity waves.
    // The changing wake bends the short trains locally without ever
    // moving the pressure imprint, the rain impacts or the film clock.
    let orbit=broad.xy+fine.xy*minor;
    let bend=.143*hull.xy*inverseSqrt(1.+18.*dot(hull.xy,hull.xy));
    // The same wind lanes vary the phase of the short trains, so
    // a repeated spectral tile never repeats as a rigid sheet.
    let shear=fetch*(roll-.5+.17*(streak-.5))+.225*crosswind*(streak-.5);
    let packet=windRipple(current-orbit-bend-.46*shear,ripple.xy,l/f.optic.x);
    let windEnergy=(.466+.926*gust+.174*disturbance)*select(1.,.932+.412*lee,fresh);
    slope+=packet.xy*windEnergy;
    residual=packet.zw*square(windEnergy)+broad.zw+fine.zw*square(minor);
  }
  if(footprint<.103&&!fresh){
    let field=vec2f(dot(current,fetch),dot(current,crosswind))+ripple.xy*.057;
    let crease=capillary(field*vec2f(10.25,7.32)+vec2f(-.384,.163)*f.eye.w);
    let line=capillary(field*vec2f(18.7,27.1)+vec2f(.211,-.263)*f.eye.w);
    let film=crease*(.0078*(1.-smoothstep(.019,.103,footprint)))+
               line*(.0043*(1.-smoothstep(.007,.047,footprint)));
    slope+=(film.x*fetch+film.y*crosswind)*select(.47+.35*gust,.39,held);
  }
  var drops=vec4f(.0);
  let rain=rainReach(p+vec3f(.0,.072,.0))*rainAmount(p);
  if(!held){
    drops=riverImpacts(p,l/f.optic.x,waterCone.xy);
    slope+=drops.xy*(1.-.47*airContent);
  }
  let n0=unit(vec3f(-slope.x,1.,-slope.y));
  let wind=fetch;
  let unresolved=smoothstep(.032,.51,footprint);
  // Unresolved steep slopes in the splash spread its incident light.
  // Neither the rim nor the trough supplies light of its own.
  let lip=saturate(drops.w)*(1.-airContent);
  let wetVariance=rain*rain*mix(.000022,.000121,unresolved)+.219*drops.z+.0024*lip;
  let moment=vec2f(.000036,.000024)*select(1.,.49,held)*(.49+.854*gust+select(.74,2.62,held)*unresolved+5.39*vortex.x+5.27*airContent)+residual+wetVariance;
  let facing=visibleSlopes(n0,-ray,wind,moment);
  let n=unit(n0+vec3f(facing.x,.0,facing.y));
  let glint=radiance(p,n,-ray,l,pixel.xy,moment*facing.w,wind);
  let rough=mix(clamp(.054+.072*ripple.z,.056,.129),.49,airContent);
  let spec=glitter(n,-ray,rough,moment*facing.w,wind);
  let normal=vec3f(0.,1.,0.);
  let rawCover=visibility(p,normal);
  var cover=rawCover;
  // The bulk silt reflects diffuse light even outside the specular cone.
  // Both terms see the same overlapping blockers in the solar disc.
  if(!dark()||spec>.001){cover=penumbra(p,normal,rawCover,pixel.xy);}
  cover*=solarDimmer(p);
  let fresnel=facing.z;
  let silt=noise(current*.107);
  let depth=dusk(mix(vec3f(.0075,.0095,.0077),vec3f(.022,.023,.015),silt),vec3f(.00047,.00063,.00077));
  // The submerged bubble cloud is wider and longer lived than the
  // broken patches above. It is seen through the same water interface
  // as the silt. Keep the glancing reflection of the passing ship.
  let deepAir=cloud*vec3f(.471,.745,.733);
  let scatter=dusk(vec3f(.165,.199,.174),vec3f(.010,.016,.023));
  let turbidity=(depth+scatter*deepAir)*(.245+cover*.76);
  var c=mix(turbidity,glint,fresnel);
  // The diffuse fringe of the moon is already carried by radiance().
  // Only the compact component is integrated again over wave slopes.
  c+=f.beam.xyz*cover*spec*select(.849,.137,dark());
  var albedo=depth+deepAir*.147;
  if(airContent>.001){
    // A frothy patch reflects the visible hemisphere, with a softer
    // lobe from the sun. A hull can screen the direct term. Gaslight
    // now sees the much higher diffuse albedo of live foam.
    let opening=headroom(p+vec3f(.0,.163,.0));
    let hemi=dusk(dayScatter(n),nightScatter(n))*mix(.234,.691,opening);
    let disc=f.beam.xyz*(cover*max(.0,.048+.927*dot(f.sun.xyz,n))/PI);
    // By night the froth is grey-brown river scum with dark holes. Its texture carries the lamp, not a white sheet.
    let speck=noise(current*31.+1.7*vec2f(noise(current*5.3),noise(current.yx*5.7)));
    let clot=noise(current*9.1+.7*noise(current*2.9));
    let pith=1./(1.+square(footprint/.05));
    let grime=mix(.62,.16+.92*square(mix(speck,clot,.45)),pith);
    let froth=mix(vec3f(.691,.691,.663),vec3f(.612,.548,.474)*grime,hour());
    let cream=froth*(hemi+disc*mix(1.,.287,hour()));
    let spread=saturate(airContent*(.545+.425*(1.-fresnel)))*mix(1.,.713,hour());
    albedo=mix(albedo,froth,spread);
    c=mix(c,cream,spread);
  }
  let tidal=select(.0,(1.-smoothstep(25.,42.,f.focus.y))*(1.-smoothstep(.16,.93,airContent)),dark()&&!held);
  c+=surfaceLamps(p,n,-ray,albedo,max(rough,.193+.055*unresolved),vec3f(.0204),tidal,false);
  c+=stationLight(p,n,-ray,albedo,max(rough,.205+.067*unresolved),vec3f(.0204));
  let docked=hour()*quayNear(p);
  if(docked>.0&&!held){
    // Only a wave face tilted towards the eye finds the open strip. Flat water mirrors the dark fronts.
    let tilt=-dot(n.xz,ray.xz)/max(.05,length(ray.xz));
    // The strip has no edge: cloud thins towards the roofs, so a face turns bright gradually.
    let find=smoothstep(.022,.150,tilt)*smoothstep(.790,.985,dot(reflect(ray,n),vec3f(-.0555,.7880,-.6131)));
    c+=vec3f(.128,.212,.372)*(find*1.45*docked*fresnel*(1.-.8*airContent));
  }
  // Seen from out over the river the wharf burners stand at the strength of the Cycles study, and so do their trails.
  if(tidal>.0){c+=tidal*(1.+1.7*overWharves()*hour())*tideLight(p,n,-ray,rough,moment*facing.w,wind);}
  switch(i32(f.nearby.w)){
    case 13:{c=vec3f(cover);}
    case 14:{c=glint*fresnel;}
    case 15:{c=spec*f.beam.xyz*cover;}
    case 16:{c=.34+2.78*vec3f(slope.x,slope.y,hull.z);}
    case 17:{c=vec3f(vortex.x,airContent,4.7*hull.y);}
    case 18:{c=vec3f(rawCover);}
    default:{}
  }
  // Carry the reflecting parcel through one actual game interval.
  // At a fixed lock gate there is no ebb. A screw race disrupts it.
  let drift=vec2f(.68,.14)*clamp(f.screen.w,.0,.073)*select(1.-.612*disturbance,.0,held);
  let prior=p-vec3f(drift.x,.0,drift.y);
  return finishPlate(air(c,p),.81,pixel,f.previous*vec4f(prior,1.));
}
