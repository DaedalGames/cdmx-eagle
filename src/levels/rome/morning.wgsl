// This pass uses the same logarithmic, depth-bounded air columns as the
// canal and lake districts. Integrate illumination at each interval, so a
// column or a moving figure changes the light all the way to the viewer.
@group(0) @binding(1) var solid:texture_depth_2d;
@group(0) @binding(2) var nearMap:texture_depth_2d;
@group(0) @binding(3) var farMap:texture_depth_2d;
@group(0) @binding(4) var smp:sampler_comparison;
@group(0) @binding(5) var medium:texture_storage_3d<rgba16float,write>;
@group(0) @binding(6) var trodden:texture_2d<f32>;
@group(0) @binding(7) var footprintSampler:sampler;
@group(0) @binding(8) var skyMask:texture_2d<f32>;

fn airSun(p:vec3f)->f32{
  let a=uvz(p,0u);
  if(border(a.xy)<.495&&a.z>0.&&a.z<1.){return textureSampleCompareLevel(nearMap,smp,a.xy,a.z);}
  let b=uvz(p,1u);
  if(border(b.xy)<.495&&b.z>0.&&b.z<1.){return textureSampleCompareLevel(farMap,smp,b.xy,b.z);}
  return .79;
}
fn litter(p:vec3f,t:f32)->f32{
  if(p.y>38.){return 0.;}
  let uv=(vec2f(576.,512.)+p.xz*vec2f(1.,-1.))/1024.;
  let land=textureSampleLevel(trodden,footprintSampler,uv,0.).rg;
  let h=p.y+16.-land.y*64.;
  if(h<-.35||h>8.8||land.x<.002){return 0.;}
  // Two wind speeds break the updraft into small drifting pockets.
  // This world-space field is registered with the render scene.
  let wind=vec3f(p.x,-p.z,h);
  let w=sin(dot(wind,vec3f(.447,.754,.592))-.592*t);
  let a=sin(dot(wind,vec3f(.935,-.248,-1.166))-.311*t+.87*w);
  let b=sin(dot(wind,vec3f(-1.652,.739,.747))+.937*t+.611*a);
  let fog=.5+.241*w+.177*a+.082*b;
  let wave=fog*fog;
  let depth=1.-smoothstep(1.01,3.5+5.22*wave,h);
  return .015*land.x*(.151+1.849*wave)*depth*smoothstep(-.35,.51,h)*f.optic.w;
}
@compute @workgroup_size(8,8)
fn integrateAir(@builtin(global_invocation_id) gid:vec3u,@builtin(local_invocation_index) lane:u32,@builtin(workgroup_id) block:vec3u){
  let size=textureDimensions(medium);
  let finish=beamEnd(lane,vec2i(block.xy)*8,size.xy,size.z);
  if(any(gid.xy>=size.xy)){return;}
  let pixel=vec2f(gid.xy);
  let uv=(pixel+.5)/vec2f(size.xy);
  let ray=unit(unproject(uv,.00025)-f.eye.xyz);
  let solar=f.light.w*f.sunlight.rgb;
  let mu=clamp(dot(f.light.xyz,ray),-1.,1.);
  let bulk=solar*scattering(mu,f.optics.z);
  let pollen=solar*scattering(mu,.611);
  let s=1./f32(size.z);
  let seed=noise12(pixel+f.clock.y*5.31);
  var sum=vec3f(0.);
  var transmission=1.;
  var prev=0.;
  for(var k=0u;k<finish;k++){
    let d=airDistance((f32(k)+.5)*s);
    let span=d-prev;
    let mid=f.eye.xyz+ray*(prev+span*.5);
    let a=airSun(f.eye.xyz+ray*(prev+span*seed*.5));
    let b=airSun(f.eye.xyz+ray*(prev+span*(.507+.477*fract(seed+.71))));
    let sun=.5*(a+b)*above(mid.y)*sunOpening(mid,skyMask,footprintSampler);
    let dust=litter(mid,f.eye.w);
    let gas=density(mid.y);
    let total=gas+dust;
    let incident=hazeTone*((f.air.rgb+bulk*sun)*gas);
    let particles=vec3f(.936,.819,.652)*((vec3f(.15,.146,.147)+pollen*sun)*dust);
    let step=exp(-total*span);
    sum+=(incident+particles)*(transmission*(1.-step)/total);
    transmission*=step;
    textureStore(medium,vec3u(gid.xy,k),vec4f(sum,transmission));
    prev=d;
  }
}
