// Projected winter inversion on the survey grid. Red is open water,
// green is the vertically integrated soot, blue its solar projection at
// 36 m above the river. Alpha carries diffuse spill from fixed lamps.
// The projection only uses level zero. Blue in levels 2–6 integrates
// the skyward exitance of the windows and fixed lamps over 16–256 m.
@group(0) @binding(13) var quays:texture_2d<f32>;
// One advected shower field drives raindrops, wet receivers, spray and
// the short, low curtains of light visible in front of the warehouses.
fn upwindClip(p:vec3f)->vec3f{
  let h=vec4f(p,1.);
  return vec3f(dot(f.oldDive,h),dot(f.survey,h),dot(f.drift,h));
}
fn rainAmount(p:vec3f)->f32{
  let source=p.xz+(.1231527*p.y-f.eye.w)*vec2f(2.48,1.59);
  let band=noise(vec2f(.0037*source.x-.0069*source.y,.0131*source.y+.0038*source.x));
  let gust=noise(source*.0321+vec2f(31.,-78.));
  return .42+.58*smoothstep(.19,.72,.72*band+.28*gust);
}
// Three rows for each metric orthographic projection. Sample the same
// static field on solid stone, smoke and the winter air between them.
fn basinCoord(p:vec3f,k:u32)->vec3f{
  let h=vec4f(p,1.);
  return vec3f(dot(f.boroughs[k],h),dot(f.boroughs[k+1u],h),dot(f.boroughs[k+2u],h));
}
fn basinSun(p:vec3f,field:texture_depth_2d_array,tap:sampler_comparison)->f32{
  let a=basinCoord(p,0u);
  let margin=max(abs(a.x),abs(a.y));
  if(margin>.999||a.z<=.0||a.z>=1.){return 1.;}
  let layer=1+i32(f.hearth.x);
  let t=textureSampleCompareLevel(field,tap,ndcToUv(a.xy),layer,a.z-.000066);
  // Preserve relief across the end of the detailed survey. Fade only
  // where the edge of the actual far projection runs out of casters.
  return mix(t,1.,smoothstep(.857,.999,margin));
}
fn basinRoof(p:vec3f,field:texture_depth_2d_array,tap:sampler_comparison)->f32{
  let a=basinCoord(p,3u);
  let margin=max(abs(a.x),abs(a.y));
  if(margin>.999||a.z<=.0||a.z>=1.){return 1.;}
  let t=textureSampleCompareLevel(field,tap,ndcToUv(a.xy),3,a.z-.00146);
  return mix(t,1.,smoothstep(.883,.999,margin));
}
fn districtSun(p:vec3f,local:vec3f,field:texture_depth_2d_array,tap:sampler_comparison)->f32{
  let margin=max(max(abs(local.x),abs(local.y)),2.*abs(local.z-.5));
  var light=1.;
  if(margin<.994){light=textureSampleCompareLevel(field,tap,ndcToUv(local.xy),0,local.z);}
  if(margin<.671){return light;}
  return mix(light,basinSun(p,field,tap),smoothstep(.671,.994,margin));
}
fn district(xz:vec2f,level:f32)->vec4f{
  let at=(xz-f.probes.xy)*f.probes.zw;
  return textureSampleLevel(quays,envFilter,clamp(at,vec2f(.004),vec2f(.996)),level);
}
// Blue changes meaning below level two. At larger footprints it is
// the upward window and gas flux per square metre, not a colour.
fn streetFlux(xz:vec2f,pitch:f32)->f32{
  let v=district(xz,log2(clamp(.25*pitch,4.,64.))).b;
  return v/(1.237-1.036*v);
}
fn coalLoad(q:f32)->f32{return q/max(.128,1.-q);}
fn outflow(p:vec3f)->f32{
  if(p.y>65.||f.hearth.x>.5){return 1.;}
  let proj=p.xz+(36.-p.y)*f.sun.xz/f.sun.y;
  // Breakup is attached to the column, never the camera. The entire sun
  // ray receives the same advection, including its submerged reflection.
  let q=proj-f.eye.w*vec2f(2.48,1.59);
  let eddy=sin(vec2f(.095*q.x+.035*q.y,.146*q.y-.041*q.x));
  let sheet=district(proj+3.21*eddy,0.).b;
  let mass=coalLoad(sheet)*(.972+.107*eddy.x+.139*eddy.y);
  return exp(-.179*mass*(1.-smoothstep(13.,65.,p.y)));
}
// Differential extinction between the sun and a receiver. The atlas
// carries integral optical depth and the first two depth moments along the
// solar axis. The two-sided estimate matters on a wing above a smoking
// stack. Only a receiver behind the moving plume sees its whole shadow.
fn plumeTransmission(p:vec3f)->f32{
  let axis=(f.shadow[0]*vec4f(p,1.)).xy;
  let edge=max(abs(axis.x),abs(axis.y));
  if(edge>=.997){return 1.;}
  let m=textureSampleLevel(smog,envFilter,ndcToUv(axis),0,0.);
  if(m.x<.002){return 1.;}
  let d=dot(f.focus.xyz-p,f.sun.xyz)/16.;
  let avg=m.y/m.x;
  // The within-section variance gives a lower bound in case cancellation
  // in half-precision moments would otherwise produce a hard shadow.
  let local=max(.000184,m.w/m.x);
  let variance=max(local,m.z/m.x-avg*avg);
  let z=(d-avg)*inverseSqrt(variance);
  let column=smoothstep(-2.,2.,z)*m.x*(1.-smoothstep(.81,.997,edge));
  return exp(-column);
}

// A broken low stratus deck. In addition to the two longer sunlit
// corridors, a ragged break crosses the City west of the Pool. Project
// the same opening on buildings, mist and water, including in free flight.
fn stormWindow(p:vec3f,d:vec3f)->f32{
  let height=max(.0,398.-p.y);
  let wind=vec2f(2.48,1.59)*f.eye.w;
  let spot=p.xz+d.xz*(height/max(.041,d.y))-wind;
  let q=vec2f(spot.x*.0029,dot(spot,vec2f(-.24,1.))*.0043);
  let front=noise(q);
  let billow=noise(q*3.62+vec2f(27.,-13.));
  let lane=q.y+(.68*front+.32*billow-.5)*1.57;
  let seam=min(abs(lane-1.267),abs(lane+.925)*1.12);
  let clear=1.-smoothstep(.089,.557,seam);
  let along=q.x+.493*q.y+.73*(billow-.5);
  let centre=abs(lane-.22-.251*(front-.5));
  let spur=abs(lane+.346+.389*(billow-.5));
  let branch=max(.884*(1.-smoothstep(.077,.415,centre)),.691*(1.-smoothstep(.031,.259,spur)));
  let gap=max(clear,branch*(1.-smoothstep(.395,1.05,abs(along-3.46))));
  return mix(1.,.112+.888*gap,smoothstep(.0,86.,height));
}
// Project the broken high smoke layer onto one common plane perpendicular
// to the sun. Surfaces, water, plumes and intervening air sample the same
// opening regardless of the position or orientation of the viewer.
// Christmas rain. Relative to the low shower the broken scud is driven
// faster eastward. The coordinates belong to the underside at 358 m,
// not the camera. A receiver and an air sample on the same moon ray
// therefore integrate the same column, even across an atlas boundary.
fn scud(spot:vec2f)->f32{
  let xz=spot-vec2f(3.61,2.17)*f.eye.w;
  let q=vec2f(dot(xz,vec2f(.91,.414)),dot(xz,vec2f(-.414,.91)))*
        vec2f(.0031,.00564)+vec2f(6.,-20.);
  let layer=noise(q);
  let billow=noise(q*1.74+vec2f(-q.y,q.x)*1.06+vec2f(.57,17.8));
  let edge=noise(q*vec2f(4.79,3.62)+vec2f(13.1,21.8));
  // Coherent rolls along a passing front. A break is tens of metres
  // across, so a dome, a spire and the houses below need not share
  // its exposure. The high sheet moves with its own measured clock.
  let clear=smoothstep(.32,.711,.511*layer+.321*billow+.168*edge);
  let along=dot(xz,vec2f(.856,.515));
  let phase=(along+96.)*.01639+(layer-.5)*2.16+(billow-.5)*1.37;
  let rolls=.5+.5*cos(phase);
  let gap=smoothstep(.518,.884,.664*rolls+.218*billow+.118*edge);
  let back=.041+.163*clear;
  let direct=back+(1.-back)*gap*smoothstep(.193,.827,clear);
  return direct;
}
fn sheetLayer(p:vec3f)->f32{
  if(f.hearth.x>.5){
    let height=358.-p.y;
    if(height<=.0){return 1.;}
    let point=p.xz+f.sun.xz*(height/f.sun.y);
    return mix(1.,scud(point),smoothstep(.0,67.,height));
  }
  let s=f.sun.xyz;
  let broken=stormWindow(p,s);
  if(p.y>169.){return broken;}
  let d=unit(vec3f(s.z,0.,-s.x));
  let u=cross(d,s);
  let smoke=p-vec3f(2.48,0.,1.59)*f.eye.w;
  let q=(vec2f(dot(smoke,d),dot(smoke,u))+vec2f(21.765,36.822))*.01326;
  let front=noise(q);
  let rolls=noise(vec2f(q.x*2.84+q.y*1.24,q.y*2.84-q.x*1.24)+30.);
  let density=mix(rolls,front,0.715);
  let column=smoothstep(.374,.746,density)*(1.-smoothstep(113.,169.,p.y));
  return broken*exp(-2.23*column);
}

// The weather and smoke coordinates are constant along rays to the
// sun below the inversion. Share their transmission among receivers
// on that ray. The plume moments and geometry shadows stay independent.
fn lightAxes()->mat2x3f{
  let axis=unit(vec3f(f.sun.z,0.,-f.sun.x));
  return mat2x3f(axis,cross(axis,f.sun.xyz));
}
// The cell covers 1, 2 or 3 samples depending on the size chosen at
// startup. A runtime quality change cannot move the projection.
const lightCell=vec2f(1.926,1.042);
const lightSpan=256.*lightCell;
fn lightBase(axes:mat2x3f)->vec2f{
  return floor((f.focus.xyz*axes)/lightCell)*lightCell;
}
fn stormSeason()->bool{
  return f.hearth.x>.5&&((u32(f.booking.w)>>3u)&7u)>=4u;
}
// The first quarter of the shared layer holds light arriving at the
// cloud base. All points on one moon ray address the same texel.
// Coordinates wrap in the cloud deck independently of any camera.
fn transmittedMoon(p:vec3f)->f32{
  let spot=p.xz+f.sun.xz*((scudBase-p.y)/f.sun.y)-scudVelocity*f.eye.w;
  let uv=.5*fract(vec2f(.5)+spot/scudVolume);
  let border=.5/f32(textureDimensions(smog,0).x);
  let q=textureSampleLevel(smog,envFilter,clamp(uv,vec2f(border),vec2f(.5-border)),1,0.).xy;
  let bottom=.019+.935*q.x+.046*q.y;
  return mix(bottom,1.,smoothstep(scudBase,scudBase+scudSpan,p.y));
}
fn highLayer(p:vec3f)->f32{
  if(stormSeason()){return transmittedMoon(p);}
  return sheetLayer(p);
}
fn cloudPath(p:vec3f)->f32{
  if(stormSeason()){return transmittedMoon(p);}
  let axes=lightAxes();
  let uv=.25+(p*axes-lightBase(axes))/(2.*lightSpan);
  let delta=abs((p-f.focus.xyz)*axes)/(2.*lightSpan);
  let margin=max(delta.x,delta.y);
  if(margin>=.247||p.y>=113.){return outflow(p)*highLayer(p);}
  let sky=textureSampleLevel(smog,envFilter,uv,1,0.);
  var value=sky.x;
  if(p.y>13.){value=sky.y*exp(sky.z*(1.-smoothstep(13.,65.,p.y)));}
  // A soft boundary, independent of the integer grid origin, avoids
  // dragging a texel of broken sky along with a fast moving observer.
  let edge=max(smoothstep(.207,.247,margin),smoothstep(102.,113.,p.y));
  if(edge>.0){return mix(value,outflow(p)*highLayer(p),edge);}
  return value;
}
fn solarDimmer(p:vec3f)->f32{return cloudPath(p)*plumeTransmission(p);}
