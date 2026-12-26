import {wherryCast} from './wherry.js'
// Pedestrians, passengers and draught animals use independent time sources
// for movement through the city and movement within the body. Every render
// pass shares the resulting palette, including reflections and motion vectors.
import {bound,locationOf} from './harbour.js'
import {standing,settleStride} from './stand.js'
import {roadClock} from './road-clock.js'
import {wheelTravel,lampBays,saloonLamps,fireLamp,coalFire,coalGlow,meanDraught} from './rail.js'
import {footways} from './footways.js'
import {passStandards} from './passing.js'
import {stepAlong} from './errands.js'
import {hireRoot,travel,planted} from './hire.js'
import {frustum,visible} from './visibility1895.js'
const {min,max,floor,sqrt}=Math
export async function castSource(plan,read){
  const {walk,rigs=[],cast=[]}=plan
  if(!cast.length)return null
  const files=new Map()
  async function take(file,count){
    if(!files.has(file))files.set(file,read(file).then(b=>new Float32Array(b)))
    const rows=await files.get(file)
    if(rows.length!==count*12||!rows.every(Number.isFinite))throw Error('Invalid cast action '+file)
    return rows
  }
  const roots=walk?take(walk.file,walk.frames*walk.actors):null
  const library=await Promise.all(rigs.map(async(r,i)=>{
    if(r.id!==i||!Number.isInteger(r.parts)||r.parts<=0||r.parts>32767)throw Error('Invalid rig '+i)
    return Promise.all(r.clips.map(async c=>({frames:c.frames,rate:c.fps/c.frames,samples:await take(c.file,c.frames*r.parts)})))
  }))
  const idle=await Promise.all(rigs.map(async r=>{
    if(!r.idle)return
    if(r.idle.frames!==1)throw Error('Expected one standing pose on '+r.id)
    return standing(await take(r.idle.file,r.parts),r)
  }))
  return {roots:await roots,library,idle}
}
// Material, rigid part, rig stride and a sentinel. Eagle's own joint layout
// is unchanged. Articulated pieces cannot borrow the two lanes for mitres.
export function rigidParts(chunk,blob,plan){
  if(!chunk.performers?.length)return
  const r=plan.rigs[chunk.rig]
  const lead=plan.cast?.[chunk.performers[0]]
  if(lead?.kind==='rail'&&chunk.lod===0)carriagePanes(chunk,blob,plan,lead)
  const words=new Int16Array(blob,0,chunk.nv*20)
  for(let i=15;i<words.length;i+=20){
    if(words[i]<0||words[i]>=r.parts)throw Error('Part outside rig on '+chunk.name)
    words[i+1]=r.parts
    if(chunk.skin===2){
      const code=-1-words[i+2],other=code>>8
      if(code<0||other>126||other>=r.parts||(code&&!(code&255)))throw Error('Invalid secondary joint on '+chunk.name)
    }else words[i+2]=-1
  }
}
// The lamp over each compartment has a different measured position
// and a different oil setting. Resolve it once in carriage coordinates.
// Do not carry the guard's red tail lamp into the passenger windows.
function carriagePanes(chunk,blob,plan,lead){
  const panes=plan.materials?.find(m=>m.glass&&/^Ashford\s*\/\s*hand-ground plate$/.test(m.name))
  if(!panes)return
  const lights=saloonLamps(lead)
  if(!lights.length)return
  const words=new Int16Array(blob,0,chunk.nv*20)
  const f=new Float32Array(blob,0,chunk.nv*10)
  for(let i=0;i<f.length;i+=10)if(words[2*i+14]===panes.id){
    let nearest=1.02,oil=0
    for(const l of lights){
      const dx=f[i]-l.pos[0]
      if(Math.abs(dx)<Math.abs(nearest)){nearest=dx;oil=l.power}
    }
    f[i+4]=nearest
    f[i+5]=oil/17
  }
}
function frame(pose,part,channel,cycles,rows,address,cut){
  const f=(cycles-floor(cycles))*channel.frames
  const i=floor(f),u=f-i,N=part.parts
  const data=channel.samples
  let a=i*N*12,b=((i+1)%channel.frames)*N*12
  for(let j=0;j<N;j++,address+=24,a+=12,b+=12){
    // Three affine rows of root times each sampled part. The gait track
    // is cyclic, so the last interval ends on the first key, never a hold.
    for(let k=0;k<4;k++){
      const x=data[a+k]+u*(data[b+k]-data[a+k])
      const y=data[a+k+4]+u*(data[b+k+4]-data[a+k+4])
      const z=data[a+k+8]+u*(data[b+k+8]-data[a+k+8])
      const w=k===3?1:0
      for(let l=0;l<12;l+=4){
        const slot=address+l+k
        const v=pose[l]*x+pose[l+1]*y+pose[l+2]*z+pose[l+3]*w
        rows[slot+12]=cut?v:rows[slot]
        rows[slot]=v
      }
    }
  }
}
export function troupe(objects,plan,source,fleet){
  const {walk,cast=[],rigs=[]}=plan
  const convoys=new Map(),lamps=[]
  const walkers=footways(walk,source?.roots,cast),roads=roadClock(plan,source?.roots)
  const members=cast.map((a,i)=>{
    const r=rigs[a.rig],clip=source?.library[a.rig]?.[a.clip||0]
    if(a.id!==i||!r||!clip||(!a.pose&&!a.errand&&!a.hire&&(!walk||a.track<0||a.track>=walk.actors||!Number.isInteger(a.track))))throw Error('Invalid performer '+i)
    const bounds={min:[0,0,0],max:[0,0,0],detail:-1}
    const pose=new Float32Array(a.pose||12)
    const register=coalGlow(a)
    const oil=register.map(l=>({...l,...(l.page?{mount:pose}:{}),pos:[0,0,0]}))
    lampBays(a).forEach((width,i)=>{if(width>0)oil[i].partition=width})
    lamps.push(...oil)
    // The coach and all draught horses have separate rigs. Couple their
    // distance transitions so reins, shafts and hitch points remain paired.
    let team
    // Each rail carriage is independently visible on a curve or through
    // the next arch. Retain wheel and body detail for that carriage alone.
    const wheel=a.kind==='rail'?wheelTravel(a,walk,source.roots,clip):null
    if(a.train!=null&&!wheel){
      if(!Number.isInteger(a.train)||a.train<0)throw Error('Invalid carriage group '+i)
      if(!convoys.has(a.train))convoys.set(a.train,{distance:Infinity,pixels:0})
      team=convoys.get(a.train)
    }
    return {a,r,clip,wheel,idle:source?.idle?.[a.rig],pose,oil,register,grate:fireLamp(a),team,bounds,levels:new Set(),addresses:[],drawn:false}
  })
  let next=1
  const spans=new Map()
  for(const o of objects){
    if(!o.performers?.length)continue
    const id=o.rig+':'+o.performers.join(',')
    const N=rigs[o.rig].parts
    const lod=o.lod??0
    o.moving=true;o.personDetail=lod
    const fresh=!spans.has(id)
    if(fresh){
      const first=Math.ceil(next/N)
      next=(first+o.performers.length)*N
      spans.set(id,first)
    }
    o.base=spans.get(id)
    o.bounds=o.performers.map((k,n)=>{
      const member=members[k]
      if(!member||member.a.rig!==o.rig)throw Error('Missing rig on '+o.name)
      member.levels.add(lod)
      if(fresh)member.addresses.push((o.base+n)*N*24)
      return member.bounds
    })
  }
  for(const m of members){
    const ordered=[...m.levels].sort((a,b)=>a-b)
    m.near=ordered[0];m.middle=ordered[1]??m.near;m.far=ordered.at(-1)
    if(!ordered.length)throw Error('No meshes for '+m.a.label)
  }
  const river=fleet&&wherryCast(objects,fleet,next,lamps)
  const rows=new Float32Array((river?.end??next)*24)
  function rootAt(m,time,out){
    if(m.a.errand)stepAlong(out,m.a.errand,time)
    else if(m.a.hire)hireRoot(out,m.a.hire,time)
    else if(m.a.pose)out.set(m.a.pose)
    else if(!roads.root(out,m.a.id,time)){
      walkers.at(out,m.a.track,time)
      if(m.a.lane==='godliman'&&m.r.performers&&plan.stepsAside)passStandards(out,plan.stepsAside)
    }
  }
  function bodyAt(m,time,pose,out,address=0,cut=true){
    const {a,r,clip,idle}=m
    const job=a.hire?.turn
    const phase=m.wheel?m.wheel(time):(a.phase||0)+(a.rate??clip.rate)*(job?travel(job,time)/job.unit:roads.clock(a.id,time))
    const source=idle?settleStride(clip,phase,idle,job?planted(job,time):roads.rest(a.id,time)):clip
    frame(pose,r,source,phase,out,address,cut)
  }
  const counts=[0,0,0,0]
  const streetPlanes=new Float64Array(24)
  const clips=Array.from({length:3},()=>new Float64Array(24))
  function update(time,cut,eye,focal,quality,main,mirror,shadow,street,arcs=false){
    roads.observe(eye,main,mirror)
    roads.advance(time)
    counts.fill(0)
    const culling=!!(main&&mirror&&shadow)
    if(culling){
      if(street)frustum(streetPlanes,street)
      frustum(clips[0],main);frustum(clips[1],mirror);frustum(clips[2],shadow)
    }
    for(const team of convoys.values()){team.distance=Infinity;team.pixels=0}
    for(const m of members){
      const {a,r,pose,bounds,oil,team}=m
      rootAt(m,time,pose)
      for(let i=0;i<oil.length;i++)locationOf(pose,m.register[i].pos,oil[i].pos)
      if(m.grate>=0){
        const j=m.grate
        // The doors stand open, as in the Cycles study at 5502, and the coal burns out the backhead.
        const bed=coalFire(a.id,time,m.wheel(time))
        if(a.firebox){
          for(let k=j;k<oil.length;k++)oil[k].power=m.register[k].power*(bed/meanDraught)
        }else{
          oil[j].power=1.7*a.lamps[j].power*bed
          oil[oil.length-1].power=m.register[oil.length-1].power*bed
        }
      }
      bound(pose,r,bounds)
      const x=pose[3]-eye.x,y=.5*(bounds.min[1]+bounds.max[1])-eye.y,z=pose[11]-eye.z
      m.d2=x*x+y*y+z*z
      const size=max(bounds.max[1]-bounds.min[1],bounds.max[0]-bounds.min[0],bounds.max[2]-bounds.min[2])
      m.pixels=max(focal,352)*size/sqrt(max(.25,m.d2))
      if(team){
        team.distance=min(team.distance,m.d2)
        team.pixels=max(team.pixels,m.pixels)
      }
    }
    for(const m of members){
      const {r,pose,bounds,addresses,team}=m
      const d2=team?team.distance:m.d2,pixels=team?team.pixels:m.pixels
      if(m.wheel){
        const full=quality>1?148:quality>0?187:237
        bounds.detail=pixels<2.8||d2>1730**2?-1:
          d2<39**2||pixels>full&&d2<171**2?m.near:
          d2<131**2||pixels>42&&d2<402**2?m.middle:m.far
      }else if(team){
        const close=quality>1?36:quality>0?28:22
        const nearPixels=quality>1?105:quality>0?136:174
        bounds.detail=pixels<2.4||d2>1020**2?-1:
          d2<close*close||pixels>nearPixels&&d2<64**2?m.near:
          d2<124**2||pixels>30&&d2<196**2?m.middle:m.far
      }else{
        bounds.detail=pixels<2.3||d2>840*840?-1:
          pixels>(quality>1?26:quality>0?33:49)||d2<18*18?m.near:
          pixels>9?m.middle:m.far
      }
      // Preserve a moving silhouette even when the body itself lies beyond
      // the chase or river view. The closest contacts retain the fine mesh.
      bounds.silhouette=bounds.detail<0?-1:d2<10*10?bounds.detail:d2<61*61?m.middle:m.far
      // The footprint resolves three centimetres at normal quality. A
      // carriage's fine lettering and reins cannot cast a legible shadow
      // at this scale. Keep the measured shoe and wheel diameters instead.
      bounds.footprint=bounds.detail<0?-1:quality>1&&d2<36?m.near:m.middle
      // A train outside the chase frustum can cross a lamp visible on
      // the opposite platform. Keep those articulated bodies current.
      const across=arcs&&(m.a.errand||m.a.hire&&!m.a.hire.parish||m.wheel||pose[3]>375&&pose[3]<571&&pose[11]>-151&&pose[11]<216)
      if(bounds.detail<0||!across&&culling&&!clips.some(planes=>visible(planes,bounds))&&(!street||!visible(streetPlanes,bounds))){
        counts[3]++
        m.drawn=false
        continue
      }
      counts[min(bounds.detail,2)]++
      bodyAt(m,time,pose,rows,addresses[0],cut||!m.drawn)
      for(let i=1;i<addresses.length;i++)rows.copyWithin(addresses[i],addresses[0],addresses[0]+24*r.parts)
      m.drawn=true
    }
    river?.update(rows,time,cut,eye,focal,culling?clips:null,street&&culling?streetPlanes:null)
    return counts
  }
  return {members,rows,lamps,convoys,walkers,roads,update,rootAt,bodyAt}
}
