// Two-metre probes integrate the visible sash windows and first
// return of the arc and gas lamps. The second brick stores the first
// angular moment, pointing towards the light. Keep it unnormalised.
struct Spill {
  energy:vec3f,
  axis:vec3f,
}
fn reflectedCity(p:vec3f,occupancy:texture_3d<u32>,transport:texture_3d<f32>,tap:sampler)->Spill{
  let q=(p+vec3f(1024.,16.,1280.))/16.;
  let tile=vec3i(floor(q));
  let size=vec3i(textureDimensions(occupancy));
  if(any(tile<vec3i(0))||any(tile.xzy>=size)){return Spill();}
  let key=textureLoad(occupancy,tile.xzy,0).r;
  if(key==0u){return Spill();}
  let atlas=textureDimensions(transport);
  let grid=atlas/vec3u(9,18,9);
  let i=key-1u;
  let b=vec3u(i%grid.x,(i/grid.x)%grid.y,i/(grid.x*grid.y));
  let local=fract(q)*8.;
  let position=vec3f(b*vec3u(9,18,9))+local+.5;
  let uv=1./vec3f(atlas);
  let e=textureSampleLevel(transport,tap,position*uv,0.);
  let a=textureSampleLevel(transport,tap,(position+vec3f(0.,9.,0.))*uv,0.);
  let l=(a.rgb*255.-128.*a.a)/(127.*max(.25,a.a));
  let energy=(.21/PI)*(e.rgb*e.rgb)/max(vec3f(.032),1.-(e.rgb*e.rgb));
  return Spill(energy,l);
}
