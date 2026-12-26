// Rain among the street lamps on the Christmas night flight.
// close-work.js fits these into the shared shower after dark.
// A drop is a small lens. Beside a flame it outshines the wall behind it,
// and away from the lamps it all but vanishes.
fn brightDrop(gaslit:vec3f,arc:vec3f)->vec3f{
  // The shared lamp loop returns x/(1+1.9x). Recover x, then keep a much
  // higher shoulder so that nearer lamps stay brighter.
  let known=min(gaslit,vec3f(.46));
  let sum=known/(1.-1.9*known)+arc;
  return sum/(1.+.19*sum);
}
// Most drops are small and faint. A few heavy ones carry the light and
// draw out over nearly the whole of the frame, 16 ms of 16.7.
fn dropWeight(size:f32)->f32{return mix(.113,.812,size*size*size);}
const shortShutter=false;
fn dropStreak(size:f32,travel:f32)->f32{
  if(shortShutter){
    return .976+min(f.screen.y/1080.*mix(4.3,14.7,size*size*size),.5*travel*mix(.64,1.13,size*size));
  }
  return .976+min(f.screen.y/1080.*mix(4.3,24.,size*size*size),.5*travel*mix(.64,1.63,size*size));
}
// At night the eye sees only the rain that a lamp lights, and the far
// drops are too few to fill that small space. Move each one sideways,
// toward the axis of its nearest lantern. The step depends only on where
// its path crosses the height of the flame, so it holds all the way down
// and every streak keeps its slant. High above the flame a drop gives
// back what the crowding added. xyz is the drop, w its weight.
const rainLamps=array<u32,3>(/* LANTERNS */);
fn lampRain(p:vec3f,speed:vec3f)->vec4f{
  let span=arcSpan(p);
  var least=81.;
  var off=vec2f(.0);
  var over=.0;
  for(var i=span.x;i<span.y;i++){
    if(i>95u||((rainLamps[i>>5u]>>(i&31u))&1u)==0u){continue;}
    let lamp=f.arc[i].pos.xyz;
    let d=p.xz+speed.xz*((lamp.y-p.y)/speed.y)-lamp.xz;
    let r2=dot(d,d);
    if(r2<least){least=r2;off=d;over=p.y-lamp.y;}
  }
  if(least>=81.){return vec4f(p,1.);}
  let r=sqrt(least)/9.;
  let at=p.xz+off*(r*sqrt(r)-1.);
  return vec4f(at.x,p.y,at.y,mix(1.,min(1.,2.5*r*r*r),smoothstep(.7,3.6,over)));
}
