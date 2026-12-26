import {millWorks} from './mill-race.js'
import {wetPaper} from './paper.js'
import {layCrossing,meetDeck} from './crossings.js'
import {morningRush,riverWork} from './tideway.js'
import {skylines} from './skylines.js'
import {shutters} from './shutters.js'
// Native circulation on the reconstructed street segments. The exact
// walking, boarding and trading patterns are contemporary inventions.
import {casting} from './company.js'
import {walkDistrict} from './precinct.js'
import {position,crewFinish} from './traffic.js'
import {manner,reaction,contacts} from '../../native/commons.js'
import {neighbours} from '../../native/neighbours.js'
import {advanceResponses,anchor} from '../../native/encounters.js'
import {random} from '../../native/math.js'
import {clamp} from '../../flight.js'
import {walkRialto,onStairs} from './rialto-walk.js'
import {shipping} from './shipping.js'

const {PI,min,max,sin,cos,abs,hypot,floor,atan2}=Math
const LIVE=27,tau=2*PI
const basename=(n,lev)=>'E/street/'+n+'-'+lev
const rigs=[2,1,5,3,4,9,8,10,12,9,5,11,0]
function fit(pack){
  // Joint locations from the actual clothing block. Reuse the stance,
  // anticipation, foot plant and gestures of the shared game. There are
  // no ties into the other city's texture or landmark catalogue.
  const arm=s=>[[s*.102,.864,0],[s*.102,.453,0],[s*.102,.052,0],[s*.208,1.369,.003],[s*.241,1.075,.02],[s*.247,.821,.053]]
  pack.performers=pack.performers.map((q,i)=>{
    const m=pack.models['actor'+i+'0']
    if(m)m.drapes={}
    return [[0,.876,0],[0,.946,0],[0,1.072,0],[0,1.44,.01],[0,1.501,.018],...arm(1),...arm(-1)]
  })
}
function reserve(scene,name,n){
  const m=scene.pack.models[name]
  if(m)m.passMask|=LIVE
  scene.reserve(name,n)
}
function planQuarter(city,ground){
  const P=city.plan,venice=P.id==='venice'
  const R=random(venice?653416:348033),range=(a,b)=>a+R()*(b-a),pick=a=>a[floor(R()*a.length)]
  const paints=venice?[0xbb876a,0x9eafbb,0xb9b9ac,0xe2d5ca,0xe0ae82,0xd1dbd3,0xd8e0ac,0xffdcb3,0xd6aaa6,0xbfc6da,0x856864,0x637582]:
    [0xbcc9d3,0xefcd97,0xb78059,0xe6d2ac,0xc7ccbf,0x8e919d,0xa78991,0x95ac91,0xce997d,0x93989e,0xc9c8c2,0xffeed8]
  const people=[]
  const rialto=P.portals.find(e=>e[0]==='rialto')
  function person(x,y,z,a,job,costume,size,lane=null,radius=0,speed=0,phase=0){
    const porter=costume===12,id=people.length,kind=rigs[costume]
    const seed=R()*tau
    const p={x,y,z,a,lane,walker:!!lane,job,kind,costume,size,width:size*range(.928,1.095),phase,speed,radius,
      seed,paint:pick(paints),rate:lane?speed*tau/(size*1.38):range(1.138,2.192),motion:[id,kind,0,0],
      approach:0,disturbance:0,look:0,behavior:R(),step:lane?min(1.06,.78*speed):0,exchange:null,procession:null,
      advance:0,walkTime:0,companion:0,narrow:0,range:Infinity,resting:false,stoppage:0,preparing:0,spin:0,
      sprig:porter?undefined:false,batch:0,slot:0,sample:-1,deal:0,onStep:false,travel:null}
    manner(p,id)
    people.push(p)
    return p
  }
  for(let [x,z,u,v,r,n,bridge,way] of P.walks){
    const d=hypot(u-x,v-z),dx=(u-x)/d,dz=(v-z)/d
    const lane={x,z,dx,dz,length:d,yaw:atan2(dx,dz),corridor:r,bridge}
    if(bridge>=3&&way)layCrossing(lane,P.vaults[bridge-3],way,!!P.rioBoats)
    const L=lane.length
    if(bridge===1){lane.c=cos(rialto[4]);lane.s=sin(rialto[4]);lane.x0=rialto[1];lane.z0=rialto[3]}
    const cruise=range(1,1.465)*((bridge===1||lane.crossing) ? .847 : 1)
    const start=R()
    let last=null
    for(let i=0;i<n;i++){
      const rad=r*range(.716,.992),k=R()<.106?12:floor(R()*12)
      const size=range(.91,1.051)
      let phase=((start+(i+range(-.19,.19))/n)%1)*2*(L+PI*rad)
      // Friends walking in two groups leave a gap between them. Their
      // starting places are the same at every departure. They keep their
      // real stride clocks, approach responses and personal space.
      if(lane.crossing?.key==='BARETE'){
        const half=L+PI*rad
        phase=(14+(i<4?i*1.95:half+(i-4)*1.95))%(half*2)
      }
      const p=person(x,1.15,z,lane.yaw,0,k,size,lane,rad,cruise*range(.943,1.031),phase)
      if(!bridge&&L>10&&r>1.039&&last&&!last.clan&&R()<.144){
        last.clan=p.clan=22000+p.id
        last.companion=-.343;p.companion=.343
        p.radius=last.radius=r*.62
        last.partner=-1;p.partner=1
        p.speed=last.speed;p.rate=p.speed*tau/(size*1.38)
        p.phase=last.phase+range(-.318,.418)
      }else if(!bridge&&r>1&&L>11&&R()<.218){
        p.pause={period:2*(L+PI*rad)/p.speed,duration:range(1.6,5.41),where:range(1,L-1),turn:lane.yaw+PI*.36}
      }
      last=p
    }
  }
  // The near-side of the counter is open for access. A keeper stands
  // under each shade, aware of a close swoop past the table.
  for(const [x,y,z,a,k]of P.traders){
    const p=person(x,y,z,a,1,(k*5+floor(R()*8))%12,range(.924,1.044))
    p.freedom=.039;p.quayside=true
  }
  for(const [x,y,z,a,size,k,action,key]of P.actors){
    if((key.startsWith('landing')||key.startsWith('porter'))&&ground.land(x,z)===0&&y<1)continue
    // Theatre galleries and benches retain their hand fitted floor datums.
    const seated=action==='peer'||action==='listen'
    const p=person(x,y,z,a,seated?6:action==='reckon'?1:action==='barter'?2:0,k??3,size)
    p.freedom=seated?0:.08
  }
  if(P.rialto)walkRialto(people,rialto)
  if(venice)for(const [x,y,z,angle,costume,size,job,paint,featured,prop]of city.level.film.company){
    const p=person(x,y,z,angle,job,costume,size)
    p.freedom=.022;p.film=true;p.paint=paint;p.feature=featured;p.prop=prop
  }
  return people
}
function locate(p,time,land){
  position(p,time-(p.stoppage||0))
  const l=p.lane
  if(l.rialto){
    p.walkTime=time-(p.stoppage||0)
    onStairs(p,false)
  }else if(l.bridge===1){
    const u=(p.x-l.x0)*l.c-(p.z-l.z0)*l.s
    p.y=9.174-max(0,abs(u)-2.11)*.365
    p.grade=abs(u)<2.11?0:Math.sign(-u)*(sin(p.a)*l.c-cos(p.a)*l.s)*.365
  }else if(l.bridge===2){
    p.y=7.881
  }else if(l.crossing){
    meetDeck(p,l)
  }else p.y=land(p.x,p.z)+.024
}
export function quarters(scene,city,ground){
  morningRush(city.plan)
  riverWork(city.plan)
  const people=planQuarter(city,ground)
  const drawPaper=wetPaper(scene,city),mills=millWorks(scene,city.plan)
  const drawScreens=shutters(scene,city)
  const birds=skylines(scene,city)
  const skin=scene.pack
  fit(skin)
  const commerce=shipping(scene,city,people.length)
  const {boats,riders}=commerce,population=people.length+boats.length+riders.length
  const parts=scene.company=casting(max(64,population),boats.length+riders.length)
  const groups=[]
  for(let c=0;c<=12;c++){
    const n=people.reduce((s,p)=>s+(p.costume===c),0)+boats.filter(b=>b.costume===c).length+riders.filter(p=>p.costume===c).length
    groups[c]=[0,1,2,3].map(l=>basename(c,l))
    if(n)for(let name of groups[c])reserve(scene,name,n+3)
  }
  if(city.plan.id==='venice')for(const k of new Set(city.level.film.company.map(a=>a[8]).filter(Boolean))){
    const key='Camera/neighbour/'+k
    if(scene.pack.models[key])reserve(scene,key,people.filter(p=>p.feature===k).length+1)
  }
  const near=city.sighted=[],physical=city.nearby=[],region=[]
  const witness=neighbours(ground),district=walkDistrict(people)
  const stats={people:people.length,walking:people.filter(p=>p.lane).length,standing:people.filter(p=>!p.lane).length,boats:boats.length,passengers:riders.length}
  let last=-1
  function update(time,dt,camera,state,boatsOnly=false,eye=camera.position){
    const playback=state.replay,eyeDraw=camera.position,looking=eye!==eyeDraw
    const reset=abs(time-(playback?.last??last))>.23
    parts.reset()
    if(!boatsOnly&&!playback)advanceResponses(state,dt)
    if(playback)playback.last=time
    else if(!boatsOnly)last=time
    commerce.move(time,dt,state,reset)
    if(boatsOnly)return
    parts.frame(eyeDraw,time,dt,reset,state.p)
    drawScreens(state,eyeDraw)
    drawPaper(state,eyeDraw,time)
    stats.mills=mills(time,eyeDraw)
    birds(time,dt,state,eyeDraw,stats)
    witness.gather(state)
    const onWater=commerce.draw(parts,groups,witness,time,dt,state,reset,eye,eyeDraw)
    near.length=region.length=0
    const candidates=district(eye)
    stats.candidates=candidates.length
    for(const actor of candidates){
      const p=playback?playback.get(actor):actor
      if(p.lane)locate(p,time,city.land)
      const d=(eye.x-p.x)**2+(eye.z-p.z)**2+(eye.y-p.y-.915*p.size)**2
      if(d>244**2){p.range=Infinity;continue}
      p.range=d;region.push(p)
      const close=d<33**2
      const stay=!close&&!playback&&witness.local(p)
      reaction(p,state,dt,time,reset,d,false,stay)
      if(close||stay)near.push(p)
    }
    if(!playback){
      if(witness.active)witness.choose(near)
      for(const p of near)witness.listen(p,state,dt)
    }
    const active=playback?.physical??physical
    contacts(near,active,state,ground,scene.grounding,dt,witness)
    let alarms=0
    for(const p of region){
      const d=looking?(p.x-eyeDraw.x)**2+(p.z-eyeDraw.z)**2+(eyeDraw.y-p.y-.91*p.size)**2:p.range
      const lod=d<21**2?0:d<44**2?1:d<96**2?2:3
      if(p.disturbance>.34||p.response)alarms++
      const pose=p.motion
      pose[2]=p.seed+(p.lane?p.walkTime:time)*p.rate
      pose[3]=p.lane?(1-p.still)*(1-p.stop)*(1-(p.response?.hold||0)):0
      const turn=(p.pivot*(1-.77*p.still)+p.watchTurn)*p.authority
      p.drawA=p.a+(p.job>=5?0:p.lane?turn:.061*sin(p.seed+time*.722)+.184*p.look)
      if(p.response)anchor(p)
      if(playback)playback.restore(p)
      if(p.lane?.rialto)onStairs(p,true)
      const special=p.feature?'Camera/neighbour/'+p.feature:null
      const use=special&&scene.pack.models[special]&&d<72*72
      pose[1]=use?scene.pack.models[special].head:p.kind
      if(use&&p.prop)pose[3]=-p.prop
      const i=scene.place(use?special:groups[p.costume][lod],p.drawX,p.y,p.drawZ,p.drawA,p.width,p.size,p.size,p.paint,248,LIVE,0,pose,crewFinish(p,state.elapsed))
      parts.cue(i,p.seed,p.behavior,p.job,clamp(p.look-turn*.882,-1.45,1.45),p.disturbance,time,p.pitch,p)
    }
    stats.active=region.length;stats.nearby=near.length;stats.reacting=alarms+onWater;stats.contacts=active.length
    stats.underway=commerce.active;stats.boatReactions=onWater
  }
  return {population,people,boats,riders,near,stalls:city.plan.traders,pairs:[],stats,update,
    restart(){last=-Infinity;physical.length=0;near.length=0;commerce.restart()}}
}
