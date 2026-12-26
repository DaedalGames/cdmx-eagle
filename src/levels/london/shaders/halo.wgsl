// The four Gaussian components of the light scattered by the lens.
// Retain a unit integral for each wavelength, including dark sources.
fn scatteredPlate(p:vec2f,c:vec3f)->vec3f{
  let a=textureSampleLevel(flux,lensSampler,p,0.).rgb;
  let b=textureSampleLevel(flux,lensSampler,p,1.).rgb;
  let e=textureSampleLevel(flux,lensSampler,p,2.).rgb;
  let g=textureSampleLevel(flux,lensSampler,p,3.).rgb;
  return mix(c,.383*a+.261*b+.190*e+.166*g,f.post.w);
}
