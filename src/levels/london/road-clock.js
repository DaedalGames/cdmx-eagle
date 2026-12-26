// The 10 Hz transfer owns the directed take exactly. Thereafter every
// carriage keeps its surveyed lane, pace and draught formation. Never move
// a team between two open ends while the player can see either terminus.
import {mat4} from 'gl-matrix'
import {frustum,visible} from './visibility1895.js'
import {prepareRoot} from './footways.js'
const {min,max,floor,sqrt}=Math
function evaluate(out,lane,s){
  const {step,rows}=lane
  const key=max(0,min(rows.length-1,s/step))
  const i=min(rows.length-2,floor(key)),u=key-i
  const a=rows[i],b=rows[i+1]
  for(let k=0;k<12;k++)out[k]=a[k]+(b[k]-a[k])*u
}
function inverseAttachment(pose,carrier){
  const a=new Float64Array(16),b=new Float64Array(16)
  a[15]=b[15]=1
  for(let i=0;i<12;i++){
    const k=(i%4)*4+(i>>2)
    a[k]=carrier[i];b[k]=pose[i]
  }
  if(!mat4.invert(a,a))throw Error('Degenerate carriage pose')
  return mat4.multiply(b,a,b)
}
function attach(out,m,local){
  for(let i=0;i<12;i+=4)for(let j=0;j<4;j++){
    const k=4*j
    out[i+j]=m[i]*local[k]+m[i+1]*local[k+1]+m[i+2]*local[k+2]+(j===3?m[i+3]:0)
  }
}
function endpoint(row){
  const x=row[3],y=row[7],z=row[11]
  return {x,y,z,min:[x-14,y-1,z-14],max:[x+14,y+7,z+14]}
}
function guarded(q,p,main,mirror){
  const d=(q.x-p.x)**2+(q.z-p.z)**2+(q.y-p.y)**2
  if(d<90**2)return true
  if(d>1050**2)return false
  return main&&visible(main,q)||mirror&&visible(mirror,q)
}
function streams(plan,roots,end){
  const lanes=new Map(),trains=new Map(),slots=[]
  for(const r of plan.road||[]){
    if(r.rows.length<2||!Number.isFinite(r.speed)||r.speed<=0||!r.step||r.length<=20)throw Error('Invalid carriageway '+r.lane)
    // Leave a coach length of ground beneath the pole horses. The entire
    // turnout is well within the portal used for the frustum test.
    const at=r.closed?0:5,far=r.closed?r.length:r.length-6
    lanes.set(r.lane,{r,at,far,span:far-at,head:endpoint(r.rows[0]),tail:endpoint(r.rows.at(-1)),teams:[],hold:false})
  }
  if(!lanes.size)return {lanes,slots}
  const matrix=new Float64Array(12),root=new Float64Array(12)
  for(const a of plan.cast){
    if(a.kind!=='coach'||a.train==null||a.pose)continue
    const lane=lanes.get(a.lane)
    if(!lane)continue
    const start=a.station+lane.r.speed*end
    if(!Number.isFinite(start)||start<lane.at||start>=lane.far)throw Error('Coach outside '+a.lane+' at end of take')
    const team={id:a.train,lane,start,current:start,previous:start,lap:0,previousLap:0,oldSpeed:lane.r.speed,speed:lane.r.speed}
    lane.teams.push(team)
    trains.set(a.train,team)
  }
  for(const a of plan.cast){
    if(a.pose||a.kind==='rail'||a.train==null)continue
    const team=trains.get(a.train)
    if(!team)continue
    // The final attachment includes the actual scale and the slight height
    // and lateral offsets of the individual horse, shaft and carriage.
    evaluate(matrix,team.lane.r,team.start)
    prepareRoot(root,plan.walk,roots,a.track,end)
    slots[a.id]={team,attach:inverseAttachment(root,matrix)}
  }
  for(const lane of lanes.values()){
    const q=lane.teams.sort((x,y)=>x.start-y.start)
    for(let j=0;j<q.length;j++){
      const team=q[j],leader=q[(j+1)%q.length]
      const gap=leader.start+(j+1===q.length?lane.span:0)-team.start
      if(gap<=0)throw Error('Invalid spacing on '+lane.r.lane)
      team.leader=leader
      team.nextLap=j+1===q.length?lane.span:0
      team.spacing=min(8.31,gap-.015)
    }
  }
  return {lanes,slots}
}
function progress(lane,dt){
  const {r,far,span,hold,teams}=lane
  const brake=.68
  for(let j=teams.length-1;j>=0;j--){
    const t=teams[j]
    const exit=far+span*t.lap
    const room=max(0,t.leader.current+t.nextLap-t.current-t.spacing)
    const distance=hold?min(room,max(0,exit-t.current)):room
    // A visible queue forms progressively. Each coach can close only the
    // surplus distance between itself and the turnout in front of it.
    const queue=sqrt(t.leader.speed**2+2*brake*room)
    const target=min(r.speed,queue,hold?sqrt(2*brake*max(0,exit-t.current)):Infinity)
    const next=min(t.speed+.483*dt,max(target,t.speed-.78*dt))
    const move=min(distance,(t.speed+next)*.5*dt)
    t.current+=move
    t.speed=move<1e-9?0:next
    if(!hold&&t.current>=exit)t.lap++
  }
}
export function roadClock(plan,roots){
  const {walk}=plan
  const end=walk?(walk.frames-1)/walk.fps:0
  const {lanes,slots}=streams(plan,roots,end)
  const main=new Float64Array(24),mirror=new Float64Array(24),matrix=new Float64Array(12)
  let now=end,previous=end
  function observe(eye,view,reflection){
    if(!eye||!lanes.size)return
    const a=view?frustum(main,view):null,b=reflection?frustum(mirror,reflection):null
    for(const lane of lanes.values()){
      lane.hold=!lane.r.closed&&!!(guarded(lane.tail,eye,a,b)||guarded(lane.head,eye,a,b))
    }
  }
  function advance(time){
    if(!lanes.size)return
    if(time<now&&now>end){
      for(const lane of lanes.values())for(const t of lane.teams){
        t.current=t.previous=t.start
        t.lap=t.previousLap=0
        t.speed=t.oldSpeed=lane.r.speed
      }
      now=previous=end
    }
    if(time<=now)return
    previous=now
    for(const lane of lanes.values()){
      for(const t of lane.teams){
        t.previous=t.current;t.previousLap=t.lap;t.oldSpeed=t.speed
      }
      // Preserve braking and queue order through a long animation frame.
      let seconds=time-now
      while(seconds>1e-9){
        const dt=min(seconds,.08)
        progress(lane,dt);seconds-=dt
      }
    }
    now=time
  }
  function station(t,time){
    if(time>=now)return t.current+(time-now)*t.speed
    if(time<=previous)return t.previous
    const u=(time-previous)/(now-previous)
    return t.previous+(t.current-t.previous)*u
  }
  function root(out,id,time){
    if(time<=end)return false
    const slot=slots[id]
    if(!slot)return false
    const {team}=slot,lane=team.lane
    const distance=station(team,time)
    // Preserve the left endpoint of the preceding motion interval for the
    // moving-body sweeps. A permitted recycle is always behind the camera.
    let lap=team.lap
    if(time<=previous+1e-7)lap=team.previousLap
    else if(time<now-1e-7&&lap!==team.previousLap){
      lap=min(lap,max(team.previousLap,floor((distance-lane.at)/lane.span)))
    }
    const place=min(lane.far,max(lane.at,distance-lap*lane.span))
    evaluate(matrix,lane.r,place)
    attach(out,matrix,slot.attach)
    return true
  }
  function clock(id,time){
    if(time<=end||!slots[id])return time
    const {team}=slots[id]
    return end+(station(team,time)-team.start)/team.lane.r.speed
  }
  function rest(id,time){
    if(time<=end||!slots[id])return 0
    const {team}=slots[id]
    const u=time>=now?1:time<=previous?0:(time-previous)/(now-previous)
    const speed=team.oldSpeed+(team.speed-team.oldSpeed)*u
    const t=max(0,min(1,1-speed/(.876*team.lane.r.speed)))
    return t*t*(3-2*t)
  }
  return {end,lanes,slots,clock,root,advance,observe,rest}
}
