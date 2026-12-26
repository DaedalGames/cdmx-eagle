// night-steam. The exhaust of a locomotive working into the train shed, laid back over its coaches.
// Every beat is its own mass of steam: four to a turn of the wheels, none quite like the last. Each keeps the
// place where it left the chimney, so the cloud stays behind while the engine runs on, and a seek replays it.
// The buffer layout is the one in blastpipe.js. The wider envelope selects the matching field in exhaust.wgsl.
import {locationOf} from './harbour.js'
import {wind} from './stack-profiles.js'
import {draught,engineSeed} from './rail.js'
import {smooth} from '../../native/math.js'
import {cannon,railStation} from './cannon.js'
import {width,pitch} from './blastpipe.js'

const {cos,sin,hypot,min,max,abs,exp,floor,PI}=Math
export const rollWidth=12.4
const rollHeight=11,floorBelow=-1.9
const steps=40,life=4
const axis=cannon.axis
const aboveBox=s=>smooth(3.04,8.51,abs(s-cannon.station))
const chance=(beat,k)=>{const v=sin(beat*k)*43758.5453;return v-floor(v)}

function release(company,m,p,pose,now,a,seed){
  const t=max(0,now-a)
  company.rootAt(m,t,pose)
  const q=locationOf(pose,p),s=railStation(q)
  const cover=smooth(93,128,s)
  const breeze=1.-.792*cover
  const dx=wind[0]*breeze*a,dz=wind[1]*breeze*a
  const free=aboveBox(s)*aboveBox(s+dx*axis[0]+dz*axis[1])
  // The blast lifts it clear of the chimney. Then the slipstream bends it flat and only its warmth carries it up.
  const rise=(1.55*(1-exp(-3.4*a))+(.62-.18*cover)*a)*(1+.1*sin(seed+2.04*t))*(.19+.81*free)
  const spread=(.205+.6*(1-exp(-3.1*a))+.4*a)*(.73+.27*free)
  const sway=.33*spread*sin(1.9*t+seed)*(1-exp(-3*a))
  return {x:q[0]+dx+axis[1]*sway,z:q[2]+dz-axis[0]*sway,y:q[1]+rise,spread,draught:draught(t,seed),
    valve:8*PI*m.wheel(t),free,t}
}
export function rolling(company,m,p,time,bank,slot,coverage=1){
  const pose=new Float32Array(12),seed=engineSeed(m.a.id),row=[]
  for(let i=0;i<=steps;i++)row.push(release(company,m,p,pose,time,life*i/steps,seed))
  const head=row[0],tail=row[steps]
  const dx=tail.x-head.x,dz=tail.z-head.z,span=hypot(dx,dz)
  if(span<1.6)return 0
  const u=dx/span,v=dz/span,length=span+1.4
  let last=-1
  for(const q of row){
    const x=q.x-head.x,z=q.z-head.z
    q.long=max(last+.003,x*u+z*v);q.cross=z*u-x*v;last=q.long
  }
  const at=slot*pitch
  bank.set([head.x,head.y,head.z,seed, u,v,length,rollWidth, rollHeight,-.62,-rollWidth*.5,floorBelow,
    1/length,1/rollWidth,1/rollHeight,time],at)
  let j=1
  for(let i=0;i<width;i++){
    const x=(i+.5)*length/width-.62
    while(j<steps&&row[j].long<x)j++
    const a=row[j-1],b=row[j],k=max(0,min(1,(x-a.long)/(b.long-a.long)))
    const lerp=name=>a[name]+(b[name]-a[name])*k
    const age=(j-1+k)*life/steps,valve=lerp('valve'),spread=lerp('spread')
    const beat=floor(valve/(2*PI)+.5),pulse=.5+.5*cos(valve)
    const keep=(1-smooth(.5,2.1,age))*smooth(0,.12,age),grown=smooth(.02,.25,age)
    const force=.35+.85*chance(beat,12.9898)
    const size=spread*(1+keep*grown*.92*force*(pulse-.45))
    const hop=keep*spread*pulse*(chance(beat,78.233)-.42)*1.25*smooth(.05,.5,age)
    const aside=keep*spread*pulse*(chance(beat,37.719)-.5)*.9
    const jet=1+(1-smooth(.5,2.1,age))*(.1+1.7*force*pulse**1.4-1)
    const gate=smooth(-.267,.085,x)*(1-smooth(2.88,life,age))
    bank.set([lerp('cross')+aside,lerp('y')-head.y+hop,size,age,
      lerp('draught')*jet*gate,lerp('free'),.5+.5*sin(lerp('t')*1.41+seed),coverage],at+16+i*8)
  }
  return 1
}
