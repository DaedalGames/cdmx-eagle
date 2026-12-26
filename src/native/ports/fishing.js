// The same moving fish on both sides of the surface. The blade of each
// toe is swept against a short capsule on the fish's animated backbone.
// No attraction, height correction or scripted change of heading.
import {feedingPose} from '../surface-fish.js'
import {award} from '../lines.js'
import {moment} from '../encounters.js'
import {smooth} from '../math.js'
const {sin,cos,hypot,exp,min,max,PI,sqrt}=Math
const limit=(x,a,b)=>min(b,max(a,x))
const pose=new Float64Array(12)
export function blankCreel(s){
  s.creel=[];s.cast=s.carryingFish=false
  s.lastToes=null
}
export function reachDown(s,input,dt){
  const catch0=s.creel.at(-1)
  const held=s.carryingFish&&catch0
  s.cast=!!(input.snatch&&!held&&!s.target&&!s.carry&&!s.swoopSpent&&!s.waterRun&&
    !s.windowPass&&!s.resting&&s.speed>9.6&&s.floor<=.02&&s.p.y<1.213&&!s.entryPitch&&s.impact<.12)
  if(s.cast||held){
    const grasp=held?smooth(.014,.094,s.elapsed-catch0.at):0
    const want=1-.39*grasp
    s.reach+=(want-s.reach)*(1-exp(-39*dt))
    s.grip=grasp
  }else s.lastToes=null
}
function snag(s,q,f,i,k,gap,site){
  const [x,y,z,length,yaw]=site
  const data={pool:q.id,index:i,foot:k,gap,length,x,y,z,yaw,seed:f.seed,phase:f.phase}
  const paid=award(s,'fish','Silver catch',315,'fishing.'+q.id,data)
  const e=paid?s.moments.at(-1):moment(s,'fish',x,y,z,data)
  s.creel=[...s.creel.filter(v=>s.elapsed-v.at<17).slice(-7),e]
  s.cast=false;s.carryingFish=true;s.lastToes=null;s.swoopSpent=true
}
export function overlap(a,b,fish){
  // Solve for closest points on the short travel of a talon (0..1) and
  // along the fish spine (-.34..+.34 lengths). Includes glancing tail hits.
  const [x,y,z,size,yaw,pitch]=fish
  const ux=sin(yaw)*cos(pitch),uy=sin(pitch),uz=cos(yaw)*cos(pitch)
  const dx=a.x-b.x,dy=a.y-b.y,dz=a.z-b.z
  const qx=b.x-x,qy=b.y-y,qz=b.z-z
  const d=max(1e-8,dx*dx+dy*dy+dz*dz)
  const u=dx*ux+dy*uy+dz*uz
  const p=qx*ux+qy*uy+qz*uz
  const e=qx*dx+qy*dy+qz*dz
  let t=limit((p*u-e)/max(1e-8,d-u*u),0,1)
  let v=limit(p+t*u,-.341*size,.34*size)
  t=limit((v*u-e)/d,0,1)
  v=limit(p+t*u,-.341*size,.34*size)
  return hypot(qx+t*dx-v*ux,qy+t*dy-v*uy,qz+t*dz-v*uz)
}
export function fishFeet(s,eagle,lake,city){
  if(s.carryingFish){
    const e=s.creel.at(-1),t=s.elapsed-e.at
    const p=eagle.talons[e.foot]
    const speed=.286
    const y=max(p.y,.018),vy=max(-5.2,min(1.24,s.vy*.215))-.63
    const fall=(vy+sqrt(vy*vy+19.62*y))/9.81
    const landing=city.land(p.x+s.vx*speed*fall,p.z+s.vz*speed*fall)
    if(s.waterRun||s.impact>.64||(t>1.35&&!s.floor&&p.y<5&&landing===0)){
      // Retain a release record for reverse seeks. Never advance the
      // school clock to force an apparent catch on the following lap.
      e.release={at:s.elapsed,x:p.x,y:p.y,z:p.z,vy,vx:s.vx*speed,vz:s.vz*speed,yaw:s.yaw,duration:fall}
      s.carryingFish=false
      moment(s,'release',p.x,p.y,p.z,{pool:e.pool,foot:e.foot})
    }
    return
  }
  if(!s.cast||s.reach<.51||s.impact>.16||s.floor>.02)return
  const feet=eagle.talons
  const last=s.lastToes??(s.lastToes=feet.map(p=>({x:p.x,y:p.y,z:p.z})))
  const t=s.elapsed
  lake.nearby(s.p.x,s.p.z,4.14,q=>{
    if(s.carryingFish)return
    const dash=s.shoals.findLast(a=>a.id===q.id&&a.at<=t)
    for(let i=0;i<q.feeders.length;i++){
      if(s.creel.some(e=>e.pool===q.id&&e.index===i&&t-e.at<17))continue
      const f=q.feeders[i],leap=s.leaps.findLast(v=>v.id===q.id&&v.i===i&&v.t<=t)
      if(!f.surface&&!leap)continue
      feedingPose(pose,0,q,f,dash,leap,t)
      if(pose[1]<-.187||pose[1]>s.p.y+.08)continue
      for(let k=0;k<2;k++){
        const d=overlap(last[k],feet[k],pose)
        if(d<.087+pose[3]*.119){
          snag(s,q,f,i,k,d,pose)
          return
        }
      }
    }
  })
  if(!s.carryingFish)for(let i=0;i<2;i++){
    last[i].x=feet[i].x;last[i].y=feet[i].y;last[i].z=feet[i].z
  }
}
export function fishInFoot(o,i,e,now,eagle,s){
  const age=now-e.at,foot=eagle.talons[e.foot]
  const drop=e.release,loose=drop&&now>=drop.at
  const t=loose?now-drop.at:0
  if(loose&&t>drop.duration+.21)return false
  const mix=smooth(0,.059,age)
  const x=loose?drop.x+t*drop.vx:foot.x
  const y=loose?drop.y+t*(drop.vy-4.905*t):foot.y
  const z=loose?drop.z+t*drop.vz:foot.z
  o[i]=e.x+(x-e.x)*mix;o[i+1]=e.y+(y-e.y)*mix-.013;o[i+2]=e.z+(z-e.z)*mix;o[i+3]=e.length
  const target=(loose?drop.yaw:s.yaw)+(e.foot?1:-1)*1.422
  const twist=Math.atan2(sin(target-e.yaw),cos(target-e.yaw))
  o[i+4]=e.yaw+twist*mix+.073*sin(38*age)
  o[i+5]=.216*sin(24*age)-t*.53
  o[i+6]=.227*sin(35*age)+.78*mix+4.11*t
  o[i+7]=age*43.27+e.phase;o[i+8]=1.43;o[i+9]=.42*sin(28*age)
  o[i+10]=e.seed;o[i+11]=e.phase
  return true
}
