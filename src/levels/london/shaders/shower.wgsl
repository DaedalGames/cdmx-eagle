// Passing rain, in metres. A layer of unbounded cells moves with the
// wind. The eye selects which cells to draw and never drives their motion.
// The two spacings stand for different drop sizes in the distribution.
const fallSpeed=/* RAIN_VECTOR */;
fn showerSeed(cell:vec3i)->vec4f{
  var v=vec3u(cell)*1664525u+1013904223u;
  v.x+=v.y*v.z;v.y+=v.z*v.x;v.z+=v.x*v.y;
  v^=v>>vec3u(16u);
  v.x+=v.y*v.z;v.y+=v.z*v.x;v.z+=v.x*v.y;
  return vec4f(vec4u(v,v.x^v.y^v.z)>>vec4u(8u))*(1./16777216.);
}

// The tilted depth field is rasterised with the solid city. It sees
// through an opening beside a canopy, but stops at the first real roof,
// whether the pilot is below the arch or passing over its parapet.
fn rainReach(p:vec3f)->f32{
  let a=upwindClip(p);
  let edge=max(max(abs(a.x),abs(a.y)),2.*abs(a.z-.5));
  // The centre of the cached field advances in steps. Complete the
  // transition *inside* the common footprint of two successive maps.
  let span=length(p-f.focus.xyz);
  if(edge>=.997||span>=68.){return headroom(p);}
  let open=textureSampleCompareLevel(wardShadows,shadeSampler,ndcToUv(a.xy),4,a.z-.000126);
  if(span<43.&&edge<.911){return open;}
  return mix(open,headroom(p),max(smoothstep(43.,68.,span),smoothstep(.911,.997,edge)));
}
// Give the largest drops a physical address and an arrival time at
// the datum. Use the next crossing for a falling drop, the last for
// the wave travelling out from it. No tile of rain ever repeats.
// The shallow reflection of a gas flame lands well ahead of the
// observer. Place the pressure grid there, retaining the same four
// texels per eighth metre. The event key stays fixed to the Thames.
// In a vertical dive the patch is centred directly below the pilot.
fn pressureAxis()->vec2f{
  return f.focus.xz+vec2f(f.clip[0].w,f.clip[2].w)*7.75;
}
fn pressureOrigin()->vec2f{return round(pressureAxis()*8.)*.125;}
fn impactEvent(index:u32,forward:bool,base:vec2f)->vec4f{
  let cell=vec2i(floor(base*6.))+vec2i(i32(index%160u),i32(index/160u))-80;
  let phase=showerSeed(vec3i(cell,931)).w;
  let clock=f.eye.w/.843+phase;
  let cycle=i32(floor(clock))+i32(forward);
  let age=(clock-f32(cycle))*.843;
  let hit=showerSeed(vec3i(cell,cycle));
  let centre=(vec2f(cell)+hit.xy)/6.;
  return vec4f(centre,age,hit.w);
}
struct Ring{
  @builtin(position) clip:vec4f,
  @location(0) delta:vec2f,
  @location(1) @interpolate(flat) stamp:vec3f,
}
// Take shelter at the landing site. A crest can run into the lee of
// a pier, but a drop below the stone span cannot seed an outgoing wave.
// The entire 24 m patch fits inside the common wind-map footprint.
fn impactSky(site:vec2f)->f32{
  let a=upwindClip(vec3f(site.x,.074,site.y));
  return textureSampleCompareLevel(wardShadows,shadeSampler,ndcToUv(a.xy),4,a.z-.000126);
}
fn impactInFrame(centre:vec2f,radius:f32)->bool{
  // Include the displaced intersection on a crest, the whole ring,
  // the bilinear kernel and the long edge of a sloping water pixel.
  let h=f.clip*vec4f(centre.x,.0,centre.y,1.);
  let box=(abs(f.clip[0].xyw)+abs(f.clip[2].xyw))*(radius+.175)+abs(f.clip[1].xyw)*1.95;
  return all(abs(h.xy)<=box.xy+vec2f(h.w+box.z));
}
@vertex fn ringPatch(@builtin(vertex_index) i:u32,@builtin(instance_index) id:u32)->Ring{
  var o:Ring;
  o.clip=vec4f(0.,0.,-1.,1.);
  let originMap=pressureOrigin();
  let drop=impactEvent(id,false,originMap);
  // Carry the pressure packet downstream with the same current as the
  // Kelvin field. The projection moves by an integer four texels at a time.
  let local=drop.xy+drop.z*vec2f(.68,.14)-originMap;
  let extent=.118+drop.z*.416;
  if(any(abs(local)>vec2f(12.+extent))||drop.z>.813){return o;}
  if(!impactInFrame(local+originMap,extent)){return o;}
  let sky=impactSky(drop.xy);
  if(sky<=.001){return o;}
  // Evaluate the translating storm at the instant of impact. The
  // river carries the wave more slowly than the wind carries the rain.
  let origin=drop.xy+drop.z*fallSpeed.xz;
  let exposure=sky*rainAmount(vec3f(origin.x,.0,origin.y));
  let corner=array<vec2f,6>(vec2f(-1.,-1.),vec2f(1.,-1.),vec2f(-1.,1.),
             vec2f(-1.,1.),vec2f(1.,-1.),vec2f(1.,1.))[i];
  o.delta=corner*extent;
  o.stamp=vec3f(drop.zw,exposure);
  o.clip=vec4f((local+o.delta)*vec2f(1./12.,-1./12.),.5,1.);
  return o;
}
@fragment fn ringSlope(ring:Ring)->@location(0) vec4f{
  let age=ring.stamp.x;
  let r=length(ring.delta);
  // The outer crest leads the short trailing wavelets. Different
  // impact energies generate different wavelengths and damping.
  let energy=ring.stamp.y;
  // The phase travels faster than the packet. Different crests feed
  // the leading lip over its lifetime instead of expanding in lockstep.
  // Dispersion in metres, including the surface tension of the water.
  let k=mix(58.,41.,energy);
  let sigma=.000073*k*k;
  let omega=sqrt(k*(9.81+sigma));
  let group=(9.81+3.*sigma)*.5/omega;
  let front=.022+age*group;
  let phase=r*k-age*omega;
  let width=.043+.051*age;
  let envelope=exp(-.5*square((r-front)/width));
  let start=smoothstep(.0,.028,age)*smoothstep(.0,.022,r);
  let power=ring.stamp.z*mix(.044,.213,energy*energy)*exp(-2.71*age)*(1.-smoothstep(.568,.812,age));
  let ringlet=power*envelope*start*(sin(phase)+.161*cos(phase*1.17-.6));
  // A falling drop first pushes a dimple into the river. Its wet lip
  // can turn a reflection in either direction. Integrate that very
  // short event at the 31.25 mm grid scale instead of painting foam.
  let rim=.018+.278*min(age,.094);
  let dist=(r-rim)/.028;
  let crown=exp(-square(dist)-square((age-.042)/.039))*start*energy*ring.stamp.z;
  let radial=ringlet-.273*dist*crown;
  return vec4f(radial*ring.delta/max(.0001,r),radial*radial,crown);
}
fn riverImpacts(p:vec3f,scale:f32,stretch:vec2f)->vec4f{
  let relative=abs(p.xz-pressureAxis());
  let range=max(relative.x,relative.y);
  if(range>=11.78||f.focus.y>=16.){return vec4f(0.);}
  let xy=p.xz-pressureOrigin();
  let uv=.5+xy/24.;
  let mid=textureSampleLevel(wingWake,envFilter,uv,1,.0);
  // Pixel footprints stretch along the sloping water plane. Integrate
  // in that direction alone, keeping transverse ripples in the long
  // reflections of the lamps. The pressure map has 31.25 mm texels.
  let span=length(stretch)*scale;
  let weight=.25*smoothstep(.012,.047,span);
  var ripples=mid;
  var lost=.0;
  if(weight>.0){
    let dx=stretch*(min(.084,span*.47)/max(.00001,length(stretch))/24.);
    let a=textureSampleLevel(wingWake,envFilter,uv-dx,1,.0);
    let b=textureSampleLevel(wingWake,envFilter,uv+dx,1,.0);
    ripples+=weight*(a+b-2.*mid);
    let m=mid.xy-ripples.xy;let u=a.xy-ripples.xy;let v=b.xy-ripples.xy;
    lost=(1.-2.*weight)*dot(m,m)+weight*(dot(u,u)+dot(v,v));
  }
  let fade=(1.-smoothstep(8.88,11.78,range))*(1.-smoothstep(10.,15.98,f.focus.y));
  let resolve=exp2(-214.*square(scale))*(1.-smoothstep(.071,.224,span));
  let slope=ripples.xy*fade*resolve;
  let variance=mix(ripples.z,lost,square(resolve))*square(fade);
  return vec4f(slope,variance,ripples.w*fade*resolve);
}
// A round raindrop, relative refractive index 4/3. The solid angle
// seen by the eye is the projected disc on the incident beam.
// Fresnel is unpolarised and evaluated independently at both interfaces.
fn rainFresnel(c:f32,t:f32,n:f32)->f32{
  let s=(c-n*t)/(c+n*t);
  let p=(n*c-t)/(n*c+t);
  return .5*(s*s+p*p);
}
fn rainPhase(angle:f32)->f32{
  let n=4./3.;
  let mu=clamp(angle,-1.,1.);
  // Reflection has uniform projected area per solid angle. Its
  // incidence cosine is sin(delta/2) for scattering angle delta.
  let spec=sqrt(.5-.5*mu);
  let transmit=sqrt(1.-(1.-spec*spec)/(n*n));
  var power=rainFresnel(spec,transmit,n);
  // The primary transmitted ray turns through delta=2*(i-r).
  // For cos(delta/2)<1/n no such ray leaves a spherical drop.
  let g=sqrt(.5+.5*mu);
  if(n*g>1.){
    let q=1.+n*n-2.*n*g;
    let glass=rainFresnel(n*g-1.,n-g,n);
    power+=square(1.-glass)*n*n*(n-g)*(n*g-1.)/(g*q*q);
  }
  // 5.22 percent of the light leaves after internal reflection.
  // Spread that residual and a fraction of the primary over the
  // disturbed surface. Preserve the angular integral at unity.
  return mix(1.,power+.05219,.688)/(4.*PI);
}
// The vault stored by the air solver is radiance, not a sun shadow.
// The moon disc is evaluated separately at the drop. Below the horizon
// the transmitted ray sees the ground. Lamps enter through their own
// directional integrals, including the returns of the churchyard.
fn rainVault(d:vec3f)->vec3f{
  if(d.y< -.14){return vec3f(.0);}
  let vapour=stormView(d);
  let high=vec3f(.035,.062,.112);
  return smoothstep(-.14,.17,d.y)*(vapour.rgb+vapour.a*high);
}
fn dropRing(d:vec3f,x:vec3f,y:vec3f,mu:f32)->vec3f{
  let spread=sqrt(1.-mu*mu);
  let u=x*spread;
  let v=y*spread;
  let origin=mu*d;
  return .25*(rainVault(origin+u)+rainVault(origin-u)+rainVault(origin+v)+rainVault(origin-v));
}
fn fallingSky(d:vec3f)->vec3f{
  // Remove the constant floor of the measured sphere phase function,
  // then match the first four moments of the remainder with two rings.
  let axis=unit(cross(d,select(vec3f(.0,1.,.0),vec3f(1.,.0,.0),abs(d.y)>.99)));
  let pole=cross(axis,d);
  let inner=dropRing(d,axis,pole,.9222);
  let outer=dropRing(d,.70710678*(axis+pole),.70710678*(pole-axis),.5282);
  let wide=.5*nightScatter(vec3f(.0,1.,.0));
  return .36195*wide+.5444*inner+.09365*outer;
}
fn rainArcs(p:vec3f,d:vec3f)->vec3f{
  let span=shedSpan(p);
  var sum=vec3f(.0);
  for(var burner=span.x;burner<span.y;burner++){
    let i=shedSlot(burner,span);
    let flux=arcPower(p,vec3f(0.),i,wardShadows,shadeSampler,smog);
    if(flux.x<=.0){continue;}
    sum+=flux*rainPhase(dot(unit(f.arc[i].pos.xyz-p),d));
  }
  return sum;
}
// The interior windows and the opal dials have already been
// projected through real glass, stone and tracery. Their first
// angular moment shortens for light from opposite sides.
fn paneOnDrop(p:vec3f,d:vec3f)->f32{
  let at=(p-vesperMin)/vesperSize;
  let edge=.5-abs(at-.5);
  if(any(edge<=vec3f(0.))){return .0;}
  let raw=textureSampleLevel(sanctuaryWall,wallFilter,at,0.);
  let flow=2.*raw.rgb-1.;
  let focus=length(flow);
  let phase=mix(1./(4.*PI),rainPhase(dot(flow,d)/max(.01,focus)),saturate(focus));
  return raw.a*raw.a*raw.a*(1./.461)*phase*smoothstep(.0,.052,min(edge.x,min(edge.y,edge.z)));
}
fn bellsOnDrop(p:vec3f,d:vec3f)->vec3f{
  let first=bellStart(p);
  var sum=bellBounce(p,.0)/PI;
  for(var i=first;i<first+12u;i++){
    let q=ringer[i].xyz-p;
    let d2=dot(q,q);
    if(d2<324.){
      let r=max(.0001,sqrt(d2));
      let power=bellPower(i,-q,r,false)/max(ringerRadius*ringerRadius,d2);
      let phase=mix(rainPhase(dot(q,d)/r),1./(4.*PI),saturate(square(ringerRadius/r)));
      sum+=power*phase;
    }
  }
  return ringerGas*sum;
}
struct Trail{
  @builtin(position) clip:vec4f,
  @location(0) @interpolate(flat) position:vec3f,
  @location(1) @interpolate(linear) local:vec2f,
  @location(2) @interpolate(flat) optics:vec3f,
  @location(3) @interpolate(flat) pane:vec3f,
  @location(4) @interpolate(flat) vault:vec4f,
}
// Read the live displacement, including the pressure of each hull.
// The first layer is the 96 m wake field. Its texels are 125 mm apart.
fn riverCrest(xz:vec2f)->f32{
  let local=xz-f.lake.xy;
  let loc=vec2f(383.5)+local*8.;
  let ix=vec2i(floor(loc));
  let w=fract(loc);
  let a=textureLoad(wingWake,ix,0,0).b;
  let b=textureLoad(wingWake,ix+vec2i(1,0),0,0).b;
  let c=textureLoad(wingWake,ix+vec2i(0,1),0,0).b;
  let d=textureLoad(wingWake,ix+1,0,0).b;
  let strength=1.-smoothstep(39.,47.5,max(abs(local.x),abs(local.y)));
  return deepWave(xz,.0).z+strength*mix(mix(a,b,w.x),mix(c,d,w.x),w.y);
}
@vertex fn dropTrail(@builtin(vertex_index) i:u32,@location(0) id:u32)->Trail{
  // One small rebound for the strongest incipient rings. Derive both
  // position and timing from the very same cell as the incoming drop.
  if(id>=91136u){
    let near=id-91136u;
    let index=160u*(near/96u+32u)+near%96u+32u;
    let splash=impactEvent(index,false,round(f.focus.xz*8.)*.125);
    let t=splash.z;
    let force=smoothstep(.24,.97,splash.w);
    let h=.421+.882*splash.w;
    let arc=t*(h-4.905*t);
    let phi=splash.w*217.72;
    let side=vec2f(cos(phi),sin(phi))*(.34+.54*force)+fallSpeed.xz*.104;
    let at=splash.xy+t*side;
    var point=vec3f(at.x,.004+arc,at.y);
    let velocity=vec3f(side.x,h-9.81*t,side.y);
    let eye=length(point-f.eye.xyz);
    let area=force*smoothstep(.001,.023,arc)*(1.-smoothstep(1.15,5.92,eye))*
          (1.-smoothstep(4.8,6.92,f.eye.y))*smoothstep(.043,.784,eye);
    var unblocked=.0;
    if(area>.0){unblocked=impactSky(splash.xy);point.y+=riverCrest(at);}
    return openShutter(i,point,velocity,splash.w,area*1.28*unblocked,.0,2.);
  }
  let outer=id>=32768u;
  let step=select(.713,1.946,outer);
  let impact=id>=65536u;
  let speed=fallSpeed*select(select(.927,1.034,outer),1.,impact);
  let offset=f.eye.w*speed;
  let block=vec3i(i32(id&31u),i32((id>>5u)&31u),i32((id>>10u)&31u))-16;
  let cell=block+vec3i(floor((f.eye.xyz-offset)/step));
  var sample=showerSeed(cell+select(vec3i(0),vec3i(3757,-115,177),outer));
  var p=(vec3f(cell)+sample.xyz)*step+offset;
  if(impact){
    // Rain stays with the eye even when the vessel atlas looks ahead.
    let event=impactEvent(id-65536u,true,round(f.focus.xz*8.)*.125);
    sample.w=event.w;
    p=vec3f(event.x,.0,event.y)+speed*event.z;
  }
  let delta=p-f.eye.xyz;
  let radius=length(delta);
  var gain=smoothstep(select(1.86,8.1,outer),select(4.18,12.7,outer),radius)*
      (1.-smoothstep(11.8,14.65,radius/step));
  if(!impact&&stormSeason()){
    // Partition unity in the overlap between two independently seeded
    // volumes. Neither gets to claim the whole column of water as the
    // eye crosses the seam or leave an annulus of clear air between.
    let blend=smoothstep(23.,42.,p.y);
    let covered=smoothstep(7.68,10.44,radius);
    let amount=select(smoothstep(1.86,4.18,radius)*(1.-covered),
                      covered*(1.-smoothstep(11.8,14.65,radius/step)),outer);
    gain=mix(gain,amount,blend);
  }
  if(impact){
    gain=.484*smoothstep(1.76,4.31,radius)*(1.-smoothstep(5.1,7.85,radius))*
         (1.-smoothstep(4.6,6.46,p.y));
  }
  return openShutter(i,p,speed,sample.w,gain,select(.0,1.,outer),.0);
}
// Steamers throw water even in the lee of a bridge. Each packet is
// anchored to its vessel at release and starts its own ballistic path.
// The paddle boxes release a short pulse as each blade leaves the tide.
@vertex fn steamTrail(@builtin(vertex_index) i:u32,@location(0) seed:vec4f,
  @location(1) flow:vec4f,@location(2) source:vec4f,@location(3) drive:vec4f)->Trail{
  var hidden:Trail;
  hidden.clip=vec4f(.0,.0,-1.,1.);
  let wheel=source.x>1.5;
  let screw=source.x==1.;
  let slot=i32(i/6u);
  let j=showerSeed(vec3i(slot,933,i32(source.z)));
  let period=.678;
  let life=flow.w/period+j.x;
  var cycle=i32(floor(life));
  var t=period*fract(life)/max(.048,source.w);
  if(wheel){
    let count=drive.x-.36*(j.x-.5);
    cycle=i32(floor(count))-slot%4;
    t=(fract(count)+f32(slot%4))/max(.03,drive.y);
  }
  if(t>.615){return hidden;}
  let q=showerSeed(vec3i(slot,cycle,i32(source.z)));
  let k=select(select(.687,.674,screw),.82,wheel);
  let launch=min(2.98,flow.z*k)*(.421+.609*j.y);
  let arc=t*(launch-4.905*t);
  if(arc<.001){return hidden;}
  let axis=seed.zw;
  let side=vec2f(-axis.y,axis.x)*source.y;
  var run=.49+min(3.84,drive.w*1.72)*q.x;
  // Same shoulder rule as the pressure chart. Paddle-wheel centres and
  // the screw use their own local coordinates instead of the stem.
  var beam=1.29*drive.w*(1.-exp(-run/(drive.w*1.708)))+.132*run+.29*(q.y-.5);
  var forward=.342*flow.z;
  var lateral=.412+.827*q.z;
  if(wheel){
    run=.218*(q.x-.5);
    beam=1.134*(q.y-.5);
    forward=-.832+.817*q.x;
    lateral=.182+1.164*q.z;
  }
  if(screw){
    run=.14+2.27*q.x;
    beam=drive.w*.66*(q.y-.5);
    forward=-.459*flow.z;
    lateral=(q.y-.5)*1.87+.351*(q.w-.5);
  }
  let origin=seed.xy-axis*run+side*beam-flow.xy*t;
  let pressure=axis*forward+side*lateral+vec2f(.68,.14);
  let drift=(fallSpeed.xz-pressure)*(.141+.193*j.z);
  let at=origin+pressure*t+drift*square(t);
  let delta=at-f.eye.xz;
  if(dot(delta,delta)>39.*39.){return hidden;}
  let point=vec3f(at.x,riverCrest(at)+arc,at.y);
  let velocity=pressure+2.*t*drift;
  let motion=vec3f(velocity.x,launch-9.81*t,velocity.y);
  let range=length(point-f.eye.xyz);
  let clear=smoothstep(.006,.063,arc)*smoothstep(1.03,2.86,range)*(1.-smoothstep(21.,38.,range));
  let gain=clear*smoothstep(.12,.91,source.w)*select(1.68,2.74,wheel);
  return openShutter(i%6u,point,motion,.372+.628*j.w,gain,.0,3.);
}
@vertex fn drainTrail(@builtin(vertex_index) i:u32,@location(0) lip:vec4f,@location(1) roof:vec4f)->Trail{
  // Water collects at a failing gutter joint, releases, then accelerates.
  // Larger drops initially follow the face and gradually turn downwind.
  // The exposure always ends while they are above the street or river.
  let phase=f.eye.w*(.748+.282*lip.w)+lip.w*52.341;
  let order=f32(i/6u);
  let now=phase-order/6.;
  let release=showerSeed(vec3i(i32(lip.w*1.e6),i32(floor(now)),i32(order)));
  let rate=.748+.282*lip.w;
  let t=max(.0,(fract(now)-release.z*.103)/rate);
  let sheet=smoothstep(.29,.8,release.y+.22*roof.w);
  let basin=select(.717,1.,roof.z>=2.);
  let runoff=roof.xy*mix(.077,.326,release.x);
  let wind=fallSpeed.xz*mix(.061,.144,release.z);
  let xz=lip.xz+t*(runoff+t*wind);
  let across=runoff+2.*t*wind;
  let start=.19+.552*release.w;
  let p=vec3f(xz.x,lip.y-t*(start+4.905*t),xz.y);
  let speed=vec3f(across.x,-start-9.81*t,across.y);
  let r=length(p-f.eye.xyz);
  let range=(1.-smoothstep(9.8,18.6,length(lip.xyz-f.eye.xyz)))*
             smoothstep(.54,1.94,r)*(1.-smoothstep(11.,20.,r));
  let energy=(1.-smoothstep(.497,.942,t))*smoothstep(.0,.044,t)*sheet*basin*range;
  return openShutter(i%6u,p,speed,.747+.253*release.x,energy*1.82,.0,1.);
}
fn openShutter(i:u32,p:vec3f,speed:vec3f,size:f32,gain:f32,outer:f32,kind:f32)->Trail{
  var out:Trail;
  out.clip=vec4f(0.,.0,-1.,1.);
  let head=f.clip*vec4f(p,1.);
  if(gain<.001||head.w<.31||any(abs(head.xy)>vec2f(1.061*head.w))){return out;}
  let radius=length(p-f.eye.xyz);
  // The changing camera basis includes bank and angular velocity. Remove
  // the subpixel sampling phase before integrating the shutter interval.
  let dt=clamp(f.screen.w,.0001,.18);
  let before=f.previous*vec4f(p-speed*dt,1.);
  let stationary=f.clip*vec4f(p-speed/60.,1.);
  let screen=.5*f.screen.xy;
  let arriving=(head.xy/head.w-before.xy/max(.1,before.w))*screen-f.jitter.xy*f.screen.xy*vec2f(1.,-1.);
  let rest=(head.xy/head.w-stationary.xy/max(.1,stationary.w))*screen*60.;
  let motion=select(rest,arriving/dt,f.screen.w>.001&&f.screen.w<.16&&f.optic.w>.0);
  let hall=hour()*(1.-smoothstep(13.,29.,abs(p.y-walkCentre.y)))*
      (1.-smoothstep(38.,69.,length(p.xz-walkCentre.xz)));
  let high=select(.0,smoothstep(23.,42.,p.y),kind==.0&&stormSeason());
  let exposure=mix(.0054,.0071,hour())+.002*hall+.00123*high*(1.-hall);
  let footprint=motion*exposure*select(1.,.48,kind>1.5);
  let lengthPx=length(footprint);
  let axis=select(vec2f(.0,1.),footprint/max(.001,lengthPx),lengthPx>.001);
  let direction=vec2f(-axis.y,axis.x);
  // Defocus only within the near few metres. A fast crossing gives
  // the same packet a longer, dimmer exposure. Preserve its projected
  // energy as the small forward halo spreads across adjacent pixels.
  let defocus=1.-smoothstep(1.9,5.63,radius);
  let steam=kind==3.;
  // The finer bow spindrift represents a tuft of droplets. Project its
  // physical width through this lens and conserve the shutter integral.
  let fine=(1.-smoothstep(.412,.861,size))*select(.0,1.,steam);
  let veil=fine*clamp(.028*f.optic.x/radius,.0,3.72);
  let blur=mix(.93,1.433,size)+.491*defocus;
  let track=.976+min(10.7*f.screen.y/1080.,.5*lengthPx);
  // A subpixel slit crosses the pupil. Spread its integral over the
  // Airy core and the growing circle of confusion in the foreground.
  let optical=mix(1.,1.21+1.526*defocus+.193*size,hall);
  var width=blur*optical+veil;
  var height=mix(track,.976+min(16.75*f.screen.y/1080.,.5*lengthPx),hall)+veil;
  var pupil=.0;
  if(high>.0){
    // The bird and the rain share the same 36 mm back. Project the
    // aperture at the drop depth relative to focus on the moving bird.
    let lens=f.optic.x;
    let focal=.036*lens/f.screen.x;
    let axisZ=vec3f(f.clip[0].w,f.clip[1].w,f.clip[2].w);
    let focus=max(.7,dot(f.eagle.xyz-f.eye.xyz,axisZ));
    let stop=mix(5.,1.48,hall);
    let confusion=.5*lens*focal*abs(1./head.w-1./focus)/(stop*(1.-focal/focus));
    let scale=f.screen.y/1080.;
    let aperture=.803*(.93+.503*size)*scale;
    let streak=.976*scale+min(16.75*scale,.5*lengthPx);
    // Add variances. A uniform pupil has variance r²/4 along either
    // diameter. The streak's width and length have different profiles.
    let blur2=square(min(8.*scale,confusion));
    let w=sqrt(square(aperture)+1.84*blur2);
    let h=sqrt(square(streak)+1.267*blur2);
    // The shutter distributes the projected cross section of a sphere
    // over a trail. The integral of the two cubic profiles is 1.479.
    // A packet 20 m away no longer covers as much of the film as one
    // in front of the bird. Diameters in the squall are 1 to 4.7 mm.
    let reach=mix(.0005,.00235,size)*lens/max(.51,head.w);
    // Integrate the catchment of a particle in either grid. For one
    // uniformly distributed radius per drifting cell the precipitation
    // is 3600000 * E[4/3 πr³] * speed / cell³ in mm/h. A particle
    // represents enough drops to give the same 5.7 mm/h on both sides.
    let catchment=5.7/mix(1.287974,.07066233,outer);
    // The visible exposure resolves a small cluster in front of the
    // pupil. A remote cell holds many clusters, only the fluctuation
    // above its mean density reaches this part of the image. The
    // smooth field already carries the rest of its extinction.
    let clusters=mix(1.,20.33,outer);
    let group=catchment/clusters;
    let contrast=smoothstep(.0,.5,reach/scale)/max(1.,w/aperture);
    let packet=mix(1.,sqrt(catchment),contrast)+(group-sqrt(group))*(1.-outer);
    let area=PI*reach*reach*gain*packet;
    let weight=area/(1.479*aperture*streak);
    pupil=(1.-exp(-weight))*aperture*streak/(w*h);
    width=mix(width,w,high);
    height=mix(height,h,high);
  }
  let corner=array<vec2f,6>(vec2f(-1.,-1.),vec2f(1.,-1.),vec2f(-1.,1.),
             vec2f(-1.,1.),vec2f(1.,-1.),vec2f(1.,1.))[i];
  // The shutter result is composited *after* temporal reconstruction.
  // Remove the jitter of the current camera from its absolute position,
  // as well as removing the change in jitter from its velocity above.
  let offsetPx=f.jitter.zw*f.screen.xy*vec2f(1.,-1.);
  let shift=direction*(width*corner.x)+axis*(height*corner.y)-offsetPx;
  out.clip=vec4f(head.xy+shift*head.w/screen,head.zw);
  out.position=p;
  if(dark()&&!steam){
    let view=(p-f.eye.xyz)/max(.01,radius);
    if(high>.0){
      let opening=highFieldReach(p);
      var vault=overcastRain(view)*highFieldPower(p);
      if(opening<1.){vault=mix(fallingSky(view),vault,opening);}
      out.vault=vec4f(vault,high);
    }
    let yard=yardField(p,sanctuaryWall,wallFilter);
    var scattered=(yard.z+yard.w)/(4.*PI);
    for(var j=0u;j<2u;j++){
      if(yard[j]<=.0001){continue;}
      let beam=yardBeam(p,j,yard[j]);
      let phase=rainPhase(dot(beam.axis,view));
      scattered+=beam.energy*mix(phase,1./(4.*PI),square(beam.sine));
    }
    out.pane=paneOnDrop(p,view)*vec3f(1.,.468,.184)+scattered*yardColour;
  }
  out.local=corner;
  let power=mix(.43,1.,size*size)*mix(1.,1.39,outer);
  let area=clamp(1.88*f.optic.x*.0025/max(.51,head.w),.118,1.);
  let spread=sqrt((2.18+.0022*f.screen.y)/(1.72+height))/(1.+.372*defocus);
  let energy=select(1.,(1.+3.71*fine)*blur*track/(width*height),steam);
  let product=gain*power*area*min(1.09,spread)*energy/optical;
  let base=select(mix(.359,.98,hour()),mix(.281,.142,hour()),steam)*product;
  let limit=select(mix(.176,.318,hour()),mix(.154,.073,hour()),steam);
  out.optics=vec3f(mix(limit*(1.-exp(-base/limit)),pupil,high),kind,size);
  return out;
}

// Only local flames that can see the drop contribute. Mist and visible
// rain share the same surveyed gas lights, hoods and occluding masonry.
fn dropLamp(p:vec3f,d:vec3f)->vec3f{
  if(!dark()||gasCount()==0u){return vec3f(0.);}
  let tile=vec2i(floor((p.xz-f.lightField.xy)*f.lightField.z));
  if(any(tile<vec2i(0))||any(tile>=vec2i(i32(f.lightField.w)))){return vec3f(0.);}
  let k=u32(tile.x)+u32(f.lightField.w)*u32(tile.y);
  let end=lightBins[k+1u];
  var result=vec3f(0.);
  for(var j=lightBins[k];j<end;j++){
    let lamp=gas[lightBins[j]];
    let ray=lamp.p.xyz-p;
    let dist2=dot(ray,ray);
    if(dist2>lamp.energy.w){continue;}
    let fall=screenedLight(lamp.sector,-ray.xz)*square(1.-dist2/lamp.energy.w);
    let phase=rainPhase(dot(d,unit(ray)));
    let vis=lampPath(p,vec3f(0.),ray,lamp.p.w,lamp.tile,lamp.orientation);
    result+=lamp.energy.rgb*(phase*vis*fall/(dist2+.18));
  }
  return result/(1.+result*1.9);
}
@fragment fn exposeDrop(drop:Trail)->@location(0) vec4f{
  let p=drop.position;
  let drain=drop.optics.y==1.;
  let spray=drop.optics.y>=2.;
  let steamer=drop.optics.y==3.;
  var shelter=1.;
  if(drain){shelter=headroom(p);}
  else if(!steamer){shelter=rainReach(p);}
  if(shelter<=.008){discard;}
  let d=unit(p-f.eye.xyz);
  let lit=visibility(p,vec3f(.0,1.,.0))*solarDimmer(p);
  let forward=pow5(saturate(dot(f.sun.xyz,d)));
  let liquid=dark()&&!steamer;
  let direct=f.beam.xyz*lit*select(.029+.149*forward,rainPhase(dot(f.sun.xyz,d)),liquid);
  var arc=vec3f(0.);
  if(liquid){arc=rainArcs(p,d);}
  else{arc=arcAerosol(p,d,wardShadows,shadeSampler,smog);}
  let lamps=dropLamp(p,d)+arc/(1.+arc*.923);
  // The lens sees little reflected sky from a droplet against the
  // vault. A hooded flame produces a warmer pinprick on its far side.
  let skyWeight=1.-.64*smoothstep(.05,.52,d.y);
  // The upper arc of a spheroid carries cloud even where a building
  // occults the direct source. Sample well above the horizon to avoid
  // duplicating the solar glint. Below a cornice restrict that arc to
  // the remaining sky. The suspended drops then catch lamp colour.
  let crown=unit(vec3f(.718*d.x,.742+.216*d.y,.718*d.z));
  let cloud=stratus(p,crown);
  let opening=headroom(p+vec3f(.0,.108,.0));
  let diffuse=dusk(vec3f(.207,.271,.364),vec3f(.048,.071,.113));
  let sky=diffuse*skyWeight*mix(.246,1.,opening)*clamp(.801+1.18*cloud,vec3f(.803),vec3f(1.57));
  let response=select(select(1.,1.38,spray),mix(1.19,.72,hour()),steamer);
  var flux=sky*response+direct*select(mix(.838,1.17,hour()),.327,liquid)+lamps*2.04;
  if(drop.vault.w>.0){
    // The droplet size is already measured by its projected disc.
    // Light from the break over Ludgate comes through a finite cloud
    // opening. Keep both its colour and its direction with the lead.
    let exposed=westRiftShare(p)*smoothstep(29.,55.,p.y);
    let crowns=ludgateLight*rainPhase(dot(d,westRift))*opening;
    let vault=drop.vault.rgb*mix(.21,1.,opening);
    // The lower hemisphere sees the city. Keep the return of the
    // street openings independent of the unobstructed upper sky.
    let openingLight=streetFlux(p.xz,1.5*p.y);
    let city=vec3f(.036,.018,.007)*openingLight*(1.-smoothstep(-.58,.39,d.y));
    let silver=roofsLight*rainPhase(dot(d,wardRift))*opening;
    let incident=vault+direct+mix(silver,crowns,exposed)+city;
    let power=mix(1.,3.2,exposed)*(.553+.972*square(drop.optics.z)*drop.optics.z);
    flux=mix(flux,incident*power+lamps*2.04,drop.vault.w);
  }
  let lane=litStreet(p);
  if(lane>.0){
    let L=winterCell(p,false);
    let sparkle=.083+.354*pow(drop.optics.z,3.66);
    let evening=vec3f(.081,.112,.179)*(.641+2.057*drop.optics.z);
    flux=mix(flux,.118*flux+.387*sparkle*min(L.rgb,vec3f(3.))+evening,lane);
  }
  if(liquid){
    flux+=drop.pane;
    if(nearBelfry(p)){flux+=bellsOnDrop(p,d);}
    if(byClock(p)){
      for(var i=0u;i<2u;i++){
        let beam=clockBeam(p,i);
        if(beam.energy<=0.){continue;}
        let phase=rainPhase(dot(beam.axis,d));
        flux+=opalLight*beam.energy*mix(phase,1./(4.*PI),square(beam.sine));
      }
    }
  }
  if(dark()&&highWalk(p)){
    let t=walkAddress(p);
    let first=u32(t+.5)-1u;
    var mantle=.0;
    for(var k=0u;k<3u;k++){
      let i=first+k;
      let ray=jetPosition(i).xyz-p;
      let r=max(.0001,length(ray));
      let phase=rainPhase(dot(d,ray)/r);
      mantle+=burnerPower(i,-ray,r,false)*phase;
    }
    let warm=mantle*cloisterGas;
    let key=highLight*rainPhase(dot(d,highKey))*keyOpening(p);
    let light=2.54*warm/(1.+.713*warm)+key;
    let gleam=.553+.972*pow(drop.optics.z,3.);
    let falloff=1.-smoothstep(9.,13.,abs(p.y-walkCentre.y));
    flux+=2.53*gleam*light*falloff;
  }
  let edge=1.-smoothstep(.02,1.,abs(drop.local.x));
  let shutter=1.-smoothstep(.46,.99,abs(drop.local.y));
  let core=select(edge*shutter,exp(-3.71*dot(drop.local,drop.local))*edge*shutter,steamer&&drop.optics.z<.681);
  let opacity=drop.optics.x*core*shelter*select(rainAmount(p),1.,steamer);
  if(liquid){
    // For alpha compositing on a plate which has already integrated
    // fog, the foreground has to contain the same air up to the drop.
    let at=vec3f(drop.clip.xy/f.screen.xy,airSlice(length(p-f.eye.xyz)));
    let fog=textureSampleLevel(threadAir,envFilter,at,0.);
    flux=fog.rgb+flux*fog.a;
  }
  return vec4f(flux*opacity,opacity);
}
