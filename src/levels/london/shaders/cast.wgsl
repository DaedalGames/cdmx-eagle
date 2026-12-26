// The same vertex can be answered by two articulated parts. Both matrices
// are pivot-corrected in the exported mesh basis. Blending the transformed
// normals preserves the curved coat as a shoulder or hock bends.
struct Placement {current:mat3x4f,prior:mat3x4f}
@group(0) @binding(10) var<storage,read> poses:array<Placement>;
@group(0) @binding(12) var<storage,read> performances:array<Placement>;
struct CastVertex {now:vec3f,prior:vec3f,normal:vec3f}
fn placement(m:Mesh,id:u32)->Placement{
  if(m.joint.w<0){return performances[id*u32(m.joint.z)+u32(m.joint.y)];}
  return poses[id];
}
fn skinIndex(m:Mesh,id:u32)->u32{
  return id*u32(m.joint.z)+(u32(-1-m.joint.w)>>8u);
}
fn skinWeight(m:Mesh)->f32{
  return f32(u32(-1-m.joint.w)&255u)*(1./255.);
}
fn castNormal(linear:mat3x4f,n:vec3f)->vec3f{
  let x=linear[0].xyz;let y=linear[1].xyz;let z=linear[2].xyz;
  return vec3f(dot(cross(y,z),n),dot(cross(z,x),n),dot(cross(x,y),n));
}
fn castPoint(m:Mesh,id:u32)->CastVertex{
  if(id==0u){return CastVertex(m.p,m.p,m.n.xyz);}
  let p=vec4f(m.p,1.);
  let a=placement(m,id);
  var current=p*a.current;
  var last=p*a.prior;
  var n=castNormal(a.current,m.n.xyz);
  if(m.joint.w< -1){
    let b=performances[skinIndex(m,id)];
    let w=skinWeight(m);
    current=mix(current,p*b.current,w);
    last=mix(last,p*b.prior,w);
    n=unit(mix(unit(n),unit(castNormal(b.current,m.n.xyz)),w));
  }
  return CastVertex(current,last,n);
}
fn castDepth(m:Mesh,id:u32)->vec3f{
  if(id==0u){return m.p;}
  let p=vec4f(m.p,1.);
  var current=p*placement(m,id).current;
  if(m.joint.w< -1){
    current=mix(current,p*performances[skinIndex(m,id)].current,skinWeight(m));
  }
  return current;
}
fn castPigment(m:Mesh)->vec3f{
  let c=m.pigment.rgb;
  if(m.joint.w>=0){return c;}
  return select(c/12.92,pow((c+.055)/1.055,vec3f(2.4)),c>vec3f(.04045));
}
