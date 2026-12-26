// Holly's opening sashes. V40, bit 8 (illuminated) only. Existing winter
// pages use nonnegative joint.yz. A negative y stores a burner height
// in centimetres, negative z one of the four rigid motions below.
// All times are London seconds, including the prior exposure.
fn hollyTurn(part:i32,t:f32)->vec4f{
  var axis=vec3f(0.,1.,0.);
  var theta=.222*sin(1.73*t+.42)+.052*sin(3.46*t+.15);
  if(part==2){
    axis=vec3f(.153,0.,.98823);
    theta=.143*sin(2.23*t-1.61)-.043*sin(4.46*t-.77);
  }
  if(part==3){
    axis=vec3f(.201,0.,.97959);
    theta=.026*sin(3.51*t+.71)+.008*sin(2.49*t+.31);
  }
  if(part==4){
    axis=vec3f(.349,0.,.93712);
    theta=-.22-.206*sin(1.73*t-.33);
  }
  return vec4f(axis*sin(.5*theta),cos(.5*theta));
}
fn hollyRotate(q:vec4f,d:vec3f)->vec3f{
  return d+2.*cross(q.xyz,cross(q.xyz,d)+q.w*d);
}
fn hollyPose(m:Mesh,s:Stone)->Stone{
  var o=s;
  if(m.joint.y<0){
    o.measure.x=-255.*m.pigment.a;
    o.measure.y=-.01*f32(m.joint.y);
  }
  if(m.joint.z<0){
    // A local lever arm in millimetres to within 4 mm. Even the
    // largest nod moves a shared seam by less than a millimetre.
    let d=1.82*(m.pigment.xyz-.5);
    let q=hollyTurn(-m.joint.z,f.eye.w);
    let old=hollyTurn(-m.joint.z,f.oldEye.w);
    o.n=hollyRotate(q,s.n);
    o.p=s.p+hollyRotate(q,d)-d;
    o.h=f.clip*vec4f(o.p,1.);
    o.prior=f.previous*vec4f(s.p+hollyRotate(old,d)-d,1.);
  }
  return o;
}
// Direct evaluation is confined to fragments INSIDE the new shops.
// One surveyed opal per room. The colour varying carries indirect return,
// measure.w the soft visibility of that opal, evaluated with the room BVH.
fn hollyInterior(m:Stone,N:vec3f,dx:vec3f,dy:vec3f,film:ptr<function,f32>)->vec3f{
  let s=rainCoat(m,N,dx,dy,false,false);
  let v=unit(f.eye.xyz-m.p);
  let burner=vec3f(m.uv.x,m.measure.y,m.uv.y);
  let d=burner-m.p;
  let dd=max(.00001,dot(d,d));
  let l=d*inverseSqrt(dd);
  let rough=max(.246,s.rough);
  let f0=mix(vec3f(.033),s.body,s.metal);
  let gloss=slateFlux(s.n,v,l,rough,min(.34,.0132/dd),f0);
  let body=s.body*(1.-s.metal);
  let flux=-m.measure.x*liveBurner(u32(abs(burner.x)*7.))/(12.56637*(dd+.026));
  let glow=vec3f(1.,.566,.267);
  let reach=flux*saturate(m.measure.w)*glow;
  let direct=reach*(body*saturate(dot(s.n,l))/PI+gloss);
  var jet=matter[m.mat].hearth.rgb;
  if(m.mat==258u){
    jet*=.543+.244*saturate(dot(v,s.n));
    *film=1.85;
  }
  let indirect=m.color*(body+.39*f0);
  return air(jet+indirect+direct,m.p);
}

// Shop glazing has its own vertex pipeline. Keep the lantern's glass
// rigidly attached to its cage in both the street and the water pass.
fn hollyPane(m:Mesh,s:Stone)->Stone{
  var glazed=s;
  if(m.joint.z== -3){glazed=hollyPose(m,s);}
  glazed.measure=vec4f(m.uv,-1.15625,.0);
  return glazed;
}
fn hollySheet(m:Stone)->bool{
  return m.mat==706u&&m.measure.z== -1.15625;
}
fn hollyRunnels(m:Stone,ray:vec3f)->vec4f{
  let n=unit(m.n)*select(1.,-1.,dot(m.n,ray)>0.);
  let width=plateWidth(m.p,dot(n,ray));
  let amount=rainAmount(m.p)*(1.-smoothstep(.010,.057,width));
  if(amount<.003){return vec4f(n,.183);}
  let side=unit(vec3f(n.z,0.,-n.x));
  let q=m.measure.xy;
  // A slow sheet finds fixed channels in the soot. Thicker beads travel
  // down the washed tracks, disturbing both transmission and reflection.
  let old=noise(q*vec2f(15.7,1.32));
  let lane=q.x+.043*(old-.5);
  let run=noise(vec2f(52.4*lane,q.y*1.28));
  let salt=noise(vec2f(lane*63.1,q.y*37.6));
  let water=noise(vec2f(lane*39.47,(q.y+.246*f.eye.w)*9.83));
  let bead=amount*smoothstep(.499,.837,.63*run+.37*water);
  let dx=(old-.5)*.023+bead*(salt-.5)*.144;
  let dy=bead*(water-.5)*.17+amount*(salt-.5)*.009;
  return vec4f(unit(n+dx*side+vec3f(0.,dy,0.)),.146+.087*bead+.045*old);
}
