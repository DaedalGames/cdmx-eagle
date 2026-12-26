// A wet engine sees the same moving volumes as the player. The fine
// grid carries opacity. Its first mip holds energy and direction for
// the full exchange of light, independent of the position of the eye.
@group(2) @binding(8) var trainLight:texture_3d<f32>;
@group(2) @binding(13) var<storage,read> chimneys:array<Envelope>;
fn glossLevel()->f32{return .25*floor(f.booking.w*.001953125);}
// The cab roof is one rolled sheet, 5.2 m in radius, built of fifteen flat strips. Each strip mirrored its own piece of steam.
// Measure holds the engine's own metres: along, up, nothing, across. The engine heads into the shed.
fn cabCrown(measure:vec4f,n:vec3f)->vec3f{
  if(n.y<.93||measure.y<3.45||measure.y>3.61||measure.x< -3.77||measure.x> -1.31){return n;}
  let across=vec2f(.9523,.30517)*(.195*measure.w);
  return unit(vec3f(across.x,1.,across.y));
}
// Project the visible cap onto the receiving hemisphere. At the
// terminator, its rim and the horizon bound two different arcs.
// The projected area is evaluated in units of pi * sin(theta)^2.
fn fireCosine(c:f32,s2:f32,b:f32)->f32{
  if(c*c>=s2){return max(.0,c);}
  let e=sqrt(max(.0,s2-c*c));
  if(s2<.003){
    let s=sqrt(s2);
    return max(.0,c)+(.66666667/PI)*square(s-abs(c))/s;
  }
  return saturate((s2*c*atan2(e,-c*b)+atan2(e,b)-e*b)/(PI*s2));
}
// Close to the fire, the edge of its image sweeps across the enamel.
// Integrate the GGX slope distribution in chord distance about the
// reflected eye vector. Its transverse width contracts at grazing
// angles. Use the projected variance normal to the closest rim.
fn fireMirror(n:vec3f,v:vec3f,l:vec3f,nl:f32,rough:f32,f0:vec3f,s2:f32,b:f32)->vec3f{
  let r2=2.*s2/(1.+b);
  let broad=smoothstep(.10,.35,sqrt(s2))*(1.-smoothstep(.29,.495,rough));
  var light=vec3f(.0);
  if(broad<1.){
    light=roundDisc(n,v,l,rough,f0,PI*r2)*(2./(1.+b));
    if(broad<=.0){return light;}
  }
  let nv=clamp(dot(n,v),.018,1.);
  let axis=2.*nv*n-v;
  let pole=clamp(dot(axis,l),-1.,1.);
  let across=saturate(square(dot(l,cross(axis,n)))/max(1.e-8,1.-pole*pole));
  let a=square(max(.0064,square(rough)));
  let width=4.*a*max(nv*nv,1.-across);
  let z=r2-2.*(1.-pole)-width;
  let count=.5+.5*z*inverseSqrt(max(1.e-14,z*z+4.*width*r2));
  let F=mix(f0,vec3f(1.),pow5(1.-nv));
  let mask=nv*inverseSqrt(nv*nv*(1.-a)+a);
  let edge=smoothstep(-sqrt(s2),.0,nl);
  return mix(light,F*(count*mask*edge/(PI*s2)),broad);
}
// g.energy.rgb is wattage divided by 4 pi. The solid angle is
// finite even when the lip of the cab touches the emitter. Keep the
// central depth lookup on the true enamel, at its own metric scale.
fn footplateLight(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f,g:Mantle,reach:f32)->vec3f{
  let u=g.p.xyz-p;
  let d2=max(1.e-8,dot(u,u));
  let facing=dot(u,n);
  if(facing<= -g.p.w||d2>=g.energy.w){return vec3f(.0);}
  let d=sqrt(d2);
  let c=clamp(facing/d,-1.,1.);
  let block=wickVisibility(n*((.006+.015*d)*(1.-max(.0,c)))-u,g.tile,g.orientation);
  if(block<=.0){return vec3f(.0);}
  let radius2=square(g.p.w);
  let scale=max(d2,radius2);
  let s2=radius2/scale;
  let b=sqrt(max(.0,1.-s2));
  let spread=fireCosine(c,s2,b);
  let shine=fireMirror(n,v,u/d,c,rough,f0,s2,b);
  let power=g.energy.rgb*(reach*block*square(1.-square(d2/g.energy.w))/scale);
  return power*(spread*(diff/PI)+shine);
}
// Forty years of smoke on the red brick inside the shed. Clean, its piers and window arches were twice as bright as in the study.
fn shedBrick(id:u32,p:vec3f)->vec3f{
  if((id!=489u&&id!=463u)||!dark()||p.y<11.){return vec3f(1.);}
  let d=p.xz-cannonOrigin;let s=dot(d,stationAxis);let t=abs(dot(d,vec2f(stationAxis.y,-stationAxis.x)));
  if(s<98.||s>335.||t>34.){return vec3f(1.);}
  return vec3f(.42,.48,.58);
}
// A ray from below can leave through the open sides of the cab.
// Test it against the actual arched sheet. Its outer edges are
// 1.241 m from centre, .146 m below the crown. Coordinates are in
// metres from the funnel, with the longitudinal axis aft positive.
fn underCrown(p:vec3f,d:vec3f,aft:f32)->bool{
  if(p.z>=-.461||d.z<=.0){return false;}
  let a=.0948*d.y*d.y;
  let b=d.z+.1896*p.y*d.y;
  let c=p.z+.495+.0948*p.y*p.y;
  let disc=b*b-4.*a*c;
  if(disc<=.0){return false;}
  let root=sqrt(disc);
  let t=select((-b+root)/max(.000001,2.*a),-2.*c/max(.000001,b+root),b>=.0);
  let hit=p.xy+t*d.xy;
  let along=hit.x*aft;
  return t>.018&&abs(hit.y)<=1.241&&along>=4.9486&&along<=7.364;
}
fn steamOverPaint(p:vec3f,ray:vec3f,rough:f32)->vec4f{
  let level=glossLevel();
  if(level<=.0||f.fittings.z<.5||ray.y<-.25){return vec4f(.0);}
  let tag=chimneys[0].strips[0].thermal.w;
  if(!wasSolved(tag)){return vec4f(.0);}
  let axis=chimneys[0].axis.xy;
  let size=chimneys[0].scale.xyz;
  let foot=stackLocal(axis,p-chimneys[0].mouth.xyz);
  let gaze=stackLocal(axis,ray);
  let q=(foot-chimneys[0].box.yzw)*size;
  let d=gaze*size;
  let inv=select(vec3f(-1.),vec3f(1.),d>=vec3f(.0))/max(abs(d),vec3f(.0000001));
  let a=-q*inv;
  let b=(1.-q)*inv;
  let lo=min(a,b);
  let hi=max(a,b);
  let enter=max(.06,max(lo.x,max(lo.y,lo.z)));
  let stop=min(34.,min(hi.x,min(hi.y,hi.z)));
  if(enter>=stop||underCrown(foot,gaze,tag+2.)){return vec4f(.0);}
  let segments=ceil((stop-enter)/(.22+.26*rough));
  let dt=(stop-enter)/segments;
  let weight=dt*chimneys[0].strips[0].pressure.w;
  let slots=f32(textureDimensions(trainLight).z)/64.;
  var sum=vec4f(.0);
  for(var k=.5;k<segments;k+=1.){
    let pos=q+d*(enter+k*dt);
    let density=textureSampleLevel(trainLight,envFilter,steamUV(pos,0u,slots),0.).a;
    if(density<.0001){continue;}
    let uv=angleUV(pos,32.*slots);
    let power=textureSampleLevel(trainLight,envFilter,uv.xyz,1.);
    let direction=textureSampleLevel(trainLight,envFilter,uv.xyw,1.).xyz;
    let lobe=direction/max(.000001,dot(power.rgb,luminance));
    let radiance=power.rgb*(scatterShape(lobe,gaze)/max(.00001,power.a));
    sum+=vec4f(radiance,1.)*((1.-sum.a)*(1.-exp(-weight*density)));
    if(sum.a>.995){break;}
  }
  return sum*vec4f(vec3f(level),min(level,1.));
}
