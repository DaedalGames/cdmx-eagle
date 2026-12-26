// night-steam. Gaslights along the high footway of Tower Bridge, for the London Christmas night only (URL &sky=0 removes them).
// From Cannon Street each flame is a tenth of a pixel wide. It is drawn as the light it sends to the eye: spread over the pixel
// where it falls, thinned by the air between, and hidden by whatever stands nearer. Close up it is a flame of its own size.
struct Gaslight{@builtin(position) h:vec4f,@location(0) @interpolate(flat) at:vec2f,@location(1) @interpolate(flat) away:f32}
@vertex fn highWalk(@builtin(vertex_index) k:u32,@builtin(instance_index) id:u32)->Gaslight{
  var out:Gaslight;
  out.h=vec4f(-2.,-2.,0.,1.);
  let n=floor(f.booking.w*.125);
  if(n-8.*floor(n*.125)<=0.){return out;}
  // Midway between the lattice sides of the western footway, under its roof.
  let s=11.*f32(id)-22.;
  let p=vec3f(1563.2+.39*s,47.3,495.3-.92*s);
  let c=f.clip*vec4f(p,1.);
  if(c.w<=2.){return out;}
  let corner=vec2f(f32((k==1u)||(k==2u)||(k==4u)),f32((k==2u)||(k==4u)||(k==5u)))*2.-1.;
  out.at=(c.xy/c.w*vec2f(.5,-.5)+.5)*f.screen.xy;
  out.away=distance(p,f.eye.xyz);
  out.h=vec4f(c.xy+corner*(2.*max(3.,.5*f.optic.x/c.w)*c.w/f.screen.xy),.5*c.w,c.w);
  return out;
}
@fragment fn gaslight(v:Gaslight)->@location(0) vec4f{
  let uv=v.h.xy/f.screen.xy;
  // The near lattice stands three metres in front of the flame.
  if(distance(projectBack(uv,textureLoad(front,vec2i(v.h.xy),0)),f.eye.xyz)<v.away-4.5){discard;}
  let metre=f.optic.x/v.away;
  let size=.5625+square(.14*metre);
  let miss=v.h.xy-v.at;
  let air=textureSampleLevel(haze,opticsFilter,vec3f(uv,airSlice(v.away)),0.).a;
  return vec4f(vec3f(6.,3.02,.97)*(air*metre*metre/(6.2832*size)*exp(-.5*dot(miss,miss)/size)),0.);
}
