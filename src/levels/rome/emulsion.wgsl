@group(0) @binding(1) var source:texture_2d<f32>;
@group(0) @binding(2) var prior:texture_2d<f32>;
@group(0) @binding(3) var motion:texture_2d<f32>;
@group(0) @binding(4) var linearSampler:sampler;
@group(0) @binding(5) var agx:texture_3d<f32>;
@group(0) @binding(6) var mainDepth:texture_depth_2d;
const isolateVanes=false;
fn historyCeiling()->f32{return 64.;}
fn readAt(ij:vec2i)->vec3f{return textureLoad(source,ij,0).rgb;}

@fragment fn accumulate(i:FS)->@location(0) vec4f {
  let pos=vec2i(i.pixel.xy);
  if(f.clock.z<0.){return textureLoad(source,pos,0);}
  let z=textureLoad(mainDepth,pos,0);
  let distance=viewDepth(z);
  let flow=textureLoad(motion,pos,0);
  var vector=vec4f(flow.xyz,max(.0,flow.w));
  if(z<.000001){
    let last=f.previous*vec4f(unproject(i.uv,0.),1.);
    vector=vec4f(toUV(last)-i.uv,f.optic.z,0.);
  }
  // The portico's scattering is already integrated in linear light.
  return reconstructFilm(pos,i.uv,distance,vector,readAt(pos),vec3f(1.),vec3f(0.),f.clock.z,0.);
}
@fragment fn grade(i:FS)->@location(0) vec4f {
  let ij=vec2i(i.pixel.xy);
  let x=readAt(ij)*f.sunlight.w;
  let v=(clamp((log2(max(x,vec3f(.000061035)))+14.)/21.,vec3f(0.),vec3f(1.))*63.+.5)/64.;
  let c=textureSampleLevel(agx,linearSampler,v,0.);
  return vec4f(c.rgb,1.);
}
