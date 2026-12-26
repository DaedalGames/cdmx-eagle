// Reconstruct the last eight seconds of motion from short pressure
// records. Pack the actual wave slope and elevation in one world atlas.
struct Segment{
  mid:vec2f,dir:vec2f,
  speed:f32,amplitude:f32,age:f32,trail:f32
}
@group(0) @binding(0) var<storage,read> course:array<Segment>;
@group(0) @binding(1) var atlas:texture_2d_array<f32>;
@group(0) @binding(2) var waterFilter:sampler;
struct Hull{
  @builtin(position) p:vec4f,
  @location(0) uv:vec2f,
  @location(1) @interpolate(flat) dir:vec2f,
  @location(2) @interpolate(flat) level:vec4f
}
@vertex fn corner(@builtin(vertex_index) i:u32,@builtin(instance_index) j:u32)->Hull{
  let q=array<vec2f,6>(vec2f(-1.,-1.),vec2f(1.,-1.),vec2f(-1.,1.),vec2f(-1.,1.),vec2f(1.,-1.),vec2f(1.,1.))[i];
  let m=course[j];
  let right=vec2f(m.dir.y,-m.dir.x);
  let world=m.mid+(m.dir*q.y+right*q.x)*(3.67+m.age*1.93);
  if(m.age<0.){
    let p=q*vec2f(6.4,10.48)-vec2f(0.,4.08);
    let local=m.mid+(m.dir*p.y+right*p.x)*m.amplitude;
    return Hull(vec4f(local*vec2f(1.,-1.)/48.,0.,1.),p,m.dir,vec4f(m.amplitude,m.speed,m.trail,-m.age));
  }
  let k=clamp(m.speed*2.5,.0,7.999);
  return Hull(vec4f(world*vec2f(1.,-1.)/48.,0.,1.),q,m.dir,vec4f(9.*m.age+floor(k),fract(k),m.amplitude,m.trail));
}
// Match the same loft as squero.mjs. The upper strakes flare out. The
// keel draws less near each end and the stem runs up out of the water.
// First intersect the skin at tide level, then estimate the pressure
// rise, trough and return wave relative to that intersection.
fn boatCut(p:vec2f,measure:vec4f,speed:f32)->vec2f{
  let lenHalf=measure.x;
  let broad=measure.w>.5;
  let u=abs(p.y);
  let t=min(1.,u/(lenHalf*.963));
  let tt=t*t;
  let free=measure.z+select(select(.544,.622,p.y>.0),.125,broad)*(.227*tt+.773*tt*tt*tt);
  let depth=.328-.14*tt;
  let b=depth/(free+depth);
  let lo=lenHalf*(.95+.05*b);
  let at=min(1.,u/lo);
  let bell=1.-select(.964,.37,broad)*pow(at,select(2.37,3.12,broad));
  let radius=measure.y*bell*(.402+.598*pow(b,.506));
  let v=vec2f(p.x-radius,u-lo);
  let d=length(max(v,vec2f(.0)))+min(.0,max(v.x,v.y));
  let bow=smoothstep(.39,.943,at)*smoothstep(0.,.41,p.y);
  let tail=smoothstep(.536,.995,at)*smoothstep(0.,.55,-p.y);
  let power=.158+.914*bow+.392*tail;
  let curl=exp(-53.*(d-.064)*(d-.064));
  let draw=exp(-21.*(d-.354)*(d-.354));
  let edge=exp(-152.*(d-.026)*(d-.026));
  let second=exp(-19.*(d-.711)*(d-.711));
  let side=exp(-21.*(d-.151)*(d-.151));
  let up=(.044*curl-.021*draw+.0072*second)*power*speed+.0034*edge;
  let air=(.793*curl+.369*side)*power*speed+.048*edge;
  let stream=abs(p.x-.782*measure.y+min(.0,p.y+.91*lo)*.193);
  let trailing=tail*(1.-smoothstep(.892,2.67,-p.y-lo))*exp(-19.*stream*stream);
  return vec2f(up,air+.456*trailing*speed);
}
fn hull(v:Hull)->vec4f{
  let size=v.level.x;
  let beam=v.level.z;
  let speed=clamp(v.level.y,0.,1.518);
  let ticks=floor(v.level.w*.5);
  let code=v.level.w-2.*ticks;
  let lenHalf=select(2.594,.005*ticks,ticks>31.);
  let measure=vec4f(lenHalf,beam,fract(code),floor(code));
  let q=vec2f(abs(v.uv.x),v.uv.y);
  // Keep the spreading wake in metres. Only translate its origin from
  // the old launch's bow to the pressure centre of the current vessel.
  let rise=smoothstep(.018,.913,speed)*min(1.21,speed*1.048);
  let uv=vec2f(q.x/6.4,(q.y-((.858*lenHalf)-2.382)+12.)/16.64);
  let fade=smoothstep(.0,.059,uv.y)*(1.-smoothstep(.896,1.,uv.y));
  var state=textureSampleLevel(atlas,waterFilter,uv,94,0.)*(.758*rise*fade);
  if(q.x<beam+2.03&&abs(q.y+1.09)<lenHalf+2.3){
    let h=boatCut(q,measure,speed);
    let dx=vec2f(.036,.0);
    let across=boatCut(q+dx,measure,speed).x-boatCut(q-dx,measure,speed).x;
    let along=boatCut(q+dx.yx,measure,speed).x-boatCut(q-dx.yx,measure,speed).x;
    state+=vec4f(vec2f(across,along)/.072,h);
  }
  let right=vec2f(v.dir.y,-v.dir.x);
  let slope=right*sign(v.uv.x)*state.x+v.dir*state.y;
  return vec4f(slope*min(1.,.481/max(.01,length(slope))),size*state.z,.935*state.w);
}
@fragment fn pressure(v:Hull)->@location(0) vec4f{
  if(v.level.w>1.5){return hull(v);}
  let st=vec2f(abs(v.uv.x),v.uv.y*.5+.5);
  let layer=i32(v.level.x);
  let a=textureSampleLevel(atlas,waterFilter,st,layer,0.);
  let b=textureSampleLevel(atlas,waterFilter,st,layer+1,0.);
  let s=mix(a,b,v.level.y)*v.level.z;
  let side=vec2f(v.dir.y,-v.dir.x);
  let gradient=side*sign(v.uv.x)*s.x+v.dir*s.y;
  // The centres of the stored pressure segments are also historical
  // stern positions. Accumulate two streaks of air along this actual
  // track. Their width expands as the vortices lose energy. Integrate a
  // full segment in the travel direction so faster boats leave no gaps.
  var air=.0;
  if(v.level.w>.5){
    let age=floor(v.level.x*(1./9.));
    let t=age+.5;
    let speed=.4*(v.level.x-9.*age+v.level.y);
    let local=vec2f(abs(v.uv.x),v.uv.y)*(3.67+age*1.93);
    let arm=.281+.131*t;
    let width=.124+.056*t;
    let u=(local.x-arm)/width;
    let halfRun=.4*speed;
    let w=local.y/(.104+1.07*halfRun);
    let spread=exp(-.51*u*u-.71*w*w);
    let amount=.714*speed/(.229+speed);
    air=amount*v.level.z*28.37*exp(-.293*t)*spread;
  }
  return vec4f(gradient,s.z,air);
}
