import {register} from './register.js'
const turns=register('hire')
const town=register('turnouts')
// The Thames jobs and the City teams. Horse, hand, reins and shaft
// share one rigid carriage transform. The articulation uses wheel travel,
// with zero translation and planted shoes before and after the journey.


const {min,max,hypot,floor}=Math

export function carriages(plan){
  if(plan.edition!=='surveyZ'||!plan.errands||plan.hires)throw Error('Missing surveyed street')
  return assign(plan,turns,false)
}
export function lateTraffic(plan){
  if(plan.edition!=='surveyZ'||plan.hires!==turns.length)throw Error('Missing Upper Thames jobs')
  return assign(plan,town,true)
}
function assign(plan,jobs,parish){
  const cast=plan.cast.slice(),roles=new Map()
  let train=1+cast.reduce((a,b)=>max(a,b.train??0),0)
  for(const q of jobs){
    if(!q.samples.length||Math.abs((q.samples.length-1)*q.step-q.metres)>1e-5||
       q.speed<=0||q.unit<=0||q.attach<1.8||q.metres<=q.ramp*q.speed)throw Error('No cab rank for '+q.name)
    for(let j=0;j<q.roles.length;j++){
      const role=q.roles[j],model=plan.cast[q.root+j]
      if(model.kind!==role.kind||model.rig!==role.rig||model.train!==plan.cast[q.root].train||
         j>0&&!plan.rigs[role.rig].idle)throw Error('Incomplete '+q.name)
      const id=cast.length,hire={turn:q,horse:j>0,offset:role.offset??0,parish}
      const road=parish?'City':'Upper Thames Street'
      const a={id,rig:model.rig,clip:model.clip,phase:model.phase,rate:model.rate,
        kind:model.kind,label:road+'   /   '+q.name+'   /   '+model.kind,train,hire}
      if(model.lamps)a.lamps=model.lamps
      if(!roles.has(model.rig))roles.set(model.rig,[])
      roles.get(model.rig).push(id)
      cast.push(a)
    }
    train++
  }
  const enrolled=new Set()
  const chunks=plan.chunks.map(c=>{
    if(!c.performers?.length||!roles.has(c.rig))return c
    enrolled.add(c.rig)
    return {...c,performers:c.performers.concat(roles.get(c.rig))}
  })
  if(enrolled.size!==roles.size)throw Error('Missing horse or driver')
  return {...plan,cast,chunks,hires:(plan.hires||0)+jobs.length}
}

// Travel is the integral of a smoothstep start and stop at either end.
function walk(u){return u*u*u*(1.-.5*u)}
export function travel(q,t){
  const a=t-q.start,b=q.metres/q.speed+q.ramp-a
  if(a<=0)return 0
  if(b<=0)return q.metres
  if(a<q.ramp)return q.speed*q.ramp*walk(a/q.ramp)
  if(b<q.ramp)return q.metres-q.speed*q.ramp*walk(b/q.ramp)
  return (a-.5*q.ramp)*q.speed
}
export function planted(q,t){
  const a=t-q.start
  const r=max(0,min(1,min(a,q.metres/q.speed+q.ramp-a)/q.ramp))
  return 1-r*r*(3-2*r)
}

export function hireRoot(out,{turn:q,horse,offset=0},t){
  const at=travel(q,t)/q.step
  const k=min(floor(at),q.samples.length-2),b=at-k,a=1-b
  const p=q.samples[k],r=q.samples[k+1]
  const x=a*p[3]+b*r[3],y=a*p[4]+b*r[4],z=a*p[5]+b*r[5]
  const s=horse?q.scale:1,d=horse?q.attach:0
  const l=hypot(x,z),h=hypot(l,y),m=s/h
  out[0]=m*x;out[1]=-m*y*x/l;out[2]=-s*z/l;out[3]=a*p[0]+b*r[0]+x*d/h-offset*z/l
  out[4]=m*y;out[5]=m*l;out[6]=0;out[7]=a*p[1]+b*r[1]+y*d/h
  out[8]=m*z;out[9]=-m*y*z/l;out[10]=s*x/l;out[11]=a*p[2]+b*r[2]+z*d/h+offset*x/l
  return out
}
