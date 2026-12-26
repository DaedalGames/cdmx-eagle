// Brockie arcs. All positions are in the survey frame. Direct, reflected,
// airborne and transmitted paths share the SAME visibility query. Sector
// boundaries are outside the support of the first and last lamps omitted.
fn arcSpan(p:vec3f)->vec2u{
  let local=p.xz-vec2f(160.,-144.);
  if(all(local>=vec2f(0.))&&all(local<vec2f(gasShape)*8.)&&p.y<30.&&f.fittings.w>.0){
    let cell=vec2u(local*.125);
    let idx=cell.x+cell.y*gasShape.x;
    let ab=f.gasLots[idx>>2u][idx&3u];
    return vec2u(ab&255u,ab>>8u);
  }
  if(f.fittings.x+f.booking.x==0.||p.y>54.){return vec2u(0u);}
  let d=p.xz-vec2f(426.304,179.737);
  let s=dot(d,vec2f(.30517,-.95230));
  let t=dot(d,vec2f(-.95230,-.30517));
  if(s< -16.||s>346.||abs(t)>80.){return vec2u(0u);}
  if(s>279.&&f.booking.x>0.){
    return vec2u(select(8u,10u,f.fittings.x==0.),streetStart);
  }
  if(f.fittings.x==0.){return vec2u(0u);}
  if(s<27.){return vec2u(0u,1u);}
  if(s<58.){return vec2u(0u,2u);}
  if(s<98.){return vec2u(u32(s>78.),4u);}
  if(s<119.){return vec2u(1u,5u);}
  if(s<132.){return vec2u(1u,7u);}
  if(s<174.){return vec2u(2u,7u);}
  if(s<208.){return vec2u(3u,8u);}
  if(s<241.){return vec2u(5u,9u);}
  return vec2u(select(7u,8u,s>279.),10u);
}
// The five lamps outside share the gas atlas, not its address range.
// Append them only in the goods lane and the part of the shed they can
// reach. Keep all original slot indices for the shop and booking lights.
fn shedSpan(p:vec3f)->vec3u{
  let classic=arcSpan(p);
  if(yardCount==0u||classic.x==classic.y||f.fittings.x<=0.||p.x<440.||p.y>54.){
    return vec3u(classic,classic.y);
  }
  let a=p.xz-vec2f(426.304,179.737);
  let s=dot(a,vec2f(.30517,-.95230));
  let t=dot(a,vec2f(-.95230,-.30517));
  let outside=s<84.||s>236.||t>14.||t< -78.;
  return vec3u(classic.x,classic.y+select(yardCount,0u,outside),classic.y);
}
fn shedSlot(k:u32,span:vec3u)->u32{
  return select(k,yardStart+k-span.z,k>=span.z);
}
// Squares 0..9 hold the pendant lights. The eye uses 10. The lane is
// in 11..15. Every shadow receiver reads the same exhaust moments.
fn smokeCoord(i:u32,cell:vec2f)->vec2f{
  let k=select(i,11u+i-yardStart,i>=yardStart);
  return (cell+vec2f(vec2u(k&3u,k>>2u)))*.25;
}
// Shed fittings share the measured reflector profile used by the
// working steam. The game camera and the lamp each have their own
// field of view. Invert the lamp projection to measure the angle at
// the source. A fade in projected radius cuts very different fractions
// of the beam from a broad shade and a narrow one.
fn inShed(i:u32)->bool{
  return (i>=4u&&i<10u)||i>=yardStart;
}
fn reflector(i:u32,cosine:f32)->f32{
  let lens=transpose(f.arc[i].clip)[0].xyz;
  let x=dot(lens,lens);
  let lip=sqrt(x/(1.+x));
  return smoothstep(lip,mix(lip,1.,select(.49,.425,i>=yardStart)),cosine);
}
fn shadeOpening(i:u32,r2:f32,w:f32,near:f32,d:f32)->f32{
  let neck=smoothstep(near,near+.26,w);
  if(inShed(i)){
    return neck*reflector(i,w/d)*(1.-smoothstep(.92,.972,r2));
  }
  return neck*(1.-smoothstep(.361,.972,r2));
}
// Inverse square falloff handles dimming with distance. Only fade the
// last part of the shadow frustum to keep its end out of view.
fn arcRange(i:u32,d2:f32)->f32{
  let x=d2*f.arc[i].energy.w;
  if(inShed(i)){return 1.-smoothstep(.75,1.,x);}
  return square(1.-square(x));
}
// The two exposed carbons behind the gable have no directional shade.
fn arcCrater(i:u32,down:f32)->f32{
  if(i!=2u&&i!=3u){return 1.;}
  let upper=smoothstep(.047,.695,down);
  let lower=1.-.43*smoothstep(.766,1.,down);
  return .159+1.144*upper*lower;
}
// For the two lights behind the river gable, the hard shadow and
// the projected source footprint live in one of the two otherwise
// unused lower quadrants of the last static square. Decode before
// interpolation so a fractional sample never crosses a packed field.
fn screenProbe(field:texture_depth_2d_array,xy:vec2i,z:f32)->vec2f{
  let sample=u32(textureLoad(field,xy,7,0)*16777216.);
  return vec2f(step(z,f32(sample>>8u)/65535.),f32(sample&255u)/255.);
}
fn screenTransmission(field:texture_depth_2d_array,uv:vec2f,z:f32,p:vec3f,light:vec3f)->f32{
  let t=uv*f.fittings.y-.5;
  let k=vec2i(floor(t));
  let a=fract(t);
  let ab=mix(screenProbe(field,k,z),screenProbe(field,k+vec2i(1,0),z),a.x);
  let cd=mix(screenProbe(field,k+vec2i(0,1),z),screenProbe(field,k+vec2i(1,1),z),a.x);
  let pair=mix(ab,cd,a.y);
  // As the receiver touches the gable the shadow closes to a point.
  // The arc itself remains visible through the milky surrounding globe.
  let axis=vec2f(.30517,-.95230);
  let normal=axis+.0198*vec2f(axis.y,-axis.x);
  let gap=110.43-.0198*4.364-dot(p.xz-vec2f(426.304,179.737),normal);
  let spread=(gap-.49)/max(.5,dot(light.xz-p.xz,normal));
  return mix(pair.x,pair.y,.812*smoothstep(.0,.78,spread));
}
// Two angular scales. A motionless pinhole projection holds the fine
// lattice while entrance, piston rods, coaches and individual moving
// vanes are rasterised into a coarser square on every flight step.
fn arcClear(p:vec3f,i:u32,cell:vec2f,z:f32,w:f32,field:texture_depth_2d_array,tap:sampler_comparison)->f32{
  let staticUV=(cell+vec2f(vec2u(i&1u,(i>>1u)&1u)))*.5;
  let live=(cell+vec2f(vec2u(i&3u,i>>2u)))*.25;
  let delta=.61/(f.fittings.y*w);
  var wall=textureSampleCompareLevel(field,tap,staticUV,5+i32(i>>2u),z-delta);
  let train=textureSampleCompareLevel(field,tap,live,8,z-delta*3.3);
  if(f.booking.y>.0&&(i==2u||i==3u)&&wall*train>.0){
    wall*=screenTransmission(field,staticUV,z-delta,p,f.arc[i].pos.xyz);
  }
  return wall*train;
}
fn smallShadow(i:u32,cell:vec2f,z:f32,w:f32,field:texture_depth_2d_array,tap:sampler_comparison)->f32{
  let j=i-10u;
  let panel=(cell+vec2f(vec2u(j&3u,(j>>2u)&3u)))*.25;
  let liveUV=(cell+vec2f(vec2u(j&7u,(j>>3u)&7u)))*.125;
  let safe=1.37/(f.fittings.y*w);
  let fabric=textureSampleCompareLevel(field,tap,panel,9+i32(j>>4u),z-safe);
  let group=textureSampleCompareLevel(field,tap,liveUV,gasMovement+i32(j>>6u),z-safe*2.64);
  return fabric*group;
}
fn arcDirect(p:vec3f,n:vec3f,i:u32,field:texture_depth_2d_array,tap:sampler_comparison)->vec3f{
  let u=f.arc[i].pos.xyz-p;
  let d2=dot(u,u);
  if(d2>=f.arc[i].pos.w){return vec3f(0.);}
  let dist=sqrt(d2+.000001);
  let gas=i>=10u;
  let shift=clamp(dist*(select(1.81,3.8,gas)/f.fittings.y),.007,.062);
  let h=f.arc[i].clip*vec4f(p+n*shift,1.);
  let near=select(.55,.297,gas);
  if(h.w<=near){return vec3f(0.);}
  let q=h.xyz/h.w;
  let r2=dot(q.xy,q.xy);
  if(r2>.972){return vec3f(0.);}
  let hood=shadeOpening(i,r2,h.w,near,dist);
  let edge=arcRange(i,d2);
  let cell=ndcToUv(q.xy);
  if(gas){
    let seen=smallShadow(i,cell,q.z,h.w,field,tap);
    let town=select(f.booking.x,f.fittings.w,i>=streetStart);
    let source=select(town,yardTransmission*f.fittings.x,i>=yardStart);
    return f.arc[i].energy.rgb*(source*seen*hood*edge/(d2+.227));
  }
  let clear=arcClear(p,i,cell,q.z,h.w,field,tap);
  let gain=f.fittings.x*clear*hood*edge*arcCrater(i,u.y/dist)/(d2+.292);
  return f.arc[i].energy.rgb*gain;
}
fn arcPower(p:vec3f,n:vec3f,i:u32,field:texture_depth_2d_array,tap:sampler_comparison,air:texture_2d_array<f32>)->vec3f{
  let direct=arcDirect(p,n,i,field,tap);
  if((i>=10u&&i<yardStart)||f.fittings.z+f.booking.z<.5||direct.r<.00014){return direct;} // night-steam: booking.z, smoke at the lamp
  let h=f.arc[i].clip*vec4f(p,1.);
  let cell=ndcToUv(h.xy/max(.55,h.w));
  let uv=smokeCoord(i,cell);
  let mass=textureSampleLevel(air,envFilter,uv,2,0.).xyz;
  if(mass.x<=.001){return direct;}
  let mean=mass.y/mass.x;
  let radius=1.928*sqrt(.047+max(.0,mass.z/mass.x-mean*mean));
  let ahead=smoothstep(mean-radius,mean+radius,distance(p,f.arc[i].pos.xyz));
  // Allow for forward and multiple scattering. Most light is lost
  // in a dense column, but the receiver is still lit by the room.
  return direct*(.062+.938*exp(-vec3f(.869,.917,.984)*mass.x*ahead));
}
// A broad droplet phase plus the much narrower forward lobe on the
// damped, backlit side of the suspended mist.
fn arcAerosol(p:vec3f,ray:vec3f,field:texture_depth_2d_array,tap:sampler_comparison,air:texture_2d_array<f32>)->vec3f{
  let span=arcSpan(p);
  var radiance=vec3f(0.);
  for(var i=span.x;i<span.y;i++){
    let flux=arcPower(p,vec3f(0.),i,field,tap,air);
    if(flux.r<=.0){continue;}
    let cosTheta=dot(unit(f.arc[i].pos.xyz-p),ray);
    let den=max(.04,1.5184-1.44*cosTheta);
    let forward=.038325*inverseSqrt(den*den*den);
    radiance+=flux*(.031+.114*pow5(saturate(cosTheta))+.714*forward);
  }
  return radiance;
}
