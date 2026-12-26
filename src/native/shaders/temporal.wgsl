// Accumulate in a luminance/chroma basis with compressed highlight range.
// A hot water sample or sun glint cannot dominate the next several frames.
fn perceptual(c:vec3f)->vec3f{
  let q=sqrt(clamp(c,vec3f(0.),vec3f(historyCeiling())));
  return vec3f(dot(q,vec3f(.25,.5,.25)),(q.r-q.b)*.5,dot(q,vec3f(-.25,.5,-.25)));
}
fn energy(c:vec3f)->vec3f{
  let q=max(vec3f(0.),vec3f(c.x+c.y-c.z,c.x+c.z,c.x-c.y-c.z));
  return q*q;
}
// The sign bit of resolved range is the eagle mask. Keeping it with
// the colour uses no extra attachment, texture slot or storage buffer.
// At a crossing the sky may be 10 km away but a hand, reed or sail
// can be a few millimetres from a primary. Depth alone cannot tell
// which surface we are following. Never interpolate across that split.
struct HistorySample { light:vec3f, depth:f32, support:f32 }
fn interpolateHistory(uv:vec2f,bird:bool,z:f32)->HistorySample{
  // Five-tap, normalised Catmull-Rom reconstruction (suppress corners).
  let size=f.screen.xy;
  let p=uv*size;
  let base=floor(p-.5)+.5;
  let f1=p-base;
  let depths=textureGather(3,prior,linearSampler,uv);
  let same=(depths<vec4f(0.))==vec4<bool>(bird);
  let gap=abs(abs(depths)-z)/max(.115,z);
  // When an edge is passing over a surface with the same material
  // classification, an interpolated depth can fall between both layers.
  // Test the four actual contributors before taking any negative lobes.
  if(!all(same)||any(gap>vec4f(.043))){
    if(!any(same)){return HistorySample(vec3f(0.),0.,0.);}
    // Gather order is lower left, lower right, upper right, upper left.
    let a=vec4f(1.-f1.x,f1.x,f1.x,1.-f1.x);
    let b=vec4f(f1.y,f1.y,1.-f1.y,1.-f1.y);
    let valid=1.-smoothstep(vec4f(.018),vec4f(.073),gap);
    let w=select(vec4f(0.),a*b*valid,same);
    let total=dot(w,vec4f(1.));
    if(total<.031){return HistorySample(vec3f(0.),0.,0.);}
    let last=vec2i(size)-1;
    let origin=vec2i(floor(base));
    var rgb=textureLoad(prior,clamp(origin+vec2i(0,1),vec2i(0),last),0).rgb*w.x;
    rgb+=textureLoad(prior,clamp(origin+vec2i(1),vec2i(0),last),0).rgb*w.y;
    rgb+=textureLoad(prior,clamp(origin+vec2i(1,0),vec2i(0),last),0).rgb*w.z;
    rgb+=textureLoad(prior,clamp(origin,vec2i(0),last),0).rgb*w.w;
    return HistorySample(rgb/total,dot(abs(depths),w)/total,sqrt(total));
  }
  // A slightly steeper interpolant for subpixel pans. Limit the result
  // in perceptual space below, before it can become another sample.
  let tension=select(.699,.566,bird);
  let w0=-tension*f1*(1.-f1)*(1.-f1);
  let w1=1.+f1*f1*(tension-3.+(2.-tension)*f1);
  let w2=f1*(tension+f1*((3.-2.*tension)+(tension-2.)*f1));
  let w3=-tension*f1*f1*(1.-f1);
  let w12=w1+w2;
  let center=(base+w2/w12)/size;
  let left=(base-1.)/size;let right=(base+2.)/size;
  let sharp=textureSampleLevel(prior,linearSampler,center,0.);
  var sum=sharp.rgb*(w12.x*w12.y);
  sum+=textureSampleLevel(prior,linearSampler,vec2f(left.x,center.y),0.).rgb*(w0.x*w12.y);
  sum+=textureSampleLevel(prior,linearSampler,vec2f(right.x,center.y),0.).rgb*(w3.x*w12.y);
  sum+=textureSampleLevel(prior,linearSampler,vec2f(center.x,left.y),0.).rgb*(w12.x*w0.y);
  sum+=textureSampleLevel(prior,linearSampler,vec2f(center.x,right.y),0.).rgb*(w12.x*w3.y);
  return HistorySample(sum/(w12.y+w12.x-w12.x*w12.y),abs(sharp.a),1.);
}
// A pixel on a silhouette may see the near layer on one exposure and
// the far layer on the next. Track the near layer's own velocity through
// both. Use the coverage in the previous film even at a partial sample,
// but only when that exact foreground surface still projects onto it.
// Never extend motion or colour across the bird, or past the waterline.
struct Boundary{
  rgb:vec3f,trust:f32,extent:f32
}
fn boundaryHistory(pos:vec2i,uv:vec2f,z:f32,flow:vec4f)->Boundary{
  let last=vec2i(f.screen.xy)-1;
  let diag=array<vec2i,4>(vec2i(-1,-1),vec2i(1,-1),vec2i(1,1),vec2i(-1,1));
  var nearest=z;
  var farthest=z;
  var address=pos;
  for(var j=0u;j<4u;j++){
    let q=clamp(pos+diag[j],vec2i(0),last);
    let depth=viewDepth(textureLoad(mainDepth,q,0));
    address=select(address,q,depth<nearest);
    nearest=min(nearest,depth);
    farthest=max(farthest,depth);
  }
  let discontinuity=smoothstep(.02,.102,(farthest-nearest)/max(.24,nearest));
  if(discontinuity<=.0){return Boundary(vec3f(.0),.0,.0);}
  let moving=textureLoad(motion,address,0);
  if(abs(moving.w-.0625)<.003||moving.w>.72||moving.z<=.031){
    return Boundary(vec3f(.0),.0,.0);
  }
  let p=uv+moving.xy+f.jitter.xy;
  if(any(abs(p-.5)>vec2f(.499))){return Boundary(vec3f(.0),.0,discontinuity);}
  let depth=textureGather(3,prior,linearSampler,p);
  if(any(depth<vec4f(.0))){return Boundary(vec3f(.0),.0,.0);}
  let rel=abs(depth-moving.z)/max(moving.z,.14);
  let range=min(min(rel.x,rel.y),min(rel.z,rel.w));
  let present=1.-smoothstep(.006,.048,range);
  let front=1.-smoothstep(.01,.047,abs(nearest-z)/max(.14,z));
  let span=length((flow.xy-moving.xy)*f.screen.xy);
  // Coverage of a newly uncovered surface should not be inherited
  // from its foreground. Preserve full coverage on the front layer.
  let crossed=smoothstep(.28,2.41,span);
  let agreement=mix(.799-.337*crossed,1.,front);
  let rgb=textureSampleLevel(prior,linearSampler,p,0.).rgb;
  let travel=length((moving.xy+f.jitter.xy)*f.screen.xy);
  let weight=present*agreement*discontinuity*(1.-.214*smoothstep(13.,67.,travel));
  return Boundary(rgb,weight,discontinuity);
}

// Measure the nearest and farthest layers before combining exposures.
// Depth is camera-space range along the optical axis in metres. Motion
// supplies UV displacement, previous axial depth and a coverage class.
// The level computes the visible radiance for this pixel and the linear
// transform to apply to neighbouring samples in the same footprint.
fn reconstructFilm(pos:vec2i,coords:vec2f,depth:f32,vector:vec4f,hdr:vec3f,
                   scale:vec3f,offsetLight:vec3f,retention:f32,crossing:f32)->vec4f{
  let feather=abs(vector.w-.0625)<.003;
  let center=perceptual(hdr);
  let tagged=select(1.,-1.,feather)*min(depth,10000.);
  let uv=coords+vector.xy+f.jitter.xy;
  let outside=any(abs(uv-.5)>vec2f(.4998));
  let validUV=!outside&&retention>.01&&vector.z>0.;
  var h=HistorySample(vec3f(0.),0.,0.);
  if(validUV){h=interpolateHistory(uv,feather,vector.z);}
  var boundary=Boundary(vec3f(.0),.0,.0);
  if(!feather&&vector.w<.7&&validUV){
    boundary=boundaryHistory(pos,coords,depth,vector);
    let strength=boundary.trust;
    h.light=mix(h.light,boundary.rgb,strength);
    h.depth=mix(h.depth,vector.z,strength);
    h.support=mix(h.support,1.,strength);
  }
  let edge=boundary.extent;
  let movingEdge=edge*smoothstep(1.52,12.,length(vector.xy*f.screen.xy));
  let foreground=edge*(1.-smoothstep(.32,.61,vector.w));

  // The frame sample is displaced by the projection jitter. For a new
  // surface or a fast pan, reconstruct the neighbourhood at the output
  // pixel centre. Use a *bounded* filter, especially across the wing and
  // the one-pixel gaps between feathers. Preserve a lone glint without
  // letting it dominate the statistics of all eight of its neighbours.
  let offset=f.jitter.zw*f.screen.xy;
  let vel=length((vector.xy+f.jitter.xy)*f.screen.xy);
  let rapid=smoothstep(1.4,17.3,vel);
  let pan=smoothstep(.217,3.3,vel);
  let spray=vector.w>.725;
  var moment1=vec3f(0.);var moment2=vec3f(0.);
  var tilt=vec2f(0.);
  var lo=center;var hi=center;
  var loAxis=center;var hiAxis=center;
  var lit=vec3f(0.);var mass=.0;
  var footprintY=vec2f(0.);
  // The same vane covers many more pixels in a close orbit than on the
  // wide chase lens. Integrate the unresolved barbs only within that web.
  let vaneWidth=depth/max(1.,f.optic.x);
  let webSupport=mix(.567,.264,smoothstep(.0028,.013,vaneWidth));
  for(var y=-1;y<=1;y++){for(var x=-1;x<=1;x++){
    let at=clamp(pos+vec2i(x,y),vec2i(0),vec2i(f.screen.xy)-1);
    var c=perceptual(textureLoad(source,at,0).rgb*scale+offsetLight);
    if(x==0&&y==0){c=center;}
    let distance=vec2f(f32(x),f32(y))-offset;
    // Broaden only where the lens covers two depth layers. Integrate
    // unresolved subpixel colour before reprojecting into display space.
    // Resolve coverage near a silhouette with its own sampling
    // footprint. Do not smear a pole into a neighbouring face when
    // a pan separates their angular velocities.
    let support=select(mix(.758,.383+.019*movingEdge,edge),webSupport,isolateVanes&&feather);
    let d2=dot(distance,distance);
    let w=saturate(1.-support*d2);
    var overlap=1.;
    if(isolateVanes&&feather&&(x!=0||y!=0)){
      let other=textureLoad(motion,at,0);
      let reach=max(.016,9.7*vaneWidth);
      let sameSheet=1.-smoothstep(.37*reach,reach,abs(other.z-vector.z));
      let shift=length((other.xy-vector.xy)*f.screen.xy);
      overlap=select(.0,sameSheet*(1.-smoothstep(.81,3.74,shift)),abs(other.w-.0625)<.003);
      // Do not allow sky or ironwork behind a primary to widen its
      // temporal clipping bounds. Retain the actual silhouette.
      c=mix(center,c,overlap);
    }else if(foreground>.01&&w>.001&&(x!=0||y!=0)){
      let other=viewDepth(textureLoad(mainDepth,at,0));
      let gap=abs(depth-other)/max(.12,min(depth,other));
      let separate=smoothstep(.016,.139,gap);
      // Keep a narrow foreground thread over the background it
      // crosses. Its own projection now defines the sample centre.
      let span=separate*smoothstep(.112,1.562,d2);
      overlap=1.-foreground*span*(.243+.167*movingEdge);
    }
    let energyWeight=overlap*w*w/(1.+.433*max(.0,c.x-.7));
    lit+=c*energyWeight;mass+=energyWeight;
    footprintY+=energyWeight*vec2f(c.x*c.x,c.x);
    tilt+=vec2f(f32(x),f32(y))*c.x;
    moment1+=c;
    moment2+=c*c;
    lo=min(lo,c);hi=max(hi,c);
    if(x*y==0){loAxis=min(loAxis,c);hiAxis=max(hiAxis,c);}
  }}
  // The sensor integrates radiance, while a square-root average
  // of subpixels produces black seams around bright objects. Recover
  // the missing second moment up to a single stop of local contrast.
  let moment=footprintY/max(.001,mass);
  let power=max(.0,moment.x-moment.y*moment.y);
  let coverage=select(mix(.0,.726,foreground),.438,isolateVanes&&feather);
  let compensated=min(.136*moment.y+.008,sqrt(moment.y*moment.y+power)-moment.y);
  let filtered=lit/max(.001,mass)+vec3f(compensated*coverage,0.,0.);
  let mean=moment1/9.;
  let dev=sqrt(max(vec3f(0.),moment2/9.-mean*mean));
  let raw=perceptual(h.light);
  let disparity=abs(h.depth-vector.z)/max(.115,vector.z);
  let valid=1.-smoothstep(.008,select(.051,.034,feather),disparity);
  let confidence=max(h.support*mix(.17,1.,valid),boundary.trust);
  let thin=smoothstep(.051,.183,vector.w)*(1.-smoothstep(.21,.75,vector.w));
  // Preserve as much contrast as possible while cutting off excursions
  // outside of the current luminance/chroma box. Clip along a ray back
  // to the current colour so skin, bright cloth and glints keep their hue.
  // Fit the local illumination to a plane in the sensor. On a
  // three-by-three footprint each slope is its signed moment / 6,
  // and explains 2/3 of the squared slope in the variance. Energy
  // outside this model on a flat surface is mostly unresolved grain
  // and subpixel coverage. A moving edge should converge faster.
  let variance=dev.x*dev.x;
  let qualityOfFit=saturate(dot(tilt,tilt)/(54.*variance+.000031));
  let unresolved=(1.-smoothstep(.127,.722,qualityOfFit))*
      smoothstep(.005,.041,dev.x)*(1.-smoothstep(.03,.43,edge));
  let movingTexture=select(unresolved*confidence*(.13+.87*pan),.0,feather||spray);
  let line=select(smoothstep(.47,.757,qualityOfFit)*confidence,.0,feather||spray);
  let gamma=1.619-.302*pan-.137*rapid+.173*thin+.224*boundary.trust+
     .106*movingEdge+.187*movingTexture-.139*line;
  let band=dev*gamma+vec3f(.0047,.003,.003);
  let lower=max(mix(lo,loAxis,.364)-.005,mean-band);
  let upper=min(mix(hi,hiAxis,.364)+.005,mean+band);
  let anchor=clamp(mix(center,mean,.38),lower,upper);
  let reach=select(anchor-lower,upper-anchor,raw>anchor);
  let shift=abs(raw-anchor)/max(reach,vec3f(.0031));
  let limit=max(1.,max(shift.x,max(shift.y,shift.z)));
  let history=mix(anchor,raw,1./limit);
  let residual=abs(raw.x-mean.x)/(.012+dev.x+.031*boundary.trust);
  let changed=smoothstep(.98,2.39,residual);
  let stable=.909-.036*vector.w;
  let turning=select(.744,.716,feather)+.063*thin;
  let following=mix(stable,turning,.67*pan+.33*rapid);
  let agreement=1.-changed*(.12+.53*rapid);
  // A sample close to the pixel centre is a stronger observation of
  // that pixel than one on its corner. In a pan, centre the incoming
  // samples first so the jitter pattern does not run along a cornice.
  let radius=dot(offset,offset);
  let baseWeight=following+(radius-.161)*.183*pan;
  let integrated=baseWeight+.063*movingTexture*(1.-.83*changed)-.061*line*rapid;
  let alternating=edge*(1.-boundary.trust);
  let influence=clamp(mix(integrated,.747,boundary.trust)-.135*alternating,.52,.93);
  let weight=retention*confidence*agreement*influence*(1.-vector.w*mix(.119,.301,rapid))*(1.-crossing*.906);
  let align=clamp((1.-confidence)*.822+.498*pan+select(.0,.141,spray)+radius*.624,.106,.936);
  let footprint=mix(align,1.,.54*movingTexture);
  let fresh=mix(center,filtered,mix(footprint,.988,edge));
  let combined=mix(fresh,history,weight);
  let meanLight=energy(combined);
  // Sqrt-domain interpolation on a thin high-contrast line can darken
  // it. Restore a fraction of the missing second moment. Restrict the
  // energy correction to areas covered by two surfaces.
  let energySum=mix(energy(fresh),energy(history),weight);
  let flux=max(meanLight,min(energySum,meanLight*1.416+.009));
  return vec4f(mix(meanLight,flux,.609*edge),tagged);
}
