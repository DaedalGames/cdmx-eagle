// Integral numbers of wave periods in each square, evaluated at the
// centre of each texel. Extend the train one texel beyond every edge
// for seamless linear filtering on the edge of the repeating patch.
struct Train {
  kx:vec4f,kz:vec4f,origin:vec4f,east:vec4f,crossing:vec4f
}
@group(0) @binding(0) var<uniform> trains:array<Train,30>;
struct TidalView {levels:array<f32,43520>,wet:array<u32,17>}
@group(0) @binding(1) var<storage,read> coverage:TidalView;
@vertex fn waveCorners(@builtin(vertex_index) j:u32,@builtin(instance_index) deferred:u32)->@builtin(position) vec4f{
  // The first draw runs before the eagle and must never use a previous
  // frame's aperture. Only the deferred draw sees the current footprint.
  if(deferred!=0u&&coverage.wet[16]==0u){return vec4f(0.,0.,-1.,1.);}
  let p=array<vec2f,3>(vec2f(-1.,-1.),vec2f(-1.,3.),vec2f(3.,-1.))[j];
  return vec4f(p,.0,1.);
}
@fragment fn facets(@builtin(position) loc:vec4f)->@location(1) vec4f{
  let lane=u32(loc.x)/194u;
  let row=u32(loc.y)/194u;
  let p=(loc.xy-vec2f(vec2u(lane,row)*194u+1u))/192.;
  var dx=vec4f(0.);
  var dz=vec4f(0.);
  let start=array<u32,4>(0u,3u,7u,10u);
  for(var i=start[row];i<start[row+1u];i++){
    let train=trains[lane*10u+i];
    let c=cos(train.kx*p.x+train.kz*p.y+train.origin);
    dx+=c*train.east;
    dz+=c*train.crossing;
  }
  return vec4f(.0,.0,dot(dx,vec4f(1.)),dot(dz,vec4f(1.)));
}
