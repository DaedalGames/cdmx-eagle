// The three rectangular truss lights are surveyed in the market's frame.
// Use the same air volume for dust, reflected panes and diffuse transfer.
fn hallPoint(p:vec3f)->vec3f{
  let axis=f.arcade[0];
  let d=p.xz-axis.xy;
  return vec3f(dot(d,vec2f(axis.z,-axis.w)),dot(d,-axis.wz)-f.arcade[3].x,p.y);
}
fn hallExtent(q:vec3f)->f32{
  let aisles=f.arcade[1];
  let lantern=f.arcade[2];
  let axial=f.arcade[3];
  let dx=abs(q.x-lantern.x);
  let crown=1.-smoothstep(lantern.w-.27,lantern.w+.27,dx);
  let top=mix(aisles.w,lantern.z,crown);
  let width=.5*(aisles.y-aisles.x)+aisles.z+lantern.w-lantern.y;
  let inside=smoothstep(-.3,.1,min(width-dx,axial.y-abs(q.y)));
  return inside*(1.-smoothstep(top-.33,top+.01,q.z))*smoothstep(3.83,4.43,q.z);
}
fn roomAir(p:vec3f)->f32{
  if(f.arcade[3].z<=0.){return .0;}
  return hallExtent(hallPoint(p))*f.arcade[3].z;
}
// Project the near and far edges of one pane into the cosine hemisphere.
// A separable approximation weights both x and y extents in world metres.
// This avoids the singularity of a point lamp just under a rooflight.
fn courtSpan(d:vec2f,halfSize:vec2f,height:f32)->f32{
  let lo=d-halfSize;let hi=d+halfSize;
  let fraction=.5*(hi*inverseSqrt(hi*hi+height*height)-lo*inverseSqrt(lo*lo+height*height));
  return fraction.x*fraction.y;
}
fn stockfish(p:vec3f,n:vec3f,original:vec3f)->vec3f{
  let axial=f.arcade[3];
  if(axial.z<=0.){return original;}
  let q=hallPoint(p+n*.096);
  let zone=hallExtent(q);
  if(zone<.001){return original;}
  let aisles=f.arcade[1];let lantern=f.arcade[2];
  let axis=f.arcade[0];
  let normal=vec3f(dot(n.xz,vec2f(axis.z,-axis.w)),dot(n.xz,-axis.wz),n.y);
  let under=1.-smoothstep(9.27,9.67,q.z);
  let gallery=(1.-smoothstep(lantern.w-1.2,lantern.w+1.2,abs(q.x-lantern.x)))*under;
  let dz=max(.25,aisles.w-q.z);
  let side=vec2f(aisles.z,axial.y);
  let west=courtSpan(vec2f(q.x-aisles.x,q.y),side,dz);
  let east=courtSpan(vec2f(q.x-aisles.y,q.y),side,dz);
  let oblong=courtSpan(vec2f(q.x-lantern.x,q.y),vec2f(lantern.y,axial.y),max(.25,lantern.z-q.z));
  let middle=oblong*(1.-under)*.32;
  let image=west+east+middle;
  let offset=dot(vec3f(west,east,middle),vec3f(aisles.xy,lantern.x)-q.x);
  let along=-sign(q.y)*max(0.,abs(q.y)-axial.y+dz)*.62;
  let direction=normalize(vec3f(offset/max(.003,image),along,dz));
  let visible=max(.0,.161+.839*dot(normal,direction));
  let beam=visible*image*(1.-.917*gallery);
  // The central stockfish floor blocks light from the clerestory. The
  // side openings continue to illuminate the ceiling and timber below.
  let light=vec3f(.40,.484,.547)*(.846*axial.z*beam);
  // Vertical walls see the bright upper strip nearly edge on. Also
  // integrate the reflected strip from the opposite sloping eave.
  let inward=max(.0,dot(normal.xy,-q.xy+vec2f(lantern.x,0.))/max(2.,length(q.xy-vec2f(lantern.x,0.))));
  let high=smoothstep(6.77,12.911,q.z)*(1.-abs(normal.z));
  let awning=high*(.55+.45*inward)*(.694+.306*normal.x);
  let lining=vec3f(.31,.291,.236)*awning*axial.z;
  let source=.382+.618*smoothstep(5.9,14.49,q.z);
  let returnLight=vec3f(.061,.054,.049)*source*(1.-.44*gallery);
  let night=f.hearth.x;
  let mixed=mix(light+returnLight+lining,original*.82,night);
  return mix(original,mixed,zone);
}
