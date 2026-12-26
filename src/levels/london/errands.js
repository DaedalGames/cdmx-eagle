import {register} from './register.js'
const lane=register('errands')
const platforms=register('passengers')
const landing=register('quay-walk')
// An uninterrupted pavement route in the original actor system. Local +X
// is forward. Normals and walking speed use the surveyed street grade.



const {floor,hypot}=Math

export function marketCrowd(plan){
  if(plan.edition!=='surveyZ'||!plan.stepsAside||!plan.cast||plan.errands)
    throw Error('Vintry requires the surveyed winter costumes')
  return contribute(plan,[lane],'errands','Upper Thames Street')
}

export function onPlatforms(plan){
  if(plan.edition!=='surveyZ'||!plan.errands||plan.passengers)
    throw Error('Cannon Street passengers need the dressed survey')
  return contribute(plan,platforms,'passengers','Cannon Street')
}

export function onQuay(plan){
  if(plan.edition!=='surveyZ'||!plan.passengers||plan.dockers)
    throw Error('The east quay needs the winter passenger list')
  return contribute(plan,landing,'dockers','Queenhithe')
}

function contribute(plan,paths,numberField,place){
  const people=plan.cast.slice(),roles=new Map()
  for(const route of paths){
    const {length,step,speed,points,cast}=route
    if(!(Math.abs(step*points.length-length)<1e-6&&points.length>=100&&speed>0))
      throw Error('Incomplete walking path at '+place)
    for(const {rig,at,phase,number,scale,stride} of cast){
      if(!(at>=0&&at<length&&phase>=0&&phase<1&&stride>1&&stride<1.4&&scale>=.85&&scale<=1.2))
        throw Error('Bad walking clock at '+place+' '+number)
      const outfit=plan.rigs[rig]
      if(!outfit||outfit.parts!==12||outfit.clips[0].frames!==64)
        throw Error('Missing fitted costume '+rig)
      const id=people.length
      people.push({id,rig,kind:'foot',clip:0,phase,rate:speed/(scale*stride),
        errand:{at,scale,route},label:place+'   /   '+number})
      if(!roles.has(rig))roles.set(rig,[])
      roles.get(rig).push(id)
    }
  }
  const found=new Set()
  const chunks=plan.chunks.map(c=>{
    if(!roles.has(c.rig)||!c.performers?.length)return c
    found.add(c.rig)
    return {...c,performers:c.performers.concat(roles.get(c.rig))}
  })
  if(roles.size!==found.size)throw Error('Street actor has no visible costume')
  return {...plan,chunks,cast:people,[numberField]:people.length-plan.cast.length}
}

export function stepAlong(out,person,time){
  const {length,step,speed,reference,points}=person.route||lane
  const distance=person.at+(time-reference)*speed
  const t=(distance-length*floor(distance/length))/step
  const i=floor(t),f=t-i,h=1-f,n=points.length
  const a=points[i%n],b=points[(i+1)%n]
  const dx=h*a[3]+f*b[3],dy=h*a[4]+f*b[4],dz=h*a[5]+f*b[5]
  const size=person.scale,r=size/hypot(dx,dy,dz),q=size/hypot(dx,dz)
  const x=dx*r,y=dy*r,z=dz*r,s=-dz*q,c=dx*q
  out[0]=x;out[1]=-c*y/size;out[2]=s;out[3]=h*a[0]+f*b[0]
  out[4]=y;out[5]=(c*x-s*z)/size;out[6]=0;out[7]=h*a[1]+f*b[1]
  out[8]=z;out[9]=s*y/size;out[10]=c;out[11]=h*a[2]+f*b[2]
  return out
}
