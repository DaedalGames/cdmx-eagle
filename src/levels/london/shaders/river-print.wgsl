const isolateVanes=true;
// Feed the original edge-aware temporal resolve with the current colour and
// its companion depth. Wing and water have reserved tags in the native code.
@group(1) @binding(6) var medium:texture_3d<f32>;
@group(1) @binding(7) var rising:texture_2d<f32>;
@group(1) @binding(8) var threads:texture_2d<f32>;
// The luminous wire of a small gas mantle can exceed 300 before
// exposure. Keep that radiant energy until it reaches the lens.
fn historyCeiling()->f32{return select(64.,4096.,f.hearth.x>.5);}
// A black post a few centimetres in front of a burner ends the camera
// ray inside a log-depth interval. Split that interval by angle about
// the source to exclude light scattered behind the post. The ordinary
// trilinear fraction remains correct for the transmittance of the air.
fn lastParcel(uvw:vec3f,p:vec3f,path:f32,base:vec4f)->vec4f{
  if(abs(p.y-walkCentre.y)>2.8||abs(length(p.xz-walkCentre.xz)-22.179)>2.8){return base;}
  let jet=jetPosition(u32(walkAddress(p)+.5)).xyz;
  let gap=length(p-jet);
  if(gap>2.8){return base;}
  let shape=vec3f(textureDimensions(medium));
  let k=floor(uvw.z*shape.z-.5)+.5;
  let lo=airDistance(k/shape.z);
  let hi=airDistance((1.+k)/shape.z);
  let d=unit(p-f.eye.xyz);
  let l=jet-f.eye.xyz;
  let mid=dot(l,d);
  let sep=l-mid*d;
  let cone=.274*path*f.screen.x/(shape.x*f.optic.x);
  let h=sqrt(dot(sep,sep)+.062*.062+cone*cone);
  let first=atan((lo-mid)/h);
  let last=atan((hi-mid)/h);
  let frac=clamp((atan((path-mid)/h)-first)/max(.00001,last-first),.0,1.);
  let corrected=vec3f(uvw.xy,(k+frac)/shape.z);
  let warm=textureSampleLevel(medium,linearSampler,corrected,.0);
  let fade=1.-smoothstep(.67,2.8,gap);
  return vec4f(mix(base.rgb,warm.rgb,fade),base.a);
}
fn sampleAir(uv:vec2f,radial:f32,z:f32)->vec4f{
  // The photographed dome already contains its far atmosphere. Only
  // transport it through the nearby inversion above the horizon.
  var path=radial;
  if(z<=.0&&f.hearth.x<.5){
    let up=unit(projectBack(uv,.00025)-f.eye.xyz).y;
    // At grazing angles the column of polluted air extends beyond
    // the last district. Taper its *inverse* length continuously
    // with elevation. A linear blend in metres puts most of the
    // transmission change into a few rows immediately above the roofs.
    let rise=max(0.,up);
    let run=max(0.,min(radial,AIR_END)-65.);
    // A ray departing at a shallow angle spends tens of metres of
    // vertical travel inside the basin. A high eye sees a shorter
    // column. Both converge to the terrain path at zero elevation.
    let height=mix(57.,29.,smoothstep(24.,136.,f.eye.y));
    let travel=run*rise/height;
    path=65.+run*inverseSqrt(1.+travel*travel);
  }
  // The cloud ceiling sits over the lane. Exclude the column beyond
  // the deck at this sightline, leaving the dynamic weather in front.
  let court=f.eye.z+113.2-.202*(f.eye.x-233.);
  let reachEast=smoothstep(184.,214.,f.eye.x)*(1.-smoothstep(327.,390.,f.eye.x));
  let low=reachEast*(1.-smoothstep(11.,24.,abs(court)))*(1.-smoothstep(17.,35.,f.eye.y))*f.hearth.x;
  if(z<=.0&&low>.0){
    let up=unit(projectBack(uv,.00025)-f.eye.xyz).y;
    let limit=26.+.061*min(1240.,91./max(.017,up));
    path=mix(path,limit,low);
  }
  let uvw=vec3f(uv,airSlice(path));
  var drop=textureSampleLevel(medium,linearSampler,uvw,0.);
  if(f.hearth.x>.5&&f.booking.w>0.&&path<48.&&abs(f.eye.y-walkCentre.y)<26.&&
     length(f.eye.xz-walkCentre.xz)<71.&&z>.0){
    let proximity=1.-smoothstep(35.,48.,path);
    let portion=lastParcel(uvw,projectBack(uv,z),path,drop);
    drop=mix(drop,portion,proximity);
  }
  if(low>.0){
    let dt=vec3f(.822,.822,.0)/vec3f(textureDimensions(medium));
    let ds=dt*vec3f(1.,-1.,1.);
    let spread=textureSampleLevel(medium,linearSampler,uvw+dt,.0)
      +textureSampleLevel(medium,linearSampler,uvw-dt,.0)
      +textureSampleLevel(medium,linearSampler,uvw+ds,.0)
      +textureSampleLevel(medium,linearSampler,uvw-ds,.0);
    drop=mix(drop,.25*spread,low*.631);
  }
  return mix(vec4f(.0,.0,.0,1.),drop,select(1.,0.,f.nearby.w>.5));
}
@fragment fn resolve(v:Screen)->@location(0) vec4f{
  let pos=vec2i(v.h.xy);
  let current=textureLoad(source,pos,0);
  let z=textureLoad(mainDepth,pos,0);
  let depth=viewDepth(z);
  let motionSample=textureLoad(motion,pos,0);
  // Reflectance is a shading input only. Temporal weights must see
  // the original static geometry tag, even under a bright reflection.
  let vector=vec4f(motionSample.xyz,max(.0,motionSample.w));
  let ao=select(contactVis(pos,depth),1.,vector.w>.7);
  let surfaceLight=current.rgb;
  let radial=length(vec3f((v.h.xy-.5*f.screen.xy)/f.optic.x,1.))*depth;
  let air=sampleAir(v.uv,radial,z);
  let transmission=pow(vec3f(max(.000004,air.a)),1.+smoothstep(131.,1722.,radial)*vec3f(-.107,0.,.145));
  let selfLit=saturate(current.a-1.);
  var scale=transmission*mix(.147,1.,mix(ao,1.,selfLit));
  var offsetLight=air.rgb+scale*pavementLight(v.uv,current.a,z,depth,motionSample.w,surfaceLight);
  let rope=textureLoad(threads,pos,0);
  scale*=1.-rope.a;
  offsetLight=offsetLight*(1.-rope.a)+rope.rgb;
  return harbourFilm(pos,v.uv,depth,vector,surfaceLight,scale,offsetLight);
}
