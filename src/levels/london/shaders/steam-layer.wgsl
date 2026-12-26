// Integrate the moving engine's exhaust to the end of the cloud, independent of
// the solid in front. A wing crossing the smoke changes the stop, never the
// light behind it. The two distances bracket the support of the integral.
struct SteamRay {
  @location(0) radiance:vec4f,
  @location(1) reach:vec2f,
}
@fragment fn steamRay(v:Air)->SteamRay{
  let p=particles[u32(v.footprint)];
  let uv=2.*v.h.xy/f.screen.xy;
  let rd=unit(projectBack(uv,0.)-f.eye.xyz);
  let phase=fract(ig(floor(v.h.xy))+.61803399*(f.sun.w%16.));
  var reach=vec2f(65000.,0.);
  let sample=traverse(u32(p.style.z),uv,rd,65000.,p.p.w,phase,&reach);
  return SteamRay(vec4f(sample.rgb*sample.a,sample.a),reach);
}
@group(2) @binding(12) var steamPlate:texture_2d<f32>;
@group(2) @binding(13) var steamSpan:texture_2d<f32>;
@fragment fn maskedSteam(v:Air)->@location(0) vec4f{
  let uv=v.h.xy/f.screen.xy;
  let depth=textureLoad(front,vec2i(v.h.xy),0);
  let ray=projectBack(uv,depth)-f.eye.xyz;
  let scene=length(ray);
  let st=v.h.xy*(.5/vec2f(textureDimensions(steamPlate)));
  let near=textureGather(0,steamSpan,opticsFilter,st);
  let first=min(min(near.x,near.y),min(near.z,near.w));
  if(scene<first-.26){return vec4f(0.);}
  let far=textureGather(1,steamSpan,opticsFilter,st);
  let last=max(max(far.x,far.y),max(far.z,far.w));
  if(scene>last+.26){
    let c=textureSampleLevel(steamPlate,opticsFilter,st,0.);
    return vec4f(c.rgb/max(c.a,.00001),c.a);
  }
  // The surface cuts the cloud. Trace that ray at the native pixel centre,
  // using the same quadrature, folds, phase and stop rule as the direct path.
  let p=particles[u32(v.footprint)];
  let phase=fract(ig(floor(v.h.xy))+.61803399*(f.sun.w%16.));
  return develop(u32(p.style.z),uv,unit(projectBack(uv,0.)-f.eye.xyz),scene,p.p.w,phase);
}
