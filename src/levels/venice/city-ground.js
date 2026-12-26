import {fitScreens} from './screens.js'
import {grove} from './grove.js'
import {pilesOf,discardPiles,splits,shear} from './rio-piles.js'
// One metric plan drives the foreground, flight, chart and the water field.
// Bins hold crossings of each parallel. They retain even a narrow rio and
// avoid distance-field sampling error in the free pilot.
const {min,max,abs,sqrt,floor,cos,sin,hypot}=Math
function index(loops){
  const rows=new Map()
  for(const ring of loops){
    for(let k=0;k<ring.length;k++){
      const [a,b]=ring[k],[x,z]=ring[(k+1)%ring.length]
      if(z===b)continue
      const lo=min(z,b),hi=max(z,b),edge=[a,b,(x-a)/(z-b),lo,hi]
      for(let q=floor(lo*.125);q<=floor(hi*.125);q++){
        if(!rows.has(q))rows.set(q,[])
        rows.get(q).push(edge)
      }
    }
  }
  return (x,z)=>{
    const edges=rows.get(floor(z*.125))
    if(!edges)return false
    let inside=false
    for(const e of edges)if(z>=e[3]&&z<e[4]&&x<e[0]+e[2]*(z-e[1]))inside=!inside
    return inside
  }
}
function locate(axis,x){
  let a=0,b=axis.length-1
  while(b-a>1){
    const i=(a+b)>>1
    if(axis[i]<x)a=i
    else b=i
  }
  return a
}
const lerp=v=>min(1,max(0,v))
const pavement=1.146
export function landProfile(plan){
  if(plan.land){
    const isLand=index(plan.land.flat())
    return (x,z)=>isLand(x,z)?pavement:0
  }
  const river=index([plan.thames]),fleet=index([plan.fleet])
  const [outer,inner,dam,gate,inlet]=plan.moat.map(p=>index([p]))
  const wet=(x,z)=>river(x,z)||fleet(x,z)||inlet(x,z)||outer(x,z)&&!inner(x,z)&&!dam(x,z)&&!gate(x,z)
  const {xs,zs,values}=plan.grade
  const E=new Int32Array(values),w=xs.length
  return (x,z)=>{
    if(wet(x,z))return 0
    const i=locate(xs,x),j=locate(zs,z)
    const u=lerp((x-xs[i])/(xs[i+1]-xs[i])),v=lerp((z-zs[j])/(zs[j+1]-zs[j]))
    const a=j*w+i
    const y=u>=v?E[a]*(1-u)+E[a+1]*(u-v)+E[a+w+1]*v:E[a]*(1-v)+E[a+w]*(v-u)+E[a+w+1]*u
    return y*.001+.028
  }
}
// The island tops are drawn as continuous surfaces. Only their vertical
// quay edges occur in the solid list. A hard bank can send the end of
// the chase arm through that missing face. Intersect the descending
// sightline with the surveyed island at the height of the lens sphere.
// The open lagoon and the route under each bridge must stay clear.
export function pavementRay(land){
  return (p,dx,dy,dz,r,reach)=>{
    if(dy>=0||p.y+dy*reach>=pavement+r||p.y<=pavement+r)return reach
    const t=(p.y-pavement-r)/-dy
    return land(p.x+t*dx,p.z+t*dz)>0?t:reach
  }
}
import {slopes,roofHeight} from '../../native/roof-sweep.js'
export function attachGround(city,ground,scene){
  const P=city.plan,space=ground.cover
  fitScreens(P)
  const land=landProfile(P)
  ground.land=city.land=land
  if(P.id==='venice'&&P.land)ground.lens=pavementRay(land)
  const high=[],low=[]
  const under=new Map(),posts=[]
  for(const [x,y,z,width,h,depth,a,kind,owner] of P.blocks){
    const o=space.block(x,y,z,width,h,depth,a,kind)
    if(kind==='post'&&P.rio)posts.push(o)
    if(owner)o.flyThrough=owner
    if(kind==='bridge')o.crossing=true
    // An upper storey may straddle a street, bridge opening, courtyard
    // or flight alley. Let the pilot read its underside before deciding
    // to climb above the ridge. Solid contact tests remain unchanged.
    else if(y>1.39)o.lintel=true
    // Envelope used only in guided flight. The free pilot and chase camera
    // use the oriented surface and its underside.
    ground.add(o.x0,o.z0,o.x1,o.z1,y+h,null,false)
    if(kind==='wall'&&h>1.56&&width>1.31&&depth>1.31&&width*depth<4800){
      city.occluders.push(x,y+h*.5,z,h*.5-.154,width*.5-.16,depth*.5-.16,cos(a),sin(a))
    }
  }
  if(posts.length)city.timber={piles:pilesOf(posts),discardPiles,splits,shear}
  for(const q of P.roofs||[])slopes(space,...q)
  // A safe subset of the walls inside the long-street buildings. London
  // supplies volumes directly, Venice mostly contributes narrow rim faces.
  if(!city.occluders.length)city.occluders.push(0,-444,0,1,1,1,1,0)
  grove(city,ground,scene)
  const broad=ground.at
  ground.at=(x,z,trees=false)=>{
    let top=land(x,z)
    space.query(high,x,70,z,.45,78,238)
    for(const o of high){
      if(o.hi<=top||!trees&&(o.kind==='leaves'||o.kind==='trunk'))continue
      const a=x-o.x,b=z-o.z
      if(abs(a*o.c-b*o.s)>o.w+.096||abs(a*o.s+b*o.c)>o.d+.096)continue
      top=max(top,o.slopes?roofHeight(o,x,z):o.hi)
    }
    return top
  }
  ground.ceiling=(x,y,z)=>{
    let h=land(x,z)
    space.query(low,x,y,z,.25,277,1)
    for(let o of low){
      if(o.lo>y||o.hi<h||o.kind==='leaves'||o.kind==='trunk')continue
      const a=x-o.x,b=z-o.z
      if(abs(a*o.c-b*o.s)>o.w+.025||abs(a*o.s+b*o.c)>o.d+.025)continue
      const t=o.slopes?roofHeight(o,x,z):o.hi
      if(t<=y+.1)h=max(h,t)
    }
    return h
  }
  ground.survey=broad
}
