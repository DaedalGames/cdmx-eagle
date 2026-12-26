// Extra light relative to the sky seen in vacuum. Predicted by
// transport between the 140 m ceiling and the city at the bottom,
// including light lost before reaching this point. Compute the two
// angular terms once per ray, then interpolate by layer height.
struct SkyLayer{centre:vec3f,gradient:vec3f}
fn skyColumn(mu:f32)->SkyLayer{
  return SkyLayer(
    vec3f(0.000469360,0.000884447,0.001923876)+mu*(vec3f(-0.000751097,-0.001415444,-0.003082139)+mu*(vec3f(-0.000002957,-0.000005524,-0.000011047)+mu*(vec3f(0.000373578,0.000704017,0.001534131)))),
    vec3f(0.000291930,0.000550191,0.001199958)+mu*(vec3f(-0.000001945,-0.000003662,-0.000007324)+mu*(vec3f(-0.000211297,-0.000398234,-0.000868956)+mu*(vec3f(0.000002871,0.000005405,0.000010811)))));
}
