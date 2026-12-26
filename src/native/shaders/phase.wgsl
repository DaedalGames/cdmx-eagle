// Henyey-Greenstein scattering, normalized over the sphere.
fn scattering(cosine:f32,g:f32)->f32{
  return (1.-g*g)/pow(1.+g*g-2.*g*cosine,1.5)/(4.*PI);
}
