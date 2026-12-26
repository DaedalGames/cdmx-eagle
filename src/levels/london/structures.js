// Collisions come from the same surveyed faces as the visible city. Keep
// the immutable triangle coordinates packed, and only materialize native
// Eagle contact shapes around the current wing, feet, sightline and boom.
import {shape} from '../../native/clearance.js'
import {slopes} from '../../native/roof-sweep.js'
import {streetGrade} from './grade.js'
const {floor,min,max,abs,sqrt,hypot}=Math
const SIZE=8192,WIDTH=18,step=16
const QUAD=1,WALL=2,QUAY=4,SMALL=8,NIGHT=16,DAY=32
const tri=[0,1,2],pair=[0,1,2,0,2,3]
const cell=(x,z)=>x+z*65536
const shellSpace={block:(x,y,z,w,h,d,a,kind)=>shape(x,y,z,w*.5,h,d*.5,kind,a)}
function span(p,q){
  const x=q[0]-p[0],z=q[2]-p[2]
  return x*x+z*z
}
function side(points,quay){
  const [a,b]=points
  let length=0,p=a,q=b
  for(let i=0;i<points.length;i++){
    const f=points[i],g=points[(i+1)%points.length],v=span(f,g)
    if(v>length){length=v;p=f;q=g}
  }
  if(length<.0001)return
  length=sqrt(length)
  const cosine=(q[0]-p[0])/length,sine=(p[2]-q[2])/length
  let lo=1e8,hi=-1e8,u0=1e8,v0=1e8,u1=-1e8,v1=-1e8
  const local=[]
  for(const [x,y,z] of points){
    const u=x*cosine-z*sine,v=x*sine+z*cosine
    u0=min(u,u0);u1=max(u,u1);v0=min(v,v0);v1=max(v,v1)
    lo=min(lo,y);hi=max(hi,y)
    local.push([u,y])
  }
  const U=(u0+u1)*.5,V=(v0+v1)*.5
  const o=shape(U*cosine+V*sine,lo,V*cosine-U*sine,.5*(u1-u0),hi-lo,
      max(.011,.5*(v1-v0)),quay?'quay':'wall',Math.atan2(sine,cosine))
  // Preserve the cutout under a pointed or segmented arch. Full rectangular
  // quads already have all four boundaries in the native box.
  let area=0
  for(let j=0;j<local.length;j++){
    const r=local[j],s=local[(j+1)%local.length]
    area+=r[0]*s[1]-s[0]*r[1]
  }
  if(abs(area)<1.996*(u1-u0)*(hi-lo)){
    const sign=area>0?1:-1
    const cuts=[]
    for(let j=0;j<local.length;j++){
      const r=local[j],s=local[(j+1)%local.length]
      const x=s[0]-r[0],y=s[1]-r[1],k=hypot(x,y)
      if(k<.0001||abs(x)<.0001||abs(y)<.0001)continue
      const nx=sign*y/k,ny=-sign*x/k
      cuts.push(nx,ny,(r[0]-U)*nx+r[1]*ny)
    }
    if(cuts.length)o.cuts=new Float64Array(cuts)
  }
  return o
}
export function structuralField(plan){
  const records=[],cells=new Map(),cache=new Map(),ground=[]
  const stats={triangles:0,records:0,refs:0,walls:0,roofs:0,bytes:0,terrain:0,queries:0,active:0}
  let stamp=0,current,at=SIZE,night=false
  function append(points,a,b,c,d,tag,x0,y0,z0,x1,y1,z1){
    if(at===SIZE){
      current={f:new Float32Array(SIZE*WIDTH),tag:new Uint8Array(SIZE),seen:new Uint32Array(SIZE)}
      records.push(current);at=0
      stats.bytes+=SIZE*(WIDTH*4+5)
    }
    const id=stats.records++,k=at*WIDTH,o=current.f
    current.tag[at++]=tag
    o[k]=x0;o[k+1]=y0;o[k+2]=z0;o[k+3]=x1;o[k+4]=y1;o[k+5]=z1
    for(let i=0;i<3;i++){
      o[k+6+i]=points[a+i];o[k+9+i]=points[b+i];o[k+12+i]=points[c+i];o[k+15+i]=points[d+i]
    }
    const l=floor((x0-.021)/step),r=floor((x1+.021)/step)
    const u=floor((z0-.021)/step),v=floor((z1+.021)/step)
    for(let j=u;j<=v;j++)for(let i=l;i<=r;i++){
      const key=cell(i,j),list=cells.get(key)
      const bucket=list||[]
      if(!list)cells.set(key,bucket)
      bucket.push(id)
      if((tag&WALL)&&y1-y0>2.67&&(x1-x0+z1-z0)>1.83){
        // The exposure meter must ignore any solid removed from that
        // look. Use both crests so alternating day and night stays O(1).
        if(!(tag&NIGHT))bucket.dayCrest=max(bucket.dayCrest||0,y1)
        if(!(tag&DAY))bucket.nightCrest=max(bucket.nightCrest||0,y1)
      }
      stats.refs++
    }
  }
  function register(chunk,blob){
    if(chunk.collision===false||chunk.actors||chunk.performers)return
    const {name,nv,ne}=chunk
    if(name.startsWith('grade.')){
      const mesh=streetGrade(chunk,blob)
      ground.push(mesh);stats.terrain+=mesh.faces;stats.bytes+=mesh.bytes
      return
    }
    const points=new Float32Array(nv*3),source=new Float32Array(blob,0,nv*10)
    const faces=new Uint32Array(blob,nv*40,ne)
    const quay=name.startsWith('quays.'),arch=name.startsWith('masonry.')
    const ward=name.startsWith('ward.'),shop=name.startsWith('shop.')
    const minimum=shop?.083:ward?.108:arch?.107:.043
    const mask=(quay?QUAY:0)|(chunk.nightOnly?NIGHT:0)|(chunk.dayOnly?DAY:0)
    for(const m of chunk.instances??[null]){
      for(let j=0,k=0;j<nv*10;j+=10,k+=3){
        const x=source[j],y=source[j+1],z=source[j+2]
        points[k]=m?x*m[0]+y*m[1]+z*m[2]+m[3]:x
        points[k+1]=m?x*m[4]+y*m[5]+z*m[6]+m[7]:y
        points[k+2]=m?x*m[8]+y*m[9]+z*m[10]+m[11]:z
      }
      stats.triangles+=ne/3
      for(let i=0;i<ne;i+=3){
        const a=3*faces[i],b=3*faces[i+1],c=3*faces[i+2]
        const x=points[a],y=points[a+1],z=points[a+2]
        const u=points[b]-x,v=points[b+1]-y,w=points[b+2]-z
        const j=points[c]-x,k=points[c+1]-y,l=points[c+2]-z
        const nx=v*l-w*k,ny=w*j-u*l,nz=u*k-v*j
        const area=nx*nx+ny*ny+nz*nz
        if(area<.000001)continue
        let tag=mask,d=c
        // Only merge coplanar adjacent faces that reuse their diagonal.
        if(i+5<ne&&faces[i+3]===faces[i]&&faces[i+4]===faces[i+2]){
          const f=3*faces[i+5]
          const s=points[f]-x,t=points[f+1]-y,h=points[f+2]-z
          const flat=nx*s+ny*t+nz*h
          const aligned=nx*(k*h-l*t)+ny*(l*s-j*h)+nz*(j*t-k*s)
          if(flat*flat<.000025*area&&aligned>.000001){d=f;tag|=QUAD;i+=3}
        }
        const down=min(y,points[b+1],points[c+1],points[d+1]),up=max(y,points[b+1],points[c+1],points[d+1])
        // The continuous London Bridge arches and piers are analytic Eagle
        // spans. Add the physical standards and projections above the coping.
        if(up<-.24||arch&&up<13.84)continue
        const height=up-down
        const wall=ny*ny<.011*area
        const physical=tag&QUAD?area:area*.25
        if(physical<minimum*minimum&&!(wall&&height>.64&&physical>.0016))continue
        if(wall&&height<.122)continue
        const x0=min(x,points[b],points[c],points[d]),x1=max(x,points[b],points[c],points[d])
        const z0=min(z,points[b+2],points[c+2],points[d+2]),z1=max(z,points[b+2],points[c+2],points[d+2])
        if(wall){
          if(x1-x0+z1-z0<.019)continue
          tag|=WALL
          stats.walls++
        }else{
          if(x1-x0<.04||z1-z0<.04)continue
          if(ny<0&&physical<.1024)continue
          stats.roofs++
        }
        if(physical<.24&&height<1.77)tag|=SMALL
        append(points,a,b,c,d,tag,x0,down,z0,x1,up,z1)
      }
    }
  }
  function ready(){
    stats.bytes+=stats.refs*4
    for(const [key,list] of cells){
      const values=new Uint32Array(list)
      values.dayCrest=list.dayCrest||0
      values.nightCrest=list.nightCrest||0
      cells.set(key,values)
    }
  }
  function materialize(id,page,k,tag){
    const v=page.f,quad=tag&QUAD
    const points=[]
    for(let j=k+6;j<k+(quad?18:15);j+=3)points.push([v[j],v[j+1],v[j+2]])
    const o=tag&WALL?side(points,tag&QUAY):slopes(shellSpace,points,quad?pair:tri)
    if(o){
      if(o.slopes&&!o.slopes.length){cache.set(id,null);return null}
      o.faceId=id;o.minor=!!(tag&SMALL)
      cache.set(id,o)
    }else cache.set(id,null)
    return o
  }
  function query(out,x,y,z,r,down=r,up=r,horizon=false){
    const t=++stamp
    const x0=x-r-.03,x1=x+r+.03,z0=z-r-.03,z1=z+r+.03,lo=y-down-.04,hi=y+up+.204
    const left=floor(x0/step),right=floor(x1/step),top=floor(z0/step),bottom=floor(z1/step)
    const disabled=night?DAY:NIGHT
    for(let j=top;j<=bottom;j++)for(let i=left;i<=right;i++){
      const ids=cells.get(cell(i,j))
      if(!ids)continue
      for(let k=0;k<ids.length;k++){
        const id=ids[k],page=records[id>>>13],a=id&8191
        if(page.seen[a]===t)continue
        page.seen[a]=t
        const c=a*WIDTH,v=page.f,tag=page.tag[a]
        if(tag&disabled||horizon&&(tag&SMALL)||v[c]>x1||v[c+1]>hi||v[c+2]>z1||v[c+3]<x0||v[c+4]<lo||v[c+5]<z0)continue
        if(tag&SMALL&&r>9&&(v[c]>x+7||v[c+3]<x-7||v[c+1]>y+5||v[c+4]<y-5||v[c+2]>z+7||v[c+5]<z-7))continue
        let o=cache.get(id)
        if(o===undefined)o=materialize(id,page,c,tag)
        if(o){o.visit=t;out.push(o)}
      }
    }
    if(cache.size>22000&&t%24===0)for(const [id,o] of cache)if(!o||o.visit<t-50)cache.delete(id)
    stats.queries++;stats.active=cache.size
    return out
  }
  function land(x,z){
    let h=0
    for(let i=0;i<ground.length;i++)h=max(h,ground[i].land(x,z))
    return h
  }
  function lens(p,x,y,z,r,limit){
    for(let i=0;i<ground.length;i++)limit=ground[i].lens(p,x,y,z,r,limit)
    return limit
  }
  // Estimate the height of masonry above the eye from neighbouring
  // building bins. Crossfade over world space so measured camera seeks
  // and a pilot entering the same enclosure get the same exposure.
  function enclosure(p){
    const x=p.x/step-.5,z=p.z/step-.5,i=floor(x),j=floor(z)
    const ease=a=>a*a*(3-2*a)
    const u=ease(x-i),v=ease(z-j)
    function angle(a,b){
      const deck=land((a+.5)*step,(b+.5)*step)
      if(!deck)return 0
      const set=cells.get(cell(a,b))
      const hi=set?(night?set.nightCrest:set.dayCrest):0
      return ease(max(0,min(1,(hi-p.y+4.33)/15.7)))*ease(min(1,deck/7))
    }
    return (1-v)*((1-u)*angle(i,j)+u*angle(i+1,j))+v*((1-u)*angle(i,j+1)+u*angle(i+1,j+1))
  }
  return {query,register,ready,land,lens,enclosure,stats,light(v){night=v}}
}
