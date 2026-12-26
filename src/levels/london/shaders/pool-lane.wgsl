// night-steam. The air over the Upper Pool, for the London Christmas night only (URL &sky=0 restores it). Smoke gathers over the
// wards on both banks, while the river draws a lane of thinner air up from the sea. Tower Bridge stands at the end of that lane,
// against the thick pale air beyond it. The lane is a real place 80 m to either side of midstream, so a view that is not along
// it crosses it in a few steps and keeps its murk.
fn poolLane(p:vec3f)->f32{
  let n=floor(f.booking.w*.125);
  let level=n-8.*floor(n*.125);
  if(level<=0.||p.x<560.||p.x>1690.){return 1.;}
  let d=p.xz-vec2f(640.,274.);
  let s=dot(d,vec2f(.9724,.2334));
  let t=dot(d,vec2f(-.2334,.9724));
  return 1.-min(.5,.125*level)*smoothstep(-60.,170.,s)*(1.-smoothstep(900.,1010.,s))*exp(-square(t*.0125))*smoothstep(4.,13.,p.y);
}
