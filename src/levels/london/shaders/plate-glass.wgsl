// Thin crown and polished plate glass. Weak surface deviations bend a ray
// through the room actually drawn behind the shop window. The window only
// masks its own light, so painted lettering and mullions remain opaque.
struct PaneLight{value:vec3f,alpha:f32,normal:vec3f}
// There is no row of brightly lit rooms outside the train shed. Work in
// metres on its two sides. The only interior lights behind these plates
// are the ones on the booking floor and the upper rooms of the hotel.
// The side windows of the shed seen from inside it: the pane lies further from the middle of the hall than the eye does.
fn insideShed(p:vec3f)->bool{
  let across=vec2f(-.9523,-.30517);let middle=vec2f(426.304,179.737);
  return abs(dot(f.eye.xz-middle,across))<abs(dot(p.xz-middle,across));
}
fn terminusPane(p:vec3f,v:vec3f,n:vec3f,section:f32,tint:vec3f)->vec3f{
  let axis=normalize(vec2f(.30517,-.9523));
  let delta=p.xz-vec2f(426.304,179.737);
  let s=dot(delta,axis);
  let t=dot(delta,vec2f(axis.y,-axis.x));
  let u=select(s,t,section==2.||section==4.);
  let y=p.y-12.5156;
  let centre=round((t+4.364)/4.008);
  let stain=noise(vec2f(u*.678,y*.241));
  let veil=noise(vec2f(u*5.91,y*.449));
  let grime=(.71+.38*stain)*(.792+.368*veil);
  let eye=saturate(dot(n,v));
  let transmission=.5+.5*eye;
  let silvery=vec3f(.0062,.0096,.0162)*(.51+.61*stain);
  if(section==2.){
    // Each booking bay has deep reveals and an upper fanlight. The
    // lower doors and the hotel above it keep different light levels.
    let level=select(select(1.,2.,y>16.9),.0,y<10.6);
    let health=hash(vec2f(centre,level)+23.5);
    let working=select(smoothstep(.29,.71,health),.37+.58*health,level==0.);
    let transom=select(1.,.237+.373*(1.-smoothstep(4.08,7.47,y)),level==0.&&y>4.62);
    let amber=(.008+working*working*.309)*transom;
    return (silvery*.37+tint*amber*transmission)*grime;
  }
  if(section==1.){
    if(yardCount>0u){return silvery*(.19+.21*veil);}
    // Warm spill is concentrated near the sill, where the light from
    // the street below can reach it. The upper lights see the sky.
    let lamp=smoothstep(.354,.643,noise(vec2f(.189*u,sign(t)*1.43)));
    let below=exp2(-.884*max(.0,y-4.15));
    let wash=.017+below*lamp*.323;
    if(dark()&&insideShed(p)){
      // As in the study: a grey night sky through sooty crown glass, darker towards the head, and the town's glow at the sill.
      let up=max(0.,y-4.15);
      let night=vec3f(.0190,.0250,.0430)*mix(.72,1.08,exp2(-.21*up));
      let town=vec3f(.43,.235,.080)*(exp2(-2.1*up)*mix(.45,1.,lamp))+vec3f(.0125,.0078,.0036)*exp2(-.42*up);
      return (night+town+tint*.017)*((.86+.20*stain)*(.93+.12*veil));
    }
    return (silvery*vec3f(3.1,3.9,4.6)*(.763+.393*eye)+tint*wash)*grime*transmission;
  }
  // The iron roof lanterns look straight into the rain. Steam and
  // hanging arcs contribute separately in the same visibility pass.
  return (silvery+tint*select(.026,.181,section==4.))*grime;
}
// Location in fitted 1.276 m by 1.16 m glazing lights. The first
// coordinate follows the glazing bars and the second falls with rain.
fn curvedPane(m:Stone)->bool{
  return m.measure.z== -1.3125&&m.measure.w==5.;
}
fn signalPane(m:Stone)->bool{
  return m.measure.z== -1.3125&&m.measure.w==6.;
}
fn plateWidth(p:vec3f,incidence:f32)->f32{
  return distance(f.eye.xyz,p)/(f.optic.x*max(.112,abs(incidence)));
}
fn sheetShadow(q:vec2f,width:f32)->vec2f{
  let u=fract(q);
  let corner=min(u,1.-u);
  let nearest=min(corner.x,corner.y);
  let broad=min(.31,.006+.42*width);
  let fillet=1.-smoothstep(.007-broad,.034+broad,nearest);
  // The bar holds condensation above the overlap. A thin washed
  // streak makes a break in the line of older black putty.
  let streak=noise(vec2f(q.x*11.26,q.y*1.317));
  let drip=smoothstep(.713,.976,u.y)*(.331+.831*streak);
  let stock=hash(floor(q)+.41);
  let grain=.331*noise(q*vec2f(.917,2.983))+.669*noise(q*.277);
  let fine=.134+.298*stock+.28*grain+.184*drip+.282*fillet;
  let cloud=mix(fine,.492+.18*(grain-.5),smoothstep(.127,.455,width));
  return vec2f(cloud,fillet*(1.-smoothstep(.078,.314,width)));
}
fn streamingPane(m:Stone,N:vec3f,ray:vec3f)->vec4f{
  let width=plateWidth(m.p,dot(N,ray));
  let q=m.uv;
  let high=signalPane(m);
  let along=select(vec3f(stationAxis.x,.0,stationAxis.y),vec3f(stationAxis.y,.0,-stationAxis.x),high);
  let crossSlope=select(unit(cross(N,along)),vec3f(.0,1.,.0),high);
  let seed=hash(floor(q)+vec2f(17.45,3.76));
  let bow=(fract(q)-.5)*vec2f(.035,.053)*(seed-.53);
  let flow=q+vec2f(.0,select(-.137,.349,high)*f.eye.w);
  let course=noise(flow*vec2f(18.17,1.362));
  let bead=noise(flow*vec2f(9.48,10.333));
  let wetting=rainAmount(m.p)*(1.-smoothstep(.023,.14,width));
  let water=wetting*smoothstep(.47,.839,.73*course+.27*bead);
  let grain=vec2f(noise(q*vec2f(1.214,.415)),noise(q*.579))-.5;
  let normal=bow+.017*grain+water*vec2f(.059*(bead-.5),.081*(course-.5));
  let slope=normal*(1.-smoothstep(.059,.273,width));
  let n=unit(N+along*slope.x+crossSlope*slope.y);
  let dull=.246+.047*grain.x+.116*smoothstep(.067,.243,width)+.119*water;
  return vec4f(n,dull);
}
// Reflecting a down-facing sheet into the hall. Carry the view ray to
// the wet platform and evaluate the actual directional arc and its
// occluders there. A ray through a stone side wall cannot see the floor
// beyond the station. Keep the narrow black track wells separate.
fn floorInGlass(p:vec3f,ray:vec3f,dull:f32,old:vec3f)->vec3f{
  if(ray.y>=-.049||p.y<=26.6||!dark()){return old;}
  let travel=(p.y-13.3426)/(-ray.y);
  if(travel>83.){return old;}
  let hit=p+travel*ray;
  let radius=clamp(travel*dull*dull*.631,.704,3.85);
  let road=apronSpread(hit,radius);
  if(road<.001){return old;}
  let shadow=1.-smoothstep(56.,83.,travel);
  let stone=vec3f(.271,.195,.149);
  let up=vec3f(.0,1.,.0);
  let flux=stationLight(hit,up,-ray,stone,sqrt(.089+square(dull)),vec3f(.021));
  return old+flux*road*(.864*shadow);
}

fn runningPane(m:Stone)->bool{
  return dark()&&m.radius<0.&&matter[m.mat].scale.w== -11.;
}
// The old rain on a moving carriage continues to drain under cover.
// Waviness, soot and runnels all travel with the sash. Narrow tracks
// disappear into a rougher film once they become smaller than a pixel.
fn railGlass(m:Stone,normal:vec3f,ray:vec3f)->vec4f{
  let q=m.measure.xy;
  let side=unit(vec3f(normal.z,.0,-normal.x));
  let tilt=dot(ray,normal);
  let footprint=distance(m.p,f.eye.xyz)/(f.optic.x*max(.183,abs(tilt)));
  let detail=1.-smoothstep(.011,.061,footprint);
  let fall=q+vec2f(0.,.137*f.eye.w);
  let ribbon=noise(fall*vec2f(31.,1.93));
  let drop=noise(fall*vec2f(37.,17.4));
  let comb=detail*smoothstep(.57,.84,.725*ribbon+.275*drop);
  let pitch=noise(q*vec2f(3.7,2.16))-.5;
  let warped=normal+side*(pitch*.024+.049*comb*(drop-.5))
                    +vec3f(0.,.019*(noise(q*5.31)-.5)+.034*comb*(ribbon-.5),0.);
  let film=.122+.047*abs(pitch)+.074*(1.-detail)+.081*comb;
  return vec4f(unit(warped),film);
}
fn paneLight(m:Stone,ray:vec3f,other:vec3f,confidence:f32,wet:vec4f)->PaneLight{
  let material=matter[m.mat];
  let v=-ray;
  let base=unit(m.n)*select(-1.,1.,dot(m.n,v)>=0.);
  let coach=runningPane(m);
  let local=select(m.p.xz+vec2f(m.p.y*.154,-m.p.y*.481),m.measure.xy,coach);
  let a=noise(local*vec2f(2.46,.62))-.5;
  let b=noise(local.yx*vec2f(1.69,1.18))-.5;
  let pitched=curvedPane(m);
  let cabin=signalPane(m);
  let treated=coach||pitched||cabin||hollySheet(m);
  let n=select(unit(base+.039*vec3f(a,b,-a*.552)),wet.xyz,treated);
  let dull=select(saturate(mix(material.base.w,material.day.w,hour())+.084*a),wet.w,treated);
  let iv=max(.0001,dot(n,v));
  let single=.0414+.9586*pow5(1.-iv);
  let reflected=2.*single/(1.+single);
  let opacity=clamp(material.wear.w,.0,.9);
  let age=select(.013+.047*pow5(saturate(pecan(m.p*2.31))),.007+.039*square(a+.5),coach);
  let blur=mix(.1,.42,dull);
  let upper=reflect(ray,n);
  let open=vault(m.p,base);
  let street=dusk(vec3f(.048,.045,.039),vec3f(.0026,.0028,.0047));
  let env=mix(street,filteredSky(upper,blur),smoothstep(-.14,.249,upper.y)*(.47+.53*open));
  var facing=env;
  if(pitched&&base.y<.0){
    facing=floorInGlass(m.p,upper,dull,street);
  }
  let light=mix(facing,other,confidence);
  let white=mix(vec3f(1.),material.base.rgb,.287);
  let f0=vec3f(.0414);
  let direct=distribution(n,v,f.sun.xyz,max(.15,dull),f0)*visibility(m.p,base)*solarDimmer(m.p)*f.beam.rgb;
  let localLight=gaslight(m.p,n,v,vec3f(.021),max(.127,dull),f0);
  let fog=age*material.base.rgb*dusk(vec3f(.242,.251,.264),vec3f(.0077,.0092,.0135));
  var emission=dusk(material.day.xyz,material.hearth.xyz);
  if(m.measure.z== -1.3125&&!cabin){
    let diffused=smoothstep(.097,.311,dull);
    let reflectedLight=stationLight(m.p,n,v,vec3f(.014+.019*diffused),max(.166,dull),f0);
    emission=terminusPane(m.p,v,n,m.measure.w,material.hearth.xyz)+reflectedLight;
    if(yardCount>0u&&pitched&&base.y<.0){
      // The weather side of the wire glass picks up the reflector
      // beams above it. Soot scatters a little into the hall.
      let mist=sheetShadow(m.uv,plateWidth(m.p,iv));
      emission+=stationLight(m.p,-n,v,vec3f(.0031+.0148*mist.x),.74,vec3f(.0));
    }
  }
  if(coach){
    // Most of the transmission comes from real seats and passengers
    // behind the plate. A little oil light scatters in condensed water
    // near the top edge. The arc sees the moving face and the ironwork.
    let lamp=square(.89*m.uv.x)+square(2.93-m.measure.y);
    let gauze=.193+.231*smoothstep(2.55,2.91,m.measure.y);
    let oil=m.uv.y*(gauze+.153*b)/(.781+lamp);
    let arc=stationLight(m.p,n,v,vec3f(.0048),max(.184,dull),f0);
    emission=material.hearth.xyz*(.038+oil)+arc;
  }
  var opacityLoss=.276*opacity+age;
  if(cabin){
    // Both faces were emitting as a lamp. Use the light in the actual
    // room, with a little scatter in condensation along the sash. The
    // observer can see right through it to the other side of the bridge.
    let soil=sheetShadow(m.uv,plateWidth(m.p,iv)*1.82);
    let edge=saturate(soil.x*.28+soil.y*.217);
    let mist=.032+edge*.61;
    opacityLoss=mist;
    emission=stationLight(m.p,n,v,vec3f(.011+mist*.258),max(.18,dull),f0);
  }
  // Years of engine smoke on the shed windows. Clear glass here showed the brick of the next wall as a print on the sky.
  if(dark()&&m.measure.z== -1.3125&&m.measure.w==1.){
    if(yardCount>0u){
      // No backing: the real city, sky and carbon arc come through the
      // plate. Wet soot scatters some light into the room on the way in.
      let axis=dot(m.p.xz,vec2f(.30517,-.9523));
      let soil=noise(vec2f(axis*8.16,m.p.y*.75));
      let mist=.106+.236*soil+.06*b;
      opacityLoss=mist;
      if(insideShed(m.p)){
        emission+=stationLight(m.p,-n,v,vec3f(mist*.36),.74,vec3f(0.));
      }
    }else if(insideShed(m.p)){opacityLoss=.93;}
  }
  if(pitched){
    let film=sheetShadow(m.uv,plateWidth(m.p,iv));
    // Attenuation through condensate and the soot above the bars.
    // Reserve the direct glint. A blackened edge still carries rain.
    let dirt=saturate(.034+film.x*.762+.339*film.y);
    opacityLoss=dirt;
    emission*=max(.066,.818-.713*dirt);
  }
  let alpha=saturate(reflected+(1.-reflected)*opacityLoss);
  let value=white*(reflected*light+direct+localLight)+emission+fog;
  return PaneLight(value,alpha,n);
}
fn localReflection(p:vec3f,normal:vec3f,ray:vec3f)->vec4f{
  let d=distance(f.eye.xyz,p);
  if(d>35.){return vec4f(0.);}
  let r=reflect(ray,normal);
  let start=p+normal*.021;
  // Real objects that share the frame appear in the glazing. Behind the
  // camera, fall back to the rough sky and local diffuse irradiance.
  var march=.16;
  for(var j=0u;j<11u;j++){
    let at=start+r*march;
    let h=f.clip*vec4f(at,1.);
    if(h.w<f.optic.y){break;}
    let uv=ndcToUv(h.xy/h.w);
    if(any(abs(uv-.5)>vec2f(.499))){break;}
    let z=viewDepth(textureLoad(mirrorDepth,vec2i(uv*f.screen.xy),0));
    let distanceToSurface=h.w-z;
    if(distanceToSurface>0.){
      let strength=1.-smoothstep(.033,.163+march*.41,distanceToSurface);
      let edge=max(abs(uv.x-.5),abs(uv.y-.5));
      let weight=strength*(1.-smoothstep(.369,.496,edge))*(1.-smoothstep(21.,35.,d));
      let c=textureSampleLevel(mirrorColour,smoothTex,uv,0.).rgb;
      return vec4f(c,.876*weight);
    }
    march=march*1.508+.127;
  }
  return vec4f(0.);
}
@fragment fn pane(m:Stone)->@location(0) vec4f{
  let ray=unit(m.p-f.eye.xyz);
  let N=unit(m.n)*select(1.,-1.,dot(m.n,ray)>0.);
  // A closed 16 mm transom has two faces. The Fresnel term already
  // includes both interfaces. Composite once per sheet along the ray.
  var wet=vec4f(N,.0);
  if(curvedPane(m)||signalPane(m)){wet=streamingPane(m,N,ray);}
  if(yardCount>0u&&m.measure.z== -1.3125&&m.measure.w==1.&&dot(ray,m.n)>=0.){discard;}
  if(runningPane(m)){
    if(dot(ray,m.n)>=.0){discard;}
    wet=railGlass(m,N,ray);
  }
  if(hollySheet(m)){wet=hollyRunnels(m,ray);}
  let reflection=localReflection(m.p,wet.xyz,ray);
  let coat=paneLight(m,ray,reflection.rgb,reflection.a,wet);
  let uv=m.h.xy/f.screen.xy;
  let bent=refract(ray,coat.normal,1./1.51);
  let thickness=select(.0047,.016,runningPane(m))/max(.218,abs(dot(coat.normal,bent)));
  let projected=f.clip*vec4f(m.p+thickness*bent,1.);
  let offset=ndcToUv(projected.xy/max(.001,projected.w))-uv;
  let p=clamp(uv+offset,vec2f(.0001),vec2f(.9999));
  let through=textureSampleLevel(mirrorColour,smoothTex,p,0.).rgb;
  let straight=textureLoad(mirrorColour,vec2i(m.h.xy),0).rgb;
  let tint=mix(vec3f(1.),matter[m.mat].base.rgb,.064);
  let difference=(through*tint-straight)*(1.-coat.alpha);
  return vec4f(coat.value+difference,coat.alpha);
}
@fragment fn paneInRiver(m:Stone)->@location(0) vec4f{
  trimReflection(m.p);
  let ray=unit(m.p-f.eye.xyz);
  var wet=vec4f(.0);
  if(curvedPane(m)||signalPane(m)){
    let N=unit(m.n)*select(1.,-1.,dot(m.n,ray)>0.);
    wet=streamingPane(m,N,ray);
  }
  if(yardCount>0u&&m.measure.z== -1.3125&&m.measure.w==1.&&dot(ray,m.n)>=0.){discard;}
  if(runningPane(m)){
    if(dot(ray,m.n)>=.0){discard;}
    wet=railGlass(m,unit(m.n),ray);
  }
  if(hollySheet(m)){wet=hollyRunnels(m,ray);}
  let coat=paneLight(m,ray,vec3f(0.),0.,wet);
  return vec4f(coat.value,coat.alpha);
}
