// The 1819 approach continues to its old toe. At the northern end both
// footways now turn the corner and meet the crown of Upper Thames Street.
// Install the road AND the stone flags before building the contact, rain,
// shadow and reflection views. Neither old strip may survive in the horizon.
const surfaces=[
  ['junction.bed','iron.deck.Queen Street Place.0',13680,20520,
   'a43fa67ef44722048d9877c5bde640fb07437a11af5489d0c38b645362954185'],
  ['junction.flags','iron.flags.Queen Street Place.decor.0',25680,38520,
   '6c552853ac35382542ae20701c8bf09370ad319d1062cb54b812cc704a8bd527'],
]
const stationary=p=>p&&!p.actors&&!p.instances&&!p.performers&&p.rig==null
function located(p){
  if(p.min?.length!==3||p.max?.length!==3)return false
  const low=[302.6,6.0,-94],high=[362.4,11.8,20.5]
  return low.every((a,i)=>a<=p.min[i]&&p.min[i]<p.max[i]&&p.max[i]<=high[i])
}
export function returnKerbs(plan,pages,cache){
  const addition=pages.filter(p=>p.name.startsWith('junction.'))
  if(addition.length!==surfaces.length)throw Error('Incomplete Queen Street Place junction')
  const fit=surfaces.map(([label,name,nv,ne,source])=>{
    const i=plan.chunks.findIndex(p=>p.name===name)
    const road=plan.chunks[i],p=addition.find(q=>q.name===label)
    if(!stationary(road)||road.nv!==nv||road.ne!==ne||road.file!=='surveyZ/'+name+'.bin'||
       plan.chunks.some((q,j)=>q.name===name&&j!==i)||!stationary(p)||p.replaces!==name||
       p.collision!==road.collision||p.sourceSHA256!==source||!located(p)||
       !/^[a-f0-9]{64}$/.test(p.sha256)||p.file!=='additions/'+p.sha256.slice(0,12)+'/'+label+'.bin'||
       !Number.isSafeInteger(p.nv)||!Number.isSafeInteger(p.ne)||p.nv<3||p.ne<3||p.ne%3!==0)
      throw Error('Mismatched Queen Street Place page '+label)
    return {i,p,name}
  })
  const chunks=plan.chunks.slice()
  for(const {i,p,name} of fit){
    cache?.retire(i,p)
    chunks[i]={...p,name}
  }
  return {...plan,chunks}
}
