const walkCentre=vec3f(-25.05,72.712,-421.10);
fn walkAddress(p:vec3f)->f32{
  let a=p.xz-walkCentre.xz;
  return (atan2(a.y,a.x)+.084)*2.54647908947+15.25;
}
fn jetPosition(i:u32)->vec4f{return cloister[i&15u];}
