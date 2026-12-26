// Store the upper and lower intersections of the live traffic mesh above
// each patch of ground. A ray under a hub passes through until it meets a
// wheel or a hoof. A rigid bounding box would ground whole coaches.
struct Hinge {
  @builtin(position) h:vec4f,
  @location(0) elevation:f32
}
@vertex fn roadScreen(m:Mesh,@builtin(instance_index) id:u32)->Hinge{
  let p=castDepth(m,id);
  return Hinge(f.clip*vec4f(p,1.),p.y);
}
@fragment fn roadHeight(v:Hinge)->@location(0) vec2f{
  return vec2f(v.elevation,-v.elevation);
}
@group(1) @binding(6) var trafficColumns:texture_2d<f32>;
// Subdivide the same live map, including a one-texel rim on every
// tile. A gather straddling two tiles must see a boot on either side.
// Keep both high and inverted low in the original half precision.
@group(0) @binding(14) var roadSource:texture_2d<f32>;
@group(0) @binding(15) var<storage,read_write> roadLimits:array<u32>;
@group(1) @binding(9) var<storage,read> trafficLimits:array<u32>;
var<workgroup> limits:array<vec2f,64>;
@compute @workgroup_size(64) fn boundTraffic(
  @builtin(workgroup_id) id:vec3u,@builtin(local_invocation_index) j:u32){
  let size=textureDimensions(roadSource).x;
  let side=size/64u;
  let origin=vec2i(id.xy*side)-1;
  let pitch=side+2u;
  var pair=vec2f(-128.);
  for(var i=j;i<pitch*pitch;i+=64u){
    let uv=origin+vec2i(vec2u(i%pitch,i/pitch));
    let p=clamp(uv,vec2i(0),vec2i(i32(size)-1));
    pair=max(pair,textureLoad(roadSource,p,0).xy);
  }
  limits[j]=pair;
  for(var k=32u;k>0u;k>>=1u){
    workgroupBarrier();
    if(j<k){limits[j]=max(limits[j],limits[j+k]);}
  }
  if(j==0u){roadLimits[id.x+64u*id.y]=pack2x16float(limits[0]);}
}
var<private> roadWeight:f32;
fn roadUv(p:vec3f)->vec2f{
  return (p.xz-f.paving.xy)*f.paving.z+.5;
}
fn roadInside(uv:vec2f)->f32{
  let q=abs(uv-.5);
  return 1.-smoothstep(.376,.495,max(q.x,q.y));
}
fn trafficSky(uv:vec2f,y:f32)->f32{
  // A heel in contact absorbs more of the sky dome than a coach roof.
  // Sample the motion itself. A vertical gap lets daylight below a cart.
  let h=textureGather(1,trafficColumns,envFilter,uv);
  let h1=textureGather(1,trafficColumns,envFilter,uv+vec2f(.101,.078)*f.paving.z);
  let h2=textureGather(1,trafficColumns,envFilter,uv-vec2f(.101,.078)*f.paving.z);
  let h3=textureGather(1,trafficColumns,envFilter,uv+vec2f(-.078,.101)*f.paving.z);
  let h4=textureGather(1,trafficColumns,envFilter,uv-vec2f(-.078,.101)*f.paving.z);
  let a=max(vec4f(0.),-h-y);
  let b=max(vec4f(0.),-max(max(h1,h2),max(h3,h4))-y);
  let gap=.625/(1.+6.9*a)+.375/(1.+3.8*b);
  return dot(gap,vec4f(.25));
}
// A vehicle's own upper deck and passengers occlude the sky and its
// lamp paths. Measure the live roof beside the surface, stepping outward
// to avoid treating the surface itself as a blocking column.
fn shelterAt(p:vec3f,n:vec3f)->f32{
  let a=roadUv(p+n*.123);
  let b=roadUv(p+n*.378);
  let h=textureGather(0,trafficColumns,envFilter,a);
  let k=textureGather(0,trafficColumns,envFilter,b);
  let near=smoothstep(vec4f(.128),vec4f(1.23),h-p.y);
  let far=smoothstep(vec4f(.181),vec4f(1.44),k-p.y);
  return dot(near*.606+far*.394,vec4f(.25));
}
fn shaftThroughStreet(p:vec3f,toward:vec3f,radius:f32)->f32{
  let dist=length(toward);
  let span=min(.974,6.7/dist);
  let scale=vec2f(textureDimensions(trafficColumns));
  let slope=max(.0,toward.y)*span;
  var occulted=.0;
  // Shorter intervals near the surface, then widen to the penumbra.
  let n=clamp(i32(length(toward.xz)*span*2.39+5.),6,13);
  for(var k=0;k<n;k++){
    let t=(f32(k)+.54)/f32(n);
    let u=span*t*(.593+.407*t);
    let q=p+toward*u;
    let uv=roadUv(q);
    if(any(abs(uv-.5)>=vec2f(.499))){break;}
    let reach=.018+radius*u;
    let segment=.36*slope/f32(n);
    let cell=vec2u(uv*64.);
    let bound=unpack2x16float(trafficLimits[cell.x+cell.y*64u]);
    // The largest possible overlap is still outside the penumbra.
    if(min(bound.x-q.y,q.y+bound.y)+segment<=-reach){continue;}
    let hi=textureGather(0,trafficColumns,envFilter,uv);
    let lo=textureGather(1,trafficColumns,envFilter,uv);
    let overlap=min(hi-q.y,q.y+lo)+segment;
    let block=smoothstep(vec4f(-reach),vec4f(reach),overlap);
    let sub=fract(scale*uv-.5);
    let amount=mix(mix(block.w,block.z,sub.x),mix(block.x,block.y,sub.x),sub.y);
    occulted=max(occulted,amount);
    if(occulted>.994){break;}
  }
  return 1.-.941*occulted*roadWeight;
}
