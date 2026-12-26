// The current camera already drew terrain, the bird and every front wall.
// A reflected object is needed only where that depth admitted a water tile.
// These are the Ports 32 by 16 wet mask and 1.207 overscan. London bounds
// are rectangular already, so preserve the aspect ratio of long buildings.
struct WaterField {levels:array<f32,43520>,wet:array<u32,17>,waterLine:array<f32,512>}
struct Interval {
  lo:vec3f, count:u32,
  hi:vec3f, first:u32,
  base:u32, copies:u32,
}
struct Batches {count:u32, list:array<Interval>}
struct Draw {length:u32, instances:u32, first:u32, offset:i32, base:u32}
@group(1) @binding(0) var<storage,read> field:WaterField;
@group(1) @binding(1) var<storage,read> batches:Batches;
@group(1) @binding(2) var<storage,read_write> output:array<Draw>;

fn reachesRiver(item:Interval)->bool{
  if(field.wet[16]==0u){return false;}
  var lo=vec2f(1.);
  var hi=vec2f(0.);
  var farthest=.0;
  for(var k=0u;k<8u;k++){
    let box=select(item.lo,item.hi,(vec3u(k,k>>1u,k>>2u)&vec3u(1u))!=vec3u(0u));
    let h=f.mirror*vec4f(box,1.);
    if(h.w<1.84){return true;}
    let uv=.5+vec2f(.6035,-.6035)*h.xy/h.w;
    lo=min(lo,uv);hi=max(hi,uv);farthest=max(farthest,h.w);
  }
  let margin=vec2f(.082,.149)*mix(1.51,.388,smoothstep(2.,19.,f.focus.y));
  let a=min(vec2u(31u,15u),vec2u(saturate(lo-margin)*vec2f(32.,16.)));
  let b=min(vec2u(31u,15u),vec2u(saturate(hi+margin)*vec2f(32.,16.)));
  let columns=(0xffffffffu<<a.x)&(0xffffffffu>>(31u-b.x));
  for(var j=a.y;j<=b.y;j++){
    var hits=columns&field.wet[j];
    while(hits!=0u){
      let col=countTrailingZeros(hits);
      if(field.waterLine[j*32u+col]*.95<farthest+.79){return true;}
      hits&=hits-1u;
    }
  }
  return false;
}
@compute @workgroup_size(64)
fn selectRiver(@builtin(global_invocation_id) id:vec3u){
  let i=id.x;
  if(i>=batches.count){return;}
  let item=batches.list[i];
  let visible=select(0u,item.copies,reachesRiver(item));
  output[i]=Draw(item.count,visible,item.first,0,item.base);
}

// The building raster is a reversed depth field. Every sample in the full
// projected rectangle, including sub-bins across its interior, must be
// nearer than the closest corner of the submitted geometry. An empty texel
// from a lane or narrow opening propagates up the hierarchy as zero.
fn behindStone(item:Interval)->bool{
  var lo=vec2f(1.);var hi=vec2f(0.);var nearest=.0;
  for(var k=0u;k<8u;k++){
    let p=select(item.lo,item.hi,(vec3u(k,k>>1u,k>>2u)&vec3u(1u))!=vec3u(0u));
    let h=f.clip*vec4f(p,1.);
    if(h.w<2.47){return false;}
    let uv=ndcToUv(h.xy/h.w);
    lo=min(lo,uv);hi=max(hi,uv);
    nearest=max(nearest,h.z/h.w);
  }
  let guard=vec2f(.00242,.00488);
  lo=saturate(lo-guard);hi=saturate(hi+guard);
  let diameter=(hi-lo)*vec2f(256.,128.);
  let span=max(diameter.x,diameter.y);
  let l=select(select(0u,1u,span>20.),select(2u,3u,span>80.),span>40.);
  let size=vec2u(256u,128u)>>vec2u(l);
  let a=min(vec2u(lo*vec2f(size)),size-1u);
  let b=min(vec2u(hi*vec2f(size)),size-1u);
  let start=array<u32,4>(0u,32768u,40960u,43008u)[l];
  let margin=nearest*1.013+.000001;
  for(var j=a.y;j<=b.y;j++){
    let offset=start+j*size.x;
    for(var i=a.x;i<=b.x;i++){
      if(field.levels[offset+i]<=margin){return false;}
    }
  }
  return true;
}
@compute @workgroup_size(64)
fn selectCity(@builtin(global_invocation_id) id:vec3u){
  let i=id.x;
  if(i>=batches.count){return;}
  let item=batches.list[i];
  let activeCopies=select(item.copies,0u,behindStone(item));
  output[i]=Draw(item.count,activeCopies,item.first,0,item.base);
}
