@group(2) @binding(6) var threadAir:texture_3d<f32>;
// Actual focal length of the active view, including the wider reflected
// frustum and its smaller render target.
fn threadFocal()->f32{
  return .5*f.screen.y*length(vec3f(f.clip[0].y,f.clip[1].y,f.clip[2].y));
}
// Keep a solid core only where it is resolved. The shadow, collision
// and asset vertices still use the complete authored tube.
fn threadBody(m:Mesh,id:u32,a:CastVertex)->Stone{
  let pose=poses[id];
  let centre=vec4f(m.uv,bitcast<f32>((u32(m.joint.y)&65535u)|(u32(m.joint.z)<<16u)),1.);
  let now=centre*pose.current;
  let prior=centre*pose.prior;
  let radius=f32(m.joint.w-8192)*.00001*length(pose.current[0].xyz);
  let axis=f.clip*vec4f(now,1.);
  let r=radius*threadFocal()/max(.003,axis.w);
  let solid=smoothstep(.612,1.64,r);
  let p=mix(now,a.now,solid);
  let previous=mix(prior,a.prior,solid);
  return Stone(f.clip*vec4f(p,1.),p,a.normal,vec2f(.0),m.pigment.rgb,u32(m.joint.x),
    f.previous*vec4f(previous,1.),vec4f(.0),.0);
}
struct Cord {
  @builtin(position) h:vec4f,
  @location(0) p:vec3f,
  @location(1) @interpolate(flat) tangent:vec3f,
  @location(2) @interpolate(linear) shape:vec4f,
  @location(3) @interpolate(flat) pixel:vec2f,
  @location(4) @interpolate(flat) material:u32,
  @location(5) @interpolate(linear) core:f32,
}
@vertex fn threadEnds(@location(0) first:vec4f,@location(1) last:vec4f,
  @builtin(vertex_index) i:u32,@builtin(instance_index) id:u32)->Cord{
  let pose=poses[id].current;
  let start=vec4f(first.xyz,1.)*pose;
  let stop=vec4f(last.xyz,1.)*pose;
  let edge=f.optic.y*1.027;
  let wa=(f.clip*vec4f(start,1.)).w;
  let wb=(f.clip*vec4f(stop,1.)).w;
  var o:Cord;
  o.h=vec4f(2.,2.,.5,1.);
  if(max(wa,wb)<=edge){return o;}
  let a=mix(start,stop,saturate((edge-wa)/max(.000001,wb-wa)));
  let b=mix(stop,start,saturate((edge-wb)/max(.000001,wa-wb)));
  let A=f.clip*vec4f(a,1.);
  let B=f.clip*vec4f(b,1.);
  let dpi=threadFocal();
  let radius=first.w*length(pose[0].xyz)*dpi;
  if(radius>1.94*max(A.w,B.w)){return o;}
  let span=(B.xy/B.w-A.xy/A.w)*(.5*f.screen.xy);
  let lengthPx=length(span);
  if(lengthPx<.0002){return o;}
  let axis=span/lengthPx;
  let n=vec2f(-axis.y,axis.x);
  let foot=.5*(abs(n.x)+abs(n.y));
  let corner=array<vec2f,6>(vec2f(0.,-1.),vec2f(1.,-1.),vec2f(0.,1.),vec2f(0.,1.),vec2f(1.,-1.),vec2f(1.,1.))[i%6u];
  let end=corner.x;
  let root=mix(A,B,end);
  var r=min(2.1,radius/root.w);
  o.core=r;
  var material=u32(max(.0,last.w)+.5);
  if(last.w<0.){
    // Project the in-plane breadth and the cast depth onto the local
    // screen normal. An oblique view sees both side and front faces.
    let section=u32(-1.-last.w);
    material=section&32767u;
    let depth=f32(section>>15u)*.001;
    let d=vec4f(.0,.0,1.,.0)*pose;
    let b=cross(unit(stop-start),d);
    let dClip=f.clip*vec4f(d,0.);
    let bClip=f.clip*vec4f(b,0.);
    let dp=dot(n,(dClip.xy-root.xy*(dClip.w/root.w))*.5*f.screen.xy);
    let bp=dot(n,(bClip.xy-root.xy*(bClip.w/root.w))*.5*f.screen.xy);
    r=min(3.2,(abs(dp)*depth+abs(bp)*first.w)/root.w);
  }
  let across=(r+foot)*corner.y;
  let over=(2.*end-1.)*foot;
  // Analytic coverage is already integrated across a pixel. Stabilise
  // its footprint as the opaque city's projection jitters underneath.
  let jitter=select(f.jitter.zw*f.screen.xy*vec2f(-1.,1.),vec2f(0.),f.screen.z>1.5);
  let offset=n*across+axis*over+jitter;
  o.h=root+vec4f((2./f.screen.xy)*offset*root.w,0.,0.);
  o.p=mix(a,b,end);
  o.tangent=unit(stop-start);
  o.shape=vec4f(across,r,end*lengthPx+over,lengthPx);
  o.pixel=vec2f(max(abs(n.x),abs(n.y)),min(abs(n.x),abs(n.y)));
  o.material=material;
  return o;
}
// Exact cumulative area of a square pixel on one side of a line. Its
// projection onto the normal is trapezoidal except at 0 and 45 degrees.
fn cordArea(s:f32,pixel:vec2f)->f32{
  let centre=.5*(pixel.x-pixel.y);
  if(abs(s)<=centre){return .5+s/pixel.x;}
  let tail=max(0.,.5*(pixel.x+pixel.y)-abs(s));
  let area=tail*tail/max(.000001,2.*pixel.x*pixel.y);
  return select(area,1.-area,s>0.);
}
@fragment fn strand(v:Cord)->@location(0) vec4f{
  let x=v.shape.x;
  let r=v.shape.y;
  let w=cordArea(r-x,v.pixel)-cordArea(-r-x,v.pixel);
  let h=cordArea(v.shape.z,v.pixel)-cordArea(v.shape.z-v.shape.w,v.pixel);
  let alpha=w*h*(1.-smoothstep(1.15,1.94,v.core));
  let p=v.p;
  if(alpha<.002||(f.screen.z>1.5&&p.y<.0)){discard;}
  let eye=unit(f.eye.xyz-p);
  let lateral=unit(cross(v.tangent,eye));
  let n=unit(cross(lateral,v.tangent)+lateral*clamp(x/max(.6,r),-.82,.82));
  let mat=matter[v.material];
  let pigment=mat.base.rgb;
  let lit=visibility(p,n)*solarDimmer(p);
  let direct=(.187+.753*saturate(dot(n,f.sun.xyz)))*lit*f.beam.xyz/PI;
  let fill=dusk(vec3f(.339,.353,.371),vec3f(.011,.016,.027))*(.81+.19*n.y);
  let local=gaslight(p,n,eye,pigment/PI,mat.base.w,vec3f(.029));
  var color=pigment*(fill+direct)+local;
  if(f.screen.z>1.5){
    color=air(color,p);
  }else{
    // Use the thread's own optical distance. A mast silhouetted against
    // the horizon does not share the sky's path through two miles of fog.
    let uv=v.h.xy/f.screen.xy;
    let distanceM=length(f.eye.xyz-p);
    let light=textureSampleLevel(threadAir,envFilter,vec3f(uv,airSlice(distanceM)),0.);
    color=light.rgb+color*light.a;
  }
  return vec4f(color*alpha,alpha);
}
