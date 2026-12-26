// The curved depth scale follows the shared eye-ray integral. Keep the
// detailed atmosphere near the city, then integrate clear air to the edge
// of the physical volume analytically. A dome pixel can be kilometres away.
const AIR_NEAR=3.;
const AIR_RATE=6.;
const AIR_END=189.;
fn airDistance(t:f32)->f32{return AIR_NEAR*(exp2(t*AIR_RATE)-1.);}
fn airSlice(s:f32)->f32{return log2(1.+min(AIR_END,s)/AIR_NEAR)/AIR_RATE;}
fn viewDepth(depth:f32)->f32{
  return .077/(depth+(1.-depth)*.077/f.optic.z);
}
fn density(y:f32)->f32{return .00158*exp(-y/72.);}
fn thickness(d:f32,y:f32,alt:f32)->f32{
  let s=d*alt/72.;
  if(abs(s)<.01){return d*density(y)*(1.-.5*s);}
  return (density(y)-density(y+d*alt))*(72./alt);
}
fn above(y:f32)->f32{
  return exp(-max(0.,(density(y)-density(269.))*(72./f.light.y)));
}
fn uvz(p:vec3f,idx:u32)->vec3f{
  let h=f.sunView[idx]*vec4f(p,1.);
  return vec3f(h.xy*vec2f(.5,-.5)+.5,h.z);
}
fn border(uv:vec2f)->f32{return max(abs(uv.x-.5),abs(uv.y-.5));}
const hazeTone=vec3f(.89,.91,.94);
const skyReturn=vec3f(.285,.319,.375);
