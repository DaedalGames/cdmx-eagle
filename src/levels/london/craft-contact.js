// Grid the finest supplied hull in its own coordinate system. Greedy boxes
// retain the deck, sloped holds, stacks, sails and overhead clearance without
// allowing a distant display LOD to change an encounter.
import {shape} from '../../native/clearance.js'
const {abs,hypot,atan2,sin,cos,max,min,floor,ceil}=Math

export function fleetGauge(plan){
  const specs=new Map()
  for(const c of plan.chunks){
    if(c.collision===false||!c.actors?.length||c.wheel)continue
    const m=/^ship\.([^.]+)\.(\d+)\.(\d+)$/.exec(c.name)
    if(!m)continue
    const [kind,lod]=[m[1],+m[2]]
    let s=specs.get(kind)
    if(s&&s.lod<lod)continue
    if(!s||lod<s.lod){
      s={kind,lod,lo:c.min.slice(),hi:c.max.slice(),sections:[]}
      specs.set(kind,s)
    }else for(let i=0;i<3;i++){s.lo[i]=min(s.lo[i],c.min[i]);s.hi[i]=max(s.hi[i],c.max[i])}
  }
  const lamps=new Map()
  let night=false
  function gridFor(s,spacing){
    const length=s.hi[0]-s.lo[0]
    s.step=spacing??(length>30?.393:length>11?.242:.176)
    s.n=s.hi.map((x,j)=>max(1,ceil((x-s.lo[j])/s.step)+1))
    s.nx=s.n[0];s.ny=s.n[1];s.nz=s.n[2]
    s.grid=new Uint8Array(s.nx*s.ny*s.nz)
  }
  for(const s of specs.values())gridFor(s)
  function register(chunk,blob){
    if(!chunk.actors?.length||chunk.wheel||chunk.collision===false)return
    const m=/^ship\.([^.]+)\.(\d+)\.(\d+)$/.exec(chunk.name)
    let s
    if(chunk.nightOnly&&chunk.name.startsWith('ship.working-tow.')){
      // Accessories are individual to this ship. An extra spar above
      // the short mast must not block a sister vessel or a day flight.
      const [actor]=chunk.actors
      if(chunk.actors.length!==1||lamps.has(actor))throw Error('Unexpected tow apparatus')
      s={lo:chunk.min.slice(),hi:chunk.max.slice(),sections:[]}
      lamps.set(actor,s)
      gridFor(s,.107)
    }else{
      if(!m)return
      s=specs.get(m[1]);if(!s||s.lod!==+m[2])return
    }
    const data=new Float32Array(blob,0,chunk.nv*10),f=new Uint32Array(blob,chunk.nv*40,chunk.ne)
    const {grid,nx,ny,nz,lo,step}=s,inv=1/step
    for(let j=0;j<f.length;j+=3){
      const a=f[j]*10,b=f[j+1]*10,c=f[j+2]*10
      const x=data[a],y=data[a+1],z=data[a+2]
      const u=data[b]-x,v=data[b+1]-y,w=data[b+2]-z
      const h=data[c]-x,k=data[c+1]-y,l=data[c+2]-z
      const span=max(u*u+v*v+w*w,h*h+k*k+l*l,(h-u)**2+(k-v)**2+(l-w)**2)
      const n=max(1,ceil(Math.sqrt(span)*inv*1.46))
      for(let i=0;i<=n;i++){
        const xp=x+u*i/n-lo[0],yp=y+v*i/n-lo[1],zp=z+w*i/n-lo[2]
        for(let j=0;j<=n-i;j++){
          const ix=max(0,min(nx-1,floor((xp+h*j/n)*inv)))
          const iy=max(0,min(ny-1,floor((yp+k*j/n)*inv)))
          const iz=max(0,min(nz-1,floor((zp+l*j/n)*inv)))
          grid[ix+nx*(iz+nz*iy)]=1
        }
      }
    }
  }
  function fit(s){
    const {grid,nx,ny,nz,lo,step,sections}=s
    const key=(x,y,z)=>x+nx*(z+nz*y)
    for(let y=0;y<ny;y++)for(let z=0;z<nz;z++)for(let x=0;x<nx;x++){
      if(!grid[key(x,y,z)])continue
      let X=x+1,Y=y+1,Z=z+1
      while(X<nx&&grid[key(X,y,z)])X++
      width:while(Z<nz){
        for(let i=x;i<X;i++)if(!grid[key(i,y,Z)])break width
        Z++
      }
      height:while(Y<ny){
        for(let i=x;i<X;i++)for(let k=z;k<Z;k++)if(!grid[key(i,Y,k)])break height
        Y++
      }
      for(let j=y;j<Y;j++)for(let k=z;k<Z;k++)for(let i=x;i<X;i++)grid[key(i,j,k)]=0
      const w=(X-x)*step*.5,h=(Y-y)*step*.5,d=(Z-z)*step*.5
      sections.push({pos:[lo[0]+x*step+w,lo[1]+y*step+h,lo[2]+z*step+d],w,h,d,r:hypot(w,d)})
    }
    s.grid=null
  }
  function ready(){
    for(const s of specs.values())fit(s)
    for(const [id,extra] of lamps){
      fit(extra)
      const hull=specs.get(plan.actors[id].kind)
      extra.hi[1]=max(extra.hi[1],hull.hi[1])
      extra.sections=hull.sections.concat(extra.sections)
    }
  }
  const scratch=new Float32Array(12)
  function moving(fleet,time,list,p,dt,reach,body){
    if(body)fleet.wherryContacts?.(time,list,p,dt,reach)
    for(const b of fleet.boats){
      const s=(night&&lamps.get(b.id))||specs.get(b.kind),m=b.pose
      if(!s||abs(m[3]-p.x)>reach+b.length||abs(m[11]-p.z)>reach+b.length||p.y>s.hi[1]+m[7]+reach)continue
      const future=fleet.poseAt(b.id,time+dt,scratch)
      const angle=atan2(-m[8],m[0]),turn=atan2(-future[8],future[0])-angle
      b.x=m[3];b.z=m[11];b.a=atan2(m[0],m[8]);b.yaw=b.a
      b.size=1;b.width=b.beam;b.riverMass=true
      if(!body){
        // The early vault cue needs the predicted waterplane. Actual hull
        // contact uses the fitted sections below, including the upperworks.
        const extent=b.length*.5
        for(let j=-1;j<=1;j++){
          const along=.792*j*extent
          const x=m[3]+along*m[0],z=m[11]+along*m[8]
          const o=shape(x,-.38,z,extent*(j?.208:.589),1.74,b.width*(j?.368:.5),'boat',angle)
          o.dx=future[3]+along*future[0]-x;o.dz=future[11]+along*future[8]-z
          o.bearing=angle;o.rotation=atan2(sin(turn),cos(turn));o.craft=b
          list.push(o)
        }
        continue
      }
      for(const section of s.sections){
        const {pos,w,h,d,r}=section
        const x=m[0]*pos[0]+m[1]*pos[1]+m[2]*pos[2]+m[3]
        if(abs(x-p.x)>reach+r)continue
        const z=m[8]*pos[0]+m[9]*pos[1]+m[10]*pos[2]+m[11]
        if(abs(z-p.z)>reach+r)continue
        const y=m[4]*pos[0]+m[5]*pos[1]+m[6]*pos[2]+m[7]
        if(abs(y-p.y)>h+6.9||(x-p.x)**2+(z-p.z)**2>(8.92+r)**2)continue
        const o=shape(x,y-h,z,w,2*h,d,'boat',angle)
        o.dx=future[0]*pos[0]+future[1]*pos[1]+future[2]*pos[2]+future[3]-x
        o.dz=future[8]*pos[0]+future[9]*pos[1]+future[10]*pos[2]+future[11]-z
        o.bearing=angle;o.rotation=atan2(sin(turn),cos(turn));o.craft=b
        list.push(o)
      }
    }
  }
  return {register,ready,moving,specs,light(on){night=on}}
}
