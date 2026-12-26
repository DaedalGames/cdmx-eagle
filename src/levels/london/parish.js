import {register} from './register.js'
const rows=register('parish')
// West of the river station. Each surveyed gate, pavement and service
// yard retains its room. Keep one real fishtail, crown glass, lighter's
// bars and tapered cast-iron base, shared by all the new street stands.

import {eastPosts} from './east-lamps.js'
const rise=3.80
export function parishLamps(){
  return rows.map(([x,z,y,,,power],i)=>({
    name:'Churchyard lane '+(i+1),pos:[x,y+rise,z],color:[1,.458,.174],radius:.184,power
  }))
}
export function parishIron(piece,blob,pattern){
  const one={source:[0,rise,0],aim:[1,0,0]}
  const master=eastPosts(piece,blob,pattern,[one])
  const instances=rows.map(([x,z,y,c,s])=>{
    const inv=1/Math.hypot(c,s)
    c*=inv;s*=inv
    return [c,0,-s,x,0,1,0,y,s,0,c,z]
  })
  return {...master,name:'parish.stands',instances}
}
