// One pass per direction, once for the static gable. Each pixel packs
// the depth of the actual iron (upper 16 bits) and the integrated visible
// fraction of the opal surround (lower 8). A 32-bit depth texel carries
// every value of this encoding exactly. The rest of the atlas is untouched.
@group(0) @binding(0) var gate:texture_depth_2d;
@group(0) @binding(1) var<uniform> spread:array<vec4f,2>;
@group(0) @binding(2) var band:texture_2d<f32>;

@vertex fn quad(@builtin(vertex_index) i:u32)->@builtin(position) vec4f{
  return vec4f(select(-1.,3.,i==1u),select(-1.,3.,i==2u),.5,1.);
}
fn deviation(p:vec2i)->f32{
  let width=i32(textureDimensions(gate).y);
  let index=u32(p.x/width);
  let local=(vec2f(p%vec2i(width))+.5)/f32(width);
  let q=local*vec2f(2.,-2.)+vec2f(-1.,1.);
  let hemi=spread[index];
  let slope=max(.0,dot(hemi.xyz,vec3f(q,1.)));
  return clamp(hemi.w*f32(width)*slope,.66,13.);
}
@fragment fn horizontal(@builtin(position) h:vec4f)->@location(0) f32{
  let p=vec2i(h.xy);
  let width=i32(textureDimensions(gate).y);
  let key=p.x/width;
  let sigma=deviation(p);
  let steps=i32(ceil(2.83*sigma));
  let power=-.72134752/(sigma*sigma);
  var integral=.0;
  var total=.0;
  for(var i= -steps;i<=steps;i++){
    let q=p+vec2i(i,0);
    let weight=exp2(f32(i*i)*power);
    var open=1.;
    if(q.x>=0&&q.x/width==key){
      open=select(.0,1.,textureLoad(gate,q,0)>=1.);
    }
    integral+=open*weight;
    total+=weight;
  }
  return clamp(integral/total,0.,1.);
}
@fragment fn vertical(@builtin(position) h:vec4f)->@builtin(frag_depth) f32{
  let width=i32(textureDimensions(gate).y);
  let p=vec2i(h.xy)-vec2i(0,width);
  let d=textureLoad(gate,p,0);
  let sigma=deviation(p);
  let steps=i32(ceil(2.83*sigma));
  let power=-.72134752/(sigma*sigma);
  var integral=.0;
  var total=.0;
  for(var i= -steps;i<=steps;i++){
    let q=p+vec2i(0,i);
    let weight=exp2(f32(i*i)*power);
    var open=1.;
    if(q.y>=0&&q.y<width){open=textureLoad(band,q,0).r;}
    integral+=open*weight;
    total+=weight;
  }
  let transmittance=clamp(integral/total,.0,1.);
  return (256.*round(d*65535.)+round(transmittance*255.))/16777216.;
}
