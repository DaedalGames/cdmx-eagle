// The motion file names the individual boat, not a render mesh. Register
// each authored prototype for the same hull family at the available LODs.
// All appearances share the one physical pose, lamp set, smoke and wake.
export function hulls(objects,boats){
  const families=new Map()
  const refits=new Map()
  for(const o of objects){
    if(o.wherryHull)refits.set(o.wherryHull,o)
    if(!o.actors?.length||o.wheel)continue
    const match=/^ship\.([^.]+)\.(\d+)\.(\d+)$/.exec(o.name)
    if(!match)continue
    const family=match[1],lod=Number(match[2])
    if(!o.actors.every(id=>boats[id]?.kind===family))continue
    if(!families.has(family))families.set(family,{meshes:[],ids:new Set(),levels:new Set()})
    const set=families.get(family)
    for(const id of o.actors)set.ids.add(id)
    set.levels.add(lod);set.meshes.push(o)
    o.hullDetail=lod
  }
  const active=[]
  for(const {levels,ids,meshes} of families.values()){
    const order=[...levels].sort((a,b)=>a-b)
    const members=[...ids].sort((a,b)=>a-b)
    // A refit can replace one hull of a shared design at one resolution.
    // Keep its sister on the stock mesh and the survey's LOD thresholds.
    for(const o of meshes){
      const refit=refits.get(o.name)
      o.drawActors=refit?members.filter(id=>!refit.actors.includes(id)):members
    }
    const choose=lod=>order.reduce((best,n)=>Math.abs(lod-n)<Math.abs(lod-best)?n:best)
    const near=choose(0),middle=choose(1),far=choose(2)
    // Quantise the projected triangle density, not the boat's name.
    // A fully rigged merchant carries a different budget from a skiff.
    // The same tier is used by the depth, direct and reflection views.
    const pixels=lod=>Math.sqrt(meshes.reduce((n,o)=>n+(o.hullDetail===lod?(o.ne||0)/3:0),0))
    const fine=Math.max(99,.998*pixels(near))
    const medium=Math.max(24,.481*pixels(middle))
    for(const id of members){
      const b=boats[id]
      b.detail=middle
      active.push({b,near,middle,far,fine,medium})
    }
  }
  return function detail(eye,focal,quality=1){
    const count=[0,0,0,0]
    const factor=quality>1?.646:quality>0?1:1.44
    for(const {b,near,middle,far,fine,medium} of active){
      const p=b.pose
      const dx=p[3]-eye.x,dy=p[7]+(b.air||0)*.29-eye.y,dz=p[11]-eye.z
      const d2=dx*dx+dy*dy+dz*dz
      const meters=Math.max(b.length,b.air||0,b.beam||0)
      // Keep the full near geometry for low flying even at preview widths.
      // The distance fallback only operates beyond the surveyed haze.
      const extent=meters*Math.max(focal,371)/Math.sqrt(Math.max(.36,d2))
      b.detail=extent<2.36||d2>2140**2?-1:
        extent>fine*factor||d2<44**2?near:
        extent>medium||d2<149**2?middle:far
      count[b.detail<0?3:b.detail]++
    }
    return count
  }
}
