import {register} from './register.js'
const incoming=register('fairway-lead')

import {outbound} from './steam-clock.js'
import {hulls} from './hull-visibility.js'
import {sideOf} from './sidelights.js'
import {surfaceBits} from './dressing.js'
// Object-space ships use the same three affine rows as the bone palette.
// All GPU passes read the same current and previous transforms. CPU picking,
// wakes, lamp positions and the contact world use the exact same sample.
const I=[1,0,0,0,0,1,0,0,0,0,1,0]
const {min,max,abs,cos,sin,sqrt,floor}=Math
// Sister ships can have distinct rigging, deck occupants and collision
// meshes. Only hydrodynamic shape and exhaust type use the design family.
export function hullFamily(kind){
  if(kind==='primrose')return 'paddle'
  if(kind==='jackdaw')return 'tug'
  return kind
}
export function locationOf(m,v,out=[0,0,0]){
  const [x,y,z]=v
  for(let j=0;j<3;j++){
    const a=j*4
    out[j]=m[a]*x+m[a+1]*y+m[a+2]*z+m[a+3]
  }
  return out
}
export function bound(m,o,b){
  const lo=o.min,hi=o.max
  for(let i=0;i<3;i++){
    const a=i*4
    let x=m[a+3],y=x
    for(let j=0;j<3;j++){
      const k=m[a+j]
      x+=k*(k>=0?lo[j]:hi[j]);y+=k*(k<0?lo[j]:hi[j])
    }
    b.min[i]=x;b.max[i]=y
  }
}
// About the local spindle, not the origin of the hull. Blender's +Y is -Z.
function paddle(a,m,t,axle,omega){
  const c=cos(-omega*t),s=sin(-omega*t)
  const u=(1-c)*axle[0]+s*axle[1],v=(1-c)*axle[1]-s*axle[0]
  for(let i=0;i<12;i+=4){
    a[i]=m[i]*c+m[i+1]*s
    a[i+1]=-m[i]*s+m[i+1]*c
    a[i+2]=m[i+2]
    a[i+3]=m[i+3]+u*m[i]+v*m[i+1]
  }
}
export function traffic(objects,plan,samples){
  const {actors=[],motion}=plan
  if(motion&&(samples?.length!==motion.frames*actors.length*12||motion.actors!==actors.length))throw Error('Incomplete vessel action')
  const boats=actors.map(a=>({...a,pose:new Float32Array(12),lanterns:(a.lamps||[]).map(l=>({...l,pos:[0,0,0]}))}))
  // Oil lanterns on the saloon companionways and afterdeck, trimmed
  // for evening passengers. Leave the coloured side sectors unchanged.
  if(plan.sailing){
    for(const l of boats[plan.sailing.vessel]?.lanterns||[]){
      if(l.type==='Low')l.power*=2.41
      if(l.type==='Warm')l.power*=1.56
    }
  }
  const lamps=boats.flatMap(a=>a.lanterns)
  for(const b of boats)for(const l of b.lanterns)if(l.page||sideOf(l.type))l.mount=b.pose
  const byId=new Map(boats.map(b=>[b.id,b]))
  const detail=hulls(objects,boats)
  const bindings=[]
  for(const o of objects){
    if(o.instances?.length||o.actors?.length){
      o.moving=!!o.actors?.length
      o.base=bindings.length+1
      o.bounds=(o.moving?(o.drawActors||o.actors):o.instances).map(value=>{
        const b={min:[0,0,0],max:[0,0,0],boat:o.moving?byId.get(value):undefined}
        bindings.push({o,b,src:o.moving?byId.get(value).pose:value,slot:bindings.length+1})
        return b
      })
    }
  }
  const rows=new Float32Array(24*(bindings.length+1))
  rows.set(I);rows.set(I,12)
  for(const link of bindings){
    link.now=rows.subarray(link.slot*24,link.slot*24+12)
    link.prior=rows.subarray(link.slot*24+12,link.slot*24+24)
    if(!link.o.moving){
      link.now.set(link.src);link.prior.set(link.src)
      bound(link.now,link.o,link.b)
    }
  }
  const moving=bindings.filter(link=>link.o.moving)
  const drift=boats.filter(b=>b.drive!==0)
  const cables=boats.filter(a=>a.towFrom!=null&&byId.get(a.towFrom)?.tow&&a.painter).map(a=>({
    boat:a,leader:byId.get(a.towFrom),bitt:a.painter,start:[0,0,0],end:[0,0,0]}))
  // The fixed end stays on the quay or the riverbed while the hull
  // rolls. The moving end shares the sampled pose of the deck bitt.
  for(const boat of boats)for(const {anchor,bitt} of boat.fasts||[]){
    if(![anchor,bitt].every(v=>v?.length===3&&v.every(Number.isFinite)))throw Error('Invalid mooring points on vessel '+boat.id)
    const chain=anchor[1]<(boat.waterLevel??0)
    cables.push({boat,bitt,chain,start:[...anchor],end:[0,0,0]})
  }
  const service=outbound(boats,motion,samples,plan.sailing)
  // A later westbound service on the Cannon Street itinerary. The clock
  // applies to the entire turn of the paddle, its lateral thrust, lamplight,
  // boiler velocity, incident pressure and collisions through free flight.
  const sailing=plan.sailing
  if(sailing){
    const ship=boats[sailing.vessel]
    if(!service||ship?.name!==sailing.name||ship.kind!=='primrose'||
       ship.id!==sailing.vessel||!(sailing.delay>0&&Number.isInteger(sailing.delay*motion.fps)))
      throw Error('Westbound sailing does not match the fleet')
  }
  // The longer flight now opens before the steam packet and tow enter
  // their measured 144-second tracks. Continue those exact curves back
  // through eight seconds of incident wake, using one common 10 Hz rule.
  const approach=new Map()
  if(sailing)for(const id of [sailing.vessel,...(sailing.tow?.members||[])]){
    const packed=incoming[id]
    const bytes=typeof Uint8Array.fromBase64==='function'?Uint8Array.fromBase64(packed):Uint8Array.from(atob(packed),c=>c.charCodeAt(0))
    const key=new Float32Array(bytes.buffer,bytes.byteOffset,bytes.length/4)
    const delay=id===sailing.vessel?sailing.delay:sailing.tow.delay
    if(key.length!==12*(1+(delay+8)*motion.fps)||
       !key.subarray(-12).every((v,j)=>v===samples[id*12+j]))throw Error('Invalid approach to '+boats[id].name)
    approach.set(id,key)
  }
  function poseAt(id,time,out){
    const t=service?service.elapsed(id,time):time
    if(service&&t>service.end)return service.at(id,time,out)
    const run=t<0&&approach.get(id)
    const frames=run?run.length/12:motion.frames
    const data=run||samples
    const at=min(frames-1,max(0,t*motion.fps+(run?frames-1:0)))
    const i=min(frames-2,floor(at)),w=at-i
    const stride=run?12:actors.length*12,start=i*stride+(run?0:id*12)
    for(let k=0;k<12;k++){
      const r=start+k
      out[k]=data[r]+(data[r+stride]-data[r])*w
    }
    return out
  }
  function sample(t){
    if(!motion)return
    for(const a of boats){
      poseAt(a.id,t,a.pose)
      a.pace=a.drive?(service?.pace(a.id,t)??1):0
      for(let j=0;j<a.lanterns.length;j++)locationOf(a.pose,a.lamps[j].pos,a.lanterns[j].pos)
    }
    for(const c of cables){
      if(c.leader)locationOf(c.leader.pose,c.leader.tow,c.start)
      locationOf(c.boat.pose,c.bitt,c.end)
    }
  }
  function update(time,cut=false){
    sample(time)
    for(const {o,b,src,now,prior} of moving){
      prior.set(now)
      if(o.wheel)paddle(now,src,service?.clock(b.boat.id,time)??time,o.axle,o.omega)
      else now.set(src)
      if(cut)prior.set(now)
      bound(now,o,b)
    }
  }
  return {boats,lamps,drift,rows,update,sample,poseAt,cables,detail,service,sampleHz:motion?.fps,duration:motion?(motion.frames-1)/motion.fps:0,moving:moving.length}
}
export function ropes(gpu,scene){
  const lines=scene.traffic.cables
  if(!lines.length)return ()=>{}
  const steps=16,sides=6,nv=(steps+1)*sides*lines.length
  const bytes=new Uint8Array(nv*40),view=new DataView(bytes.buffer),positions=new Float32Array(bytes.buffer)
  const index=[]
  const cord=scene.plan.materials.find(m=>m.name==='Ship.Hawser')?.id??0
  const iron=scene.plan.materials.find(m=>m.name==='Ship.Mooring')?.id
  if(iron==null&&lines.some(c=>c.chain))throw Error('Missing Ship.Mooring for submerged chains')
  const rim=Array.from({length:sides},(_,i)=>{
    const theta=Math.PI*2*i/sides
    return {c:cos(theta),s:sin(theta)}
  })
  for(let k=0;k<lines.length;k++)for(let i=0;i<=steps;i++)for(let j=0;j<sides;j++){
    const at=(k*(steps+1)+i)*sides,j0=at+j,j1=at+(j+1)%sides
    const v=j0*40
    view.setInt8(v+15,127);view.setInt16(v+28,lines[k].chain?iron:cord,true)
    view.setUint32(v+24,0xffffffff);view.setUint32(v+36,0xffffffff)
    if(i<steps)index.push(j0,j1,j0+sides,j1,j1+sides,j0+sides)
  }
  const vertex=gpu.buffer('Hawsers',bytes,GPUBufferUsage.VERTEX|GPUBufferUsage.COPY_DST)
  const obj={name:'Hawsers',live:true,vertex,index:gpu.buffer('Wire lay',new Uint32Array(index),GPUBufferUsage.INDEX),ne:index.length,min:[],max:[]}
  obj.surfaceBits=0
  for(const id of new Set(lines.map(line=>line.chain?iron:cord))){
    obj.surfaceBits|=surfaceBits(scene.plan.materials.find(m=>m.id===id))
  }
  scene.objects.push(obj)
  return ()=>{
    for(let k=0;k<3;k++){obj.min[k]=1e6;obj.max[k]=-1e6}
    for(let line=0;line<lines.length;line++){
      const {start:a,end:b,chain}=lines[line]
      const x=b[0]-a[0],y=b[1]-a[1],z=b[2]-a[2]
      const flat=max(.001,sqrt(x*x+z*z)),r=chain ? .030 : .031
      const level=lines[line].boat.waterLevel||0
      // Iron fasts have a fixed 241 mm belly below their chord. Rope
      // between dry bollards cannot dip below the local water surface.
      const sag=chain ? .241 : min(flat*.039,.632,.75*max(0,min(a[1],b[1])-level))
      for(let i=0;i<=steps;i++){
        const t=i/steps,dy=y+4*sag*(2*t-1),d=sqrt(flat*flat+dy*dy)
        for(let j=0;j<sides;j++){
          const {c,s}=rim[j]
          const nx=-z/flat*c-x/flat*dy/d*s,ny=flat/d*s,nz=x/flat*c-z/flat*dy/d*s
          const v=((line*(steps+1)+i)*sides+j)*10
          for(let l=0;l<3;l++){
            const normal=l===0?nx:l===1?ny:nz
            const h=a[l]+(b[l]-a[l])*t-(l===1?4*sag*t*(1-t):0)+r*normal
            obj.min[l]=min(obj.min[l],h);obj.max[l]=max(obj.max[l],h)
            positions[v+l]=h;view.setInt8(v*4+12+l,Math.round(normal*127))
          }
        }
      }
    }
    gpu.write(vertex,bytes)
  }
}
