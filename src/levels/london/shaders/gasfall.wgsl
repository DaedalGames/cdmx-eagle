// One traced field for the air, the smoke and the walls: how much gaslight and
// window light crosses a point over the streets, how much of the gas is going
// up, and the coal smoke that hangs there. See gasfall.js.
struct Gasfall {
  gas:f32,
  window:f32,
  smoke:f32,
  rise:f32,
  ward:f32,
}
const gasColour=vec3f(1.51,.692,.263);
// Smoke and wet air return the light of many fires, mixed over many bounces.
// It is paler than any one flame and never pink against the cold sky.
const hazeGas=vec3f(1.27,.80,.41);
const paneColour=vec3f(1.51,.668,.236);
// One texture binding with three independent survey boxes. Callers
// clamp to the outer cell centre on their own grid before mapping.
fn streetAtlas(uv:vec3f,box:f32)->vec3f{
  return vec3f((uv.x+box)/3.,uv.yz);
}
struct HallLight {
  power:vec3f,
  axis:vec3f,
  cover:f32,
  windows:f32,
}
// Along, above, across in railway metres. Share a ring of probes at
// the haunch of the roof so both halves interpolate up to the joint.
fn shedField(q:vec3f,field:texture_3d<f32>,tap:sampler)->HallLight{
  let v=clamp((q-hallOrigin)/hallStep,vec3f(.0),hallGrid-1.);
  let split=hallPage.y-1.;
  let upper=select(.0,1.,v.y>split);
  let uv=(vec3f(v.z+hallGrid.z*upper,v.y-split*upper,v.x)+.5)/hallPage;
  let a=textureSampleLevel(field,tap,streetAtlas(uv,1.),1.);
  let b=textureSampleLevel(field,tap,streetAtlas(uv,2.),1.);
  let t=a.rgb*a.rgb;
  return HallLight(hallProjection.y*t/max(vec3f(.005),1.-t),(b.rgb*255.-128.)/126.,a.a,b.a);
}
struct ParishField {
  sky:vec4f,
  lamp:vec4f,
  held:f32,
}
// Directional irradiance fitted at the receiving face. The displacement
// is part of the basis used offline, not a shadow-bias in world space.
fn parishLight(p:vec3f,face:vec3f,field:texture_3d<f32>,tap:sampler)->ParishField{
  let q=(p+parishShift*face-parishOrigin)/parishStep;
  let edge=min(q,parishSize-q);
  let weight=smoothstep(.25,5.5,min(edge.x,edge.z))*(1.-smoothstep(parishSize.y-2.,parishSize.y,q.y));
  let address=clamp(q,vec3f(.5),parishSize-.5)/parishSize;
  let sky=textureSampleLevel(field,tap,streetAtlas(address,1.),0.);
  let lamp=textureSampleLevel(field,tap,streetAtlas(address,2.),0.);
  let base=vec4f(vec3f(128./255.),0.);
  let raw=vec4f(vec3f(1./.494),1.);
  return ParishField((sky-base)*raw*parishSky,(lamp-base)*raw,weight);
}
// The Lambertian projection was solved before quantisation. A
// filtered sample still retains the direction for a new normal or
// for a glancing reflection in the film of water on that surface.
fn parishWick(q:vec4f,n:vec3f)->f32{
  let k=saturate(.5*(q.w+dot(q.xyz,n)));
  let t=k*k;
  return parishScale*t/max(.0078125,1.-t);
}
fn parishSkyline(q:vec4f,n:vec3f)->f32{
  return max(.0,.5*q.w+dot(q.xyz,n));
}
// The wards between the cathedral and the river, in metres along and across
// the line that joins them. x is one inside and fades before the quay, the
// churchyard and the parishes on either hand.
fn wardGround(p:vec2f)->f32{
  let q=p-vec2f(-25.05,-421.1);
  let along=dot(q,vec2f(.430,.903));
  let side=dot(q,vec2f(-.903,.430));
  let breadth=abs(side);
  // The wharves west of the dock belong to the wards down to the water.
  let wharf=112.*smoothstep(14.,54.,side)*(1.-smoothstep(130.,210.,side));
  return smoothstep(8.,72.,along)*(1.-smoothstep(330.,414.,along-wharf))*(1.-smoothstep(250.,470.,breadth));
}
// The survey records what the parish paid for. Photographs of lit streets hold
// about nine times that against a winter sky, from shops, stalls and open doors.
// Matched in Cycles, proofs/study/Lamplit: six times there, where every bounce
// between the walls is traced, and nine here, where they are not.
const wardGas=9.;
// The smoke that lies over the wards takes its share of the sky before the sky
// can reach a roof or a wall beneath it. One in the open, less under the pall.
// The wind off the water keeps it from the last rows of warehouses.
fn underPall(p:vec3f)->f32{
  let along=dot(p.xz-vec2f(-25.05,-421.1),vec2f(.430,.903));
  return 1.-.54*wardGround(p.xz)*(1.-smoothstep(34.,74.,p.y))*(1.-.62*smoothstep(236.,392.,along));
}
fn gasfall(p:vec3f,field:texture_3d<f32>,tap:sampler)->Gasfall{
  let uv=(p-gasfallLow)/gasfallSpan;
  if(any(uv.xz<=vec2f(0.))||any(uv.xz>=vec2f(1.))||uv.y>=1.||uv.y< -.06){return Gasfall(0.,0.,0.,0.,0.);}
  // Let go of the field before its border, never across one cell.
  let border=min(min(uv.x,1.-uv.x)*gasfallSpan.x,min(uv.z,1.-uv.z)*gasfallSpan.z);
  let hold=smoothstep(4.,44.,border)*(1.-smoothstep(.86,.97,uv.y));
  let at=vec3f(min(uv.x,1.-.5/parishSize.x),clamp(uv.y,.03,.97),uv.z);
  let q=textureSampleLevel(field,tap,streetAtlas(at,0.),0.);
  let v=q.rgb*q.rgb;
  let x=hold*gasfallScale*v/max(vec3f(.03),1.-v);
  let ward=wardGround(p.xz);
  return Gasfall(x.r*mix(1.,wardGas,ward),x.g,x.b,2.*q.a-1.004,ward);
}
