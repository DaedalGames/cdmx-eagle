@group(1) @binding(0) var inputImage:texture_2d<f32>;
@group(1) @binding(1) var flowMap:texture_2d<f32>;
@group(1) @binding(2) var lensSampler:sampler;
@group(1) @binding(3) var flux:texture_2d<f32>;
@group(1) @binding(4) var drizzle:texture_2d<f32>;
fn lightAt(uv:vec2f)->vec3f{return textureSampleLevel(inputImage,lensSampler,uv,0.).rgb;}
@fragment fn finish(v:Screen)->@location(0) vec4f{
  let uv=v.uv;let p=vec2i(v.h.xy);
  let vel=textureLoad(flowMap,p,0);
  let speed=vel.xy+f.jitter.xy;let dist=length(speed*f.screen.xy);
  // A camera facing away from the low sun sees a much dimmer
  // dome. Weight incident light at the optical axis, over a broad
  // field, to keep small highlights and passing masts off the meter.
  let axis=vec3f(f.clip[0].w,f.clip[1].w,f.clip[2].w);
  let away=1.-smoothstep(-.583,.74,dot(axis,f.sun.xyz));
  let highAir=smoothstep(19.,61.,f.eye.y);
  let room=(1.-f.hearth.x)*(1.-.516*f.weather.y);
  let exposure=f.params.x*exp2((.212+.206*highAir)*away*room);
  let step=1./f.screen.xy;
  let centre=lightAt(uv);
  let low=(lightAt(uv+vec2f(step.x,0.))+lightAt(uv-vec2f(step.x,0.))+lightAt(uv+vec2f(0.,step.y))+lightAt(uv-vec2f(0.,step.y)))*.25;
  let sharp=select(select(f.post.y,-.023,abs(vel.w-.0625)<.003),-.169,vel.w>.72);
  let halo=min(centre+.047,low)*.12;
  var color=max(vec3f(0.),centre+sharp*clamp(centre-low,-halo,halo));
  if(f.lens.w>.5&&dist>.84){
    let displacement=speed*f.post.z*mix(1.,.746,f.hearth.x)*min(1.,18./max(.01,dist));
    color=color*.38+(lightAt(uv+displacement)+lightAt(uv-displacement))*.122+(lightAt(uv-displacement*.48)+lightAt(uv+displacement*.48))*.188;
  }
  let span=(uv-.5)*vec2f(1.58,1.);
  let vig=1.-.269*f.lens.y*dot(span,span);
  let rain=textureLoad(drizzle,p,0);
  let signal=(lensFlux(uv,color)*(1.-rain.a)+rain.rgb)*exposure*vig;
  // Roll off both layers near the black point together. Higher sky values,
  // gaslit panes and the white solar core retain the original film shoulder.
  let y=dot(signal,luminance);
  let streetLift=mix(.458,.624,f.weather.y);
  let toe=mix(.772+.228*smoothstep(.045,.496,y),mix(streetLift,1.,smoothstep(.003,.119,y)),f.hearth.x);
  // Leave middle grey fixed. Roll the broad white shoulders of clouds and
  // the glints reflected from the river through the same logarithmic curve.
  // All channels share the gain, so the warm winter sun stays warm.
  let toeEnd=.682;
  let over=max(.0,y-toeEnd);
  let shoulder=(toeEnd+log(1.+.531*over)/.531)/max(toeEnd,y);
  let density=pow(max(.036,y/.238),.123*(1.-f.hearth.x)*(1.-.769*f.weather.y));
  let negativeExposure=signal*toe*mix(shoulder,1.,f.hearth.x)*mix(density,1.,smoothstep(.47,1.61,y));
  let res=mix(daylightResponse(negativeExposure),chromaticResponse(negativeExposure),.358);
  let grain=(ig(v.h.xy+modf(f.sun.w*.3543).fract)-.5)*.0025;
  let display=1.055*pow(max(res,vec3f(.0031308)),vec3f(.4166667))-.055;
  return vec4f(clamp(select(res*12.92,display,res>vec3f(.0031308))+grain,vec3f(0.),vec3f(1.)),1.);
}
