// A carriage is not one enclosing block. Retain the open top of the bus,
// the shafts and the spaces above the passengers and around the team.
// Build the contact shell once, in each authored joint's coordinate space.
// This shell follows the same root and part interpolants as the visible cast.
import {intersect,shape} from '../../native/clearance.js'
import {bound} from './harbour.js'
const {min,max,abs,hypot,ceil,round,atan2,sin,cos}=Math
const key=(x,y,z)=>x+4096*(z+4096*y)
function raster(o,chunk,blob){
  const p=new Float32Array(blob,0,chunk.nv*10),v=new Int16Array(blob,0,chunk.nv*20)
  const indices=new Uint32Array(blob,chunk.nv*40,chunk.ne)
  const part=new Uint16Array(chunk.nv)
  const inv=1/o.step
  function sample(id,x,y,z){
    const cells=o.cells[id],i=round(x*inv),j=round(y*inv),k=round(z*inv),code=key(i,j,k)
    const cell=cells.get(code)
    if(!cell){cells.set(code,{i,j,k,l:x,r:x,b:y,t:y,f:z,g:z});return}
    cell.l=min(cell.l,x);cell.r=max(cell.r,x)
    cell.b=min(cell.b,y);cell.t=max(cell.t,y)
    cell.f=min(cell.f,z);cell.g=max(cell.g,z)
  }
  for(let i=0;i<chunk.nv;i++){
    const packed=chunk.skin===2?-1-v[20*i+17]:0
    const id=(packed&255)>127?packed>>8:v[20*i+15]
    if(id<0||id>=o.cells.length)throw Error('Road joint outside rig '+chunk.name)
    part[i]=id
    sample(id,p[10*i],p[10*i+1],p[10*i+2])
  }
  // Fill big coach boards as well as fine harness edges. For blended
  // sections choose the nearest vertex's dominant bone for contact only.
  for(let n=0;n<indices.length;n+=3){
    const a=indices[n],b=indices[n+1],c=indices[n+2]
    const x=p[10*a],y=p[10*a+1],z=p[10*a+2]
    const X=p[10*b]-x,Y=p[10*b+1]-y,Z=p[10*b+2]-z
    const U=p[10*c]-x,V=p[10*c+1]-y,W=p[10*c+2]-z
    const d2=max(X*X+Y*Y+Z*Z,U*U+V*V+W*W,(X-U)**2+(Y-V)**2+(Z-W)**2)
    if(d2<.284*o.step*o.step)continue
    const count=ceil(1.81*inv*Math.sqrt(d2))
    for(let i=0;i<=count;i++)for(let j=0;j<=count-i;j++){
      const k=count-i-j,id=k>=max(i,j)?part[a]:i>j?part[b]:part[c]
      sample(id,x+(i*X+j*U)/count,y+(i*Y+j*V)/count,z+(i*Z+j*W)/count)
    }
  }
}
function gather(cells,bone,out){
  const seeds=[...cells.keys()].sort((a,b)=>a-b)
  for(const code of seeds){
    const q=cells.get(code)
    if(!q)continue
    const {i,j,k}=q
    let I=i+1,J=j+1,K=k+1
    while(cells.has(key(I,j,k)))I++
    depth:while(true){
      for(let u=i;u<I;u++)if(!cells.has(key(u,j,K)))break depth
      K++
    }
    height:while(true){
      for(let u=i;u<I;u++)for(let w=k;w<K;w++)if(!cells.has(key(u,J,w)))break height
      J++
    }
    for(let u=i;u<I;u++)for(let w=k;w<K;w++)for(let v=j;v<J;v++){
      const h=key(u,v,w),p=cells.get(h)
      q.l=min(q.l,p.l);q.r=max(q.r,p.r);q.b=min(q.b,p.b);q.t=max(q.t,p.t)
      q.f=min(q.f,p.f);q.g=max(q.g,p.g)
      cells.delete(h)
    }
    // Fit each occupied run to the sampled surface. A thin brass rail
    // should not inherit the full width of its sampling cell.
    const gap=.012
    out.push({bone,x:.5*(q.l+q.r),y:.5*(q.b+q.t),z:.5*(q.f+q.g),
      w:.5*(q.r-q.l)+gap,h:.5*(q.t-q.b)+gap,d:.5*(q.g-q.f)+gap})
  }
}
function transform(out,m,b,cosine,sine){
  const o=b.bone*24
  for(let i=0;i<3;i++){
    const l=o+4*i
    out[i]=b.x*m[l]+b.y*m[l+1]+b.z*m[l+2]+m[l+3]
  }
  let w=0,h=0,d=0
  for(let i=0;i<3;i++){
    const r=i===0?b.w:i===1?b.h:b.d
    const a=m[o+i],c=m[o+i+8]
    w+=r*abs(a*cosine-c*sine);d+=r*abs(a*sine+c*cosine)
    h+=r*abs(m[o+i+4])
  }
  out[3]=w;out[4]=h;out[5]=d
}

export function streetGauge(plan){
  const rigs=new Map(),active=[]
  let capacity=0
  for(const c of plan.chunks){
    if(!c.performers?.length||c.collision===false)continue
    const r=plan.rigs[c.rig],lod=c.lod??0
    const first=plan.cast[c.performers[0]]
    let o=rigs.get(c.rig)
    if(!o){
      o={lod,parts:r.parts,sections:[],step:first.kind==='horse'?.126:.166,ids:new Set(),
        cells:Array.from({length:r.parts},()=>new Map())}
      rigs.set(c.rig,o)
    }
    o.lod=min(o.lod,lod)
    for(const id of c.performers)o.ids.add(id)
    capacity=max(capacity,r.parts)
  }
  function register(chunk,blob){
    const o=rigs.get(chunk.rig)
    if(o&&chunk.collision!==false&&(chunk.lod??0)===o.lod)raster(o,chunk,blob)
  }
  function ready(cast){
    for(const o of rigs.values()){
      o.cells.forEach((cells,bone)=>gather(cells,bone,o.sections))
      o.cells=null
      for(const id of o.ids){
        const member=cast.members[id]
        const {min:a,max:b}=member.r
        const radius=hypot(max(abs(a[0]),abs(b[0])),max(abs(a[2]),abs(b[2])))
        active.push({member,sections:o.sections,radius,pose:new Float32Array(12),
          min:[0,0,0],max:[0,0,0],boxes:[]})
      }
    }
  }
  const b=new Float32Array(12)
  const now=new Float32Array(capacity*24),next=new Float32Array(capacity*24)
  const A=new Float64Array(6),B=new Float64Array(6)
  function append(cast,time,out,p,dt,reach,entry,corridor){
    const {member,sections,pose:a}=entry
    cast.rootAt(member,time+dt,b)
    cast.bodyAt(member,time,a,now)
    cast.bodyAt(member,time+dt,b,next)
    const angle=atan2(-a[8],a[0]),angle1=atan2(-b[8],b[0])
    const s=sin(angle),c=cos(angle),s1=sin(angle1),c1=cos(angle1)
    const turn=atan2(sin(angle1-angle),cos(angle1-angle))
    for(const section of sections){
      transform(A,now,section,c,s)
      if(abs(A[0]-p.x)>reach+A[3]+A[5]||abs(A[2]-p.z)>reach+A[3]+A[5]||abs(A[1]-p.y)>reach+A[4])continue
      transform(B,next,section,c1,s1)
      const lo=min(A[1]-A[4],B[1]-B[4]),hi=max(A[1]+A[4],B[1]+B[4])
      const box=shape(A[0],lo,A[2],max(A[3],B[3]),hi-lo,max(A[5],B[5]),member.a.kind,angle)
      box.dx=B[0]-A[0];box.dz=B[2]-A[2]
      box.bearing=angle;box.rotation=turn;box.performer=member.a.id
      if(corridor&&!corridor.within(box.x,box.z,lo,hi,box.w,box.d,c,s,.419+abs(box.dx)+abs(box.dz)))corridor.lens.push(box)
      else out.push(box)
    }
  }
  // Do not articulate an entire carriage procession for an eagle hidden
  // underneath the bridge. Preserve all bodies within the lens radius.
  // If a look-back, turn or wide boom actually reaches one, resolve its
  // exact same moving shells once for all the camera rays in this frame.
  const deferred=[],origin={},test={}
  let frameCast,frameTime,span,distance
  function moving(cast,time,out,p,dt,reach=14,corridor){
    if(corridor){
      deferred.length=0
      frameCast=cast;frameTime=time;span=dt;distance=reach
      origin.x=p.x;origin.y=p.y;origin.z=p.z
    }
    for(const entry of active){
      const {member,radius,pose:a}=entry
      cast.rootAt(member,time,a)
      const dx=p.x-a[3],dz=p.z-a[11]
      if(dx*dx+dz*dz>(reach+radius)**2||p.y>a[7]+member.r.max[1]+reach||p.y<a[7]+member.r.min[1]-reach)continue
      if(corridor){
        bound(a,member.r,entry)
        const {min:l,max:h}=entry
        const pad=.62+dt*6
        if(!corridor.within((l[0]+h[0])*.5,(l[2]+h[2])*.5,l[1],h[1],(h[0]-l[0])*.5,(h[2]-l[2])*.5,1,0,pad)){
          entry.pending=true;entry.boxes.length=0
          deferred.push(entry)
          continue
        }
      }
      append(cast,time,out,p,dt,reach,entry,corridor)
    }
  }
  function lens(p,dx,dy,dz,r,f,x0,x1,y0,y1,z0,z1){
    for(const a of deferred){
      const {min:l,max:h}=a,pad=.24+span*5
      if(x1<l[0]-pad||x0>h[0]+pad||y1<l[1]-pad||y0>h[1]+pad||z1<l[2]-pad||z0>h[2]+pad)continue
      if(a.pending){
        append(frameCast,frameTime,a.boxes,origin,span,distance,a)
        a.pending=false
      }
      for(const o of a.boxes){
        if(o.x0>x1||o.x1<x0||o.hi<y0||o.lo>y1||o.z0>z1||o.z1<z0)continue
        test.at=f
        if(intersect(test,o,p.x,p.y,p.z,dx,dy,dz,r,r)&&!test.interior)f=min(f,test.at)
      }
    }
    return f
  }
  return {register,ready,moving,lens,rigs,active}
}
