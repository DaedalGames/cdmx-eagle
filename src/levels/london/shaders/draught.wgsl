// Coal burned by the city before the air bends its path. First solve
// the displacement at this point in the wind. Each band sees a
// different transverse displacement from the same eddy.
@group(1) @binding(15) var coalAge:texture_3d<f32>;
@group(1) @binding(16) var coalMotion:texture_3d<f32>;
fn depositedExtent(p:vec3f,along:f32)->f32{
  let edge=min(p.xz-coalOrigin.xz,coalOrigin.xz+coalSpan.xz-p.xz);
  let dist=min(along-coalEnds.x,coalEnds.y-along);
  return smoothstep(coalFeather.x,coalFeather.y,min(min(edge.x,edge.y),dist));
}
fn airborneCurl(x:vec3f)->vec3f{
  let uvw=x+.5/vec3f(textureDimensions(coalMotion));
  return (textureSampleLevel(coalMotion,windFilter,uvw,0.).xyz*255.-128.)/30.;
}
fn domesticSmoke(p:vec3f,clock:f32)->f32{
  let q=p-coalWind*clock;
  let side=4.6*airborneCurl(q/vec3f(61.,43.,61.)).x;
  let up=2.3*airborneCurl(q/vec3f(57.,41.,57.)).z;
  let curl=.45*airborneCurl(q/vec3f(17.,13.,17.)).y;
  let lift=.4*airborneCurl(q/vec3f(15.,12.,15.)).x;
  let clot=.85*airborneCurl(q/vec3f(38.,26.,38.)).y+.55*airborneCurl(q/vec3f(12.,10.,12.)).z;
  let slow=(coalSide*side+vec3f(0.,up,0.))/coalSpan;
  let fast=(coalSide*curl+vec3f(0.,lift,0.))/coalSpan;
  let base=(p-coalOrigin)/coalSpan;
  let u=coalKnots/45.;
  let v=min(vec4f(1.),coalKnots/7.);
  // gusts must not wrap an edge into a neighbouring district
  let guard=.5/vec3f(textureDimensions(coalAge));
  let a=textureSampleLevel(coalAge,windFilter,clamp(base+slow*u.x+fast*v.x,guard,1.-guard),0.).x;
  let b=textureSampleLevel(coalAge,windFilter,clamp(base+slow*u.y+fast*v.y,guard,1.-guard),0.).y;
  let c=textureSampleLevel(coalAge,windFilter,clamp(base+slow*u.z+fast*v.z,guard,1.-guard),0.).z;
  let d=textureSampleLevel(coalAge,windFilter,clamp(base+slow*u.w+fast*v.w,guard,1.-guard),0.).w;
  let code=vec4f(a,b,c,d);
  let concentration=dot(code/max(1.-code,vec4f(.00392)),vec4f(coalPitch));
  // Preserve mean concentration as the small end of the spectrum is
  // filtered out. The calibration integrates the trilinear sampler.
  return coalGain*concentration*exp(clot-.51);
}

// Keep the points of integration in the City as the eye moves. With
// view-space steps the bird can displace a whole sample in two frames.
// A ray through a stationary point keeps sampling its neighbourhood,
// including the partial cells at both ends of a depth interval.
fn flueIntegral(ray:vec3f,origin:vec3f,phase:f32,clock:f32,start:f32,span:f32,
  saved:ptr<function,vec2f>)->f32{
  let pitch=max(2.4,span/6.);
  let first= -fract((start+phase)/pitch)*pitch;
  let count=min(7u,u32(ceil((span-first)/pitch)));
  var memo=*saved;
  var total=.0;
  for(var k=0u;k<count;k++){
    let x=first+f32(k)*pitch;
    let distanceM=start+x+.5*pitch;
    let weight=min(span,x+pitch)-max(.0,x);
    if(abs(distanceM-memo.x)>.0005){
      memo=vec2f(distanceM,domesticSmoke(origin+ray*distanceM,clock));
    }
    total+=memo.y*weight;
  }
  *saved=memo;
  return total/span;
}
