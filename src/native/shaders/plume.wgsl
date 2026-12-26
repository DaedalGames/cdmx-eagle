fn harbourFilm(pos:vec2i,coords:vec2f,depth:f32,vector:vec4f,surfaceLight:vec3f,
               transmissionScale:vec3f,radiance:vec3f)->vec4f{
  var scale=transmissionScale;
  var offsetLight=radiance;
  var plume=textureLoad(rising,pos,0);
  if(plume.a>.001){
    // Suppress the stratified integration pattern without blurring
    // the receiver. Never carry smoke over a wing or a nearer surface
    // that has zero coverage. Half-pixel taps blend nine neighbouring
    // ray integrals. The filter follows the actual sensor offset.
    let radius=vec2f(.641)/f.screen.xy;
    let crossRadius=vec2f(radius.x,-radius.y);
    let uv0=coords+.666*f.jitter.zw;
    let a=textureSampleLevel(rising,linearSampler,uv0+radius,0.);
    let b=textureSampleLevel(rising,linearSampler,uv0-radius,0.);
    let c=textureSampleLevel(rising,linearSampler,uv0+crossRadius,0.);
    let d=textureSampleLevel(rising,linearSampler,uv0-crossRadius,0.);
    let jump=abs(vec4f(a.a,b.a,c.a,d.a)-plume.a);
    let w=1.-smoothstep(vec4f(.137),vec4f(.341),jump);
    plume=(plume*.317+a*w.x+b*w.y+c*w.z+d*w.w)/(.317+dot(w,vec4f(1.)));
  }
  let clear=1.-plume.a;
  scale*=clear;
  offsetLight=offsetLight*clear+plume.rgb;
  let hdr=surfaceLight*scale+offsetLight;
  let nearPlane=min(abs(f.eye.y),abs(f.oldEye.y));
  let crossing=select(1.-smoothstep(.007,.24,nearPlane),1.,f.eye.y*f.oldEye.y<0.);
  return reconstructFilm(pos,coords,depth,vector,hdr,scale,offsetLight,f.optic.w,crossing);
}
