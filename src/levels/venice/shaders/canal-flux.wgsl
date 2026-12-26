// Exterior sky and reflected sunlight at six signed world normals.
// Every pair of neighbouring slices shares its boundary. Filtering
// premultiplied values lets a probe in open air win over a receiver
// beneath the surveyed roof without pulling black into the plaster.
fn riverSlice(uv:vec2f,d:vec3f,layer:i32)->vec3f{
  let a=textureSampleLevel(surface,bilinear,uv,layer,0.);
  let b=textureSampleLevel(surface,bilinear,uv+vec2f(d.x,0.),layer,0.);
  let sample=mix(a,b,d.z);
  let value=sample.rgb/max(.045,sample.a);
  return value*value;
}
fn riverAxis(uv:vec2f,d:vec3f,layer:i32,axis:f32,gain:vec2f)->vec3f{
  let at=uv+vec2f(.0,2.*axis*d.y);
  return riverSlice(at,d,layer)*gain.x+riverSlice(at+vec2f(.0,d.y),d,layer)*gain.y;
}
fn riverFace(uv:vec2f,d:vec3f,layer:i32,n:vec3f,gain:vec2f)->vec3f{
  let axis=select(vec3f(0.,2.,4.),vec3f(1.,3.,5.),n<vec3f(.0));
  let w=n*n;
  return riverAxis(uv,d,layer,axis.x,gain)*w.x
        +riverAxis(uv,d,layer,axis.y,gain)*w.y
        +riverAxis(uv,d,layer,axis.z,gain)*w.z;
}
// At most one field lookup over the interior of either grid. Only
// the short overlap at the perimeter requires both sets of readings.
struct Reach{
  basis:vec4f, bounds:vec4f, size:vec3f, sun:vec3f, peak:vec2f,
  first:i32, pieces:i32, radius:f32, feather:f32, bias:f32
}
fn riverCoords(p:vec3f,grid:Reach)->vec3f{
  let delta=p.xz-grid.basis.xy;
  if(abs(delta.x)>grid.radius||abs(delta.y)>grid.radius||p.y>grid.bounds.w||p.y<-.46){return vec3f(.0);}
  let q=vec2f(dot(delta,vec2f(grid.basis.z,-grid.basis.w)),dot(delta,grid.basis.wz));
  let extent=vec2f(grid.bounds.x*f32(grid.pieces),grid.bounds.y)*.5;
  let edge=extent-abs(q);
  let weight=smoothstep(0.,grid.feather,min(edge.x,edge.y))*smoothstep(-.46,.061,p.y)*
    (1.-smoothstep(grid.bounds.w-min(5.9,grid.feather),grid.bounds.w,p.y));
  return vec3f(q,weight);
}
fn riverFlux(p:vec3f,n:vec3f,ng:vec3f,thin:bool,prior:vec3f,grid:Reach,coords:vec3f)->vec3f{
  let weight=coords.z;
  if(weight<.001){return prior;}
  let u=vec2f(grid.basis.z,-grid.basis.w);
  let v=grid.basis.wz;
  let q=coords.xy;
  let extent=vec2f(grid.bounds.x*f32(grid.pieces),grid.bounds.y)*.5;
  let offset=ng*select(grid.bias,.385*grid.bias,thin);
  let section=(q+vec2f(dot(offset.xz,u),dot(offset.xz,v))+extent)/grid.bounds.xy;
  let i=clamp(i32(floor(section.x)),0,grid.pieces-1);
  let height=clamp((p.y+offset.y-grid.bounds.z)/(grid.bounds.w-grid.bounds.z),0.,1.);
  let fz=clamp(section.y,.0,1.);
  let pos=vec3f(clamp(section.x-f32(i),0.,1.),height,fz)*(grid.size-1.);
  let row=min(floor(pos.y),grid.size.y-2.);
  let uv=(vec2f(pos.x+row*grid.size.x,pos.z)+.5)/1024.;
  let d=vec3f(grid.size.xz/1024.,pos.y-row);
  // Separate the paths that struck the ground from paths to the dome.
  // The sun itself is evaluated by the moving shadow maps, once.
  let alignment=smoothstep(.31,.98,dot(f.sun.xyz,grid.sun));
  let solar=alignment*f.params.y/1.801*f.lightField.z/1.39*(.26+.74*directSky);
  let gain=vec2f(f.lightField.y/1.093,solar)*grid.peak;
  let field=riverFace(uv,d,grid.first+i,n,gain);
  if(thin){farSide=mix(farSide,riverFace(uv,d,grid.first+i,-n,gain),weight);}
  return mix(prior,field,weight);
}
