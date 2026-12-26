// night-steam. Coal smoke and spent steam hanging about each carbon arc.
// The hot lamp draws the crown layer down past its shade, and the draught
// through the river screen tears it into loose sheets. This is one moving
// volume. Its shadow is measured from every arc into the same map as the
// engine exhaust, so the shafts that cross the air are the same shafts that
// sweep the platforms, the coaches, the rain and the eagle.
const smokeReach=4.9;
// Light scattered on inside the smoke still reaches the platforms, so they take a softer pattern than the air does.
// The map holds the share that the platforms see and the air reads it back at full depth.
const smokeShare=.4;
// The engines' exhaust as the eye sees it lies in the free eleventh square of the same map: a grid with the lens's own shape,
// holding depth, depth by mean range, and depth by spread. exhaust.wgsl draws it once a frame and the beams read it.
const veilSlot=10u;
fn veilGrid(side:f32)->vec2f{return vec2f(side,min(side,ceil(side*f.screen.y/f.screen.x)));}
fn smokeCell(q:vec3f,cells:texture_3d<f32>,tap:sampler)->vec4f{
  let r=fract(q);
  return textureSampleLevel(cells,tap,(floor(q)+r*r*(3.-2.*r)+.5)/64.,0.);
}
fn lampSmoke(p:vec3f,lamp:vec3f,cells:texture_3d<f32>,tap:sampler)->f32{
  let r=length(p-lamp);
  let shell=smoothstep(.42,1.,r)*(1.-smoothstep(3.1,smokeReach,r));
  if(shell<=0.){return 0.;}
  // The shed breathes towards the river while warm air climbs past the shade.
  let time=f.eye.w;
  let q=p-vec3f(-.125,.23,.39)*time;
  let roll=smokeCell(q*vec3f(.978,.606,.978)+lamp.zxy*.37,cells,tap);
  let fold=smokeCell(q*vec3f(2.04,1.22,2.04)+(roll.yzw-.5)*2.1-vec3f(.0,.13*time,.0),cells,tap);
  let fray=smokeCell(q*4.42+(fold.zwx-.5)*1.7,cells,tap);
  // No sheet may be thinner than the gap between two samples of a beam. Sharper ones came out as rings of light round the lamp.
  let sheet=.42*roll.x+.43*fold.x+.15*fray.x;
  return shell*(.04+5.3*smoothstep(.525,.665,sheet)*(.6+.8*fray.y));
}
