// Surveyed hull imprints. The two red bytes carry a single UNORM16 value.
// Reconstruction stays linear under bilinear filtering, including the exact
// neutral channel 32768. Blue entrained air, alpha fine slope variance.
struct Wake {
  centre:vec2f, axis:vec2f,
  region:vec4f,  // apex, span, symmetric breadth, layer
  crop:vec4f,    // stored page ratio, fading, impeller
  ship:vec4f,    // waterline length, breadth, speed through water, clock
}
@group(0) @binding(0) var<storage,read> hulls:array<Wake>;
@group(0) @binding(1) var field:texture_2d_array<f32>;
@group(0) @binding(2) var linearFilter:sampler;
struct WakeVertex {
  @builtin(position) clip:vec4f,
  @location(0) local:vec2f,
  @location(1) @interpolate(flat) layer:u32
}
@vertex fn wakeCorner(@builtin(vertex_index) i:u32,@builtin(instance_index) j:u32)->WakeVertex{
  let q=array<vec2f,6>(vec2f(0.,-1.),vec2f(1.,-1.),vec2f(0.,1.),vec2f(0.,1.),vec2f(1.,-1.),vec2f(1.,1.))[i];
  let m=hulls[j];
  let side=vec2f(-m.axis.y,m.axis.x);
  let local=vec2f(m.region.x-q.x*m.region.y,q.y*m.region.z);
  let world=m.centre+m.axis*local.x+side*local.y;
  return WakeVertex(vec4f(world*vec2f(1.,-1.)/48.,0.,1.),local,j);
}
fn elevate(raw:vec2f)->f32{return dot(raw,vec2f(256.,1.))*(1./257.)-32768./65535.;}
fn readPage(uv:vec2f,layer:i32)->vec4f{
  return textureSampleLevel(field,linearFilter,clamp(uv,.5/vec2f(textureDimensions(field)),vec2f(1.)),layer,0.);
}
struct System {
  @location(0) gravity:vec4f, @location(1) turbulence:vec4f
}
// An aerated stream leaves the screw faster than the passing water.
// Its excess speed decays over several beam lengths. Integrating
// reciprocal speed along the stream gives its age, independent of the
// observer and the position of the wake texture. The two paddle boxes
// leave separate streams further forward than a screw.
fn eddies(m:Wake,local:vec2f,sample:vec2f,base:vec4f)->vec3f{
  if(m.crop.w<.5){return vec3f(base.ba,0.);}
  let paddle=m.crop.w>1.5;
  let jet=select(-.5*m.ship.x,2.1,paddle);
  let run=jet-local.x;
  if(run<-.9){return vec3f(base.ba,0.);}
  let x=max(0.,run);
  let lengthM=m.ship.y*select(2.36,1.03,paddle);
  let extra=select(.582,.323,paddle);
  let dilution=exp(-x/lengthM);
  let distance=x+lengthM*log((1.+extra*dilution)/(1.+extra));
  let clock=m.ship.w-distance/max(.35,m.ship.z)+select(0.,.172,paddle&&local.y<0.);
  let radius=select(.24*m.ship.y+.123*x,.74+.085*x,paddle);
  let offset=select(.0,sign(local.y)*(3.225+.038*x),paddle);
  let across=(local.y-offset)/radius;
  let core=exp(-.63*across*across)*smoothstep(-.9,1.65,run);
  if(core<.001){return vec3f(base.ba,0.);}
  let meander=.64*sin(2.152*clock)+.36*sin(4.179*clock+.931*across);
  let roll=sin(6.973*clock+3.31*across+1.62*meander);
  let folded=across+.44*meander+.24*roll;
  let angle=11.53*clock-3.66*folded+1.25*roll;
  let s=.5+.5*cos(angle);
  let width=core*radius*(.421*meander+.184*roll);
  let y=1.-abs(local.y-width)/m.region.z;
  let air=readPage(vec2f(sample.x,y*m.crop.y),i32(m.region.w)).ba;
  let thread=smoothstep(.32,.95,s);
  let foam=mix(base.b,air.x*(.647+.357*thread+.249*roll),core);
  let shear=mix(base.a,air.y*(.856+.33*thread),core);
  let deep=core*mix(air.x,air.y,.56)*(.714+.268*thread);
  return vec3f(foam,shear,deep);
}
@fragment fn wakeField(v:WakeVertex)->System{
  let m=hulls[v.layer];
  let id=i32(m.region.w);
  let uv=m.crop.xy*vec2f((m.region.x-v.local.x)/m.region.y,1.-abs(v.local.y)/m.region.z);
  let dx=vec2f(1./f32(textureDimensions(field).x),0.);
  let dy=vec2f(0.,1./f32(textureDimensions(field).y));
  let h=readPage(uv,id);
  let du=elevate(readPage(uv-dx,id).rg)-elevate(readPage(uv+dx,id).rg);
  let dv=elevate(readPage(uv-dy,id).rg)-elevate(readPage(uv+dy,id).rg);
  let normal=vec2f(du,dv)*.5*m.crop.xy*vec2f(textureDimensions(field))/m.region.yz;
  let side=vec2f(-m.axis.y,m.axis.x);
  let slope=m.axis*normal.x+side*normal.y*sign(v.local.y);
  let entrained=eddies(m,v.local,uv,h);
  return System(vec4f(slope,elevate(h.rg),entrained.x)*m.crop.z,vec4f(entrained.yz*m.crop.z,.0,.0));
}
