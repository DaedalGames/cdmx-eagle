// One lighting invocation per visible sample, independent of the number
// of triangles touching a quad. Two half-float attachments are borrowed
// from later in the frame. No extra textures or loss of resolution.
struct SurfaceFilm{
  @location(0) light:vec4f,@location(1) flow:vec4f,@location(2) shape:vec4f,@location(3) base:vec4f,
}
// Two 15-bit halves, each restricted to the normal range of binary16.
// Never depend on denormals, infinity or a GPU's choice of NaN bits.
fn keeper(word:u32)->vec2f{
  let low=(word&16383u)+1024u+((word&16384u)<<1u);
  let high=((word>>15u)&16383u)+1024u+((word>>14u)&32768u);
  return unpack2x16float(low|(high<<16u));
}
fn recovered(v:vec2f)->u32{
  let raw=pack2x16float(v);
  let lo=(raw&32767u)-1024u+((raw>>1u)&16384u);
  let hi=((raw>>16u)&32767u)-1024u+((raw>>17u)&16384u);
  return lo|(hi<<15u);
}
fn printed(c:vec4f,v:vec4f,r:vec4u)->SurfaceFilm{
  return SurfaceFilm(c,v,vec4f(keeper(r.x),keeper(r.w)),vec4f(keeper(r.y),keeper(r.z)));
}
var<private> lateSurface:vec4u;
fn stoneFold(p:vec2f)->vec2f{
  return (1.-abs(p.yx))*select(vec2f(-1.),vec2f(1.),p>=vec2f(0.));
}
fn stoneAxis(n:vec3f,limit:f32)->vec2u{
  let p=n.xy/max(.00001,dot(abs(n),vec3f(1.)));
  let q=select(p,stoneFold(p),n.z<.0);
  return vec2u(round(limit*saturate(q*.5+.5)));
}
fn readAxis(q:vec2u,limit:f32)->vec3f{
  let c=vec2f(q)*(2./limit)-1.;
  let z=1.-dot(abs(c),vec2f(1.));
  return unit(vec3f(select(c,stoneFold(c),z<.0),z));
}
fn writePigment(c:vec3f)->u32{
  let k=vec3u(round(511.*sqrt(saturate(c*.5))));
  return k.x|(k.y<<9u)|(k.z<<18u);
}
fn restorePigment(code:u32)->vec3f{
  let q=vec3f(vec3u(code,code>>9u,code>>18u)&vec3u(511u))/511.;
  return q*q*2.;
}
fn plateRecord(n:vec3f,diff:vec3f,f0:vec3f,rough:f32,contact:f32,N:vec3f,
               mobile:bool,pier:bool,dim:bool,cover:bool)->vec4u{
  let coat=stoneAxis(n,8190.);
  // Use even endpoint indices. Principal axes are exactly representable.
  // Two 13-bit slopes carry the wet normal. Eight bits per axis retain the
  // underlying shell for the 116 mm lamp offset on a moving vehicle.
  let geometry=stoneAxis(N,254.);
  let w=u32(round(1023.*saturate(rough)))|(u32(round(1023.*saturate(contact)))<<10u)|
      ((geometry.x&31u)<<20u)|((geometry.y&31u)<<25u);
  let bits=(u32(mobile)<<26u)|(u32(pier)<<27u)|(u32(dim)<<28u)|(u32(cover)<<29u);
  return vec4u(coat.x|(coat.y<<13u)|bits,
    writePigment(diff)|((geometry.x>>5u)<<27u),writePigment(f0)|((geometry.y>>5u)<<27u),w);
}
@group(2) @binding(13) var thermal:texture_2d<f32>;
@group(2) @binding(14) var coating:texture_2d<f32>;
@group(2) @binding(15) var ranges:texture_depth_2d;
@group(2) @binding(16) var unlit:texture_2d<f32>;
@fragment fn gasImage(screen:Screen)->@location(0) vec4f{
  let pos=vec2i(screen.h.xy);
  let base=textureLoad(unlit,pos,0);
  let normals=textureLoad(thermal,pos,0);
  if(normals.x==.0){return base;}
  let shape=recovered(normals.xy);
  let tint=recovered(normals.zw);
  let contact=f32((tint>>10u)&1023u)/1023.;
  if(contact<=.0){return base;}
  let layer=textureLoad(coating,pos,0);
  let m=vec4u(shape,recovered(layer.xy),recovered(layer.zw),tint);
  let p=projectBack(screen.h.xy/f.screen.xy,textureLoad(ranges,pos,0));
  let v=unit(f.eye.xyz-p);
  let n=readAxis(vec2u(m.x&8191u,(m.x>>13u)&8191u),8190.);
  let shell=vec2u((m.w>>20u)&31u,m.w>>25u)|((m.yz>>vec2u(27u))<<vec2u(5u));
  let N=readAxis(shell,254.);
  let rough=f32(m.w&1023u)/1023.;
  let diff=restorePigment(m.y);
  let f0=restorePigment(m.z);
  let mobile=(m.x&0x04000000u)!=0u;
  let receive=select(p,p+.116*N,mobile);
  let pier=(m.x&0x08000000u)!=0u;
  let weight=select(1.,.167,(m.x&0x10000000u)!=0u);
  // Keep the traffic mask continuous. Its footprint attenuates the
  // returned flux as well as deciding which rays can be skipped.
  if((m.x&0x20000000u)!=0u){
    roadWeight=roadInside(roadUv(p))*select(1.,.84,mobile);
  }
  let light=mountedLamps(receive,p,n,v,diff,rough,f0,.0,pier);
  let hall=weight*light.room+openHall(p,n,v,diff,rough,f0)+stationLight(p,n,v,diff,rough,f0);
  let flux=contact*hall+weight*light.grate*select(contact,1.,mobile);
  if(i32(f.nearby.w)==5){return vec4f(base.rgb+flux,base.a);}
  let c=base.rgb+flux*(1.+.83*f.weather.y*mix(.147,-.128,hour()));
  var film=base.a;
  if(film>.5){
    let source=dot((film-1.)*base.rgb+.674*flux,luminance);
    film=1.+saturate(source/max(.0001,dot(c,luminance)));
  }
  return vec4f(c,film);
}
