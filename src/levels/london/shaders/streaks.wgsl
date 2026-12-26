// Lights drawn out in the wet street on the Christmas night flight.
// close-work.js calls this in place of streetReturn after dark.
// Rain on worn stone gives a tall, narrow lobe at a low angle. The image
// of a lamp or a window reaches toward the eye and stays narrow from side
// to side, broken by the lean of each stone and by the joints. Standing
// water keeps the image whole.
fn wetStreak(p:vec3f,v:vec3f,n:vec3f,ray:vec3f,d:f32,wet:f32,broad:f32,receiver:vec3f)->vec4f{
  let still=smoothstep(.31,.97,wet);
  let grade=f.bank.x+dot(p.xz-f.focus.xz,f.bank.yz);
  // The mirror is one plane and the street is not. A long lobe hides an
  // error in height that a puddle would show.
  let slack=1.+d*mix(.058,.012,still);
  let aperture=f.bank.w*(1.-smoothstep(.23,.92,abs(p.y-grade)/slack))*(1.-smoothstep(68.,106.,d));
  if(aperture<.002){return vec4f(.0);}
  // A stone that leans away still shows the part of its lobe that
  // clears the ground.
  let climb=ray.y-dot(ray.xz,f.bank.yz);
  let r=unit(ray+vec3f(.0,max(.0,.026-climb),.0));
  let h0=f.mirror*vec4f(p,1.);
  let dh=f.mirror*vec4f(r,0.);
  if(h0.w<.04||dh.w<.04){return vec4f(.0);}
  var t=.0;
  var range=80.;
  var q=vec2f(.0);
  for(var i=0u;i<5u;i++){
    let h=h0+t*dh;
    q=ndcToUv(h.xy/h.w);
    if(any(abs(q-.5)>vec2f(.499))){return vec4f(.0);}
    range=cartDistance(q);
    let next=(range-h0.w)/dh.w;
    if(next<-.05){return vec4f(.0);}
    t=clamp(next,.0,min(112.,t*2.21+4.85));
  }
  let h=h0+t*dh;
  q=ndcToUv(h.xy/h.w);
  let guard=1.-smoothstep(.435,.495,max(abs(q.x-.5),abs(q.y-.5)));
  let miss=abs(h.w-cartDistance(q));
  let fit=1.-smoothstep(.054+.018*t,.241+.153*t,miss*mix(.45,1.,still));
  let fade=aperture*guard*fit*smoothstep(.13,.53,t)*(1.-smoothstep(82.,124.,range));
  if(fade<.002){return vec4f(.0);}
  let cosine=saturate(dot(n,v));
  let edge=unit(cross(n,v));
  let along=cartAxis(h,cross(r,edge),t);
  let across=cartAxis(h,edge,t);
  let pixels=vec2f(textureDimensions(cartway));
  let cone=mix(.215,.011,still);
  let axis=along*min(cone,41./max(length(along*pixels),.001));
  // Worn stone takes a softer image from fewer samples. lamp-row.wgsl draws
  // the narrow streaks of the lamps there.
  let most=mix(4.,9.,still);
  let reach=1.133*length(axis*pixels);
  let level=clamp(log2(max(max(1.,length(across*pixels)*cone*(.05+.55*cosine)),reach/most)),.0,3.);
  // Take enough samples that the footprints touch at this level.
  let taps=clamp(i32(ceil(reach/exp2(level))),2,i32(most));
  var light=cartColour(q,level*.6);
  var total=1.;
  for(var i=1;i<=taps;i++){
    let x=1.7*f32(i)/f32(taps);
    let w=1./square(1.+1.35*x*x);
    light+=w*(cartColour(q+x*axis,level)+cartColour(q-x*axis,level));
    total+=2.*w;
  }
  light=min(light/total,mix(vec3f(1.1),vec3f(64.),still));
  let front=.0204+.9796*pow5(1.-cosine);
  let balance=vec3f(.648,1.,1.673);
  let old=broad*balance/dot(balance,luminance);
  let coverage=wet*(.756+.244*wet);
  let bank=abs(p.z+113.2-.202*(p.x-233.));
  let lane=smoothstep(184.,214.,p.x)*(1.-smoothstep(327.,388.8,p.x))*(1.-smoothstep(11.24,16.,bank));
  let interpose=light/(1.+lane*max(.0,dot(light,luminance)-.136)*2.86);
  return vec4f(max(-.68*receiver,coverage*(front*interpose-.89*old)),fade);

}
