// A volume is swept from the live stack across the advected centres
// of four seconds of actual exhaust. World-space axes are along,
// transverse and up. Mixture and irradiance use the same coordinates.
struct Strip {
  thermal:vec4f, // transverse and vertical centre, radius, seconds
  pressure:vec4f, // relative charge after valve, headroom, firing, coverage
}
struct Envelope {
  mouth:vec4f, // funnel lip and seed
  axis:vec4f,  // normalized XZ, length and width
  box:vec4f,   // height and local origin
  scale:vec4f, // reciprocals and engine clock
  strips:array<Strip,160>,
}
fn stackWorld(origin:vec3f,axis:vec2f,q:vec3f)->vec3f{
  let xz=q.x*axis+q.y*vec2f(-axis.y,axis.x);
  return origin+vec3f(xz.x,q.z,xz.y);
}
fn stackLocal(axis:vec2f,v:vec3f)->vec3f{
  return vec3f(dot(axis,v.xz),dot(vec2f(-axis.y,axis.x),v.xz),v.y);
}
fn steamUV(q:vec3f,slot:u32,slots:f32)->vec3f{
  // The first and last depth slices must never filter into the next
  // engine when positions are sorted for the mirrored view.
  return vec3f(q.xy,(clamp(q.z,.5/64.,63.5/64.)+f32(slot))/slots);
}

// The solved exhaust cycle marks the first strip with a negative age.
fn wasSolved(age:f32)->bool{return age<-.5;}

// Normalised positions for energy and direction. A guard half cell
// at either end prevents filtering into the neighbouring range.
fn angleUV(q:vec3f,depth:f32)->vec4f{
  let z=clamp(q.z*32.,.5,31.5);
  return vec4f(q.xy,z/depth,(z+32.)/depth);
}
fn scatterShape(axis:vec3f,d:vec3f)->f32{
  let g2=dot(axis,axis);
  let a=max(.025,1.+g2-2.*dot(axis,d));
  return (1.-g2)*inverseSqrt(a*a*a);
}
