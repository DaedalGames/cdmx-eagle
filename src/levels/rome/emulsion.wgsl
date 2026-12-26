@group(0) @binding(1) var now:texture_2d<f32>;
@group(0) @binding(2) var history:texture_2d<f32>;
@group(0) @binding(3) var delta:texture_2d<f32>;
@group(0) @binding(4) var bilinear:sampler;
@group(0) @binding(5) var agx:texture_3d<f32>;
fn readAt(ij:vec2i)->vec3f{return textureLoad(now,ij,0).rgb;}
@fragment fn accumulate(i:FS)->@location(0) vec4f {
  let p=vec2i(i.pixel.xy);let x=textureLoad(now,p,0);
  if(f.clock.z<.5){return x;}
  var uv=i.uv+textureLoad(delta,p,0).xy;
  if(x.a>5000.){uv=toUV(f.previous*vec4f(unproject(i.uv,0.),1.));}
  if(any(uv<=vec2f(0.))||any(uv>=vec2f(1.))){return x;}
  let old=textureSampleLevel(history,bilinear,uv,0.);
  let a=readAt(p+vec2i(0,1));let b=readAt(p-vec2i(0,1));
  let c=readAt(p+vec2i(1,0));let d=readAt(p-vec2i(1,0));
  let low=min(x.rgb,min(min(a,b),min(c,d)));
  let high=max(x.rgb,max(max(a,b),max(c,d)));
  let rgb=clamp(old.rgb,low*.96,high*1.04);
  let valid=1.-smoothstep(.018,.11,abs(x.a-old.a)/max(x.a,.1));
  return vec4f(mix(x.rgb,rgb,valid*.82),x.a);
}
@fragment fn grade(i:FS)->@location(0) vec4f {
  let ij=vec2i(i.pixel.xy);
  let x=readAt(ij)*f.sunlight.w;
  let v=(clamp((log2(max(x,vec3f(.000061035)))+14.)/21.,vec3f(0.),vec3f(1.))*63.+.5)/64.;
  let c=textureSampleLevel(agx,bilinear,v,0.);
  return vec4f(c.rgb,1.);
}
