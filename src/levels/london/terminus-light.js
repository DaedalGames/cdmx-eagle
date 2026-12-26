import {fitSheets} from './sheet-bays.js'
import {leverLights} from './lever-room.js'
// The City terminus has three different sorts of crown glass. Platform
// lanterns have an actual fish-tail burner in the photometric register.
// The back wall is the booking office. The two side walls and clerestory
// look out into rain or towards the river, well above the street lamps.
const sections=new Map([
  ['rail.side.-1.0',6321],['rail.side.1.0',6321],
  ['rail.booking.0',6322],['hotel.hall',6322],['rail.canopy.-1.0.0',6323],
  ['rail.canopy.1.0.0',6323],['rail.lantern.0',6323],
  ['rail.river-gable.0',6324],['rail.platforms.0',0],
])

// The mean irradiance delivered to a closed shade by a central
// isotropic source is its power divided by the actual area. Keep
// the integral over all six pieces, including the flared sides.
function glassAreas(chunk,blob,p,lamps){
  const byVertex=new Map(lamps.map(([j,,,,,lamp])=>[j/10,lamp]))
  const area=new Map()
  if(!lamps.length)return area
  const index=new Uint32Array(blob,40*chunk.nv,chunk.ne)
  for(let i=0;i<index.length;i+=3){
    const lamp=byVertex.get(index[i])
    if(!lamp)continue
    if(lamp!==byVertex.get(index[i+1])||lamp!==byVertex.get(index[i+2]))throw Error('Crossed lamp glass')
    const a=10*index[i],b=10*index[i+1],c=10*index[i+2]
    const x=p[b]-p[a],y=p[b+1]-p[a+1],z=p[b+2]-p[a+2]
    const u=p[c]-p[a],v=p[c+1]-p[a+1],w=p[c+2]-p[a+2]
    const surface=.5*Math.hypot(y*w-z*v,z*u-x*w,x*v-y*u)
    area.set(lamp,(area.get(lamp)||0)+surface)
  }
  if(area.size*24!==lamps.length)throw Error('Missing enclosure')
  for(const n of area.values())if(!(n>.7&&n<1.9))throw Error('Unexpected lamp size')
  return area
}

// Keep the existing daylight index, horizon and shelter volume. The
// night insert has an identical footprint and genuinely open arches.
// Exclude the opaque original from both the surface and glass passes.
export function lightHotel(objects){
  const one=name=>{
    const pieces=objects.filter(o=>o.name===name)
    if(pieces.length!==1)throw Error('Incomplete City Terminus Hotel '+name)
    return pieces[0]
  }
  const old=one('rail.booking.0'),hall=one('hotel.hall'),rooms=one('hotel.chambers')
  if(old.nv!==43892||old.ne!==81300||!old.pages?.night?.length||!old.pages.nightGlass.length||
    !hall.pages?.nightGlass?.length||[hall,rooms].some(p=>!p.nightOnly||!p.pages?.night?.length||
      p.pages.day.length||p.pages.dayGlass.length))throw Error('Unmatched booking hall surfaces')
  for(const k of ['min','max'])for(let i=0;i<3;i++){
    if(Math.abs(hall[k][i]-old[k][i])>.001)throw Error('Moved booking hall')
    if(rooms[k][i]<old.min[i]||rooms[k][i]>old.max[i])throw Error('Room projects outside the hotel')
  }
  old.pages={...old.pages,night:[],nightGlass:[]}
}

// The old survey and its far indices stay reproducible. Give the incoming
// V40 page the station identity before registering shadows, rain and glass.
// A replaced mesh can never be drawn or cast in addition to its successor.
export function rehangScreen(plan,pages,cache){
  const replacements=pages.filter(p=>p.name==='screen.gable'||p.replaces==='rail.river-gable.0')
  const next=replacements[0]
  if(replacements.length!==1||next.name!=='screen.gable'||next.replaces!=='rail.river-gable.0')
    throw Error('Cannon Street requires exactly one river screen')
  const i=plan.chunks.findIndex(c=>c.name===next.replaces)
  const old=plan.chunks[i]
  if(!old||old.nv!==8944||old.ne!==13416||old.instances||old.performers||
      plan.chunks.some((v,j)=>j!==i&&v.name===old.name))
    throw Error('The archived screen has changed')
  const chunks=plan.chunks.slice()
  cache?.retire(i,next)
  chunks[i]={...next,name:old.name}
  return {...plan,chunks}
}
export function terminusLights(plan){
  const crown=plan.materials.find(m=>m.glass&&m.name==='Gas  /  Crown glass')?.id
  const globe=plan.materials.find(m=>m.name==='Gas  /  Ground glass')?.id
  const panes=new Set(plan.materials.filter(m=>m.glass&&/^S\.E\.R\.\s*\/\s*(?:crown pane [0-9]|wire and ground glass)$/.test(m.name)).map(m=>m.id))
  const wicks=(plan.lights||[]).filter(l=>!l.mount&&l.name?.includes('fishtail')&&
    l.pos[0]>412&&l.pos[0]<560&&l.pos[1]>15&&l.pos[1]<20&&l.pos[2]>-159&&l.pos[2]<121)
  return (chunk,blob)=>{
    if(chunk.name==='rail.cabin.0')return leverLights(chunk,blob,crown)
    const zone=sections.get(chunk.name)
    if(zone==null||chunk.performers?.length)return [0,0]
    const p=new Float32Array(blob,0,chunk.nv*10)
    const joints=new Int16Array(blob,0,chunk.nv*20)
    const lamps=[],lights=[]
    for(let i=0;i<chunk.nv;i++){
      const a=20*i+14,mat=joints[a]
      if(zone&&panes.has(mat)){
        if(joints[a+3])throw Error('Occupied S.E.R. sheet')
        lights.push(a)
      }
      if(globe!==mat)continue
      const j=i*10,x=p[j],y=p[j+1],z=p[j+2]
      let delta=null
      for(const l of wicks){
        const dx=x-l.pos[0],dy=y-l.pos[1],dz=z-l.pos[2]
        const d=dx*dx+dy*dy+dz*dz
        if(d>.214||d<.093)continue
        if(delta)throw Error('Two gas jets inside one platform lantern')
        delta=[dx,dy,dz,l]
      }
      if(!delta||joints[a+3])throw Error('Changed gas fitting on '+chunk.name)
      lamps.push([j,a,...delta])
    }
    // One complete shell for each jet. Archive pages may order faces
    // differently so never assume successive faces share the same gas jet.
    if(lamps.length%24)throw Error('Incomplete gas fitting on '+chunk.name)
    const areas=glassAreas(chunk,blob,p,lamps)
    // The moving discharge sees exactly the shell drawn on the
    // platform. Its average projected area is a quarter of the skin.
    for(const [lamp,area] of areas)lamp.opalArea=area*.25
    const sheets=fitSheets(chunk,p,lights)
    for(const a of lights)joints[a+3]=sheets.length?6325:zone
    for(const [k,u,v] of sheets){p[k+4]=u;p[k+5]=v}
    for(const [j,a,dx,dy,dz,lamp] of lamps){
      p[j+4]=dx;p[j+5]=dz
      joints[a+1]=Math.round(dy*10000)
      joints[a+2]=Math.round(areas.get(lamp)*10000)
      joints[a+3]=6320
    }
    return [lamps.length/24,lights.length]
  }
}
