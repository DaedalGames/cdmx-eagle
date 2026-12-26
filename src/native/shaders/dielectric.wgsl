// Directional albedo of the visible microsurfaces. The white-furnace
// integral lives in zw of the light grid filled by integrateInterface.
fn lightResponse(view:f32,rough:f32)->vec2f{
  let p=32.*saturate(vec2f(sqrt(view),rough));
  let at=min(vec2u(p),vec2u(31u));
  let delta=p-vec2f(at);
  let j=at.y*33u+at.x;
  return mix(mix(oil[j].zw,oil[j+1u].zw,delta.x),
             mix(oil[j+33u].zw,oil[j+34u].zw,delta.x),delta.y);
}
fn furnace(view:f32,rough:f32,ior:f32)->vec2f{
  let coefficients=lightResponse(view,rough);
  let once=interfaceReflection(vec3f(ior),coefficients).x;
  let lost=1.-coefficients.x-coefficients.y;
  let average=ior+(1.-ior)/21.;
  let extra=once*lost*average/max(.01,1.-lost*average);
  return vec2f(once,extra);
}
