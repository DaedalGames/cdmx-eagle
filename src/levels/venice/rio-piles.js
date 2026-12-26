import {pantalon} from './rio-chart.js'
import {moment} from '../../native/encounters.js'
const {abs,hypot,min,max,sin,cos,exp}=Math

// A mooring is authored as three successively narrower collision
// sections, a single tapered pile and its bindings on the art side.
// Keep the port plan immutable so replay, other starts and fresh dives
// share the same ground. A flight owns its own list of breaks.
export function pilesOf(posts){
  const piles=[]
  for(let i=0;i+2<posts.length;i++){
    const a=posts[i],b=posts[i+1],c=posts[i+2]
    if(abs(a.lo+.36)>.002||a.w>.16||a.w<.068)continue
    const h=a.hi-a.lo
    if(h<.47||h>1.42||abs(a.hi-b.lo)>.002||abs(b.hi-c.lo)>.002||
      abs(b.hi-b.lo-h)>.002||abs(c.hi-c.lo-h)>.002||
      abs(a.w-a.d)+abs(b.w-b.d)+abs(c.w-c.d)>.002||
      abs(b.w/a.w-1.75/1.84)>.002||abs(c.w/a.w-1.66/1.84)>.002||
      hypot(b.x-a.x,b.z-a.z)>.21||hypot(c.x-b.x,c.z-b.z)>.21)continue
    const t=-(a.lo+.5*h)/h
    const pile={id:piles.length,x:a.x+t*(b.x-a.x),z:a.z+t*(b.z-a.z),r:a.w,top:c.hi}
    a.pile=b.pile=c.pile=pile
    piles.push(pile)
    i+=2
  }
  return piles
}

export function discardPiles(list,s){
  for(let i=list.length-1;i>=0;i--){
    const p=list[i].pile
    if(p&&s.felled.some(k=>k.pile===p.id&&s.elapsed>=k.at))list.splice(i,1)
  }
}

// Only a swept breast impact will shear the timber. A grazing wrist
// flexes, a slow approach meets the solid and a high dive can land on top.
export function splits(o,s,hit,velocity=s){
  if(!s.instinct||s.directed||s.waterRun||abs(hit.ny)>.1)return false
  const {vx,vz}=velocity
  const v2=vx*vx+vz*vz
  return v2>11*11&&-hit.nx*vx-hit.nz*vz>1.76+o.pile.r*11
}

export function shear(s,o,hit){
  const {vx,vy,vz}=s,{nx,ny,nz}=hit
  const {id:pile,x,z,r,top}=o.pile
  const closing=-(vx*nx+vz*nz),run=hypot(vx,vz),tx=vx/run,tz=vz/run
  const force=min(1,.34+closing*.039)
  const loss=min(.172,r*(.36+closing/run*.79))
  const energy=.5*(run*run+vy*vy)*loss*(2-loss)
  s.vx*=1-loss;s.vy*=1-loss;s.vz*=1-loss;s.brakingWork+=energy
  const side=nx*tz-nz*tx
  s.bankRate+=side*.88*force
  s.brush=max(s.brush,.8*force)
  // Spend the jolt in the wrist and lens, without dropping a
  // planted foot or cancelling a launch on the next substep.
  s.impact=max(s.impact,.157*force)
  s.checkLeft=max(s.checkLeft,side>0?.94:.432)
  s.checkRight=max(s.checkRight,side>0?.432:.94)
  const e=moment(s,'timber',x,min(top,max(.13,s.p.y)),z,{pile,force,run,tx,tz,nx,ny,nz,
    vx,vy,vz,closing,energy,fixed:true,surface:'post',wet:true,kick:true})
  s.felled=s.felled.concat(e)
}

// Tag the existing lacquer, rope and timber vertices with the matched
// plan pile. The records contain index ranges in Z-up chart space. A
// new Blender export may sort these in a completely different order.
export const maxPiles=32
export function markPiles(piles=[],meta,vertex,index,chart=pantalon){
  const {ox,oz,xx,xy,capacity,pile}=chart
  if(!piles.length)return 0
  if(piles.length>capacity)throw Error('Too many moving Pali')
  const tagged=new Set()
  const ids=new Int16Array(vertex.buffer,vertex.byteOffset,vertex.byteLength/2)
  for(const [name,group,start,count,x0,y0,,x1,y1] of meta.records){
    if(group!=='05'||!name.startsWith('Pali · '))continue
    const u=.5*(x0+x1),v=.5*(y0+y1)
    const x=ox+xx*u+xy*v,z=oz+xy*u-xx*v
    let d=.45,nearest
    for(const p of piles){
      const dist=hypot(p.x-x,p.z-z)
      if(dist<d){d=dist;nearest=p}
    }
    if(!nearest||tagged.has(nearest))throw Error('Unmatched Pali '+name)
    tagged.add(nearest)
    const tag=(pile+nearest.id)<<7
    for(let i=start;i<start+count;i++){
      const k=index[i]*8+3
      if((ids[k]>>7)!==0&&(ids[k]>>7)!==pile+nearest.id)throw Error('Overlapping Pali')
      ids[k]=(ids[k]&127)|tag
    }
  }
  if(tagged.size!==piles.length)throw Error('Incomplete Pali plan')
  return tagged.size
}

// A rapid shear, then the weight of the wet timber pulls it down.
// A small second oscillation keeps the exposed wood moving with the canal.
// Each pose carries cos, sin, travel down the canal and settlement.
function writeTurn(data,k,age,force){
  const t=max(0,age),rate=3.32+2.85*force,load=1-exp(-rate*t)
  const a=1.516*load+.248*sin(9.86*t)*exp(-2.42*t)*force+.033*load*sin(4.43*t)
  data[k]=cos(a);data[k+1]=sin(a)
  data[k+2]=(.09+.287*force)*load
  data[k+3]=-.077*load-.22*force*sin(t*10.82)**2*exp(-2*t)+load*.049*sin(5.11*t)
}

// Use the flight clock even when scrubbing a replay. Never mutate or
// re-upload the chart, allocate bindings, or touch the shared solids.
export function woodMotion(data,offset,s,last,slots){
  data.fill(0,offset)
  for(const e of s.felled||[]){
    const age=s.elapsed-e.at
    if(age<0)continue
    const slot=slots?slots.get(e.pile):e.pile
    if(slot===undefined)continue
    const k=offset+12*slot
    data[k]=e.x;data[k+1]=e.z;data[k+2]=e.tx;data[k+3]=e.tz
    writeTurn(data,k+4,age,e.force)
    const prior=s.elapsed-last
    writeTurn(data,k+8,prior>=0&&prior<.16?last-e.at:age,e.force)
  }
}


// The painted chart stores two complete mooring lines in one record.
// Each thin strip belongs to the pile at its own end. A vessel that
// shears a post keeps its other line, and loss of the vessel removes
// both with the current hull mask.
export function markCords(piles=[],meta,vertex,index,ships,chart=pantalon){
  const {capacity:maxPiles,ox,oz,xx,xy,upstream,bias,cord,offset=0}=chart
  const ties=new Float32Array(maxPiles*4)
  if(!piles.length||!ships?.size)return ties
  const far=new Float32Array(maxPiles)
  const data=new Int16Array(vertex.buffer,vertex.byteOffset,vertex.byteLength/2)
  for(const [name,group,i,n] of meta.records){
    if(group!=='05'||!name.endsWith(' · moor'))continue
    const vessel=ships.get(name.split(' · ')[0])
    if(!vessel)continue
    for(let j=i;j<i+n;j++){
      const k=index[j]*8,u=data[k]/512+offset,v=data[k+1]/upstream+bias
      if((data[k+3]>>7)!==0)continue
      const x=ox+xx*u+xy*v
      const z=oz+xy*u-xx*v
      let best=2.01,id=-1
      for(const p of piles){
        const d=(x-p.x)**2+(z-p.z)**2
        if(d<best){id=p.id;best=d}
      }
      if(id<0||id>=maxPiles)continue
      data[k+3]=(data[k+3]&127)|((cord+id)<<7)
      if(best>far[id]){
        const a=id*4
        far[id]=best
        ties[a]=x;ties[a+1]=z;ties[a+2]=Math.sqrt(best);ties[a+3]=vessel.bob
      }
    }
  }
  return ties
}
