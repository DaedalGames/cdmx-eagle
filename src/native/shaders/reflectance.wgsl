// Direct and indirect light share a GGX surface. alpha2 is the square
// of the slope parameter, i.e. the fourth power of perceptual roughness.
// Callers retain their own source size and highlight limits.
fn ggxDensity(nh:f32,alpha2:f32,floorD:f32)->f32{
  let x=nh*nh*(alpha2-1.)+1.;
  return alpha2/(3.14159265*max(floorD,x*x));
}
fn smithDenominator(nv:f32,nl:f32,alpha2:f32)->f32{
  let gv=abs(nl)*sqrt(nv*nv*(1.-alpha2)+alpha2);
  let gl=nv*sqrt(nl*nl*(1.-alpha2)+alpha2);
  return gv+gl;
}
// First reflection from a unit environment. The two terms are sampled
// over visible normals and include the same correlated masking as above.
fn interfaceReflection(f0:vec3f,response:vec2f)->vec3f{
  return f0*response.x+response.y;
}
