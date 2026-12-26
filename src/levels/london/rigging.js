// Thin, round hangers and cordage can subtend less than a pixel while
// the deck still fills the frame. Recover each centreline from the cylinder
// rings once, before uploading. Keep every authored position and face for
// shadows, contacts and near views. Only use untextured surfaces whose
// UV and bevel fields are free for the centre and radius.
import {ironwork} from './filigree.js'
const {abs,max,sqrt}=Math
const cord=/^Ship\.(Rigging|Hawser|Hemp|Tarred rope)$/
const rods=/^Tower\s*\/\s*Inside flange$/
const bronze=/^Wren\s*\/\s*Blackened bronze$/
const hoist=/^(?:Cut oak|Tower\s*\/\s*Black lead)$/
export function riggingRegister(materials){
  const plain=materials.filter(m=>!m.tile&&!m.glass&&!m.nightOnly&&!m.dayOnly&&!m.edgeMillimetres)
  const ids=new Set(plain.filter(m=>cord.test(m.name)||rods.test(m.name)).map(m=>m.id))
  ids.hoists=new Set(plain.filter(m=>hoist.test(m.name)).map(m=>m.id))
  ids.balusters=new Set(plain.filter(m=>bronze.test(m.name)).map(m=>m.id))
  ids.castings=new Set(plain.filter(m=>/^Tower\s*\/\s*(Inside flange|Bright chocolate|Rubbing rail)$/.test(m.name)).map(m=>m.id))
  return ids
}
export const wireTag=8192,wireScale=100000
export function takeRings(chunk,blob,allowed){
  const hanger=chunk.name?.startsWith('tower.chain.')&&!chunk.actors&&!chunk.instances&&!chunk.performers
  const quay=/^(?:dock|shad)\./.test(chunk.name)&&!chunk.actors&&!chunk.instances&&!chunk.performers
  const gallery=chunk.name?.startsWith('model.')&&chunk.min?.[1]>80&&!chunk.actors&&!chunk.instances&&!chunk.performers
  const openwork=chunk.name?.startsWith('model.')&&chunk.instances?.length&&!chunk.actors&&!chunk.performers&&
    chunk.min?.[1]>.1&&chunk.max?.[1]<1.01&&chunk.max?.[2]<.15&&chunk.min?.[2]>-.15&&
    chunk.max?.[0]-chunk.min?.[0]>1.3&&chunk.max?.[0]-chunk.min?.[0]<1.5
  const frame=chunk.name?.startsWith('model.')&&chunk.instances?.length&&!chunk.actors&&!chunk.performers&&
    chunk.min?.[1]<0&&abs(chunk.max?.[1]-1.28)<.0001&&chunk.max?.[2]<.16&&chunk.min?.[2]>-.16&&
    chunk.max?.[0]-chunk.min?.[0]>1.4&&chunk.max?.[0]-chunk.min?.[0]<1.6
  const panel=openwork||frame
  if(panel)allowed=allowed.castings
  if(quay)allowed=allowed.hoists
  if(gallery)allowed=allowed.balusters
  if(!allowed?.size||(!hanger&&!quay&&!gallery&&!panel&&!chunk.actors?.length)||chunk.wheel)return null
  const {nv,ne}=chunk
  const p=new Float32Array(blob,0,nv*10),j=new Int16Array(blob,0,nv*20)
  const faces=new Uint32Array(blob,40*nv,ne),view=new DataView(blob)
  const same=(a,b)=>p[a*10]===p[b*10]&&p[a*10+1]===p[b*10+1]&&p[a*10+2]===p[b*10+2]
  const references=new Uint32Array(nv)
  for(let k=0;k<ne;k++)references[faces[k]]++
  const material=a=>j[20*a+14]
  function quad(i,id){
    if(i+5>=ne)return false
    const a=faces[i],b=faces[i+1],c=faces[i+2],d=faces[i+5]
    if(faces[i+3]!==a||faces[i+4]!==c)return false
    if(a===b||a===c||a===d||b===c||b===d||c===d)return false
    return material(a)===id&&material(b)===id&&material(c)===id&&material(d)===id
  }
  // Smooth rope sleeves may share a vertex around the circumference.
  // A collar, sail or adjacent tube must never inherit this coverage.
  // Count all references in the closed strip before touching any UVs.
  function isolated(at,n){
    const end=at+n*6
    for(let i=at;i<end;i++)references[faces[i]]--
    let clean=true
    for(let i=at;i<end;i++)if(references[faces[i]]){clean=false;break}
    for(let i=at;i<end;i++)references[faces[i]]++
    return clean
  }
  function endpoints(at,n,offset){
    let x=0,y=0,z=0
    for(let k=0;k<n;k++){
      const i=faces[at+k*6+offset]*10
      x+=p[i];y+=p[i+1];z+=p[i+2]
    }
    return [x/n,y/n,z/n]
  }
  function mount(index,centre,r){
    p[10*index+4]=centre[0];p[10*index+5]=centre[1]
    view.setFloat32(40*index+30,centre[2],true)
    j[20*index+17]=wireTag+Math.round(wireScale*r)
  }
  const lines=[],strip=[],depths=[]
  let quads=0
  function flush(){
    if(!strip.length)return
    const start=strip[0].i,last=strip[strip.length-1]
    const count=(last.i-start)/6+last.n
    if(isolated(start,count))for(const {i,n,A,B,r,id} of strip){
      for(let k=0;k<n;k++){
        const index=i+k*6
        mount(faces[index],A,r);mount(faces[index+1],A,r)
        mount(faces[index+2],B,r);mount(faces[index+5],B,r)
      }
      lines.push(...A,r,...B,id)
      quads+=n
    }
    strip.length=0
  }
  if(!panel)for(let i=0;i+17<ne;i+=3){
    const a=faces[i],id=material(a)
    if(!allowed.has(id)||!quad(i,id))continue
    let n=1,last=i
    while(n<16){
      const next=i+n*6
      if(!quad(next,id)||!same(faces[last+1],faces[next])||!same(faces[last+2],faces[next+5]))break
      last=next;n++
      if(same(faces[last+1],a)&&same(faces[last+2],faces[i+5]))break
    }
    if(n<3||!same(faces[last+1],a)||!same(faces[last+2],faces[i+5]))continue
    const A=endpoints(i,n,0),B=endpoints(i,n,5)
    const dx=B[0]-A[0],dy=B[1]-A[1],dz=B[2]-A[2]
    const length=sqrt(dx*dx+dy*dy+dz*dz)
    if(length<.12)continue
    // The four chain assemblies include bolts and the curved chord itself.
    // Only the vertical 5½ and 6 inch lower suspenders need line coverage.
    if(hanger&&(n!==9||length<1.4||abs(dx)>.001||abs(dz)>.001))continue
    // The warehouse hoist is a six-sided hanging rope and a pair of
    // iron stays. Preserve hooks, timbers and short fittings as solids.
    if(quay&&(n!==6||length<1.2||abs(dy)<.87))continue
    // The Golden Gallery has 80 slender balusters between eight posts.
    // Use the authored height of the six-sided vertical shafts to exclude
    // the oculus bars and bronze fittings higher on the lantern.
    if(gallery&&(n!==6||abs(length-1.118)>.0002||abs(dx)>.001||abs(dz)>.001))continue
    let shortest=Infinity,longest=0,sum=0,axial=0
    for(let k=0;k<n;k++)for(let end=0;end<=1;end++){
      const index=faces[i+k*6+end*5]*10,centre=end?B:A
      const x=p[index]-centre[0],y=p[index+1]-centre[1],z=p[index+2]-centre[2]
      const distance=sqrt(x*x+y*y+z*z)
      if(distance<shortest)shortest=distance
      if(distance>longest)longest=distance
      axial=max(axial,abs(dx*x+dy*y+dz*z)/length)
      sum+=distance
    }
    const r=sum/(n*2)
    if(r<.001||r>.101||longest-shortest>r*.032||axial>r*.032||length<5*r)continue
    if(hanger&&abs(r-.06985)>.00016&&abs(r-.0762)>.00016)continue
    if(gallery&&abs(r-.018)>.0002&&abs(r-.037)>.0002)continue
    if(quay&&abs(r-.024)>.00021)continue
    // A sagging rope shares the ring between consecutive sleeves.
    // Group neighbours only when their two encodings of that vertex
    // would coincide. Skip the whole run if any reference lies outside.
    const previous=strip[strip.length-1]
    if(previous&&(previous.i+6*previous.n!==i||previous.id!==id||
       Math.round(r*wireScale)!==Math.round(previous.r*wireScale)||
       max(abs(A[0]-previous.B[0]),abs(A[1]-previous.B[1]),abs(A[2]-previous.B[2]))>.000002))flush()
    strip.push({i,n,A,B,r,id})
    i+=6*n-3
  }
  flush()
  if(gallery||panel)quads+=ironwork({gallery,panel,frame,faces,p,quad,same,isolated,mount,material,allowed,lines,depths})
  if(!lines.length)return null
  return {samples:new Float32Array(lines),count:lines.length/8,quads,depths}
}
export function strandVertices(wire){
  const vertices=new Float32Array(wire.count*6*8)
  for(let i=0;i<wire.count;i++){
    const span=wire.samples.subarray(i*8,i*8+8)
    // Reserve negative W for metal strips with rectangular section. One
    // unsigned 15-bit material plus the half-depth in millimetres is an
    // exact float32 integer. Retain the eight-float cable layout.
    const depth=wire.depths[i]
    for(let k=0;k<6;k++){
      const offset=(6*i+k)*8
      vertices.set(span,offset)
      if(depth)vertices[offset+7]=-1-span[7]-Math.round(1000*depth)*32768
    }
  }
  return vertices
}
export function cordage(gpu,chunk,wire){
  if(!wire)return null
  const vertices=strandVertices(wire)
  return {count:wire.count,vertex:gpu.buffer(chunk.name+' • cordage',vertices,GPUBufferUsage.VERTEX)}
}
