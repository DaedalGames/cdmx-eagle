// Advection in metres. The motion clock is authoritative, even on a seek.
// Reconstruct the last four seconds at the *then* funnel position. A
// detached cloud does not move forward with the locomotive that shed it.
import {locationOf} from './harbour.js'
import {wind} from './stack-profiles.js'
import {draught,engineSeed} from './rail.js'
import {smooth} from '../../native/math.js'
import {cannon,railStation} from './cannon.js'
import {rolling} from './exhaust.js' // night-steam

const {cos,sin,hypot,min,max,abs,exp,PI}=Math
export const width=160,height=56,depth=64
export const pitch=16+8*width
const steps=40
const life=4
const axis=cannon.axis
const aboveBox=s=>smooth(3.04,8.51,abs(s-cannon.station))

// The throat projects across the river. Steam released under its
// transverse iron cannot climb until the packet has drifted clear.
function release(company,m,p,pose,now,a,seed){
  const t=max(0,now-a)
  company.rootAt(m,t,pose)
  const q=locationOf(pose,p)
  const s=railStation(q)
  const cover=smooth(93,128,s)
  const breeze=1.-.792*cover
  const distance=m.wheel(t)
  const dx=wind[0]*breeze*a,dz=wind[1]*breeze*a
  const free=aboveBox(s)*aboveBox(s+dx*axis[0]+dz*axis[1])
  const valve=8*PI*distance
  const damp=1.-exp(-5*a)
  const pull=draught(t,seed)
  const phase=seed+1.572*t
  // Four cylinder exhausts to each turn of the coupled wheels.
  // The high-frequency pulse reaches the nozzle first. Successive
  // jets entrain the last, sharing a slower roll higher in the plume.
  const roll=cos(valve*.25+.723*a+seed)
  const lift=(2.37*(1.-exp(-2.91*a))+1.213*a)*(.19+.81*free)
  const rise=lift*(1.+.213*(pull-1.)+.069*sin(phase+.382*a))*(1.-.116*cover)
          +damp*free*(.192*roll+.187*sin(phase*2.343+1.57*a))
  const spread=(.193+.628*(1.-exp(-3.81*a))+.474*a)*(.73+.27*free)
  const side=spread*damp*(.331*cos(phase)+.268*sin(phase*2.16-.73*a)-.185*sin(valve*.25+.763*a))
  const x=q[0]+dx+axis[1]*side
  const z=q[2]+dz-axis[0]*side
  const y=q[1]+rise
  return {x,y,z,spread,draught:pull,valve,free,t}
}

export function downwind(company,m,p,time,bank,slot,coverage=1){
  const pose=new Float32Array(12)
  const seed=engineSeed(m.a.id)
  const row=[]
  for(let i=0;i<=steps;i++)row.push(release(company,m,p,pose,time,life*i/steps,seed))
  const head=row[0],tail=row[steps]
  const dx=tail.x-head.x,dz=tail.z-head.z
  const span=hypot(dx,dz)
  if(span<1.6)return 0
  const u=dx/span,v=dz/span
  const length=span+1.4
  const high=10.1,wide=10.8
  let last=-1
  for(const q of row){
    const x=q.x-head.x,z=q.z-head.z
    q.long=max(last+.003,x*u+z*v)
    q.cross=z*u-x*v
    last=q.long
  }
  let j=1
  const at=slot*pitch
  // The three local axes are the projected path, horizontal transverse
  // and up. The grid follows the air, independent of the chase lens.
  bank.set([head.x,head.y,head.z,seed, u,v,length,wide, high,-.62,-wide*.5,-1.088,
      1/length,1/wide,1/high,time],at)
  for(let i=0;i<width;i++){
    const x=(i+.5)*length/width-.62
    while(j<steps&&row[j].long<x)j++
    const a=row[j-1],b=row[j]
    const k=max(0,min(1,(x-a.long)/(b.long-a.long)))
    const age=(j-1+k)*life/steps
    const lerp=name=>a[name]+(b[name]-a[name])*k
    const valve=lerp('valve')
    const beat=.5+.5*cos(valve-.51*age)
    const jet=.22+1.76*beat*beat
    const release=1.-smooth(.133,.873,age)
    const roll=.239*cos(.25*valve-.626*age+seed)+.16*sin(.5*valve+.78*age)
    const charge=lerp('draught')*(1.+release*(jet-1.)+roll*(1.-release))
    const gate=smooth(-.267,.085,x)*(1.-smooth(2.46,life,age))
    const size=lerp('spread')*(1.+release*(jet-1.)*.32+roll*(1.-release)*.42)
    const hue=.5+.5*sin(lerp('t')*1.41+seed)
    bank.set([lerp('cross'),lerp('y')-head.y,size,age,
      charge*gate,lerp('free'),hue,coverage],at+16+i*8)
  }
  return 1
}
// The first moving engine in the shed gets the solved exhaust cycle.
export function plumeBank(capacity,stroke=null){
  const data=new Float32Array(max(1,capacity)*pitch)
  let count=0,dense=false,taken=false
  return {
    data,
    begin(level=0){count=0;dense=level>0;taken=false}, // night-steam: level picks the exhaust in exhaust.js
    get count(){return count},
    get solved(){return taken},
    charge(troupe,m,p,time,s,d){
      if(!m.wheel||d>=249)return null
      const pace=abs(m.wheel(time+.11)-m.wheel(max(0,time-.11)))*abs(m.a.metresPerCycle||0)/.22
      const weight=(1-smooth(158,249,d))*smooth(.8,3.12,pace)
      if(weight<=0)return null
      if(count>=capacity)throw Error('More moving blastpipes than the timetable')
      if(dense&&stroke&&!taken){
        stroke(troupe,m,p,time,data,count*pitch,weight)
        taken=true
      }else if(!(dense?rolling:downwind)(troupe,m,p,time,data,count,dense?weight:weight*s.profile[3]))return null // night-steam
      const volume={...s,opacity:weight,d,seed:count,mode:4,solved:taken&&count===0}
      count++
      return {volume,weight}
    },
  }
}
