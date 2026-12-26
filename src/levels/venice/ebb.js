import {venetian} from './edition.js'

// The 0.25 m model occupies the first four 448 × 1152 strips in the
// first mip of the London bank image. No sampler is added, even on a
// device exposing only 16 fragment textures. Coasts always use mip 0.
// The pressure head is identical for spray, light, hulls and the film.
export function bridgeField(bed){
  if(venetian)return 'fn pierWave(q:vec2f,d:f32)->vec4f{return vec4f(0.);}\n'
  return `
fn pierMask(q:vec2f,d:f32)->f32{
  let box=smoothstep(vec2f(0.),vec2f(16.,4.),vec2f(56.,144.)-abs(q-vec2f(12.,0.)));
  return box.x*box.y*(1.-smoothstep(68.,88.,d));
}
fn pierTile(q:vec2f,i:f32)->vec2f{
  let at=(q+vec2f(44.,144.))*4.+vec2f(448.*i,0.);
  return textureSampleLevel(${bed},lakeSampler,at/3072.,1.).rg;
}
fn pierWave(q:vec2f,d:f32)->vec4f{
  let strength=pierMask(q,d);
  if(strength<.001){return vec4f(0.);}
  let water=pierTile(q,1.);
  let tilt=(pierTile(q,2.)*255.-128.)/511.;
  return vec4f(tilt,(water.r*255.-128.)/988.,water.g)*strength;
}
`
}
