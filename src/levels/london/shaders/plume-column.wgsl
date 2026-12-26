// Project a curved stack of ellipsoidal parcels onto the same light plane
// as the ward. The eye, reflected view and volumetric pass all read one
// transmission field. Ellipsoid axes are metres in the exported wind frame.
struct DriftPrint {
  @builtin(position) at:vec4f,
  @location(0) offset:vec2f,
  @location(1) @interpolate(flat) conic:vec4f,
  @location(2) @interpolate(flat) depth:vec4f,
}
fn windShape(d:vec3f)->vec3f{
  return vec3f((f.shadow[0]*vec4f(d,0.)).xy*218.,-dot(d,f.sun.xyz)/16.);
}
@vertex fn castPlume(@builtin(vertex_index) i:u32,@builtin(instance_index) j:u32)->DriftPrint{
  let a=particles[j];
  let k=f32(i/6u);
  let reach=a.style.x;
  let lo=reach*pow(k*.1,1.36);
  let hi=reach*pow((k+1.)*.1,1.36);
  let x=.5*(hi+lo);
  let dx=hi-lo;
  let r=(a.drift.x+a.drift.y*x)*1.18;
  let age=x/a.style.y-f.eye.w;
  let seed=a.style.z;
  let wave=vortex(vec3f(0.,age*.681,0.)+seed);
  let pulse=vortex(vec3f(age*.896,seed*.26,f.eye.w*.106)).xy;
  let core=r*(vec2f(sin(age*1.91+seed),cos(age*2.14-seed))*.237+wave.xz*.91+pulse*.331);
  let radial=vec3f(-a.v.y,0.,a.v.x)*a.v.w;
  let up=vec3f(0.,a.drift.w,0.);
  let p=stock(a,x)+radial*core.x+up*core.y;
  let rise=(.465*a.drift.z*inverseSqrt(1.+.93*x)+.117)*a.drift.w;
  let tangent=vec3f(a.v.x*a.v.z,rise,a.v.y*a.v.z);
  let sigma=.529*r;
  let axis=windShape(.483*dx*tangent);
  let lateral=windShape(sigma*radial);
  let vertical=windShape(sigma*up);
  let xs=vec3f(axis.x,lateral.x,vertical.x);
  let ys=vec3f(axis.y,lateral.y,vertical.y);
  let ds=vec3f(axis.z,lateral.z,vertical.z);
  let blur=select(.216,.365,f.focus.w<.5);
  let xx=dot(xs,xs)+blur*blur;
  let yy=dot(ys,ys)+blur*blur;
  let xy=dot(xs,ys);
  let det=max(.00001,xx*yy-xy*xy);
  let covariance=vec2f(dot(ds,xs),dot(ds,ys));
  let gradient=(mat2x2f(yy,-xy,-xy,xx)*covariance)/det;
  let depthSpread=max(.00008,dot(ds,ds)-dot(covariance,gradient));
  let taper=1.-smoothstep(.424*reach,reach-.14,x);
  let fire=(.88+.68*pulse.x+.54*wave.y)*a.p.w*taper*flueConcentration(a,x);
  let tau=charge(p,x,a.style)*fire*sigma*sigma*a.v.w*a.drift.w*dx*a.v.z*inverseSqrt(det);
  let corners=array<vec2f,6>(vec2f(-1.,-1.),vec2f(1.,-1.),vec2f(-1.,1.),vec2f(-1.,1.),vec2f(1.,-1.),vec2f(1.,1.));
  let delta=corners[i%6u]*sqrt(vec2f(xx,yy))*2.83;
  var v:DriftPrint;
  v.at=vec4f((f.shadow[0]*vec4f(p,1.)).xy+delta/218.,.5,1.);
  v.offset=delta;
  v.conic=vec4f(vec3f(yy,-2.*xy,xx)/det,tau);
  v.depth=vec4f(gradient,dot(f.focus.xyz-p,f.sun.xyz)/16.,depthSpread);
  return v;
}
@fragment fn plumeMoments(v:DriftPrint)->@location(0) vec4f{
  let d=v.offset;
  let w=dot(d.xxy*d.xyy,v.conic.xyz);
  let tau=max(.0,exp(-.5*w)-.018)*v.conic.w;
  let slope=dot(d,v.depth.xy)+v.depth.z;
  return tau*vec4f(1.,slope,slope*slope+v.depth.w,v.depth.w);
}
