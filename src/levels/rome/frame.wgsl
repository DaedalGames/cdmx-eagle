struct Frame {
  clip : mat4x4f,
  inverse : mat4x4f,
  previous : mat4x4f,
  sunView : array<mat4x4f,3>,
  eye : vec4f,
  light : vec4f,
  sunlight : vec4f,
  screen : vec4f,
  body : vec4f,
  clock : vec4f,
  optic : vec4f,
  jitter : vec4f,
  bank : vec4f, // origin and horizontal wind in metres per second
  optics : vec4f, // cloud scale, valley density, anisotropy, penumbra
  air : vec4f, // diffuse air light and clock selection
  sky : vec4f, // radiometric calibration and daylight weight
}
@group(0) @binding(0) var<uniform> f : Frame;
const INV_PI : f32 = .31830988618379067;
const PI=3.14159265;
fn weatherTime()->f32{return select(f.eye.w,0.,f.air.w<.5);}
fn deckAddress(xz:vec2f,t:f32)->vec2f{
  return (xz+f.bank.xy-f.bank.zw*t)/(f.optics.x*1728.);
}
fn sunOpening(p:vec3f,penumbra:texture_2d<f32>,point:sampler)->f32{
  let rise=max(0.,339.*f.optics.x-p.y);
  let q=deckAddress(p.xz+f.light.xz*(rise/f.light.y),weatherTime());
  let flux=textureSampleLevel(penumbra,point,(2.+fract(q)*384.)/388.,0.).r;
  return 1.-f.sky.w*(1.-f.optics.w)*(1.-flux);
}
fn unit(x:vec3f)->vec3f{return x*inverseSqrt(max(1e-16,dot(x,x)));}
fn noise12(p:vec2f)->f32 {
  return fract(52.982*fract(dot(p,vec2f(.06711056,.00583715))));
}
fn unproject(uv:vec2f,z:f32)->vec3f {
  let h=f.inverse*vec4f(uv*vec2f(2.,-2.)+vec2f(-1.,1.),z,1.);
  return h.xyz/h.w;
}
fn toUV(p:vec4f)->vec2f {
  return p.xy/max(.0001,p.w)*vec2f(.5,-.5)+vec2f(.5);
}
struct FS { @builtin(position) pixel:vec4f, @location(0) uv:vec2f }
@vertex fn canvas(@builtin(vertex_index) i:u32)->FS {
  let st=vec2f(f32((i<<1u)&2u),f32(i&2u));
  return FS(vec4f(st*vec2f(2.,-2.)+vec2f(-1.,1.),0.,1.),st);
}
