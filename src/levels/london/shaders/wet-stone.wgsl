// Perspective-correct local returns on setts, timber and wet slate.
// The emissive, opaque and glazed layers are complete before this trace.
// Reject taps that cross a nearer moving object or the sky line.
@group(1) @binding(9) var cartway:texture_2d<f32>;
@group(1) @binding(10) var cartDepth:texture_depth_2d;

fn cartDistance(at:vec2f)->f32{
  let size=textureDimensions(cartDepth);
  let pixel=clamp(vec2i(at*vec2f(size)),vec2i(0),vec2i(size)-1);
  return viewDepth(textureLoad(cartDepth,pixel,0));
}
// night-steam. The globe of an arc is far smaller than the lobe of a wet brick, so one tap that lands on it may not stand for the
// whole lobe: single bricks flashed white. At night nothing but the arcs is both cold and this bright. Their light on the brick is
// summed in stationLight. With the beams off, and so by day, this does nothing.
fn arcTap(c:vec3f,peak:f32)->f32{return select(0.,.9*(peak-4.),f.booking.z>0.&&c.z>c.x&&peak>4.);}
fn cartColour(at:vec2f,level:f32)->vec3f{
  let value=textureSampleLevel(cartway,linearSampler,clamp(at,vec2f(.007),vec2f(.993)),level).rgb;
  let peak=max(value.x,max(value.y,value.z));
  return value/(1.+.048*max(.0,peak-.7)+arcTap(value,peak)); // night-steam
}
fn cartAxis(h:vec4f,tangent:vec3f,t:f32)->vec2f{
  let change=f.mirror*vec4f(tangent,0.);
  return vec2f(.5,-.5)*(change.xy-(h.xy/h.w)*change.w)*(t/h.w);
}
// Reproject the reflected ray in the oblique camera. Its origin can be
// a raised kerb or a low joint. Retain the measured intersection rather
// than sliding the reflected wall across all those different surfaces.
fn streetReturn(p:vec3f,v:vec3f,n:vec3f,r:vec3f,d:f32,wet:f32,broad:f32,receiver:vec3f)->vec4f{
  let grade=f.bank.x+dot(p.xz-f.focus.xz,f.bank.yz);
  let rise=abs(p.y-grade);
  let aperture=f.bank.w*(1.-smoothstep(.23,.92,rise))*(1.-smoothstep(36.,68.,d));
  if(aperture<.002||r.y-dot(r.xz,f.bank.yz)<.009){return vec4f(.0);}
  let h0=f.mirror*vec4f(p,1.);
  let dh=f.mirror*vec4f(r,0.);
  if(h0.w<.04||dh.w<.04){return vec4f(.0);}
  var t=.0;
  var range=80.;
  var q=vec2f(.0);
  // A near miss brackets a foreground silhouette. Work in linear
  // depths and never sample the other side of the field of view.
  for(var i=0u;i<5u;i++){
    let h=h0+t*dh;
    q=ndcToUv(h.xy/h.w);
    if(any(abs(q-.5)>vec2f(.499))){return vec4f(.0);}
    range=cartDistance(q);
    let next=(range-h0.w)/dh.w;
    if(next<-.05){return vec4f(.0);}
    t=clamp(next,.0,min(97.,t*2.21+4.85));
  }
  let h=h0+t*dh;
  q=ndcToUv(h.xy/h.w);
  let guard=1.-smoothstep(.435,.495,max(abs(q.x-.5),abs(q.y-.5)));
  let offset=abs(h.w-cartDistance(q));
  let fit=1.-smoothstep(.054+.018*t,.241+.153*t,offset);
  let fade=aperture*guard*fit*smoothstep(.13,.53,t)*(1.-smoothstep(68.,107.,range));
  if(fade<.002){return vec4f(.0);}
  let cosine=saturate(dot(n,v));
  let edge=unit(cross(n,v));
  let along=cartAxis(h,cross(r,edge),t);
  let across=cartAxis(h,edge,t);
  let cone=mix(.143,.021,wet*wet);
  let pixels=vec2f(textureDimensions(cartway));
  let step=along*min(cone,17./max(length(along*pixels),.001));
  let level=clamp(log2(max(1.,length(across*pixels)*cone*(.147+.546*cosine))),.0,3.);
  // The core tracks a legible sign or a sash bar while the rough wings
  // extend a gas flame along the plane of incidence. Adjacent mip
  // levels integrate the lateral spread without a screen-aligned blur.
  let middle=cartColour(q,level*.47);
  let near=cartColour(q+.48*step,level)+cartColour(q-.48*step,level);
  let far=cartColour(q+1.44*step,level+.81)+cartColour(q-1.44*step,level+.81);
  let light=.346*middle+.216*near+.111*far;
  let front=.0204+.9796*pow5(1.-cosine);
  let balance=mix(vec3f(.967,1.,1.094),vec3f(.648,1.,1.673),f.hearth.x);
  let old=broad*balance/dot(balance,luminance);
  let coverage=wet*(.756+.244*wet);
  return vec4f(max(-.68*receiver,coverage*(front*light-.89*old)),fade);
}
fn pavingLobe(uv:vec2f,reference:f32,centre:vec3f)->vec3f{
  let at=clamp(uv,vec2f(.001),vec2f(.999));
  let depth=viewDepth(textureLoad(mainDepth,vec2i(at*f.screen.xy),0));
  let gap=abs(depth-reference)/(.321+reference*.183);
  let w=1.-smoothstep(.41,1.74,gap);
  let sample=textureSampleLevel(source,linearSampler,at,0.).rgb;
  // A flame can be many stops above its dim surround. Keep its energy
  // through the cone integration. Only roll off a hot unresolved core.
  let peak=max(sample.r,max(sample.g,sample.b));
  return mix(centre,sample/(1.+.046*max(.0,peak-.674)+arcTap(sample,peak)),w); // night-steam
}
// Differential of the actual perspective projection at the hit. A cone
// rotated in world space follows a bank without rotating the reflection
// relative to the lamp. Small slopes spread much further along the
// incidence plane than across it at low viewing angles.
fn returnAxis(h:vec4f,direction:vec3f,range:f32)->vec2f{
  let change=f.clip*vec4f(direction,0.);
  let offset=change.xy-(h.xy/h.w)*change.w;
  return vec2f(.5,-.5)*offset*(range/h.w);
}
fn pavementLight(uv:vec2f,key:f32,z:f32,d:f32,substitute:f32,receiver:vec3f)->vec3f{
  if(key>-.125||d>77.){return vec3f(0.);}
  let curved=key>-.25;
  let upright=key>-.5;
  let pane=upright&&!curved;
  let coating=pack2x16float(vec2f(-key,0.))-0x3800u;
  let encoded=select(coating,coating&1023u,upright);
  var wet=select(f32((encoded>>11u)&7u)/7.,.927,upright);
  var broadY=max(.0,-substitute);
  var up=.0;
  if(curved){
    let shape=pack2x16float(vec2f(broadY,0.))-0x0400u;
    if(shape>=28672u){return vec3f(.0);}
    wet=f32((shape>>12u)+1u)/7.;
    up=1.5*(f32(shape&255u)/255.-.5);
    broadY=exp2(f32((shape>>8u)&15u)-16.);
  }
  if(wet<.07){return vec3f(0.);}
  var n=vec3f(.0,1.,.0);
  if(upright){
    let angle=f32(encoded&1023u)*(TAU/1024.);
    let radius=sqrt(1.-up*up);
    n=vec3f(cos(angle)*radius,up,sin(angle)*radius);
  }else{
    let data=pack2x16float(vec2f(broadY,.0))-0x0400u;
    if(data>=30720u){return vec3f(.0);}
    let pitch=(encoded&1024u)!=0u;
    let bits=select(3u,4u,pitch);
    let mask=(1u<<bits)-1u;
    let x=((encoded&31u)<<bits)|(data&mask);
    let y=(((encoded>>5u)&31u)<<bits)|((data>>bits)&mask);
    let span=(32u<<bits)-2u;
    let slope=(vec2f(vec2u(x,y))/f32(span)-.5)*select(.304,2.54,pitch);
    n=unit(vec3f(slope.x,1.,slope.y));
    let stops=f32(data>>(2u*bits))/select(24.,6.,pitch);
    broadY=(exp2(stops)-1.)/65536.;
  }
  let p=projectBack(uv,z);
  let v=unit(f.eye.xyz-p);
  let r=reflect(-v,n);
  if(dot(n,v)<.008){return vec3f(0.);}
  var street=vec4f(.0);
  if(!upright&&f.bank.w>.0&&d<68.){
    street=streetReturn(p,v,n,r,d,wet,broadY,receiver);
    if(street.w>.998){return street.rgb;}
  }
  if(!upright&&r.y<.017){return street.rgb*street.w;}
  let h0=f.clip*vec4f(p+n*(.031+d*.0008),1.);
  let dh=f.clip*vec4f(r,0.);
  var t=.163;
  var before=.0;
  for(var i=0u;i<16u;i++){
    let h=h0+t*dh;
    if(h.w<=f.optic.y){break;}
    let at=ndcToUv(h.xy/h.w);
    if(any(abs(at-.5)>vec2f(.498))){break;}
    let hit=viewDepth(textureLoad(mainDepth,vec2i(at*f.screen.xy),0));
    if(h.w>hit){
      // Bisect the last segment. A near silhouette which never approaches
      // the ray is an occluder, never an image painted onto the road.
      var t0=before;var t1=t;var q=at;var excess=h.w-hit;
      for(var j=0u;j<4u;j++){
        let mid=(t0+t1)*.5;
        let a=h0+mid*dh;
        let st=ndcToUv(a.xy/a.w);
        let gap=a.w-viewDepth(textureLoad(mainDepth,vec2i(st*f.screen.xy),0));
        if(gap>.0){t1=mid;q=st;excess=gap;}else{t0=mid;}
      }
      let range=max(abs(q.x-.5),abs(q.y-.5));
      let coverage=(1.-smoothstep(.404,.497,range))*(1.-smoothstep(.034+.013*t1,.224+.09*t1,excess));
      let confidence=coverage*(1.-smoothstep(36.,77.,d))*(1.-smoothstep(23.,54.,t1));
      if(confidence<.002||textureLoad(source,vec2i(q*f.screen.xy),0).a<-.5){break;}
      // Integrate the narrow core and the rough wings of the wet layer.
      // The reflected area grows with depth. The lateral width includes
      // the increase in apparent roughness along the grazing sightline.
      let h=h0+t1*dh;
      let tangent=cross(n,v);
      let normalView=saturate(dot(n,v));
      let seed=select(vec3f(1.,.0,.0),vec3f(.0,1.,.0),upright);
      let crossAxis=unit(select(tangent,cross(n,seed),dot(tangent,tangent)<.00001));
      let along=returnAxis(h,cross(r,crossAxis),t1);
      let across=returnAxis(h,crossAxis,t1)*(.169+.831*normalView);
      let sizePx=length(along*f.screen.xy);
      let core=min(select(mix(.148,.027,wet),.021,pane),23./max(sizePx,.01));
      let rim=min(select(mix(.279,.092,wet),.067,pane),42./max(sizePx,.01));
      let a=core*along;let b=core*across;
      let c=along*rim;let u=across*rim;
      let j=.707107*(c+u);let k=.707107*(c-u);
      let depth=viewDepth(textureLoad(mainDepth,vec2i(q*f.screen.xy),0));
      let middle=pavingLobe(q,depth,vec3f(0.));
      let near=(pavingLobe(q-a,depth,middle)+pavingLobe(q+a,depth,middle)+
                pavingLobe(q-b,depth,middle)+pavingLobe(q+b,depth,middle))*.25;
      let far=(pavingLobe(q-u,depth,middle)+pavingLobe(q+u,depth,middle)+
               pavingLobe(q-c,depth,middle)+pavingLobe(q+c,depth,middle)+
               pavingLobe(q-j,depth,middle)+pavingLobe(q+j,depth,middle)+
               pavingLobe(q-k,depth,middle)+pavingLobe(q+k,depth,middle))*.125;
      let light=mix(.061*middle+.409*near+.53*far,.263*middle+.507*near+.23*far,wet);
      // Replace only the covered cone. Dark masonry removes a fraction
      // of the sky, while a lit opening is allowed to add warm radiance.
      // Diffuse and lamp components have already been evaluated upstream.
      let f0=select(.0204,.061,pane);
      let fresnel=f0+(1.-f0)*pow5(1.-normalView);
      let mask=wet*(.73+.27*wet);
      let balance=mix(vec3f(.967,1.,1.094),vec3f(.648,1.,1.673),f.hearth.x);
      let old=broadY*balance/dot(balance,luminance);
      let correction=mask*(light*fresnel-.818*old);
      return mix(max(-.63*receiver,correction)*confidence,street.rgb,street.w);
    }
    before=t;t=t*1.402+.094;
  }
  return street.rgb*street.w;
}
