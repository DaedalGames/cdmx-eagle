// night-steam. Low white steam as soft spheres, see lowsteam.js. Each is marched in five steps with billows cut from
// the shared noise. The vertex stage finds the arcs that reach it, through the same fixed and moving shadow maps as
// the platform. The strongest arc keeps its own bearing, so a puff has a lit side, and smoke at that lamp sweeps it.
struct Jet{
  @builtin(position) h:vec4f,
  @location(0) @interpolate(flat) id:u32,
  @location(1) @interpolate(flat) key:vec3f,
  @location(2) @interpolate(flat) toward:vec4f,
  @location(3) @interpolate(flat) others:vec3f,
}
@vertex fn jet(@builtin(vertex_index) i:u32,@builtin(instance_index) j:u32)->Jet{
  let corner=array<vec2f,6>(vec2f(0.,0.),vec2f(1.,0.),vec2f(0.,1.),vec2f(0.,1.),vec2f(1.,0.),vec2f(1.,1.));
  let p=particles[j];
  var out:Jet;
  out.h=vec4f(-2.,-2.,0.,1.);out.id=j;
  let r=p.p.w;
  let point=f.clip*vec4f(p.p.xyz,1.);
  if(point.w+r<=f.optic.y){return out;}
  let slope=2.*f.optic.x/f.screen.xy;
  let near=max(f.optic.y,point.w-r);let far=point.w+r;
  let l=point.xy-1.02*r*slope;let h=point.xy+1.02*r*slope;
  let a=max(vec2f(-1.),min(l/near,l/far));
  let b=min(vec2f(1.),max(h/near,h/far));
  if(any(b<=a)){return out;}
  out.h=vec4f(mix(a,b,corner[i]),.5,1.);
  out.toward=vec4f(0.,1.,0.,-1.);
  let span=shedSpan(p.p.xyz);
  for(var burner=span.x;burner<span.y;burner++){
    let k=shedSlot(burner,span);
    let flux=arcDirect(p.p.xyz,vec3f(0.),k,wardSun,pointLight);
    if(flux.g>out.key.g){
      out.others+=out.key;out.key=flux;
      out.toward=vec4f(unit(f.arc[k].pos.xyz-p.p.xyz),f32(k));
    }else{out.others+=flux;}
  }
  return out;
}
fn curls(q:vec3f)->vec4f{
  let r=fract(q);
  return vortex(floor(q)+r*r*(3.-2.*r)+.5);
}
fn whitePhase(mu:f32,tau:f32)->f32{
  let den=max(.042,1.3136-1.12*mu);
  let forward=.05462*inverseSqrt(den*den*den);
  return (.020+forward)*exp(-tau)+(.007+.049*forward)*exp(-.42*tau)+.011*exp(-.16*tau);
}
// The puffs are laid over the finished picture, and the plume from the funnel is already in it. A puff that stands behind the
// plume has to be covered by it. This reads the plume's depth and range from the same map as the beams, see exhaustSeen.
fn throughPlume(uv:vec2f,range:f32)->f32{
  if(f.fittings.z<.5||f.booking.z<=0.){return 1.;}
  let side=.25*f32(textureDimensions(smog).x);
  let grid=vec2f(side,min(side,ceil(side*f.screen.y/f.screen.x)));
  let at=clamp(uv*grid,vec2f(.5),grid-.5)+side*vec2f(2.,2.);
  let m=textureSampleLevel(smog,opticsFilter,at/(4.*side),2,0.).xyz;
  if(m.x<.002){return 1.;}
  let mean=m.y/m.x;let wide=m.z/m.x;
  return exp(-m.x*smoothstep(mean-wide,mean+wide,range));
}
@fragment fn whiteSteam(v:Jet)->@location(0) vec4f{
  let p=particles[v.id];
  let uv=v.h.xy/f.screen.xy;
  let rd=unit(projectBack(uv,0.)-f.eye.xyz);
  let radius=p.p.w;
  let o=(f.eye.xyz-p.p.xyz)/radius;
  let b=dot(o,rd);
  let disc=b*b-dot(o,o)+1.;
  if(disc<=0.){discard;}
  let root=sqrt(disc);
  let enter=max(0.,-b-root);
  let scene=distance(projectBack(uv,textureLoad(front,vec2i(v.h.xy),0)),f.eye.xyz)/radius;
  let stop=min(scene,-b+root);
  if(stop<=enter){discard;}
  let age=p.drift.x;
  let seed=p.drift.y;
  let shift=vec3f(seed*7.31,seed*3.17-.55*age,seed*5.71);
  let middle=p.p.xyz+(o+rd*(.5*(enter+stop)))*radius;
  var key=v.key;
  if(v.toward.w>=0.&&(v.toward.w<9.5||v.toward.w>=f32(yardStart))&&f.fittings.z+f.booking.z>.5){
    let i=u32(v.toward.w);
    let h=f.arc[i].clip*vec4f(middle,1.);
    // The lamp was chosen at the middle of the puff. Its far side can lie outside that lamp's cone, and a look past the edge
    // of its square found the empty seam before the next one: a bright splinter across the steam.
    let aim=h.xy/max(.55,h.w);
    key*=1.-smoothstep(.52,.95,dot(aim,aim));
    let square4=clamp(ndcToUv(aim),vec2f(.012),vec2f(.988));
    let mass=textureSampleLevel(smog,opticsFilter,smokeCoord(i,square4),2,0.).xyz;
    if(mass.x>.001){
      let mean=mass.y/mass.x;
      let wide=1.928*sqrt(.047+max(0.,mass.z/mass.x-mean*mean));
      key*=.08+.92*exp(-.94*mass.x*smoothstep(mean-wide,mean+wide,distance(middle,f.arc[i].pos.xyz)));
    }
  }
  // Fire and gas lanterns within nine metres, one estimate for the whole ray and the bearing most of it comes from.
  let grey=vec3f(.2126,.7152,.0722);
  var warm=vec3f(6.9,3.35,1.2)*(.0125*p.drift.w);
  var lean=p.v.xyz*dot(warm,grey);
  let tile=vec2i(floor((middle.xz-f.lightField.xy)*f.lightField.z));
  if(f.hearth.y>.5&&all(tile>=vec2i(0))&&all(tile<vec2i(i32(f.lightField.w)))){
    let k=u32(tile.x)+u32(f.lightField.w)*u32(tile.y);
    let end=puffTiles[k+1u];
    for(var n=puffTiles[k];n<end;n++){
      let g=puffLights[puffTiles[n]];
      let u=g.p.xyz-middle;let d2=dot(u,u);
      if(d2>min(81.,g.energy.w)){continue;}
      let to=u*inverseSqrt(d2+.0001);
      let coals=smoothstep(1.9,2.6,g.energy.r/max(.0001,g.energy.g));
      let one=g.energy.rgb*mix(vec3f(1.),vec3f(.34,.52,.55),coals)*(square(1.-d2/81.)*screenedLight(g.sector,-u.xz)/(d2+.34)*whitePhase(dot(rd,to),.9));
      warm+=one;lean+=to*dot(one,grey);
    }
  }
  let at=middle.xz-cannonOrigin;let along=dot(at,stationAxis);
  let shed=f.fittings.x*smoothstep(70.,104.,along)*(1.-smoothstep(318.,340.,along));
  let air=v.others*.026+vec3f(.0147,.0162,.0247)*(1.-.70*shed)+vec3f(.0170,.0116,.0061)*shed;
  // The puff shades itself from whichever is stronger, the arc or the flames. The other one stays soft.
  let gas=dot(warm,grey);
  let mu=dot(rd,v.toward.xyz);
  let arcs=dot(key,grey)*whitePhase(mu,.9)>gas;
  let L=select(lean/max(length(lean),.000001),v.toward.xyz,arcs);
  let single=saturate(length(lean)/max(gas,.000001));
  let density=p.v.w*radius*mix(.3,1.,smoothstep(.1,1.2,length(o)));
  let step=(stop-enter)*.2;
  let jitter=fract(ig(floor(v.h.xy))+.61803399*(f.sun.w%16.));
  var lum=vec3f(0.);var seen=0.;var depth=0.;var remain=1.;
  for(var k=0u;k<5u;k++){
    let t=enter+step*(f32(k)+jitter);
    let q=o+rd*t;
    let r=length(q);
    let big=curls(q*1.3+shift);
    let girth=.45+.74*abs(2.*big.x);
    if(r>=girth+.36){continue;} // the finer billow adds .36 at most
    let small=curls(q*3.1+shift.zxy+1.4*big.yzw);
    let shape=r/(girth+.36*abs(2.*small.x));
    let body=(1.-smoothstep(.60,1.,shape))*(1.-smoothstep(.70,1.,r));
    if(body<.003){continue;}
    let q2=q+.27*L;
    let ahead=curls(q2*1.3+shift);
    let mass=1.-smoothstep(.60,1.,length(q2)/(.63+.74*abs(2.*ahead.x)));
    let side=dot(q,L);
    let exit=sqrt(max(0.,side*side-r*r+1.))-side;
    let tau=density*(.20*body+.42*mass+.24*max(0.,exit-.4));
    let alpha=1.-exp(-density*body*step);
    let w=alpha*remain;
    // Around the mean the flames see, brighter on their side and about a quarter as bright on the other.
    lum+=w*(key*whitePhase(mu,select(.9,tau,arcs))+air+warm*select(mix(1.,.22+1.75*exp(-.9*tau),single),1.,arcs));
    seen+=w;depth+=w*t;remain-=w;
    if(remain<.01){break;}
  }
  if(seen<.002){discard;}
  let c=lum/seen;let range=depth/seen*radius;
  return vec4f(throughAir(.96*c/(1.+.36*dot(c,vec3f(.2126,.7152,.0722))),uv,range),seen*throughPlume(uv,range));
}
