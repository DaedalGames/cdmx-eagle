// The first slice is an integral along every moon ray, at deck height.
// Other slices begin one whole texel later. Keep the samples away from
// the guard slice as the camera rises into the lower reaches of the rain.
@group(1) @binding(14) var scudMass:texture_3d<f32>;
@group(1) @binding(15) var scudSampler:sampler;
fn beamAtDeck(uv:vec2f)->vec4f{
  let tap=textureSampleLevel(scudMass,scudSampler,vec3f(uv,.5/scudDepth),.0).rg;
  return vec4f(tap*tap,.0,1.);
}
// Radiance from a solid cloud, integrated once over the hemisphere
// around the optical centre. Reuse it on the Thames and every receiver.
// No jitter in screen space. Trilinear points are shared between eyes.
@fragment fn bankExposure(v:Screen)->@location(0) vec4f{
  let theta=TAU*(v.uv.x-.5);
  let phi=.5*PI*v.uv.y;
  let d=vec3f(cos(phi)*cos(theta),sin(phi),cos(phi)*sin(theta));
  let mu=clamp(dot(d,f.sun.xyz),-1.,1.);
  // At very low elevation the inversion hides the distant underside.
  // Ease into its tangent, instead of wrapping several miles of bank.
  let slope=sqrt(square(d.y)+.0051*(1.-smoothstep(.02,.312,d.y)));
  let origin=f.focus.xyz;
  let bottom=max(scudBase,origin.y);
  let thickness=scudBase+scudSpan-bottom;
  if(thickness<=.0){return vec4f(.0,.0,.0,1.);}
  let drift=origin.xz-f.eye.w*scudVelocity;
  let massXZ=drift+d.xz*((bottom-origin.y)/slope);
  let horizontal=massXZ/scudVolume+.5;
  let vertical=1.+(bottom-scudBase)*(scudDepth-1.)/scudSpan;
  let start=vec3f(horizontal,vertical/scudDepth);
  let span=vec3f(d.xz*(thickness/(scudVolume*slope)),(1.-1./scudDepth)*(thickness/scudSpan));
  // Smaller steps into the weather and longer steps out of it. The
  // low fragments occlude the moonlit bank from a shallow viewpoint.
  let shallow=1.-smoothstep(.079,.337,d.y);
  let count=i32(round(select(15.+23.*shallow,11.+11.*shallow,f.focus.w<.5)));
  let dt=1./f32(count);
  let rayDepth=scudDensity*thickness/slope;
  let ramp=.417*(1.-smoothstep(.031,.46,slope));
  // Resolve a narrower edge than the stored eight metre cells. A shear
  // rising to the top of the cloud stretches the tails of the small
  // vertical curls. Use the same wind velocity as the direct column.
  let basePoint=vec3f(massXZ,bottom);
  let direction=vec3f(d.xz/slope,1.);
  let warp=vec3f(.81,.81,1.04)/64.;
  var light=.0;
  var rim=.0;
  var opacity=.0;
  var shade=.0;
  var near=.0;
  for(var j=0;j<count;j++){
    let t=f32(j+1)*dt;
    let far=t*(1.-ramp+ramp*t);
    let h=.5*(near+far);
    let p=start+h*span;
    let point=basePoint+direction*(h*thickness);
    let curl=textureSampleLevel(mixing,windFilter,point*warp*.052,.0)-.5;
    let shift=vec3f(16./scudVolume,16./scudVolume,8./scudSpan)*curl.xyz;
    let uv=vec3f(p.xy+shift.xy,max(1.5/scudDepth,p.z+shift.z));
    let tap=textureSampleLevel(scudMass,scudSampler,uv,.0).xy;
    let m=tap*tap;
    let mass=max(.0,m.x+curl.a*min(.388,3.19*m.x)*.774);
    let loss=1.-exp(-mass*rayDepth*(far-near));
    let w=(1.-opacity)*loss;
    light+=w*m.y;
    rim+=w*m.y*m.y;
    shade+=w*(1.-h);
    opacity+=w;
    near=far;
    if(opacity>.997){break;}
  }
  let range=min(1381.,max(37.,243.-origin.y)/slope);
  let below=streetFlux(origin.xz+d.xz*range,256.);
  let closer=streetFlux(origin.xz+d.xz*min(range*.68,562.),237.);
  let urban=.66*below+.34*closer;
  let street=urban/(.676+urban);
  let warm=vec3f(.0221,.0061,.00147)*street*shade*(1.-.97*d.y);
  let far=exp2(-3.4*(1.-mu));
  let nearMoon=exp2(-21.7*(1.-mu));
  let silver=exp2(-204.*(1.-mu));
  let down=vec3f(.00118,.00237,.0054)*(.42*opacity+.71*shade);
  let blue=vec3f(.011,.0245,.054)*light*(.33+.484*far);
  let lining=vec3f(.026,.033,.059)*rim*(.27+.51*far+.84*nearMoon+4.38*silver);
  return vec4f(warm+down+blue+lining,1.-opacity);
}
