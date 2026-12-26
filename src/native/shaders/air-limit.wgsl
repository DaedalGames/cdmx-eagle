// An 8x8 group of shafts plus one neighbouring shaft on every side.
// A display sample looks up the four corners at +/-0.397 texels and
// trilinear filtering can touch a texel another unit away. The 3x3
// neighbourhood includes this complete support even on a resize.
var<workgroup> ranges:array<f32,100>;
override hiddenAir:bool=false;
fn beamEnd(slot:u32,base:vec2i,size:vec2u,steps:u32)->u32{
  let screen=vec2i(textureDimensions(solid));
  let pitch=vec2f(screen)/vec2f(size);
  for(var j=slot;j<100u;j+=64u){
    let q=base+vec2i(i32(j%10u),i32(j/10u))-1;
    let lo=clamp(vec2i(floor(vec2f(q)*pitch)),vec2i(0),screen);
    let hi=clamp(vec2i(ceil(vec2f(q+1)*pitch)),vec2i(0),screen);
    var far=1.;
    for(var y=lo.y;y<hi.y;y++){
      for(var x=lo.x;x<hi.x;x++){
        far=min(far,textureLoad(solid,vec2i(x,y),0));
      }
    }
    let delta=max(abs(vec2f(hi)-f.screen.xy*.5),abs(vec2f(lo)-f.screen.xy*.5));
    let depth=viewDepth(far);
    let radial=depth*length(vec3f(delta/f.optic.x,1.));
    ranges[j]=select(radial,AIR_END,depth>.9996*f.optic.z);
  }
  workgroupBarrier();
  let i=slot%8u+10u*(slot/8u);
  let a=max(max(ranges[i],ranges[i+1u]),ranges[i+2u]);
  let b=max(max(ranges[i+10u],ranges[i+11u]),ranges[i+12u]);
  let c=max(max(ranges[i+20u],ranges[i+21u]),ranges[i+22u]);
  let path=max(max(a,b),c);
  // Include both endpoints of the integration interval and a guard
  // for differences in the last bit of the two logarithmic mappings.
  return min(steps,2u+u32(ceil(f32(steps)*airSlice(path))));
}
