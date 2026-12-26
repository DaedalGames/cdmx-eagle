// The point spread of the glass. Each paired linear read evaluates two
// neighbours, with the offsets and weights set once per film back.
@group(0) @binding(0) var glow:texture_2d<f32>;
@group(0) @binding(1) var smoothly:sampler;
struct Gaussian { centre:vec4f, taps:array<vec4f,32> }
@group(0) @binding(2) var<uniform> kernel:Gaussian;
struct Cell{@builtin(position) at:vec4f,@location(0) uv:vec2f}
@vertex fn vertex(@builtin(vertex_index) i:u32)->Cell{
  let uv=vec2f(f32(i&1u)*2.,f32(i&2u));
  return Cell(vec4f(uv*vec2f(2.,-2.)-vec2f(1.,-1.),0.,1.),uv);
}
// A 135-row image reduces to 67 rows. A single bilinear read
// would miss some of each third texel, depending on the flame's
// latitude. Integrate the exact area falling onto a given sample.
// Axis weights before normalization: 1 - i/N, 1, (i+1)/N for
// an odd extent of 2N+1. Pair the first two reads in hardware.
@fragment fn integrate(c:Cell)->@location(0) vec4f{
  let size=textureDimensions(glow);
  let q=floor(c.at.xy);
  let inv=1./vec2f(size);
  let extra=vec2f(size&vec2u(1))/vec2f(size>>vec2u(1));
  let location=(2.*q+.5+1./(2.-q*extra))*inv;
  let end=(2.*q+2.5)*inv;
  let tail=(q+1.)*extra/(2.+extra);
  var a=textureSampleLevel(glow,smoothly,location,0.);
  if(extra.x>.0){
    a=mix(a,textureSampleLevel(glow,smoothly,vec2f(end.x,location.y),0.),tail.x);
  }
  if(extra.y>.0){
    var b=textureSampleLevel(glow,smoothly,vec2f(location.x,end.y),0.);
    if(extra.x>.0){b=mix(b,textureSampleLevel(glow,smoothly,end,0.),tail.x);}
    a=mix(a,b,tail.y);
  }
  return a;
}
@fragment fn settle(c:Cell)->@location(0) vec4f{
  var light=textureSampleLevel(glow,smoothly,c.uv,0.).rgb*kernel.centre.x;
  for(var j=0u;j<u32(kernel.centre.y);j++){
    let tap=kernel.taps[j];
    light+=tap.z*(textureSampleLevel(glow,smoothly,c.uv-tap.xy,0.).rgb+
                  textureSampleLevel(glow,smoothly,c.uv+tap.xy,0.).rgb);
  }
  return vec4f(light,1.);
}
