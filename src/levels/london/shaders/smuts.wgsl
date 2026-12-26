// London src/coal.py supplies the six profile terms for each source.
// Coordinates in the stock are (metres downwind, sideways, up). The
// direction comes from the actual sampled funnel velocity on both looks.
// Suppression at the source follows the locomotive throat. Screen
// older exhaust independently where it passes beneath Cannon Street
// No. 1, including after the engine itself has cleared the signal box.
fn charge(v:vec3f,ageM:f32,source:vec4f)->f32{
  let mode=source.w;
  // Entrainment broadens the Kestrel plume. Conserve the soot in an
  // expanding section of the same moving gas, including the late tail.
  if(mode==1.25){let r=.93+.154*ageM;return 1./(1.+.117*r*r);}
  if(mode<1.5){return 1.;}
  if(mode==3.125){return smoothstep(.01,.34,ageM)*(1.-smoothstep(4.1,8.45,ageM));}
  if(mode==3.25){
    // Each parcel remembers when it left the whistle. A short
    // condensation gap precedes the visible jet in the cold air.
    let emitted=f.eye.w+source.z-ageM/source.y;
    let pulse=smoothstep(.0,.124,emitted)*(1.-smoothstep(1.08,1.26,emitted));
    let dilution=1.-.74*smoothstep(2.81,8.71,ageM);
    return smoothstep(.045,.381,ageM)*pulse*dilution;
  }
  let at=v.xz-cannonOrigin;
  let s=abs(dot(at,stationAxis)-signalStation);
  let t=abs(dot(at,vec2f(stationAxis.y,-stationAxis.x))-.36);
  let foot=(1.-smoothstep(2.996,5.31,s))*(1.-smoothstep(17.72,18.63,t));
  let blocked=smoothstep(signalSteel-.417,signalSteel-.111,v.y)*foot;
  let steam=select(1.,smoothstep(.071,.621,ageM),mode>2.5);
  return steam*(1.-blocked);
}
// Above a domestic grate the warm, wet gas entrains air on both
// transverse axes. Its area grows quadratically with distance in
// the wind frame. A linear fall in concentration left the old tail
// carrying more and more soot. The optical column and its shadow
// use the same finite mixing core, including the wider damp flues.
fn flueConcentration(p:Particle,x:f32)->f32{
  let warm=1.+.173*x;
  if(p.style.w>=0.){return 1./warm;}
  let spread=p.drift.y*x;
  let core=.45+1.42*p.drift.x;
  return 1./(warm+spread*spread*p.v.w*p.drift.w/(core*core));
}
fn liftAt(x:f32,lift:f32)->f32{
  let along=max(0.,x);
  return lift*(sqrt(1.+.93*along)-1.)+.117*along;
}
fn basis(p:Particle,world:vec3f)->vec3f{
  let axis=p.v.xy;
  let side=vec2f(-axis.y,axis.x);
  return vec3f(dot(world.xz,axis)/p.v.z,dot(world.xz,side)/p.v.w,world.y/p.drift.w);
}
fn stock(p:Particle,x:f32)->vec3f{
  let xz=p.v.xy*x*p.v.z;
  return p.p.xyz+vec3f(xz.x,liftAt(x,p.drift.z)*p.drift.w,xz.y);
}
@vertex fn plume(@builtin(vertex_index) i:u32,@builtin(instance_index) j:u32)->Air{
  let corner=array<vec2f,6>(vec2f(0.,0.),vec2f(1.,0.),vec2f(0.,1.),vec2f(0.,1.),vec2f(1.,0.),vec2f(1.,1.));
  let p=particles[j];
  var out:Air;
  out.h=vec4f(-2.,-2.,0.,1.);
  out.footprint=f32(j);
  if(p.style.w>3.5){
    out.h=stockBounds(u32(p.style.z),corner[i]);
    return out;
  }
  let slope=2.*f.optic.x/f.screen.xy;
  var a=vec2f(1.);
  var b=vec2f(-1.);
  var z=0.;
  for(var k=0u;k<5u;k++){
    let x=p.style.x*array<f32,5>(0.,.094,.297,.614,1.)[k];
    let point=f.clip*vec4f(stock(p,x),1.);
    let r=(p.drift.x+p.drift.y*x)*2.31*max(p.v.w,p.drift.w)+.246;
    z=max(z,point.w+r);
    let frontZ=max(f.optic.y,point.w-r);
    let backZ=max(frontZ,point.w+r);
    let l=point.xy-r*slope;let h=point.xy+r*slope;
    a=min(a,min(l/frontZ,l/backZ));b=max(b,max(h/frontZ,h/backZ));
  }
  a=max(a,vec2f(-1.));b=min(b,vec2f(1.));
  if(z>f.optic.y&&all(b>a)){out.h=vec4f(mix(a,b,corner[i]),.5,1.);}
  return out;
}
// Scatter light from the same caged oil lamps that light the deck and
// the water. Trace to the rotating blocker map for each wick. A screened
// navigation lamp cannot illuminate the plume on its blind side.
@group(0) @binding(8) var<storage,read> puffLights:array<Mantle>;
@group(0) @binding(11) var<storage,read> puffTiles:array<u32>;
fn deckScatter(p:vec3f,ray:vec3f)->vec3f{
  var result=vec3f(.0);
  let tile=vec2i(floor((p.xz-f.lightField.xy)*f.lightField.z));
  let width=i32(f.lightField.w);
  if(f.hearth.w<.5||any(tile<vec2i(0))||any(tile>=vec2i(width))){return result;}
  let idx=u32(tile.x+width*tile.y);
  let stop=puffTiles[idx+1u];
  for(var j=puffTiles[idx];j<stop;j++){
    let k=puffTiles[j];
    if(k<u32(f.hearth.z)||k>=u32(f.hearth.w)){continue;}
    let lamp=puffLights[k];
    let delta=p-lamp.p.xyz;
    let rr=dot(delta,delta);
    if(rr>=lamp.energy.w||rr<.0001){continue;}
    let aperture=screenedLight(lamp.sector,delta.xz);
    if(aperture<=.0){continue;}
    var shadow=1.;
    if(lamp.tile.z>.5){shadow=wickVisibility(delta,lamp.tile,lamp.orientation);}
    let g=.451;
    let phase=(1.-g*g)/(4.*PI*pow(1.+g*g+2.*g*dot(ray,delta)*inverseSqrt(rr),1.5));
    let power=phase*aperture*shadow*square(1.-rr/lamp.energy.w)/(rr+square(lamp.p.w)+.071);
    result+=power*lamp.energy.xyz;
  }
  return result;
}
// The probes are evaluated once per pot. Interpolate energy and
// its unnormalised moment before recovering a mean light direction.
@group(1) @binding(8) var<storage,read> flueField:array<vec4f>;
fn flueScatter(j:u32,fraction:f32,ray:vec3f,wet:f32,smother:f32)->vec3f{
  let lane=7.*saturate(fraction);
  let first=min(6u,u32(lane));
  let offset=2u*(8u*j+first);
  let t=lane-f32(first);
  let a=mix(flueField[offset],flueField[offset+2u],t);
  let b=mix(flueField[offset+1u],flueField[offset+3u],t);
  let mu=clamp(dot(ray,b.xyz)/max(.000001,b.w),-1.,1.);
  let g=.371+.229*wet;
  let d=1.+g*g-2.*g*mu;
  // Wider first bounce and a narrower droplet lobe. A plume sees
  // the lit street below even after it rises above the window field.
  let forward=.07957747*(1.-g*g)*inverseSqrt(d*d*d);
  let direct=a.rgb*(.142+1.437*forward);
  let borough=vec3f(.0447,.0189,.00579)*a.w*(.69-.31*ray.y);
  return (direct+borough)*(1.-.681*smother);
}

// Coal smoke of the tug, close enough to fly through. An old puff is wide, so its eddies must be as long down the wind as they
// are across it. Its birth time is fixed: hand over from one octave of that clock to the next as the puff grows.
fn sootBank(radial:vec2f,r:f32,birth:f32,speed:f32,seed:f32)->vec2f{
  let girth=.65+.46*r;
  let octave=log2(max(.03,speed/girth));
  let base=floor(octave);let grow=octave-base;
  let slow=vec3f(radial.x/girth,birth*exp2(base),radial.y/girth);
  let fast=vec3f(slow.x,2.*slow.y,slow.z);
  let shift=vec3f(seed,.11*f.eye.w,-seed);
  let big=mix(vortex(slow*.83+shift),vortex(fast*.83+shift),grow);
  let bend=1.1*big.xyz+vec3f(4.1,.17*f.eye.w,seed);
  let mid=mix(vortex(slow*2.17+bend),vortex(fast*2.17+bend),grow);
  let bite=1.3*mid.xyz+vec3f(9.7,seed,.26*f.eye.w);
  let fine=mix(vortex(slow*5.3+bite),vortex(fast*5.3+bite),grow);
  let spread=length(radial/r-1.45*big.xz);
  let ragged=.66*spread+.84*mid.y+.46*fine.x;
  let body=1.-smoothstep(.27,1.02,ragged);
  let clot=smoothstep(-.24,.36,.72*mid.w+.44*fine.w+.42*big.w);
  let density=2.1*body*(.22+1.25*clot)*(1.-smoothstep(1.55,2.05,length(radial)/r));
  return vec2f(density,density*saturate(.56+.62*mid.y+.4*big.w));
}
@fragment fn coal(v:Air)->@location(0) vec4f{
  let p=particles[u32(v.footprint)];
  let uv=v.h.xy/f.screen.xy;
  let rd=unit(projectBack(uv,0.)-f.eye.xyz);
  let depth=textureLoad(front,vec2i(v.h.xy),0);
  // Dry parts of the river reflection are sealed at the near plane.
  if(depth>=1.){return vec4f(0.);}
  let scene=distance(projectBack(uv,depth),f.eye.xyz);
  let near=basis(p,f.eye.xyz-p.p.xyz);
  let dir=basis(p,rd);
  let reach=p.style.x;
  let speed=p.style.y;
  let seed=p.style.z;
  let steam=p.style.w>2.5;
  let hard=p.style.w>.5&&!steam;
  let lowFunnel=p.style.w==3.125||p.style.w==1.25;
  let signal=p.style.w==3.25||lowFunnel;
  let winter=p.style.w<0.;
  let damp=smoothstep(-.167,1.861,-p.style.w);
  let metres=length(f.eye.xyz-p.p.xyz);
  let noisy=select(1.-smoothstep(27.,115.,metres),1.-smoothstep(108.,203.,metres),signal);
  let jitter=fract(ig(floor(v.h.xy))+.61803399*(f.sun.w%16.));
  if(p.style.w>3.5){return develop(u32(seed),uv,rd,scene,p.p.w,jitter);}
  var tau=0.;
  var centre=0.;
  var side=0.;
  var x0=-.212;
  // Intersect each sheared segment tightly, even with the camera inside it.
  for(var k=0u;k<3u;k++){
    let a=x0;
    let b=reach*array<f32,3>(.141,.462,1.)[k];
    x0=b;
    let lower=liftAt(a,p.drift.z);
    let slope=(liftAt(b,p.drift.z)-lower)/(b-a);
    let width=p.drift.x+b*p.drift.y;
    let radius=width*2.21+.204;
    let origin=vec3f(near.x,near.y,near.z-lower-slope*(near.x-a));
    let axis=vec3f(dir.x,dir.y,dir.z-slope*dir.x);
    let inv=select(vec3f(-1.),vec3f(1.),axis>=vec3f(0.))/max(abs(axis),vec3f(.0000001));
    let t0=(vec3f(a,-radius,-radius)-origin)*inv;
    let t1=(vec3f(b,radius,radius)-origin)*inv;
    let lo=min(t0,t1);let hi=max(t0,t1);
    let enter=max(0.,max(max(lo.x,lo.y),lo.z));
    let exit=min(scene,min(min(hi.x,hi.y),hi.z));
    if(exit<=enter){continue;}
    let limit=mix(7.,mix(14.,select(23.,46.,lowFunnel),min(1.,f.focus.w)),noisy);
    let n=u32(ceil(clamp((exit-enter)*mix(1.43,4.49,noisy)/width,2.,limit)));
    let step=(exit-enter)/f32(n);
    for(var j=0u;j<n;j++){
      let u=fract(jitter+.41421356*f32(j));
      // Cover the whole step for the tug, or every change in the step count shows as a bar across the bank.
      let t=enter+step*(f32(j)+select(.263+.474*u,u,p.style.w==1.25));
      let q=near+dir*t;
      let x=max(0.,q.x);
      let r=p.drift.x+p.drift.y*x;
      let radial=vec2f(q.y,q.z-liftAt(x,p.drift.z));
      if(dot(radial,radial)>square(2.104*r)){continue;}
      var tube=radial;
      if(signal&&p.style.w!=1.25){
        let drift=x/speed-f.eye.w;
        let wake=vortex(vec3f(radial*.67,drift*3.68)+vec3f(37.1,.76*f.eye.w,2.));
        tube+=r*(wake.xz*1.29+vec2f(.164*cos(7.22*drift),.183*sin(9.17*drift)));
      }
      var cell=vec2f(0.);
      if(p.style.w!=1.25){cell=parcel(tube,x,r*1.18,reach,speed,seed,f.eye.w,noisy);}
      if(p.style.w==1.25){
        cell=sootBank(radial,r,x/speed-f.eye.w,speed,seed);
      }else if(signal){
        // A high-pressure jet draws cold air in around its edge.
        // Alternate sheets condense and clear as the vortices pass.
        let age=x/speed-f.eye.w;
        let sleeve=vec3f(tube/(.181+.62*r),age*4.72+seed);
        let curl=vortex(sleeve+seed);
        let eddy=vortex(sleeve.yxz*2.81+2.14*curl.zwy+f.eye.w*.28);
        let folded=.55*curl.x+.32*curl.y+.42*eddy.z+.24*eddy.x;
        let bead=smoothstep(-.116,.203,folded+.175*cell.x);
        cell*=.093+1.72*bead;
      }
      if(winter&&noisy>.01&&cell.x>.007){
        // A fringe of water forms on the outside of an eddy first.
        // Advect the folded, smaller scales using the same transit time.
        let travel=x/speed-f.eye.w;
        let uvw=vec3f(tube*(1.49/(.557+.78*r)),2.26*travel+seed);
        let ridge=vortex(uvw+seed*.324);
        let torn=vortex(uvw.yzx*3.69+2.449*ridge.zwy+f.eye.w*.152);
        let bead=.143+.967*ridge.w+.473*ridge.y+.65*torn.x+.27*torn.z;
        let sheet=smoothstep(-.061,.388,bead+.094*cell.x);
        cell*=mix(1.,.167+1.44*sheet,noisy*damp);
      }
      let wick=smoothstep(-.217,.072,q.x);
      let tail=1.-smoothstep(.424*reach,reach-.14,x);
      let amount=step*wick*tail*charge(f.eye.xyz+rd*t,x,p.style)*flueConcentration(p,x);
      tau+=cell.x*amount;
      centre+=t*cell.x*amount;
      side+=cell.y*amount;
    }
  }
  if(tau<.001){discard;}
  let distanceM=centre/tau;
  let cosAngle=dot(rd,f.sun.xyz);
  let g=select(select(.384,.281,hard),.507,steam);
  let phase=(1.-g*g)/(4.*PI*pow(max(.003,1.+g*g-2.*g*cosAngle),1.5));
  let core=f.eye.xyz+rd*distanceM;
  let solar=sunColor()*smokeLight(core)*solarDimmer(core)*phase;
  let dust=select(vec3f(.49,.485,.478),vec3f(.208,.202,.19),hard);
  let albedo=select(dust,vec3f(.871,.861,.836),steam);
  // Low over the wards a curl of smoke sees lit brick for half its sky.
  // Towards the river the yards are unlit and the smoke goes back to grey.
  let unlit=.75*smoothstep(210.,330.,dot(core.xz-vec2f(-25.05,-421.1),vec2f(.430,.903)));
  let hemmed=f.hearth.x*wardGround(core.xz)*(1.-smoothstep(34.,72.,core.y))*(1.-unlit);
  let around=mix(vec3f(1.),vec3f(.92,.60,.45),hemmed);
  let ambient=mix(vec3f(.242,.269,.328),vec3f(.009,.014,.026),f.hearth.x)*around;
  // Keep pale condensate distinct from the intermittent darker pulses
  // of coal escaping a house chimney. The gas cools and entrains air
  // away from the flue. Exhaust and steam retain their own source curves.
  let household=select(1.,0.,hard||steam);
  let fresh=1.-smoothstep(.6,.78*reach,near.x+dir.x*distanceM);
  let chargeDensity=.896+.395*smoothstep(-.37,.784,sin(.91*f.eye.w+seed));
  let thickness=tau*p.p.w*mix(1.,(1.55+.328*fresh)*chargeDensity,household);
  let occlusion=.382+.618*exp(-.273*thickness);
  let carbon=household*(.292+.397*fresh)*chargeDensity;
  // Condensation catches the sky in the lighter flues. The sooty
  // fraction lags the discharge and stays dense close to the stack.
  let vapour=max(household*(.5+.5*sin(seed*13.371)),damp);
  let cool=smoothstep(.204,.776,vapour)*(.671+.329*(1.-fresh));
  let wetSoot=mix(albedo*mix(1.,.632,household),vec3f(.893,.86,.817),cool);
  let diffuse=ambient*(1.-carbon)*mix(1.,1.+.344*cool,1.-f.hearth.x);
  let rim=solar*(1.-.472*carbon)*(1.+.163*cool);
  // Saturated exhaust and the coal pulse share hot cylinder gases.
  // As pressure falls beyond the blastpipe, water condenses even
  // among the entrained soot. Its broad sunlit lobe partly fills the
  // shadowed core, with less self-extinction than black carbon.
  // As cold air mixes with the products of combustion, suspended
  // vapour becomes visible further above the folded flue.
  let condensate=select(.0,.72*smoothstep(.019,.55,1.-fresh),lowFunnel);
  let chargeWet=select(condensate,smoothstep(.037,.887,1.-fresh),p.style.w>1.5);
  let droplet=select(.514*chargeWet,1.,steam);
  let scattering=mix(wetSoot,vec3f(.972,.963,.924),droplet);
  let clear=1.-.692*f.hearth.x;
  let fill=ambient*droplet*clear*mix(vec3f(1.551,.906,.327),vec3f(.75,.879,1.122),f.hearth.x);
  let close=occlusion+droplet*.427*(1.-occlusion);
  let backlight=arcAerosol(core,rd,wardSun,pointLight,smog)*(.14+.79*droplet);
  var deck=vec3f(.0);
  if(signal&&f.hearth.x>.5){
    let young=1.-smoothstep(.01,2.71,thickness);
    let illuminant=vec3f(.029,.028,.026);
    deck=deckScatter(core,rd)*(.86+.27*young)+illuminant*(.21+.61*young);
    if(lowFunnel){
      let transfer=oilReturn(core);
      deck=deck*(.573+.237*transfer.w)+transfer.rgb*1.26;
      if(hard){deck+=vec3f(.018,.024,.046)*(.362+.638*transfer.a);}
    }
  }
  var stove=vec3f(.0);
  if(f.hearth.x>.5&&!signal){
    let downstream=(near.x+dir.x*distanceM)/reach;
    stove=flueScatter(u32(v.footprint),downstream,rd,max(cool,droplet),carbon);
    if(winter){
      // Higher, thinner curls see open sky at the top of the roll.
      // The lower half is shadowed by its own head and the pot.
      let crossSection=near+dir*distanceM;
      let crest=(crossSection.z-liftAt(crossSection.x,p.drift.z))/
                       (p.drift.x+p.drift.y*max(.0,crossSection.x));
      let falloff=exp(-.431*thickness);
      let bright=smoothstep(-.816,1.37,crest+.081);
      let silver=vec3f(.0137,.0227,.0394)*(.174+.914*bright);
      stove+=damp*silver*around*(.251+.749*falloff)*(1.-.786*fresh);
    }
  }
  let nearLight=scattering*(rim+diffuse+fill+backlight+deck+stove)*close*(.69+.52*side/tau);
  let opacity=1.-exp(-thickness);
  if(opacity<.002){discard;}
  return vec4f(throughAir(nearLight,uv,distanceM),opacity);
}
