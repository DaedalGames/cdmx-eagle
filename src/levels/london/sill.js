// A dock surface only needs the second mirror when the lens can see over
// the retaining wall. Establish a lower bound on its height from the actual
// opaque triangles. A broken segment, absent mesh or open gate leaves the
// ordinary frustum test in charge.
import {isPound} from './pound.js'
import {behindStreets} from './dock-cover.js'
const id=(u,v)=>u<v?u+'|'+v:v+'|'+u
const sillPattern=/^(?:hays|katharine)\.sill(?:\.|$)/
const finite=Number.isFinite
function triangles(o,blob,visit){
 const v=new Float32Array(blob,0,o.nv*10),tri=new Uint32Array(blob,o.nv*40,o.ne)
 const p=Array.from({length:o.nv},(_,n)=>{
   const j=10*n,x=v[j],height=v[j+1],z=v[j+2]
   return {x,z,height,tag:x+','+z,material:new DataView(blob,j*4+28,2).getInt16(0,true)}
 })
 for(let i=0;i<tri.length;i+=3)visit(p[tri[i]],p[tri[i+1]],p[tri[i+2]])
}

// All interior edges must have a water triangle on both sides. Retain
// singleton edges exactly as exported, including the curved mitre returns.
function perimeter(o,blob){
 const all=new Map(),border=[]
 let valid=true
 function edge(a,b,c){
   const key=id(a.tag,b.tag)
   const side=Math.sign((b.x-a.x)*(c.z-a.z)-(b.z-a.z)*(c.x-a.x))*(a.tag<b.tag?1:-1)
   if(!side||!finite(side)||a.height!==b.height||a.x<o.min[0]-.001||a.x>o.max[0]+.001||
      a.z<o.min[2]-.001||a.z>o.max[2]+.001){valid=false;return}
   if(all.has(key)){
     if(side!==-all.get(key))valid=false
     all.set(key,0)
   }else all.set(key,side)
 }
 triangles(o,blob,(a,b,c)=>{edge(a,b,c);edge(b,c,a);edge(c,a,b)})
 if(valid)for(const [key,side] of all)if(side)border.push(key)
 return border
}

// Corner indices 0/1 and 2/3 are bottom/top at each end. A pair of
// triangles covers the rectangle if their missing corners are opposite.
// Require a complete pair in both windings as the city culls backfaces.
const covered=mask=>(mask&9)===9||(mask&6)===6
// Every ray reaches a wet surface only if its first intersection
// with the retaining wall is high enough. Along a given water
// interval the farthest point sees the highest crossing.
// Between successive vertex bearings, the order of edge hits is
// fixed. The ratio of two hit distances is a ratio of linear forms
// in the ray direction, monotone on that sector. A maximum must be
// attained at a vertex bearing, including one-sided tangent limits.
function crossingScreen(edges){
 if(edges.length<3)return
 const vertices=new Map(),pairs=[]
 const node=tag=>{
   if(!vertices.has(tag)){
     const [x,z]=tag.split(',').map(Number)
     vertices.set(tag,{x,z,degree:0})
   }
   const vertex=vertices.get(tag)
   vertex.degree++
   return vertex
 }
 for(const edge of edges){
    const [a,b]=edge.split('|').map(node)
    pairs.push([a,b])
 }
 const events=Array.from(vertices.values())
 if(events.length!==pairs.length||events.some(v=>v.degree!==2))return
 // Crossing boundaries would introduce additional events.
 const side=(a,b,c)=>(b.x-a.x)*(c.z-a.z)-(b.z-a.z)*(c.x-a.x)
 for(let i=0;i<pairs.length;i++){
   const [a,b]=pairs[i]
   for(let j=i+1;j<pairs.length;j++){
     const [c,d]=pairs[j]
     if(a===c||a===d||b===c||b===d)continue
     if(side(a,b,c)*side(a,b,d)>0||side(c,d,a)*side(c,d,b)>0)continue
     if(Math.max(a.x,b.x)<Math.min(c.x,d.x)||Math.max(c.x,d.x)<Math.min(a.x,b.x)||
        Math.max(a.z,b.z)<Math.min(c.z,d.z)||Math.max(c.z,d.z)<Math.min(a.z,b.z))continue
     return
   }
 }
 const endpoints=new Float64Array(4*pairs.length),hits=new Float64Array(pairs.length)
 for(const [j,[a,b]] of pairs.entries())endpoints.set([a.x,a.z,b.x,b.z],4*j)
 return function behindWall(eye,crest){
   const ex=eye.x,ez=eye.z
   // A small round-off guard keeps almost-tangent hits from
   // splitting an interval that could be unbroken in a neighbour.
   const clearance=.019
   for(const event of events){
     const ax=event.x-ex,az=event.z-ez
     const reach=Math.sqrt(ax*ax+az*az)
     if(reach<6)return false
     const ux=ax/reach,uz=az/reach
     let l=reach,r=reach,n=0
     for(let i=0;i<endpoints.length;i+=4){
       const x=endpoints[i]-ex,z=endpoints[i+1]-ez
       const a=x*uz-z*ux
       const y=endpoints[i+2]-ex,w=endpoints[i+3]-ez
       const b=y*uz-w*ux
       if(a>clearance&&b>clearance||a< -clearance&&b< -clearance)continue
       const s=x*ux+z*uz,t=y*ux+w*uz
       if(Math.abs(a)<=clearance&&s>0){l=Math.min(l,s);r=Math.max(r,s)}
       if(Math.abs(b)<=clearance&&t>0){l=Math.min(l,t);r=Math.max(r,t)}
       if(a*b>=0)continue
       const depth=s+(t-s)*a/(a-b)
       if(depth<=0)continue
       l=Math.min(l,depth);r=Math.max(r,depth)
       if(Math.abs(a)<=clearance||Math.abs(b)<=clearance)continue
       let j=n++
       while(j>0&&hits[j-1]>depth){hits[j]=hits[j-1];j--}
       hits[j]=depth
     }
     if(l<6)return false
     for(let j=0;j<=n;j++){
       const to=j<n?hits[j]:r
       if((to-l+.052)>=crest*(to+.026))return false
       l=to
     }
   }
   return true
 }
}

export function retainedWater(plan){
 const walls=new Map(),outlines=new Map()
 const level=plan.pound?.height
 function register(o,blob){
   if(isPound(o)){
     outlines.set(o.name,perimeter(o,blob))
     return
   }
   if(!sillPattern.test(o.name)||o.actors||o.instances||o.performers||o.dayOnly||o.nightOnly)return
   function opaque(vertex){
     const m=plan.materials[vertex.material]
     return m&&!m.glass&&!(m.alpha<1)
   }
   triangles(o,blob,(a,b,c)=>{
     if(!opaque(a)||!opaque(b)||!opaque(c))return
     const lower=Math.min(a.height,b.height,c.height),upper=Math.max(a.height,b.height,c.height)
     if(!(lower<=level&&level<upper&&finite(lower)&&finite(upper)))return
     const pair=[...new Set([a.tag,b.tag,c.tag])].sort()
     if(pair.length!==2)return
     const slot=v=>2*(v.tag===pair[1])+(v.height===upper)
     if([a,b,c].some(v=>v.height!==lower&&v.height!==upper))return
     const i=slot(a),j=slot(b),k=slot(c)
     const direction=((j>>1)-(i>>1))*((k&1)-(i&1))-((k>>1)-(i>>1))*((j&1)-(i&1))
     if(!direction)return
     const key=id(...pair)
     const group=walls.get(key)??new Map()
     const heights=lower+','+upper
     const panel=group.get(heights)??{upper,front:0,back:0}
     const bit=1<<(6-i-j-k)
     if(direction>0)panel.front|=bit
     else panel.back|=bit
     group.set(heights,panel)
     walls.set(key,group)
   })
 }
 function close(pool){
   const edges=outlines.get(pool.name)??[]
   let sill=Infinity,segments=0
   for(const key of edges){
     let top=0
     for(const f of walls.get(key)?.values()??[]){
       if(covered(f.front)&&covered(f.back))top=Math.max(top,f.upper)
     }
     if(top>level)segments++
     sill=Math.min(sill,top)
   }
   // Lower the limiting crest by at least 54 mm. Round conservatively
   // after allowing for submillimetre export and wave variation.
   const lip=Math.floor(100*(sill-.054))/100
   pool.enclosedHeight=segments>=3&&segments===edges.length&&lip>level?lip:null
   pool.sightlines=pool.enclosedHeight?crossingScreen(edges):null
   return {name:pool.name,edges:edges.length,segments,level,lip:pool.enclosedHeight}
 }
 return {register,close}
}

// For any point on the water, the line to an outside eye crosses the
// boundary before leaving this box. In one axis it can cover at most
// width / (width + gap) of its total rise before crossing the wall.
// The smaller bound from east and south works for a concave basin too.
export function hiddenWater(pool,eye,level){
 const lip=pool.enclosedHeight
 if(!lip||eye.y<=level)return false
 let fraction=1
 for(const axis of [0,2]){
   const pos=axis?eye.z:eye.x
   const lo=pool.min[axis]-.002,hi=pool.max[axis]+.002
   const gap=Math.max(lo-pos,pos-hi)
   if(gap>0)fraction=Math.min(fraction,(hi-lo)/(hi-lo+gap))
 }
 if(fraction===1)return false
 if(level+(eye.y-level)*fraction<lip)return true
 // A long bounding box can span several water spaces separated by
 // masonry. Test the longest unobstructed reach of this actual shore.
 return pool.sightlines?.(eye,(lip-level)/(eye.y-level))??false
}
export function retainVisible(list,eye,level,records,clip,focal){
 let n=0
 for(const item of list)if(!hiddenWater(item.o,eye,level)&&
    !behindStreets(item.o,eye,level,records,clip,focal))list[n++]=item
 list.length=n
 return list
}
