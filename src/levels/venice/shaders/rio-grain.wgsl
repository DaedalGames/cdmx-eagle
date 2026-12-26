@group(1) @binding(3) var rioScan:texture_2d_array<f32>;
@group(1) @binding(4) var rioMips:sampler;
struct RioLayer{color:vec3f,normal:vec3f}
fn rioFinish(v:RioPoint,n:vec3f,c:vec3f,light:f32,d:f32)->RioLayer{
  let du=dpdx(v.metres);
  let dv=dpdy(v.metres);
  let a=dpdx(v.p);
  let b=dpdy(v.p);
  if(v.tile>=112u){return volta(v,n,c,du,dv,a,b);}
  if(v.tile==0u||d>92.){return RioLayer(c,n);}
  let detail=textureSampleGrad(rioScan,rioMips,v.metres,i32(v.tile-1u),du,dv).rgb;
  let near=1.-smoothstep(38.,92.,d);
  let shade=clamp((detail.g-.501961)*2.32,-.81,.714);
  let slopes=(detail.rb-detail.gg)*2.33;
  // Tangents follow the actual polygon UVs. This keeps planks at right
  // angles to their rails, even as a broken post topples into the water.
  let handed=sign(du.x*dv.y-du.y*dv.x);
  let e=(a*dv.y-b*du.y)*handed;
  let t=(b*du.x-a*dv.x)*handed;
  let tangent=e*inverseSqrt(max(1.e-17,dot(e,e)));
  let bitangent=t*inverseSqrt(max(1.e-17,dot(t,t)));
  let relief=(tangent*slopes.x+bitangent*slopes.y)*near;
  let strength=select(.788,.522,v.tile==3u);
  let normal=normalize(n+relief*strength);
  let incident=normalize(mix(vec3f(-.19,.915,.216),rioKey,light*.73));
  let diffuse=clamp(dot(normal-n,incident),-.58,.51);
  let scale=select(1.068,.664,v.tile==3u||v.tile==11u);
  let gain=exp2(near*shade*scale)*(1.+diffuse*(.617+.577*light));
  return RioLayer(c*gain,normal);
}
