import {hullFamily} from './harbour.js'
import {smooth} from '../../native/math.js'
const {min,max,hypot,abs}=Math
// Keep the measured incident wave elevation and pressure history in
// step with the hulls present in this version of the river survey.
export function pressureChart(plan){
  const cargo=plan.actors?.[311],sweep=plan.actors?.[313]
  if(cargo?.kind==='coaster_run'&&cargo.drive&&sweep?.kind==='sweep'&&sweep.drive){
    return 'river/kelvin-redcap.json'
  }
  const vessel=plan.actors?.[198]
  return vessel?.kind==='barge'&&vessel.drive?'river/kelvin-liberty.json':'river/kelvin-pool.json'
}
// The chronological hull poses are exported with the fleet. For each
// short pressure interval, take both bow and stern tangents, then advect
// the response in the same tidal current as the visible capillary field.
// This reconstructs the wake exactly on any frame, including after a seek.
const old=new Float32Array(12)
export function course(b,time,cx,cz,values,base,poseAt){
  const m=b.pose,x=m[3]-cx,z=m[11]-cz
  const scale=max(.43,b.length/5.08),width=max(.14,.47*b.beam/scale)
  const side=b.drive<0?-1:1,speed=abs(b.drive)*(b.pace??1)
  if(!b.kelvin&&max(abs(x),abs(z))<50+1.37*b.length){
    values.set([x,z,side*m[0],side*m[8],.49*speed/Math.sqrt(scale),scale,-1,width],base++*8)
  }
  if(speed<.0001)return base
  for(let age=0;age<10;age++){
    const dt=.8*(age+.5)
    const a=poseAt(b.id,time-dt,old)
    const extrapolate=min(0,time-dt)
    const ax=a[0]*side,az=a[8]*side
    const x0=a[3]-cx+.68*(dt+extrapolate)+extrapolate*speed*ax
    const z0=a[11]-cz+.14*(dt+extrapolate)+extrapolate*speed*az
    const range=max(abs(x0),abs(z0)),reach=9+1.93*age+.5*b.length
    if(range>48+reach)continue
    const strength=(1-smooth(39+reach,48+reach,range))*Math.sqrt(scale)*min(1.6,.4*speed)
    const drag=1-.99*smooth(5.5,9.91,age)
    const weight=b.kelvin?.69:1
    for(let j=0;j<2;j++){
      const arm=(j?-.425:.412)*b.length
      const h=strength*(j?.031:.046)*drag*weight
      // The Kelvin field already includes the straight, steady-speed
      // history. Replace that part by the actual curved path, using the
      // equal and opposite straight response. No second bow wave when
      // travelling at constant heading in an undisturbed current.
      const x1=x0+arm*ax,z1=z0+arm*az
      if(b.kelvin){
        const ux=side*m[0],uz=side*m[8]
        const xx=x+ux*(arm-dt*speed),zz=z+uz*(arm-dt*speed)
        if(hypot(x1-xx,z1-zz)<.002&&abs(ux-ax)+abs(uz-az)<.0003)continue
        values.set([xx,zz,ux,uz,speed,-h,age,0],base++*8)
      }
      values.set([x1,z1,ax,az,speed,h,age,b.kelvin?0:j],base++*8)
    }
  }
  return base
}

// A repeated hull at the measured speed shares the steady pressure field.
// Its trajectory, transient pressure history and pace stay independent.
export function pressureFields(boats,layers){
  const entries=layers.map((l,i)=>{
    const actor=boats[l.id]
    if(!actor||abs(actor.drive/.514444-l.knots)>.003)throw Error('Incorrect Kelvin response for vessel '+l.id)
    return {l,i,actor}
  })
  const marked=new Set(layers.map(l=>l.id))
  for(const actor of boats){
    if(!actor.drive||marked.has(actor.id))continue
    const field=entries.find(({actor:a})=>hullFamily(a.kind)===hullFamily(actor.kind)&&
      a.length===actor.length&&
      a.beam===actor.beam&&abs(a.drive-actor.drive)<.0001)
    if(field)entries.push({l:field.l,i:field.i,actor})
  }
  for(const {actor} of entries)actor.kelvin=true
  return entries
}
