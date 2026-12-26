// The collision source is the stone the GPU draws. Build local acceleration
// only when entering a neighbourhood. A high flight pays no up-front cost
// for sorting the millions of triangles below it.
import {pathPose} from './people.js'
const {min,max,sqrt,hypot,abs}=Math
const leaf=12
const empty=()=>[Infinity,Infinity,Infinity,-Infinity,-Infinity,-Infinity]
function add(bounds,x,y,z){
  bounds[0]=min(x,bounds[0]);bounds[1]=min(y,bounds[1]);bounds[2]=min(z,bounds[2])
  bounds[3]=max(x,bounds[3]);bounds[4]=max(y,bounds[4]);bounds[5]=max(z,bounds[5])
}
function overlap(b,x,y,z,X,Y,Z){
  return b[0]<=X&&b[1]<=Y&&b[2]<=Z&&b[3]>=x&&b[4]>=y&&b[5]>=z
}
function wallBounds(m,r){
  const bounds=empty()
  for(let k=0;k<8;k++){
    const x=m[5]+(k&1?65535*m[8]:0),y=m[6]+(k&2?65535*m[9]:0),z=m[7]+(k&4?65535*m[10]:0)
    add(bounds,
      x*r[8]+y*r[9]+z*r[10]+r[11],
      x*r[12]+y*r[13]+z*r[14]+r[15],
      x*r[16]+y*r[17]+z*r[18]+r[19])
  }
  return bounds
}
function branch(position,index,a,b){
  const bounds=empty()
  if(b-a<=leaf*3){
    for(let i=a;i<b;i++){
      const v=index[i]*3
      add(bounds,position[v],position[v+1],position[v+2])
    }
    return {bounds,a,b}
  }
  const parts=[],count=min(5,Math.ceil((b-a)/(leaf*3)))
  for(let i=0;i<count;i++){
    const first=a+3*Math.floor(i*(b-a)/(count*3)),last=a+3*Math.floor((i+1)*(b-a)/(count*3))
    const sub=branch(position,index,first,last)
    const box=sub.bounds
    add(bounds,box[0],box[1],box[2]);add(bounds,box[3],box[4],box[5])
    parts.push(sub)
  }
  return {bounds,parts}
}
function expand(entry,points,indices) {
  const {mesh:r,draw:m}=entry
  const [base,count,edge,length,wind]=r
  const pts=new Float32Array(count*3)
  const idx=indices.subarray(edge,edge+length)
  for(let i=0;i<count;i++){
    const k=(base+i)*8
    const x=points[k]*r[8]+r[5],y=points[k+1]*r[9]+r[6],z=points[k+2]*r[10]+r[7]
    pts[i*3]=x*m[8]+y*m[9]+z*m[10]+m[11]
    pts[i*3+1]=x*m[12]+y*m[13]+z*m[14]+m[15]
    pts[i*3+2]=x*m[16]+y*m[17]+z*m[18]+m[19]
  }
  const tree=branch(pts,idx,0,idx.length)
  entry.bounds=tree.bounds
  // A 16.2 cm bound covers the complete procedural fabric motion.
  entry.tree={pts,idx,tree,margin:wind ? .162 : 0}
}
function visit(entry,x,y,z,X,Y,Z,process){
  const {tree,idx,pts,margin}=entry.tree
  function walk(node){
    if(!overlap(node.bounds,x,y,z,X,Y,Z))return
    if(node.parts){
      for(let i=0;i<node.parts.length;i++)walk(node.parts[i])
    }else{
      for(let k=node.a;k<node.b;k+=3)process(pts,idx[k]*3,idx[k+1]*3,idx[k+2]*3,margin)
    }
  }
  walk(tree)
}
// A query with a shrinking closest distance should not visit every carving
// in the axis-aligned search box. Descend toward the closest child first.
function bound2(b,x,y,z){
  const u=max(0,b[0]-x,x-b[3]),v=max(0,b[1]-y,y-b[4]),w=max(0,b[2]-z,z-b[5])
  return u*u+v*v+w*w
}
function closest(n,entry,node,pad) {
  const limit=n.distance+pad
  if(limit<=0||bound2(node.bounds,n.x,n.y,n.z)>=limit*limit)return
  const br=node.parts
  if(br){
    let best=-1,d2=limit*limit
    for(let k=0;k<br.length;k++){
      const d=bound2(br[k].bounds,n.x,n.y,n.z)
      if(d<d2){d2=d;best=k}
    }
    if(best<0)return
    closest(n,entry,br[best],pad)
    for(let j=0;j<br.length;j++)if(j!==best)closest(n,entry,br[j],pad)
  }else{
    const {pts,idx}=entry
    for(let k=node.a;k<node.b;k+=3)n.triangle(pts,idx[k]*3,idx[k+1]*3,idx[k+2]*3,pad)
  }
}
function edgeTo(p,x,y,z,s,t,u){
  const q=min(1,max(0,((p.x-x)*s+(p.y-y)*t+(p.z-z)*u)/max(1e-16,s*s+t*t+u*u)))
  p.record(x+q*s,y+q*t,z+q*u)
}
class Proximity{
  reset(x,y,z,r){
    this.x=x;this.y=y;this.z=z;this.r=r;this.distance=r;this.pad=0;this.hit=null
    return this
  }
  record(x,y,z){
    const u=this.x-x,v=this.y-y,w=this.z-z
    const d2=u*u+v*v+w*w
    if(d2>=(this.distance+this.pad)**2)return
    const d=sqrt(d2)
    if(d<.00000001)return
    this.distance=d-this.pad
    this.nx=u/d;this.ny=v/d;this.nz=w/d
    this.hit=this.object
  }
  triangle(q,a,b,c,pad){
    this.pad=pad
    const ax=q[a],ay=q[a+1],az=q[a+2]
    const x=q[b],y=q[b+1],z=q[b+2],X=q[c],Y=q[c+1],Z=q[c+2]
    const limit=this.distance+pad
    if(limit<=0||min(ax,x,X)>this.x+limit||max(ax,x,X)<this.x-limit||
      min(ay,y,Y)>this.y+limit||max(ay,y,Y)<this.y-limit||
      min(az,z,Z)>this.z+limit||max(az,z,Z)<this.z-limit)return
    const abx=x-ax,aby=y-ay,abz=z-az,acx=X-ax,acy=Y-ay,acz=Z-az
    const px=this.x-ax,py=this.y-ay,pz=this.z-az
    const d00=abx*abx+aby*aby+abz*abz,d01=abx*acx+aby*acy+abz*acz,d11=acx*acx+acy*acy+acz*acz
    const d20=px*abx+py*aby+pz*abz,d21=px*acx+py*acy+pz*acz
    const denom=d00*d11-d01*d01
    const u=d11*d20-d01*d21,v=d00*d21-d01*d20
    if(denom>1e-16&&u>=0&&v>=0&&u+v<=denom){
      this.record(ax+(abx*u+acx*v)/denom,ay+(aby*u+acy*v)/denom,az+(abz*u+acz*v)/denom)
      return
    }
    if(u<=0||denom<=1e-16)edgeTo(this,ax,ay,az,acx,acy,acz)
    if(v<=0||denom<=1e-16)edgeTo(this,ax,ay,az,abx,aby,abz)
    if(u+v>=denom||denom<=1e-16)edgeTo(this,x,y,z,X-x,Y-y,Z-z)
  }
}
export function landscape({city,v,e,people}){
  const points=new Uint16Array(v.buffer,v.byteOffset,v.byteLength/2)
  const indices=new Uint32Array(e.buffer,e.byteOffset,e.byteLength/4)
  const all=[]
  for(const r of city.draws){
    if(r[6]===2)continue
    const m=city.meshes[r[0]]
    all.push({mesh:m,draw:r,bounds:wallBounds(m,r),tree:null,stamp:0})
  }
  const active=[],cache=[],near=new Proximity()
  let cx=Infinity,cy=Infinity,cz=Infinity,stamp=0,calls=0
  const cast=people.members,loc=new Float32Array(4)
  const walking=cast.filter(q=>q[11]!=='Cavea')
  const audience=cast.filter(q=>q[11]==='Cavea')
  let citizens=[]
  const actors=[]
  function refresh(p){
    if(max(abs(p.x-cx),abs(p.y-cy),abs(p.z-cz))<4.)return
    stamp++
    cx=p.x;cy=p.y;cz=p.z;active.length=0
    for(const e of all){
      const [, ,x,y,z,r]=e.draw
      if((x-cx)**2+(y-cy)**2+(z-cz)**2>(r+27)**2)continue
      if(!overlap(e.bounds,cx-12,cy-16,cz-12,cx+12,cy+12,cz+12))continue
      e.stamp=stamp
      active.push(e)
    }
    if(cache.length>190)for(let i=cache.length-1;i>=0;i--){
      if(cache[i].stamp+4<stamp){cache[i].tree=null;cache.splice(i,1)}
    }
    citizens=walking.slice()
    if((cx-303.5)**2+(cz+91.2)**2<147**2)
      for(const row of audience)if(abs(row[4]-cx)<14&&abs(row[5]+cz)<14&&abs(row[6]-cy)<15)citizens.push(row)
  }
  function scan(x,y,z,X,Y,Z,process){
    for(let i=0;i<active.length;i++){
      const o=active[i]
      if(overlap(o.bounds,x,y,z,X,Y,Z)){
        if(!o.tree){expand(o,points,indices);cache.push(o);calls++}
        near.object=o.draw[1]
        visit(o,x,y,z,X,Y,Z,process)
      }
    }
  }
  function floor(p){
    refresh(p)
    const {x,y,z}=p
    let ground=y-11
    scan(x,ground,z,x,y,z,(v,a,b,c)=>{
      const abx=v[b]-v[a],abz=v[b+2]-v[a+2],acx=v[c]-v[a],acz=v[c+2]-v[a+2]
      const det=abx*acz-abz*acx
      if(abs(det)<1e-10)return
      const ax=x-v[a],az=z-v[a+2]
      const u=(ax*acz-az*acx)/det,w=(az*abx-ax*abz)/det
      if(u<0||w<0||u+w>1)return
      const h=v[a+1]+u*(v[b+1]-v[a+1])+w*(v[c+1]-v[a+1])
      if(h<y-.03)ground=max(ground,h)
    })
    return ground
  }
  function life(p,t){
    actors.length=0
    if(p.y>58)return
    for(let j=0;j<citizens.length;j++){
      const r=citizens[j]
      if(r[8]<0&&(abs(r[4]-p.x)>8||abs(r[5]+p.z)>8))continue
      pathPose(r,t,people.paths,loc,0)
      if(abs(loc[0]-p.x)>8||abs(loc[2]-p.z)>8||abs(loc[1]-p.y)>9)continue
      const h=(r[11]==='Cavea'?1.41:1.76)*r[1]
      actors.push(loc[0],loc[1],loc[2],h)
    }
  }
  function nearest(x,y,z,r,people=true){
    near.reset(x,y,z,r)
    for(let i=0;i<active.length;i++){
      const o=active[i]
      const reach=near.distance+(o.mesh[4] ? .162 : 0)
      if(reach<=0||bound2(o.bounds,x,y,z)>=reach*reach)continue
      if(!o.tree){expand(o,points,indices);cache.push(o);calls++}
      near.object=o.draw[1]
      closest(near,o.tree,o.tree.tree,o.tree.margin)
    }
    if(people){
      near.object='Crowd';near.pad=.39
      for(let j=0;j<actors.length;j+=4)near.record(actors[j],min(actors[j+1]+actors[j+3]-.282,max(actors[j+1]+.26,y)),actors[j+2])
    }
    return near
  }
  // Forecast the flight after roll lag. Find the range of turns with room
  // for the full span. The pilot owns the request everywhere it will fit.
  function forecast(s,user){
    const p=s.p
    const u=s.manual?s.vx:-Math.sin(s.yaw)*s.speed*Math.cos(s.pitch)
    const v=s.manual?s.vy:s.speed*Math.sin(s.pitch)
    const w=s.manual?s.vz:-Math.cos(s.yaw)*s.speed*Math.cos(s.pitch)
    const speed=hypot(u,w)
    if(speed<2)return {steer:0,vertical:0,dive:false,clear:false}
    const rx=-w/speed,rz=u/speed
    const depth=min(7.79,s.speed*0.72)
    const horizon=depth/s.speed
    const steps=max(3,Math.ceil(depth/0.791))
    const turn=-12.82*Math.sin(s.bank+.067*s.bankRate)
    let lo=-1,hi=1
    let rise=-1,drop=1
    let ceiling=0,dive=true
    let steer=user.steer||0,vertical=user.vertical||0
    for(let k=1;k<=steps;k++){
      const t=horizon*k/steps
      const a=.5*t*t
      const applied=.5*max(.0,t-0.234)**2
      const desired=(a-applied)*turn+applied*steer*12.1
      const dy=v*t+vertical*6.4*a
      const obstacle=nearest(p.x+u*t+rx*desired,p.y+dy,p.z+w*t+rz*desired,1.77,false)
      if(!obstacle.hit)continue
      const {nx,ny,nz,distance}=obstacle
      const side=rx*nx+rz*nz,approach=-(nx*u+nz*w)/speed
      if(approach<-.64)continue
      const guard=1.72-distance
      if(guard<0)continue
      if(abs(side)>0.27&&abs(side)>abs(ny)*0.29){
        const axis=steer+Math.sign(side)*guard/(max(.38,abs(side))*max(.147,applied*12.1))
        if(side>0)lo=max(lo,axis)
        else hi=min(hi,axis)
        steer=max(-1,min(1,lo<=hi?min(hi,max(lo,steer)):.5*(lo+hi)))
      }else if(abs(ny)>.57){
        const axis=vertical+Math.sign(ny)*guard/(abs(ny)*max(.33,6.4*a))
        if(ny<0){drop=min(drop,axis);ceiling=1}
        else{rise=max(rise,axis);dive=false}
        vertical=max(-1,min(1,rise<=drop?min(drop,max(rise,vertical)):.5*(rise+drop)))
      }
    }
    return {steer,vertical,dive,clear:!ceiling}
  }
  // Look ahead by the distance the bird will cover while its wings flare.
  // The airframe, rather than a position clamp, spends the energy to pull up.
  function prepare(s,t,floor){
    const p=s.p
    refresh(p);life(p,t)
    const dx=(s.manual?s.vx:-Math.sin(s.yaw)*s.speed)*.37
    const dz=(s.manual?s.vz:-Math.cos(s.yaw)*s.speed)*.37
    const l2=max(.01,dx*dx+dz*dz)
    let top=floor+.43
    for(let i=0;i<actors.length;i+=4){
      const x=actors[i]-p.x,z=actors[i+2]-p.z
      const t=max(0,min(1,(x*dx+z*dz)/l2))
      const d=(x-t*dx)**2+(z-t*dz)**2
      if(d<5.76&&actors[i+1]<p.y+.38){
        top=max(top,actors[i+1]+actors[i+3]+.14-.25*max(0,d-2))
      }
    }
    return top
  }
  function contact(s,h,t){
    const p=s.p
    refresh(p)
    const hull=1.383
    for(let pass=0;pass<6;pass++){
      // Static solids always get the full swept wing. At a pedestrian's
      // shoulder the body can pass overhead without inducing a lateral kick.
      const n=nearest(p.x,p.y,p.z,hull,false)
      let pad=hull-n.distance
      if(!n.hit){
        let support=-1
        for(let j=0;j<actors.length;j+=4){
          const dx=p.x-actors[j],dz=p.z-actors[j+2],d2=dx*dx+dz*dz
          if(d2>2.91)continue
          const head=actors[j+1]+actors[j+3]
          const raised=.64+.51*abs(Math.sin(s.bank))+.26*s.strokePower
          const target=head+raised-.28*d2
          if(p.y>actors[j+1]+.19&&p.y<target)support=max(support,target-p.y)
        }
        if(support<=0)break
        p.y+=support+.0008;s.vy=max(.33,s.vy)
        continue
      }
      if(pad<=0)break
      p.x+=n.nx*(pad+.0004);p.y+=n.ny*(pad+.0004);p.z+=n.nz*(pad+.0004)
      const speed=s.vx*n.nx+s.vy*n.ny+s.vz*n.nz
      if(speed<0){
        if(speed< -1)s.hitCount++
        const impulse=-speed*1.125
        s.vx+=impulse*n.nx;s.vy+=impulse*n.ny;s.vz+=impulse*n.nz
      }
    }
  }
  function boom(p,eye){
    refresh(p)
    const x=eye[0]-p.x,y=eye[1]-p.y,z=eye[2]-p.z,l=hypot(x,y,z)
    if(l<.1)return
    let s=0
    // A chain of overlapping spheres encloses the entire eye path. Capping
    // the search prevents a sculpture far outside this tube dominating input.
    for(let i=0;i<32;i++){
      const d=nearest(p.x+x*s/l,p.y+y*s/l,p.z+z*s/l,.62).distance
      if(d<.205){s=max(0,s-.19);break}
      if(s===l)break
      s=min(l,s+sqrt(d*d-.194*.194))
    }
    if(s<l){
      const q=s/l
      eye[0]=p.x+x*q;eye[1]=p.y+y*q;eye[2]=p.z+z*q
    }
  }
  return {floor,prepare,forecast,contact,boom,nearest,refresh,life,stats:()=>({built:calls,active:active.length,cache:cache.length})}
}
