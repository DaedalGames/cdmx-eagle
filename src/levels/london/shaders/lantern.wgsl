// lampDepth is a set of octahedral metric distance pages, one for every
// stationary or mounted flame. Four hardware gathers on a wider footprint are not
// required here. One gather filters four actual visibility tests.
struct Mantle {p:vec4f,energy:vec4f,tile:vec4f,orientation:vec4f,sector:vec4f}
// Screen normals point into the lit sector. A one-degree penumbra
// accounts for the finite extent of the flame and screen edge.
fn screenedLight(planes:vec4f,ray:vec2f)->f32{
  if(all(planes.xy==vec2f(0.))){return 1.;}
  let extent=max(.004,.017455*length(ray));
  let edge=min(dot(planes.xy,ray),dot(planes.zw,ray));
  return smoothstep(-extent,extent,edge);
}
fn wickVisibility(delta:vec3f,tile:vec4f,spin:vec4f)->f32{
  var fromLamp=delta;
  if(tile.w>.0001){
    let t=2.*cross(spin.xyz,delta);
    fromLamp=(delta+spin.w*t+cross(spin.xyz,t))/tile.w;
  }
  let s=abs(fromLamp);
  let p=fromLamp/max(.000001,s.x+s.y+s.z);
  var uv=p.xz;
  if(p.y<0.){uv=(1.-abs(p.zx))*select(vec2f(-1.),vec2f(1.),p.xz>=vec2f(0.));}
  let texel=tile.xy+clamp((uv*.5+.5)*tile.z,vec2f(.503),vec2f(tile.z-.503));
  let blockers=textureGather(0,lampDepth,envFilter,texel/vec2f(textureDimensions(lampDepth)));
  let distanceM=length(fromLamp);
  let footprint=distanceM/tile.z;
  let bias=.009+.637*footprint;
  let penumbra=.004+1.741*footprint;
  let depth=vec4f(distanceM-bias);
  let vis=smoothstep(depth-penumbra,depth,blockers);
  let fxy=fract(texel-.5);
  return mix(mix(vis.w,vis.z,fxy.x),mix(vis.x,vis.y,fxy.x),fxy.y);
}
