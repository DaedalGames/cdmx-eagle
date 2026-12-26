// Thames Conservancy side screens, as printed in Dickens's Dictionary
// of the Thames (1885), “Lights”. The two apertures extend ten points
// from the bow on their own sides. Hull +X is forward, +Z starboard.
export function sideOf(type){
  return type==='Port'?-1:type==='Starboard'?1:0
}
const s=Math.sin(Math.PI/8),c=Math.cos(Math.PI/8)
export function sectorPlanes(light,buffer,index){
  const m=light.mount,side=sideOf(light.type)
  const guide=light.type==='Guide'
  if((!side&&!guide)||!m){
    buffer.fill(0,index,index+4)
    return
  }
  const size=Math.hypot(m[0],m[8])
  if(size<.01)throw Error('Missing heading for a ship light')
  const x=m[0]/size,z=m[8]/size
  if(guide){
    // Four points either side of dead astern. The staff and physical
    // screen still cast shadows within that sector.
    const k=Math.SQRT1_2
    buffer[index]=(-x-z)*k
    buffer[index+1]=(x-z)*k
    buffer[index+2]=(z-x)*k
    buffer[index+3]=(-x-z)*k
    return
  }
  // Inward normals of the two screen planes in East, South order.
  const u=-side*z,v=side*x
  buffer[index]=u
  buffer[index+1]=v
  buffer[index+2]=c*x+s*u
  buffer[index+3]=c*z+s*v
}

// Register every visible glass triangle against its actual wick. Its
// emission and its reflection then meet the same screen as the light
// projected on timber. The lens has no texture or shape modifiers.
export function markSidelights(chunk,blob,plan){
  const ship=plan.actors?.[chunk.actors?.[0]]
  if(!ship||chunk.wheel)return 0
  const fixtures=ship.lamps?.filter(l=>sideOf(l.type))
  if(!fixtures?.length)return 0
  const marks=new Map()
  for(const l of fixtures){
    const material=plan.materials.find(m=>m.name==='Ship.Lamp.'+l.type)
    if(!material)continue
    const [x,y,z]=l.pos
    marks.set(material.id,{x,y,z,tag:sideOf(l.type)<0?4097:4098})
  }
  if(!marks.size)return 0
  const lanes=new Int16Array(blob),uv=new Float32Array(blob)
  let changed=0
  for(let i=0;i<chunk.nv;i++){
    const offset=20*i+14
    const point=marks.get(lanes[offset])
    if(!point)continue
    if(lanes[offset+3]!==0)throw Error('Overlapping vessel light tags')
    uv[10*i+4]=point.x
    uv[10*i+5]=point.z
    const offsetY=Math.round((point.y-uv[10*i+1])*1e4)
    if(Math.abs(offsetY)>32767)throw Error('Unregistered vessel lens')
    lanes[offset+1]=offsetY
    lanes[offset+3]=point.tag
    changed++
  }
  return changed
}
