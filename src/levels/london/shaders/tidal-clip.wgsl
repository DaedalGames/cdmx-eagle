// Reject submerged geometry at the clipper. Depth testing of the
// remaining opaque facades is then independent of their materials.
struct TidalStone {
  @builtin(position) h:vec4f,
  @location(0) p:vec3f,@location(1) n:vec3f,@location(2) uv:vec2f,
  @location(3) color:vec3f,@location(4) @interpolate(flat) mat:u32,
  @location(5) prior:vec4f,
  @location(6) measure:vec4f,@location(7) radius:f32,
  @builtin(clip_distances) bank:array<f32,1>,
}
@vertex fn tidalSlab(m:Mesh,@builtin(instance_index) id:u32)->TidalStone{
  let q=projectMasonry(m,id);
  return TidalStone(q.h,q.p,q.n,q.uv,q.color,q.mat,q.prior,q.measure,q.radius,
    array<f32,1>(waterlineDistance(q.p)));
}
fn trimReflection(p:vec3f){}
