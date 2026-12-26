// Upper Thames Street runs on past Queen Street Place to the railway, but the
// survey hung its last lantern on the corner. These six carry the row on, a
// stride off the wall and on alternate sides, so the street seen on the turn
// for the bridge has flames, pools and wet streaks to its far end. Each is the
// post and lantern of City 8, copied while the city loads. Nothing is fetched.
import {lamplight} from './night-parts.js'
const step=16.5,rise=3.8
// East, south, height of the stones, bearing out from the wall, flame.
const places=[
  [352.6,-84.9,6.836,.27,-.963,57],
  [367.4,-88.4,6.828,-.29,.957,72],
  [375.8,-77.4,6.508,.29,-.957,53],
  [390.6,-80.1,6.611,-.31,.951,66],
  [399.2,-68.7,6.371,.29,-.957,61],
  [414.8,-71.2,6.498,-.27,.963,74]]
export const row=places.map(([x,z,ground,u,w,power],i)=>({name:'City  east '+(i+1),source:[x,ground+rise,z],
  aim:[x+1.017*u,ground+rise-3.79,z+1.017*w],field:151,reach:step,energy:[power,power*.501,power*.221]}))
export const eastLamps=lamplight().includes('lanterns')?row:[]
// The ironwork, taps, flame and glass of a lantern, by material number.
const parts=new Set([254,255,256,257,259,260,261,427])
export function eastPosts(piece,blob,pattern,lamps=eastLamps){
  if(piece.name!=='vintry.flags'||!lamps.length)return null
  const {nv,ne}=piece,[x,y,z]=pattern.source
  const point=new Float32Array(blob,0,nv*10),tag=new Int16Array(blob,0,nv*20),faces=new Uint32Array(blob,nv*40,ne)
  // The foot is narrow, which leaves out the coal plates in the flags.
  const own=i=>{
    const h=point[10*i+1]-y
    return parts.has(tag[20*i+14])&&h> -3.83&&h<.7&&Math.hypot(point[10*i]-x,point[10*i+2]-z)<(h< -3?.32:.64)
  }
  const place=new Map(),index=[]
  for(let i=0;i<ne;i+=3){
    const t=[faces[i],faces[i+1],faces[i+2]]
    if(!t.every(own))continue
    for(const v of t){if(!place.has(v))place.set(v,place.size);index.push(place.get(v))}
  }
  if(index.length<3000)throw Error('The pattern for the east lanterns has moved')
  const n=place.size,out=new ArrayBuffer(lamps.length*(n*40+index.length*4))
  const bytes=new Uint8Array(out),from=new Uint8Array(blob,0,nv*40),view=new DataView(out)
  const min=[1e9,1e9,1e9],max=[-1e9,-1e9,-1e9]
  const away=Math.atan2(pattern.aim[2]-z,pattern.aim[0]-x)
  lamps.forEach((lamp,k)=>{
    const turn=Math.atan2(lamp.aim[2]-lamp.source[2],lamp.aim[0]-lamp.source[0])-away
    const c=Math.cos(turn),s=Math.sin(turn)
    for(const [v,j] of place){
      const at=(k*n+j)*40
      bytes.set(from.subarray(v*40,v*40+40),at)
      const a=point[10*v]-x,b=point[10*v+2]-z
      const p=[lamp.source[0]+a*c-b*s,lamp.source[1]+point[10*v+1]-y,lamp.source[2]+a*s+b*c]
      p.forEach((q,m)=>{view.setFloat32(at+4*m,q,true);min[m]=Math.min(min[m],q);max[m]=Math.max(max[m],q)})
      const u=view.getInt8(at+12),w=view.getInt8(at+14)
      view.setInt8(at+12,Math.round(u*c-w*s));view.setInt8(at+14,Math.round(u*s+w*c))
    }
  })
  const tri=new Uint32Array(out,lamps.length*n*40)
  lamps.forEach((_,k)=>index.forEach((v,i)=>{tri[k*index.length+i]=k*n+v}))
  return {name:'vintry.east',nightOnly:true,nv:lamps.length*n,ne:lamps.length*index.length,min,max,blob:out}
}
