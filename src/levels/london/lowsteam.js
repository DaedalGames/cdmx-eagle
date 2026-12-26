// night-steam. The white steam low on an engine: cylinder cocks blowing at each beat, the safety valve lifting as the
// driver shuts off for the platform, and a wisp at the chimney of an engine standing with its fire in.
// A puff is worked out from the instant it left the engine. Nothing is stored between frames, so a seek, a pause or
// free flight sees the same steam. It is shed at the engine's own speed, then the air stops it and it is left behind.
import {locationOf} from './harbour.js'
import {wind} from './stack-profiles.js'
import {engineSeed} from './rail.js'
import {smooth} from '../../native/math.js'
import {cannon,railStation} from './cannon.js'

const {sin,max,min,hypot,exp,floor,abs}=Math
export const jetSlots=88
const reach=150
const chance=(n,k)=>{const v=sin((n%4096)*k+k)*43758.5453;return v-floor(v)}
// Along the engine, up from the rail and to the side, in metres. Speeds are relative to the engine.
const cock=[3.783,.719,.737],valve=[.372,3.343,0],fire=[-2.4,3.1,0]

export function lowSteam(troupe,c,time,visible,slots,first){
  const list=[],pose=new Float32Array(12),later=new Float32Array(12)
  function shed(m,at,from,jet,law,n,seed,fade){
    const a=time-at
    if(a<0||a>=law.life)return
    troupe.rootAt(m,max(0,at),pose);troupe.rootAt(m,max(0,at)+.05,later)
    const q=locationOf(pose,from),next=locationOf(later,from)
    const air=1-.792*smooth(93,128,railStation(q))
    const still=(1-exp(-law.drag*a))/law.drag
    const kick=k=>pose[4*k]*jet[0]+pose[4*k+1]*jet[1]+pose[4*k+2]*jet[2]
    const blow=[wind[0]*air,0,wind[1]*air]
    const at3=[0,1,2].map(k=>q[k]+((next[k]-q[k])*20+kick(k)-blow[k])*still+blow[k]*a)
    at3[1]+=law.rise*a*a/(.6+a)
    const r=law.lip+law.swell*(1-exp(-law.open*a))+law.grow*a
    const d=hypot(at3[0]-c.x,at3[1]-c.y,at3[2]-c.z)
    if(d>reach||!visible(...at3,r))return
    const density=law.water*fade*smooth(0,.05,a)*(1-smooth(.42*law.life,law.life,a))*(1-smooth(.7*reach,reach,d))/(1+law.thin*a)
    if(density<.004)return
    troupe.rootAt(m,time,later)
    const f=locationOf(later,fire),glow=1/(1+.55*((at3[0]-f[0])**2+(at3[1]-f[1])**2+(at3[2]-f[2])**2))
    const to=f.map((v,k)=>v-at3[k]),off=max(.001,hypot(...to)) // the bearing of the fire, for the lit side of a puff
    list.push({d,row:[...at3,r, ...to.map(v=>v/off),density, a,chance(n,17.13)*61+seed%7,law.kind,at3[1]>f[1]-.4?glow:0, 0,0,0,5]})
  }
  for(const m of troupe?.members||[]){
    if(m.a.kind!=='rail'||!m.a.funnels?.length||!m.wheel)continue
    troupe.rootAt(m,time,pose)
    if(hypot(pose[3]-c.x,pose[11]-c.z)>reach+30)continue
    const seed=engineSeed(m.a.id),turns=m.wheel(time),rate=(m.wheel(time+.05)-m.wheel(max(0,time-.05)))*10
    const pace=abs(rate*(m.a.metresPerCycle||0)),going=smooth(.5,1.6,pace)
    // Cocks. Four beats to a turn of the wheels, on alternate sides. Standing, they drip and sigh.
    if(going>0)for(let k=0,b=floor(turns*4);k<20;k++,b--){
      let at=time-(turns-b*.25)/rate
      for(let j=0;j<2;j++)at-=(m.wheel(max(0,at))-b*.25)/rate
      if(time-at>cocks.life)break
      const side=b&1?1:-1,push=.7+.6*chance(b,3.71)
      shed(m,at,[cock[0],cock[1],cock[2]*side],[2.4*push,-.3,4.6*push*side],cocks,b,seed,going*(.45+.55*chance(b,9.3)))
    }
    if(going<1)for(let k=0,n=floor(time/.38+seed);k<7;k++,n--){
      const side=n&1?1:-1
      shed(m,(n-seed)*.38,[cock[0],cock[1],cock[2]*side],[.5,-.1,1.7*side*(.6+.7*chance(n,3.71))],cocks,n,seed,(1-going)*.42*chance(n,5.9))
    }
    // Safety valve. It lifts as the engine slows. A standing engine blows off now and then.
    const lifts=t=>max(smooth(8.55,8.05,pace)*going,(1-going)*smooth(.1,.5,sin(.31*t+seed)))
    // Close enough together to leave as one feather. Eight a second hung in the air as single balls.
    for(let k=0,n=floor(time*15);k<29;k++,n--){
      const at=n/15,open=lifts(at)
      if(open>.02)shed(m,at,valve,[.7*(chance(n,2.3)-.5),3.73*(.85+.3*chance(n,6.1)),.9*(chance(n,4.7)-.5)],feather,n,seed,open*(.6+.4*chance(n,8.8)))
    }
    if(going<1)for(let k=0,n=floor(time*2.6+seed);k<9;k++,n--)
      shed(m,(n-seed)/2.6,m.a.funnels[0],[.2*(chance(n,2.3)-.5),2.1,.2*(chance(n,4.7)-.5)],wisp,n,seed,(1-going)*(.4+.6*chance(n,7.7)))
  }
  list.sort((a,b)=>b.d-a.d)
  const kept=list.slice(max(0,list.length-jetSlots))
  kept.forEach(({row},i)=>slots.set(row,16*(first+i)))
  return kept.length
}
const cocks={kind:0,life:1.17,drag:4.2,rise:.52,lip:.15,swell:.72,open:2.1,grow:.30,water:1.6,thin:1.9}
const feather={kind:1,life:1.9,drag:1.17,rise:1.69,lip:.13,swell:.92,open:1.9,grow:.36,water:2.5,thin:2.2}
const wisp={kind:2,life:3.2,drag:1.2,rise:.55,lip:.21,swell:.5,open:1.,grow:.26,water:1.5,thin:1.3}
