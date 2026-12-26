// The warm source is the whole window. Recover the integrated solid
// angle and the first moment of radiance left after the outer face,
// bars and peristyle have intercepted light on its way to this parcel.
@group(1) @binding(9) var sanctuary:texture_3d<f32>;
fn windowRadiance(p:vec3f)->vec4f{
  let q=(p-vesperMin)/vesperSize;
  let edge=.5-abs(q-.5);
  if(any(edge<=vec3f(.0))){return vec4f(.0);}
  let margin=min(edge.x,min(edge.y,edge.z));
  let t=textureSampleLevel(sanctuary,windFilter,q,0.);
  let energy=t.a*t.a*t.a*(1./.461)*smoothstep(.0,.052,margin);
  return vec4f(2.*t.xyz-1.,energy);
}
fn candlePhase(s:vec4f,d:vec3f,liquid:f32)->f32{
  let mu=clamp(dot(s.xyz,d),-1.,1.);
  let forward=scattering(mu,.635);
  let soft=scattering(mu,.358);
  let multiple=.0131;
  return s.w*(multiple+.54*mix(soft,forward,.24+.484*liquid));
}
fn blownLight(p:vec3f,d:vec3f,step:f32,liquid:f32)->vec3f{
  let extent=abs(p-(vesperMin+.5*vesperSize));
  if(any(extent>.5*(vesperSize+step*abs(d)))||textureDimensions(sanctuary).x==1u){
    return vec3f(.0);
  }
  // The grid is logarithmic. Widen the quadrature with the length of
  // the actual froxel, keeping a bay still as it moves from one slice
  // to the next. Air to the far side of the wall stays behind it.
  var sum=.0;
  if(step<1.32){
    sum=candlePhase(windowRadiance(p),d,liquid);
  }else{
    let count=min(8u,u32(ceil(step*.79)));
    for(var j=0u;j<count;j++){
      let ray=p+d*step*((f32(j)+.5)/f32(count)-.5);
      sum+=candlePhase(windowRadiance(ray),d,liquid);
    }
    sum/=f32(count);
  }
  return sum*vec3f(1.,.453,.156);
}
// Cold suspended water over the lead work. The local .00223 / m in
// the gallery already includes the .00062 / m common to the city.
// Feather the edge of this volume into the drier bands off the eaves.
fn churchMist(p:vec3f,away:f32)->vec2f{
  if(p.y<18.||p.y>105.||away>420.||textureDimensions(sanctuary).x==1u){return vec2f(.0);}
  let d=(p-vec3f(-48.,54.,-411.))*vec3f(.0096,.023,.0163);
  let d2=dot(d,d);
  if(d2>=1.86){return vec2f(.0);}
  let air=p-f.eye.w*vec3f(2.1,.21,1.38);
  let fold=textureSampleLevel(mixing,windFilter,air*vec3f(.00082,.00221,.00116),0.).xyz;
  let skin=textureSampleLevel(mixing,windFilter,(air+16.*fold)*vec3f(.0035,.0036,.0014),0.).xy;
  let damp=smoothstep(.379,.75,.61*fold.b+.39*skin.x);
  let local=smoothstep(18.,43.,p.y)*(1.-smoothstep(68.,105.,p.y));
  let outer=.00064*local*(.25+.82*damp)*(1.-smoothstep(.62,1.86,d2));
  // The wet edge follows the coping. Air near the lantern on top of
  // the dome has already left the wake. Keep the two masses separate
  // for shadowing by the gallery and by the high clouds respectively.
  let edge=abs(length(p.xz-walkCentre.xz)-22.179);
  let porch=(1.-smoothstep(4.,15.,edge))*(1.-smoothstep(3.,13.5,abs(p.y-72.247)));
  // On the lee side a shear layer carries the wet lip up past the
  // ribs. Follow the same wind as the rest of this air, opening out
  // across the width of the gallery. Air curling over the top no
  // longer shares the shadow formed by the opposite coping.
  let q=p-walkCentre;
  let drift=dot(q.xz,vec2f(.835715,.549163));
  let across=dot(q.xz,vec2f(-.549163,.835715));
  let height=p.y-72.247;
  let reach=smoothstep(5.,22.,drift)*(1.-smoothstep(42.,68.,drift));
  let spread=21.+.26*max(.0,drift);
  let wake=reach*(1.-smoothstep(.68,1.24,abs(across)/spread));
  let rise=.308*drift+7.2*(skin.y-.5);
  let lift=smoothstep(1.,7.,height)*(1.-smoothstep(93.,104.,p.y));
  let ribbon=1.-smoothstep(4.6,15.5,abs(height-rise));
  let lee=wake*lift*ribbon*(.74+.26*damp)*(1.-smoothstep(1.37,1.86,d2));
  let layer=porch+(1.-porch)*lee;
  return vec2f(outer*(1.-layer),(.00223-.00062)*layer)*(1.-smoothstep(215.,420.,away));
}
// Change variables from metres along the ray to angle at the flame.
// The Jacobian absorbs the entire inverse-square falloff, so quadrature
// only has to integrate the angular pattern of the housing, visibility
// past the architecture, and the water's scattering phase. A centre
// tap on a post used to darken a whole log-depth slice behind it.
const angularNode=array<f32,3>(-.774596669,0.,.774596669);
const angularWeight=array<f32,3>(.277777778,.444444444,.277777778);
const mantleTint=.188*vec3f(1.,.858,.677);
// The mantle and the flame share one pane of crown glass. Carry its
// measured transmission and that of the swept water to both integrals.
// The visible filament is inside this shell, so its own brightness and
// the reflected image in the camera glass remain unchanged.
const sprayTint=vec3f(.831,.859,.984);
const lanternGlass=vec3f(.976,.963,.904)*(1.-.041285);
const lanternSource=(cloisterGas+mantleTint)*sprayTint*lanternGlass;
// Four samples of the moving water in the same world space as the
// surveyed lamps. Mirror at the two ends so the time derivative stays
// continuous during a long flight. The clock advances 0.001921/frame.
fn sprayTime(t:f32)->vec4f{
  let w=(t-.416666667)*.11526;
  let x=3.-abs(3.-6.*fract(w/3.));
  let j=min(2u,u32(x));
  let s=x-f32(j);
  let knots=array<vec4f,6>(vec4f(0,1,0,0),vec4f(1,0,0,0),
    vec4f(0,1,0,0),vec4f(0,0,1,0),vec4f(0,0,0,1),vec4f(0,0,1,0));
  let a=knots[j];
  let b=knots[j+1u];
  let c=knots[j+2u];
  let h=knots[j+3u];
  return b+.5*s*((c-a)+s*(2.*a-5.*b+4.*c-h+s*(3.*(b-c)+h-a)));
}
fn sprayDensity(i:u32,q:vec3f,weights:vec4f)->f32{
  let id=i&15u;
  let tile=vec3f(vec3u(id&3u,(id>>2u)&1u,id>>3u));
  // Concentrate samples around the flame. Texture coordinates stop
  // half a texel short of the adjoining parcel at either end.
  let uv=saturate(.5+1.25*q/(1.+1.5*abs(q)));
  let shape=vec3f(16.,14.,20.);
  let p=tile*shape+.5+uv*(shape-1.);
  let texel=textureSampleLevel(sanctuary,windFilter,p/vec3f(64.,28.,40.),2.);
  let water=saturate(dot(texel,weights));
  // The falloff is in distance from the centre of the parcel. A
  // falloff in squared radius leaves too much water near its edge.
  return .0187*water*(1.-smoothstep(.34,1.,length(q)));
}
// A log slice can span two lamp brackets as we clear the west front.
// Intersect each parcel swept off the coping and integrate water in
// metres. Integrate its singly scattered light in angle. Sampling both
// at the middle of the slice instead aliases a single wisp into an
// entire wall of yellow haze, then drops it on the following slice.
fn gallerySpray(p:vec3f,d:vec3f,span:f32,away:f32,cone:f32)->vec2f{
  let u=.5*span;
  let altitude=p.y-72.247;
  if(abs(altitude)>=2.681+u*abs(d.y)||away>215.||textureDimensions(lampDepth).y<6784u){return vec2f(.0);}
  if(abs(length(p.xz-walkCentre.xz)-22.179)>4.01+u){return vec2f(.0);}
  let scale=vec3f(1./3.97,1./2.681,1./4.01);
  let ray=d*scale;
  let aa=1./dot(ray,ray);
  let short=span<=9.;
  let start=select(0u,u32(walkAddress(p)+.5)-1u,short);
  let count=select(16u,3u,short);
  let weights=sprayTime(f.eye.w);
  var water=.0;
  var energy=.0;
  for(var j=0u;j<count;j++){
    let i=start+j;
    let delta=jetPosition(i).xyz-p;
    let offset=(vec3f(.0,.465,.0)-delta)*scale;
    let near=-dot(offset,ray)*aa;
    let foot=offset+near*ray;
    let gap=1.-dot(foot,foot);
    if(gap<=0.){continue;}
    let reach=sqrt(aa*gap);
    let lo=max(-u,near-reach);
    let hi=min(u,near+reach);
    if(lo>=hi){continue;}
    let along=dot(delta,d);
    let sep=delta-along*d;
    let h=sqrt(dot(sep,sep)+square(.062)+square(cone));
    let thetaLo=atan((along-hi)/h);
    let thetaHi=atan((along-lo)/h);
    var rho=.0;
    var scatter=.0;
    for(var s=0u;s<3u;s++){
      let k=.5+.5*angularNode[s];
      let t=mix(lo,hi,k);
      rho+=angularWeight[s]*sprayDensity(i,offset+t*ray,weights);
      let z=h*tan(mix(thetaLo,thetaHi,k));
      let l=sep+z*d;
      let r=max(.002,length(l));
      let at=along-z;
      let weight=sprayDensity(i,offset+at*ray,weights);
      let open=burnerPower(i,-l,r,false)*(.0064+r*r);
      let phase=scattering(clamp(z/r,-1.,1.),.478);
      scatter+=angularWeight[s]*weight*open*phase;
    }
    water+=rho*(hi-lo);
    energy+=scatter*(thetaHi-thetaLo)/h;
  }
  return vec2f(water,energy)*((1.-smoothstep(160.,215.,away))/span);
}
fn gaselierMist(p:vec3f,d:vec3f,span:f32,liquid:f32,cone:f32)->vec3f{
  if(!highWalk(p)){return vec3f(.0);}
  let t=walkAddress(p);
  let start=u32(t+.5)-1u;
  var flux=.0;
  for(var j=0u;j<3u;j++){
    let i=start+j;
    let q=jetPosition(i).xyz-p;
    let dist2=dot(q,q);
    if(dist2>square(13.5+.5*span)){continue;}
    let along=dot(q,d);
    let perpendicular=q-d*along;
    let h=sqrt(square(.062)+square(cone)+dot(perpendicular,perpendicular));
    let u=.5*span;
    let first=atan((along-u)/h);
    let last=atan((along+u)/h);
    var integral=.0;
    for(var s=0u;s<3u;s++){
      let theta=mix(first,last,.5+.5*angularNode[s]);
      let projected=h*tan(theta);
      let ray=perpendicular+d*projected;
      let r=max(.002,length(ray));
      let transmitted=burnerPower(i,-ray,r,false)*(.0064+r*r);
      let mu=clamp(projected/r,-1.,1.);
      let phase=scattering(mu,.424)*(.659+.341*liquid);
      integral+=angularWeight[s]*transmitted*phase;
    }
    flux+=integral*(last-first)/(h*span);
  }
  // The incandescent gas mantle itself is closer to white than the
  // light passing through the brass reflector and the water film.
  return lanternSource*flux;
}
// The same measure for the lamps behind the louvres. Integrate the
// far end of a slice even when its middle lies behind a column.
fn ringersMist(p:vec3f,d:vec3f,span:f32,liquid:f32,cone:f32)->vec3f{
  let first=bellStart(p);
  var flux=bellBounce(p,.0)/PI;
  for(var i=first;i<first+12u;i++){
    let q=ringer[i].xyz-p;
    let dist2=dot(q,q);
    if(dist2>=square(18.+.5*span)){continue;}
    let along=dot(q,d);
    let perpendicular=q-d*along;
    let h=sqrt(square(ringerRadius)+square(cone)+dot(perpendicular,perpendicular));
    let u=.5*span;
    let start=atan((along-u)/h);
    let end=atan((along+u)/h);
    var integral=.0;
    for(var s=0u;s<3u;s++){
      let theta=mix(start,end,.5+.5*angularNode[s]);
      let projected=h*tan(theta);
      let ray=perpendicular+d*projected;
      let r=max(.002,length(ray));
      let phase=scattering(clamp(projected/r,-1.,1.),mix(.34,.61,liquid));
      integral+=angularWeight[s]*bellPower(i,-ray,r,false)*phase;
    }
    flux+=integral*(end-start)/(h*span);
  }
  return ringerGas*flux;
}
fn triforiumMist(p:vec3f,d:vec3f,liquid:f32)->vec3f{
  let delta=p.xz-walkCentre.xz;
  if(dot(delta,delta)>1089.||textureDimensions(lampDepth).y<6784u){return vec3f(.0);}
  let t=triforiumAddress(p);
  let first=u32(t+.5)-1u;
  var gas=.0;
  for(var k=0u;k<3u;k++){
    let i=(first+k)&7u;
    let seat=triforium[i];
    let q=seat.xyz-p;
    let r=length(q);
    if(r>=14.2){continue;}
    let phase=scattering(clamp(dot(d,q)/max(.013,r),-1.,1.),.424);
    gas+=phase*triforiumRay(i,-q,r,false)*seat.w;
  }
  return triforiumGas*(gas*(.727+.273*liquid)+.276*belowGallery(p,t));
}
