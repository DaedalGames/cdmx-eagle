// night-steam. The two widest scatters of the lens come from very small images. Bilinear steps between their texels drew a
// box round every lamp against the dark. A cubic B-spline in four taps leaves a round halo. Christmas night only.
fn haloFlux(p:vec2f,level:f32)->vec4f{
  if(f.booking.w<=0.){return textureSampleLevel(flux,lensSampler,p,level);}
  let size=vec2f(textureDimensions(flux,i32(level+.5)));
  let t=p*size-.5;let i=floor(t);let a=t-i;let b=1.-a;
  let w0=b*b*b/6.;let w1=(4.-6.*a*a+3.*a*a*a)/6.;let w3=a*a*a/6.;
  let g0=w0+w1;let g1=1.-g0;
  let u=(i-.5+w1/g0)/size;let v=(i+1.5+w3/g1)/size;
  return g0.y*(g0.x*textureSampleLevel(flux,lensSampler,u,level)+g1.x*textureSampleLevel(flux,lensSampler,vec2f(v.x,u.y),level))
    +g1.y*(g0.x*textureSampleLevel(flux,lensSampler,vec2f(u.x,v.y),level)+g1.x*textureSampleLevel(flux,lensSampler,v,level));
}
