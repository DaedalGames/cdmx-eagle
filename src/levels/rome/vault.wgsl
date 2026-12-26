// Survey every direction the lens and the reflective surfaces can see.
// The hemisphere wraps at the meridian. Keep one extra column at each
// end so the standard clamp sampler filters through the seam.
@group(0) @binding(1) var cumulus:texture_3d<f32>;
@group(0) @binding(2) var parcel:sampler;
@group(0) @binding(3) var eddy:texture_3d<f32>;
@group(0) @binding(4) var skyPoint:sampler;
@group(0) @binding(5) var airColumn:texture_2d<f32>;
@group(0) @binding(6) var result:texture_storage_2d<rgba16float,write>;

const STORM_BASE=339.;
const STORM_DEPTH=216.;
const STORM_SPAN=1728.;
const lagoonDrops=false;
fn valleyColumn(d:vec3f,axis:vec3f)->vec3f{
  let uv=sqrt(saturate(vec2f(.5-.5*dot(d,axis),d.y)));
  let encoded=textureSampleLevel(airColumn,skyPoint,(.5+uv*vec2f(383.,255.))/vec2f(384.,256.),0.).rgb;
  return encoded/max(vec3f(.009),1.-encoded)*vec3f(.763,.934,1.124);
}
fn valleySky(d:vec3f,seed:f32)->vec3f{
  let air=valleyColumn(d,f.light.xyz);
  if(d.y<.074||f.sky.w==0.){return air;}
  let eye=f.eye.xyz;
  let scale=f.optics.x;
  let first=eye.xz+d.xz*((STORM_BASE*scale-eye.y)/d.y);
  let t=weatherTime();
  let address=deckAddress(first,t);
  let cloud=deckLight(d,eye/scale,f.light.xyz,f.sunlight.rgb*f.light.w,address,1.,t/scale,seed);
  return air*(1.-cloud.a)+cloud.rgb;
}
@compute @workgroup_size(8,8)
fn survey(@builtin(global_invocation_id) id:vec3u){
  // One full hemisphere on a cut. Then refresh a quarter a frame in
  // world directions so a fast bank does not uncover empty history.
  var p=id.xy;
  if(f.clock.w>=0.){
    let n=u32(f.clock.w);
    p=2u*p+vec2u(n&1u,((n>>1u)^n)&1u);
  }
  let size=vec2f(textureDimensions(result));
  let uv=(vec2f(p)+vec2f(-.5,.5))/(size-vec2f(2.,0.));
  let lon=(.5-uv.x)*2.*PI;
  let lat=uv.y*.5*PI;
  let d=vec3f(cos(lon)*cos(lat),sin(lat),-sin(lon)*cos(lat));
  let field=valleySky(d,noise12(vec2f(p)));
  textureStore(result,p,vec4f(field*f.sky.rgb,1.));
}
