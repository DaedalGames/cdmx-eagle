// Optional per-city diffuse radiance fields. A layer fits several 3D
// charts. Leave texture slots untouched and only test buildings that a
// nearby pixel could occupy. Axes of the field are always WORLD axes.
import kernel from './shaders/room-flux.wgsl?raw'
import exterior from './shaders/canal-flux.wgsl?raw'
export function roomFields(entries){
const used=new Set()
for(const entry of entries){
  if(used.has(entry.layer))throw Error('Duplicate irradiance chart index')
  used.add(entry.layer)
}
const chartDepth=entries.reduce((n,b)=>Math.max(n,b.layer+1),0)
async function uploadCharts(device,texture,read,base){
  for(const {path,layer} of entries){
    if(base>layer)throw Error('Irradiance chart overlaps a material')
    const bytes=new Uint8Array(await read(path))
    if(bytes.length!==1024*1024*4)throw Error('Invalid irradiance chart')
    device.queue.writeTexture({texture,origin:[0,0,layer]},bytes,
      {bytesPerRow:4096,rowsPerImage:1024},[1024,1024,1])
  }
}
const base=0,maxRooms=8,maxEdges=8,stride=24+4*maxEdges
const rooms=entries.flatMap(chart=>chart.rooms.map(q=>{
  const [x,y,z]=q.anchor,[sx,sy,sz]=q.outer.map(a=>a*.5)
  const [nx,ny,nz]=q.size,grid=q.size.map((n,i)=>(n-1)/(q.high[i]-q.low[i]))
  const low=q.low.map((a,i)=>a-q.anchor[i]-(i===1?sy:0))
  const c=Math.cos(q.face??0),s=Math.sin(q.face??0)
  const clip=q.clip??[]
  if(clip.length>maxEdges)throw Error('Lighting outline exceeds edge budget '+q.id)
  const data=new Float32Array(stride)
  data.set([
    x,y+sy,z,chart.layer, sx,sy,sz,q.offset,
    ...low,nx, ...grid,nz, c,s,chart.scale,ny, q.row??0,clip.length,0,0
  ])
  clip.forEach((v,i)=>data.set(v,24+4*i))
  if(!data.every(Number.isFinite))throw Error('Invalid chart '+q.id)
  return {x,y:y+sy,z,c,s,sx,sy,sz,data,range:0}
}))
// A single neighbourhood is shared by all camera views.
const chartFloats=base+4+maxRooms*stride
const near=[]
function writeCharts(frame,eye){
  let count=0
  for(const r of rooms){
    const x=eye.x-r.x,z=eye.z-r.z
    const a=Math.max(Math.abs(x*r.c-z*r.s)-r.sx,0)
    const b=Math.max(Math.abs(eye.y-r.y)-r.sy,0)
    const v=Math.max(Math.abs(x*r.s+z*r.c)-r.sz,0)
    const d=a*a+b*b+v*v
    if(d>=47*47)continue
    r.range=d
    let j=count++
    while(j>0&&near[j-1].range>d){near[j]=near[j-1];j--}
    near[j]=r
  }
  // The next candidate sets the reach in dense neighborhoods. At a
  // membership change the departing and arriving weights both vanish.
  const reach=count>maxRooms?Math.max(25,near[maxRooms].range):47*47
  count=Math.min(count,maxRooms)
  frame[base]=count
  frame[base+1]=reach
  for(let i=0;i<count;i++)frame.set(near[i].data,base+4+i*stride)
}
const noField=`
const hasLagoonField=false;
fn outdoorFlux(p:vec3f,n:vec3f,ng:vec3f,thin:bool,prior:vec3f)->vec3f{return prior;}
`
function reachConstant(grid,key,feather,bias){
  const {group,extent,size,count,peak,sun}=grid[key]
  if(!Number.isInteger(count)||count<1||size[0]*size[1]>1024||size[2]*12>1024)throw Error('Exterior chart size')
  for(let i=0;i<count;i++){
    const chunk=entries.find(e=>e.layer===grid.layer+i)
    if(!chunk||chunk.path!==grid.path.replace(/0\.bin\.gz$/,i+'.bin.gz'))throw Error('Disconnected exterior chart')
  }
  const floats=a=>a.map(f=>f.toFixed(9)).join(',')
  const reach=Math.hypot(extent[0]*count,extent[1])*.5+1
  return `
const ${key}Grid=Reach(
  vec4f(${floats(group)}),vec4f(${floats(extent)}),vec3f(${floats(size)}),
  vec3f(${floats(sun)}),vec2f(${floats(peak)}),
  ${grid.layer}i,${count}i,${reach.toFixed(5)},${feather.toFixed(3)},${bias.toFixed(4)});
`
}
function outdoorSource(){
  const canal=entries.find(e=>e.canal)
  if(!canal)return noField
  const fields=[['parish',4.6,.241],['garden',3.25,.159]]
    .map(([key,feather,bias])=>({key,feather,bias,e:entries.find(e=>e[key])})).filter(f=>f.e)
  // Sample the smallest field that fully contains a point. Crossfade
  // only at a boundary. A second grid over the northern garden thus
  // needs no additional texture reads in most of the parish.
  let body=''
  let compose='riverFlux(p,n,ng,thin,prior,canalGrid,riverCoords(p,canalGrid))'
  let constants=reachConstant(canal,'canal',13,.563)
  for(const {key,feather,bias,e} of fields){
    constants+=reachConstant(e,key,feather,bias)
    body=`
  let near${key}=riverCoords(p,${key}Grid);
  localVolume=max(localVolume,near${key}.z);
  if(near${key}.z>.999){return riverFlux(p,n,ng,thin,prior,${key}Grid,near${key});}${body}`
    compose=`riverFlux(p,n,ng,thin,${compose},${key}Grid,near${key})`
  }
  return exterior+`
const hasLagoonField=true;
${constants}
fn outdoorFlux(p:vec3f,n:vec3f,ng:vec3f,thin:bool,prior:vec3f)->vec3f{
  localVolume=0.;${body}
  return ${compose};
}
`
}
const emptyRooms=`
fn coveredFloor(p:vec3f)->bool{return false;}
fn roomFlux(p:vec3f,n:vec3f,ng:vec3f,thin:bool)->vec4f{return vec4f(0.);}
`
const openRoomCode=emptyRooms+noField
const roomCode=(rooms.length?kernel:emptyRooms)+outdoorSource()
  return {chartDepth,chartFloats,writeCharts,uploadCharts,roomCode,openRoomCode}
}
