// A lattice of diffuse and direct irradiance. The two strata share a
// coordinate system with the material clock, the moving fog and the gas
// apertures. Manual interpolation between levels never crosses a tile.
fn fromGutter(p:vec3f)->f32{
  return p.z+113.2-.202*(p.x-233.);
}
fn litStreet(p:vec3f)->f32{
  if(f.hearth.x<=.5||p.x<184.||p.x>388.8||p.y<3.61||p.y>28.25||textureDimensions(lampDepth).y<7984u){return .0;}
  let z=abs(fromGutter(p));
  let s=smoothstep(184.,214.,p.x)*(1.-smoothstep(327.,388.8,p.x));
  return s*(1.-smoothstep(11.24,16.,z))*(1.-smoothstep(21.6,28.25,p.y));
}
fn courtSTH(p:vec3f)->vec3f{
  return vec3f((p.x-184.)*2.5,32.+2.*fromGutter(p),(p.y-4.)*1.6);
}
fn courtUV(a:vec2f,h:f32)->vec2f{
  let y=floor(.5*h);
  return a+vec2f(.5*(h-y*2.),.0625*y);
}
fn winterCell(p:vec3f,bounce:bool)->vec4f{
  let pos=courtSTH(p);
  let h=clamp(pos.z-.5,.0,30.999);
  let index=floor(h);
  let layer=i32(textureNumLayers(surface))-select(4,3,bounce);
  let e=.505/f32(textureDimensions(surface).x);
  let a=clamp(pos.xy*(1./1024.),vec2f(e),vec2f(.5,.0625)-e);
  let lo=textureSampleLevel(surface,envFilter,courtUV(a,index),layer,.0);
  let hi=textureSampleLevel(surface,envFilter,courtUV(a,index+1.),layer,.0);
  let k=mix(lo,hi,fract(h));
  return vec4f(k.rgb*k.rgb*k.rgb*select(32.,1.,bounce),k.a);
}
