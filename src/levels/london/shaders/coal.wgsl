// The volume of each plume is integrated only over the portion of the ray
// in front of the first opaque surface, including the water and eagle.
@group(1) @binding(4) var haze:texture_3d<f32>;
@group(1) @binding(5) var opticsFilter:sampler;
@group(2) @binding(0) var wardSun:texture_depth_2d_array;
@group(2) @binding(1) var closeSun:texture_depth_2d;
@group(2) @binding(2) var pointLight:sampler_comparison;
@group(2) @binding(3) var skyView:texture_depth_2d;
@group(2) @binding(7) var smog:texture_2d_array<f32>;
fn smokeLight(p:vec3f)->f32{
  let q=f.shadow[1]*vec4f(p,1.);
  if(max(abs(q.x),abs(q.y))<.985&&q.z>.0&&q.z<1.){return textureSampleCompareLevel(closeSun,pointLight,ndcToUv(q.xy),q.z);}
  let m=f.shadow[0]*vec4f(p,1.);
  return districtSun(p,m.xyz,wardSun,pointLight);
}
fn sunColor()->vec3f{return f.beam.xyz*mix(1.,.264,f.hearth.x);}
fn throughAir(c:vec3f,uv:vec2f,dist:f32)->vec3f{
  if(f.screen.z>1.5){
    let t=exp(-dist*.00141);
    return mix(mix(vec3f(.389,.373,.35),vec3f(.012,.014,.024),f.hearth.x),c,t);
  }
  let column=textureSampleLevel(haze,opticsFilter,vec3f(uv,airSlice(dist)),0.);
  return column.rgb+c*column.a;
}
