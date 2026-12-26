@group(1) @binding(6) var dispersing:texture_3d<f32>;
@group(1) @binding(7) var<storage,read> bodies:array<Envelope>;
@group(1) @binding(9) var spindrift:texture_3d<f32>;

// Project the complete volume. Clipping corners to the near plane
// permits the eagle to fly inside the exhaust and steer back out.
fn stockBounds(slot:u32,uv:vec2f)->vec4f{
  let axis=bodies[slot].axis.xy;
  let box=bodies[slot].box.yzw;
  let size=1./bodies[slot].scale.xyz;
  var lo=vec2f(1.);
  var hi=vec2f(-1.);
  var front=-1.;
  for(var j=0u;j<8u;j++){
    let bits=vec3u(j&1u,(j>>1u)&1u,j>>2u);
    let world=stackWorld(bodies[slot].mouth.xyz,axis,box+vec3f(bits)*size);
    let h=f.clip*vec4f(world,1.);
    let ndc=h.xy/max(.0005,h.w);
    lo=min(lo,ndc);
    hi=max(hi,ndc);
    front=max(front,h.w);
  }
  lo=max(lo,vec2f(-1.));
  hi=min(hi,vec2f(1.));
  if(front<=f.optic.y||any(lo>=hi)){return vec4f(-2.,-2.,0.,1.);}
  return vec4f(mix(lo,hi,uv),.5,1.);
}
// Resolve the curls lost between neighbouring cells of the light field.
// The moving envelope supplies the instant and centre of each discharge.
// Follow that air with the same clock in both the eye and the river view.
// A plume that has left the lip must drift free of the advancing boiler.
fn whorl(slot:u32,q:vec3f,size:vec3f)->vec4f{
  let u=clamp(q.x*160.-.5,0.,158.999);
  let i=u32(u);
  let parcelAt=mix(bodies[slot].strips[i].thermal,bodies[slot].strips[i+1u].thermal,fract(u));
  let age=parcelAt.w;
  let spread=parcelAt.z;
  let lifted=q.yz/size.yz+bodies[slot].box.zw-parcelAt.xy;
  let radial=lifted*inverseSqrt(.37+.82*spread);
  let r=length(radial);
  let time=bodies[slot].scale.w-age;
  let spiral=vec3f(time*8.92+bodies[slot].mouth.w-.37*r,
                   radial+vec2f(.371,-.298)*age);
  let rolls=vortex(spiral*1.732);
  let tips=vortex(spiral.zxy*3.614+rolls.xyw*1.713+age*.285);
  let drops=vortex(spiral.yxz*7.492+tips.zwx*.897+rolls.xyz*1.671-age*.553);
  let grasp=smoothstep(.003,.266,age)*(1.-smoothstep(2.957,3.668,age));
  let drift=(rolls.xyz*.43+tips.wzy*.196+drops.yxz*.066)*(.24+.76*grasp);
  let drying=.97*tips.x+.638*rolls.w+.579*drops.w;
  return vec4f(drift,drying);
}
// Later engines use the procedural wakes and their own discharge clock.
fn folded(slot:u32,q:vec3f,size:vec3f,slots:f32,close:f32,coarse:vec4f)->vec4f{
  if(close<=.001){return coarse;}
  let turn=whorl(slot,q,size);
  let atFine=steamUV(q+turn.xyz*size,slot,slots);
  let edge=textureSampleLevel(dispersing,opticsFilter,atFine,0.);
  let cell=mix(coarse,edge,.859*close);
  let mist=1.-smoothstep(.131,1.23,cell.a);
  // Remove water from the margins and keep dense turbulent cores.
  // The scalar modulates extinction and scattering together.
  let froth=saturate(.531+turn.w*1.691);
  let weight=.18+1.721*froth;
  let resolve=mix(1.,weight,close*(.452+.548*mist));
  return cell*resolve;
}
// Recover the rolling edges of the measured water field below its
// sixteen-centimetre pressure pitch. The first axis follows expelled
// steam rather than the boiler. The other two follow its rise. Turning
// eight full revolutions moves the texture by exactly (12,3,-4) tiles.
// The same weight applies to radiance and extinction. The cell-averaged
// pressure still determines shadowing and the solve for multiple scatter.
fn fineDischarge(m:vec3f,q:vec3f,slot:u32,size:vec3f,slots:f32,crank:f32,gain:f32,base:vec4f)->vec4f{
  let x=max(.0,m.x);
  let lift=5.375*x/(8.42+x);
  let point=vec3f(.28481557,.07120389,-.09493852)*(m.x-crank)
            +vec3f(-.07483442,.29933767,.0)*m.y
            +vec3f(.09210390,.02302597,.29358117)*(m.z-lift);
  let turn=textureSampleLevel(spindrift,eddyFilter,point,0.);
  let slip=(turn.xyz-.5)*.814;
  let edge=textureSampleLevel(dispersing,opticsFilter,steamUV(q+slip*size,slot,slots),0.);
  let age=smoothstep(.16,1.23,max(m.z,m.x));
  let strength=gain*age*(1.-.614*smoothstep(.16,1.95,base.a));
  return mix(base,edge,strength*.834)*(1.+.998*strength*(3.50*turn.w-1.));
}
fn develop(slot:u32,uv:vec2f,rd:vec3f,scene:f32,opacity:f32,jitter:f32)->vec4f{
  var reach=vec2f(65000.,0.);
  return traverse(slot,uv,rd,scene,opacity,jitter,&reach);
}
// Intersect the ray with the swept bounds of the two wheel positions.
// Use these only to omit known empty taps on the original lattice.
fn stopAtPlanes(origin:vec4f,slope:vec4f,lo:vec4f,hi:vec4f)->vec2f{
  let inv=select(vec4f(-1.),vec4f(1.),slope>=vec4f(.0))/max(abs(slope),vec4f(.0000001));
  let a=(lo-origin)*inv;
  let b=(hi-origin)*inv;
  let near=min(a,b);
  let far=max(a,b);
  return vec2f(max(max(near.x,near.y),max(near.z,near.w)),min(min(far.x,far.y),min(far.z,far.w)));
}
fn roofPlanes(p:vec3f)->vec4f{return vec4f(p,p.z-.18*p.x);}
fn sidePlanes(p:vec3f)->vec4f{return p.zzyy+p.x*vec4f(-.43,-.82,-.14,.14);}
fn sweptInterval(slot:u32,q:vec3f,d:vec3f)->vec2f{
  let grid=vec3f(192.,56.,64.);
  let p=q*grid;
  let m=d*grid;
  let a=stopAtPlanes(roofPlanes(p),roofPlanes(m),bodies[slot].strips[1].thermal,bodies[slot].strips[2].thermal);
  let b=stopAtPlanes(sidePlanes(p),sidePlanes(m),bodies[slot].strips[1].pressure,bodies[slot].strips[2].pressure);
  return vec2f(max(a.x,b.x),min(a.y,b.y));
}
fn traverse(slot:u32,uv:vec2f,rd:vec3f,scene:f32,opacity:f32,jitter:f32,reach:ptr<function,vec2f>)->vec4f{
  let axis=bodies[slot].axis.xy;
  let size=bodies[slot].scale.xyz;
  let eye=stackLocal(axis,f.eye.xyz-bodies[slot].mouth.xyz);
  let q=(eye-bodies[slot].box.yzw)*size;
  let along=stackLocal(axis,rd);
  let d=along*size;
  let inv=select(vec3f(-1.),vec3f(1.),d>=vec3f(0.))/max(abs(d),vec3f(.0000001));
  let a=(.0-q)*inv;
  let b=(1.-q)*inv;
  let lo=min(a,b);
  let hi=max(a,b);
  let enter=max(.0,max(lo.x,max(lo.y,lo.z)));
  let exit=min(scene,min(hi.x,min(hi.y,hi.z)));
  if(enter>=exit){return vec4f(.0);}
  let slots=f32(textureDimensions(dispersing).z)/64.;
  let close=1.-smoothstep(17.,44.,enter);
  let wheel=bodies[slot].strips[0].thermal;
  let solved=wasSolved(wheel.w);
  let crank=(wheel.x+wheel.y)*.3291603703;
  let rolls=solved||bodies[slot].axis.w>11.5;
  let rate=(mix(8.2,4.32,smoothstep(26.,82.,enter))+close*2.8)*select(1.,.45,rolls);
  let ordinary=clamp((exit-enter)*rate,4.,145.);
  // Integrate every thin interval equally. Previously an empty first
  // probe suppressed up to seven more at the turbulent rim and a dense
  // one was taken to cover the next twenty centimetres. Concentrate
  // work where the solver adds detail below the 16 cm cell width.
  let count=u32(ceil(select(ordinary,(exit-enter)*mix(6.,17.,close),solved)));
  let step=(exit-enter)/f32(count);
  let phase=select(.267+.466*jitter,jitter,rolls);
  let offset=enter+step*select(phase,.38+.24*jitter,solved);
  var lum=vec3f(0.);
  var seen=.0;
  var remain=1.;
  var skim=false;var back=false;
  var j=0u;
  var stop=count;
  if(solved){
    let gate=sweptInterval(slot,q,d);
    if(max(enter,gate.x)>=min(exit,gate.y)){return vec4f(.0);}
    let limits=clamp((gate-offset)/step+vec2f(-1.,2.),vec2f(0.),vec2f(f32(count)));
    j=u32(limits.x);
    stop=u32(limits.y);
  }
  while(j<stop){
    let t=offset+step*f32(j);
    let sampleQ=q+d*t;
    let at=steamUV(sampleQ,slot,slots);
    var cell=textureSampleLevel(dispersing,opticsFilter,at,0.);
    if(cell.a<.0005){
      skim=!solved&&rolls&&!back&&j+2u<count;
      back=false;
      j+=select(1u,2u,skim);
      continue;
    }
    if(skim){skim=false;back=true;j--;continue;}
    back=false;j++;
    if(!solved){
      cell=folded(slot,sampleQ,size,slots,close,cell);
    }else if(yardCount>0u&&close>.001){
      cell=fineDischarge(eye+along*t,sampleQ,slot,size,slots,crank,close,cell);
    }
    if(cell.a<.00005){continue;}
    *reach=vec2f(min((*reach).x,t),t+step);
    let fall=step*cell.a*opacity;
    let light=(1.-exp(-fall))*remain;
    lum+=cell.rgb*(light/cell.a);
    seen+=light*t;
    remain-=light;
    if(remain<select(.003,.01,rolls)){break;}
  }
  let alpha=1.-remain;
  if(alpha<.0009){return vec4f(.0);}
  return vec4f(throughAir(lum/alpha,uv,seen/alpha),select(alpha,1.,rolls&&remain<.01));
}
