// Keep the physical branches and their moving cards in one coordinate
// frame. The same contact profile is available in unattended flight tests.
import {crownStrength} from '../../native/foliage.js'
import {creaBeds,orchardTrees,pergole} from './crea.js'
export function grove(city,ground,scene=null){
  const cores=[.335,.198,.312,.211,.372,.339]
  const trees=orchardTrees(city.plan)
  for(const [x,y,z,w,h,d,a,t,wind,c] of trees){
    const crown=scene?.pack?.crowns?.[t]
    ground.plant(x,y,z,h*1.047,cores[t]*Math.max(w,h,d),[t,a,w,h,d,crown,wind])
    city.trees.push([x,y,z,h,t,a])
    if(!scene?.place)continue
    scene.grounding?.seat(x,y,z,(t===1||t===3?.031:.048)*w,h,.91,1)
    const q=Math.min(1.37,.514+.0551*h)
    const far=Math.abs(x)>675||Math.abs(z)>668
    const masks=[27,27,27,27,19,far?223:95,far?223:95,3]
    const ranges=[111*q,92*q,135*q,129*q,16.4+Math.min(6.4,h*.493),328*q,328*q,2856]
    const near=[0,0,0,0,0,ranges[0],ranges[2],ranges[6]]
    for(let i=0;i<ranges.length;i++){
      if(i===4&&t===4)continue
      scene.place('crown'+t+i,x,y,z,a,w,h,d,i<2||i===5?0xe2cab7:c,ranges[i],masks[i],near[i],[wind,crownStrength[i],t,i===4?ranges[4]:i===3?161:247])
    }
  }
  if(scene?.pack?.models?.['E/edge00']&&scene.place){
    creaBeds(city.plan,(...args)=>scene.place(...args),trees)
  }
  pergole(city.plan,ground,scene)
}
