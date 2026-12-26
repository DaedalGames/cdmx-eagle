// Use the same events as the incoming drops and the river atlas. A drop
// reaches an elevated flagstone before it would have crossed the tide.
// The light travels over a thin, short-lived capillary wave. Its slope
// displaces a reflected shop or lamp, without adding any emission.
fn settImpact(key:vec2i,local:vec2f,clock:f32)->vec2f{
  let phase=showerSeed(vec3i(key,931)).w;
  let instant=clock+phase;
  let age=fract(instant)*.843;
  if(age<=.0||age>=.231){return vec2f(.0);}
  let event=showerSeed(vec3i(key,i32(floor(instant))));
  let delta=(local-event.xy)/6.;
  let r2=dot(delta,delta);
  if(r2>=square(.082)){return vec2f(.0);}
  let r=sqrt(r2);
  let front=age*(.298+.038*event.w);
  let offset=r-front;
  let bell=exp(-square(offset/(.019+.074*age)));
  let motion=sin(146.*offset-.419);
  let end=(1.-smoothstep(.061,.082,r))*(1.-smoothstep(.139,.231,age));
  let force=.071*(.39+.61*event.w)*smoothstep(.0,.018,age)*exp(-5.46*age);
  return (bell*motion*end*force*inverseSqrt(.000031+r2))*delta;
}
fn puddleWind(p:vec3f,extent:f32,exposure:f32)->vec2f{
  let visible=exposure*exp2(-1437.*square(extent))*(1.-smoothstep(.029,.058,extent));
  if(visible<.001){return vec2f(.0);}
  let descent=p.y/(-fallSpeed.y);
  let site=(p.xz+descent*fallSpeed.xz)*6.;
  // The event centre is free to occur anywhere in its cell. A radius
  // under half the pitch means these four cells include every overlap.
  let key=vec2i(floor(site-.5));
  let local=site-vec2f(key);
  let clock=(f.eye.w+descent)/.843;
  let a=settImpact(key,local,clock);
  let b=settImpact(key+vec2i(1,0),local-vec2f(1.,.0),clock);
  let c=settImpact(key+vec2i(0,1),local-vec2f(.0,1.),clock);
  let d=settImpact(key+vec2i(1,1),local-vec2f(1.,1.),clock);
  return (a+b+c+d)*visible;
}
