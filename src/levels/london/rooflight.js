// Register the three wired lights by their vertex positions. The panes are
// split at the trusses, so combine coplanar rectangles using their shared
// x limits. An old survey without the glazed court gets no indoor lighting.
import {frontAngle,inMarket,quayPoint,floorGrade} from './billingsgate.js'

const fieldOrder=16
const finite=Number.isFinite
const tolerance=.001
export function rooflights(plan){
 const glass=plan.materials.findIndex(m=>m.glass&&/^Billingsgate\s*\/\s*Wired glazing$/i.test(m.name))
 const strip=new Map()
 function register(chunk,blob){
   if(glass<0||!chunk.name.startsWith('upper.stockfish.')||chunk.instances||chunk.nightOnly||chunk.dayOnly)return
   const raw=new DataView(blob),v=new Float32Array(blob,0,10*chunk.nv),tri=new Uint32Array(blob,chunk.nv*40,chunk.ne)
   function vertex(i){
     if(raw.getInt16(40*i+28,true)!==glass)return null
     return inMarket([v[i*10],v[i*10+1],v[i*10+2]])
   }
   for(let i=0;i<tri.length;i+=3){
     const p=vertex(tri[i])
     if(!p)continue
     const q=vertex(tri[i+1]),r=vertex(tri[i+2])
     if(!q||!r)continue
     const xmin=Math.min(p[0],q[0],r[0]),xmax=Math.max(p[0],q[0],r[0])
     const ymin=Math.min(p[1],q[1],r[1]),ymax=Math.max(p[1],q[1],r[1])
     const h=p[2]
     if(xmax-xmin<.35||ymax-ymin<.35||Math.max(Math.abs(q[2]-h),Math.abs(r[2]-h))>tolerance)continue
     const key=[xmin,xmax,h].map(x=>x.toFixed(2)).join('/')
     const s=strip.get(key)??{xmin,xmax,ymin,ymax,h,area:0}
     s.ymin=Math.min(s.ymin,ymin);s.ymax=Math.max(s.ymax,ymax)
     s.area+=.5*Math.abs((q[0]-p[0])*(r[1]-p[1])-(r[0]-p[0])*(q[1]-p[1]))
     strip.set(key,s)
   }
 }
 function finish(){
   const panes=[...strip.values()].sort((a,b)=>a.xmin-b.xmin)
   if(panes.length!==3)return null
   const [west,lantern,east]=panes
   const centre=s=>.5*(s.xmin+s.xmax)
   const half=s=>.5*(s.xmax-s.xmin)
   const Y=.5*(west.ymax+west.ymin),length=.5*(west.ymax-west.ymin)
   if(!panes.every(s=>Math.abs(s.ymin-west.ymin)<tolerance&&Math.abs(s.ymax-west.ymax)<tolerance&&
      Math.abs(s.area/(4*half(s)*length)-1)<tolerance))return null
   const reveal=.5*(lantern.xmin-west.xmax)
   if(!(reveal>.1&&Math.abs(west.h-east.h)<tolerance&&Math.abs(half(west)-half(east))<tolerance&&
       Math.abs(centre(west)+centre(east)-2*centre(lantern))<tolerance&&lantern.h>=west.h))return null
   const [x,,z]=quayPoint(0,0,0)
   const through=1-plan.materials[glass].alpha
   if(!(through>0&&through<=1))return null
   const field=new Float32Array([
      x,z,Math.cos(frontAngle),Math.sin(frontAngle),
      centre(west),centre(east),half(west),west.h,
      centre(lantern),half(lantern),lantern.h,half(lantern)+reveal,
      Y,length,through,0
   ])
   if(!field.every(finite))return null
   return {field,centre:quayPoint(centre(lantern),Y,west.h),panes}
 }
 return {register,finish}
}

function blend(x){
 const t=Math.max(0,Math.min(1,x))
 return t*t*(3-2*t)
}

// Transition over the entire depth of each dark lead-in arcade. Independent
// of render rate, jump direction and earlier frames, including hard seeks.
export function meterCourt(roof,camera,frame){
 const offset=180 // former Canelo valley projection, reused in the river edition
 if(!roof||Math.abs(camera.x-roof.centre[0])>210||Math.abs(camera.z-roof.centre[2])>210||camera.y>150){
   frame.fill(0,offset,offset+fieldOrder)
   return 0
 }
 const f=roof.field
 const [x,y,h]=inMarket([camera.x,camera.y,camera.z])
 const outer=.5*(f[5]-f[4])+f[6]+f[11]-f[9]
 const dx=Math.abs(x-f[8]),dy=Math.abs(y-f[12])
 const side=blend((outer+2.1-dx)/4.1)
 const end=blend((f[13]+10.6-dy)/13.1)
 const crest=f[7]+(f[10]-f[7])*blend((f[11]+.6-dx)/1.2)
 const vertical=blend((crest+1.3-h)/3.2)*blend((h-floorGrade(y)+1.14)/1.7)
 const meter=side*end*vertical
 frame.set(f,offset)
 frame[offset+15]=meter
 return meter
}
