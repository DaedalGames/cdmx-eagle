import {birdBones} from '../../native/digits.js'
import {smooth} from '../../native/math.js'

const {abs,min,max,atan2,PI,exp,cos,sin,hypot}=Math
const clamp=(x,a=0,b=1)=>min(b,max(a,x))

// Back and front faces, bars and hardware share the same two pintles.
// Derive the swing from the actual board centres, including the half-open
// leaves that fold in over the pane. Leave unknown fittings rigid.
const pivot=.524,reach=.128
export function fitPanels(m,part){
  if(!/^E\/shutter[0-7]$/.test(m.name)||m.behavior!==26||!m.nv)return
  const {vertices,v0}=part
  const data=new DataView(vertices.buffer,vertices.byteOffset,vertices.byteLength)
  const boards=[[0,0,0],[0,0,0]],tags=new Map()
  for(let i=m.v-v0;i<m.v-v0+m.nv;i++){
    const k=40*i,id=vertices[k+27]
    const x=data.getFloat32(k,true),y=data.getFloat32(k+4,true)
    // The cross muntin and the centre stile stay on the frame.
    if(id!==109&&id!==77&&!(id===75&&abs(y)>.59&&abs(y)<.83))continue
    const side=x<0?-1:1
    if(id===109){
      const q=boards[+(side>0)]
      q[0]+=abs(x);q[1]+=data.getFloat32(k+8,true);q[2]++
    }
    if(data.getInt16(k+34,true)!==0)return
    tags.set(i,side)
  }
  if(!boards.every(([x,z,n])=>n===24&&abs(hypot(x/n-pivot,z/n-reach)-.252)<.002))return
  const ends=boards.map(([x,z,n],i)=>{
    const open=atan2(z/n-reach,x/n-pivot)
    const home=open>PI*.5?PI-.017:.027
    return (i?1:-1)*(open-home)
  })
  if(ends.every(angle=>abs(angle)<.027))return
  // Signed joint W is unused on the rigid district geometry.
  for(const [v,side] of tags)data.setInt16(v*40+34,side*24973,true)
  return {ends,tags}
}

// The print rays and the rendered hinges see the same moved triangles.
// Keep only live leaves in memory. A second window sharing the mesh can
// be struck independently, at any phase of the first one's return.
function shape(panel){
  const {mesh,angle,t}=panel
  const turns=angle.subarray(0,2)
  const src=mesh.triangles
  for(let k=0;k<2;k++){
    const a=turns[k],c=cos(a),s=sin(a)
    const pin=k?pivot:-pivot
    for(const i of mesh.groups[k]){
      const u=src[i]-pin,v=src[i+2]-reach
      t[i]=pin+c*u+s*v
      t[i+2]=reach-s*u+c*v
    }
  }
}

export function wallRelief(sample,scan,stats){
  const panels=new Map()
  let last=-1,body=0,nx=0,nz=0
  let events=null
  const sheet={x:0,y:0,z:0}
  const clock=stats.shutters={total:0,live:0,last:0,deflection:0,leg:[0,0]}
  function move(s,write){
    const time=s.elapsed,rail=s.slide||s.trim
    const dt=time-last
    const jump=events!==s.moments||dt<0||dt>.184
    if(jump){
      if(events!==s.moments||dt<0){
        clock.total=clock.deflection=0
      }
      for(const p of panels.values())write(p.index,p.angle.fill(0))
      panels.clear();body=0
    }
    last=time;events=s.moments
    if(rail?.side&&s.speed>6){
      const {nx,nz,tx,tz,plane}=rail
      const x=s.p.x,z=s.p.z,d=x*nx+z*nz-plane
      const rate=clamp(s.speed,6,47)
      sheet.x=x-d*nx;sheet.z=z-d*nz;sheet.y=s.p.y
      scan(sheet,nx,nz,(j,mesh,index,c)=>{
        const u=c[7]-sheet.x,w=c[15]-sheet.z
        const width=hypot(c[4],c[12]),deep=hypot(c[6],c[14])
        const on=nx*c[6]+nz*c[14]
        if(on<.96*deep||abs(nx*u+nz*w)>.114||abs(sheet.y-c[11])>.864*c[9]+.173)return
        const advance=u*tx+w*tz
        const ahead=tx*c[4]+tz*c[12]
        for(let k=0;k<2;k++){
          const drive=mesh.ends[k]
          const along=advance+(k?1:-1)*ahead*(abs(drive)>.58?.341:.736)
          const far=.38+rate*.042
          if(along>far||along<-.4-width*.27)continue
          let p=panels.get(j)
          if(!p){
            p={mesh,index,t:mesh.triangles.slice(),angle:new Float32Array(4),force:[0,0],at:[-1,-1]}
            panels.set(j,p);clock.total++
          }
          const force=smooth(far,.294,along)
          const held=time-p.at[k]<.103
          p.force[k]=max(held?p.force[k]:0,force)
          p.at[k]=time
        }
      })
    }
    for(const [j,p] of panels){
      const {angle,mesh,at,force}=p
      let done=true
      for(let k=0;k<2;k++){
        const age=time-at[k]
        const shock=force[k]*exp(-7.6*age)*cos(age*21.5)
        angle[k+2]=angle[k]
        angle[k]=age>.81?0:mesh.ends[k]*shock
        if(age<.81||angle[k+2])done=false
      }
      write(p.index,angle)
      if(done)panels.delete(j)
      else shape(p)
    }
    clock.live=panels.size
    return jump?1:dt
  }
  function seat(skin,tips,s,write){
    if(!Number.isFinite(s?.elapsed))return
    const dt=move(s,write)
    const a=s.slide||s.trim,skate=a?.skate??s.skate,hit=a?.side&&skate>.39&&tips?.length===2
    let left=0,right=0
    if(hit){
      if(nx*a.nx+nz*a.nz<.82)body=0
      nx=a.nx;nz=a.nz
      const weight=smooth(.39,.83,skate)
      // Feet meet the actual timber. The legs take short differences
      // before the crest of each sill reaches the whole bird.
      const depth=(p,along)=>{
        const d=p.x*nx+p.z*nz-a.plane
        sheet.x=p.x-d*nx+a.tx*along
        sheet.y=p.y
        sheet.z=p.z-d*nz+a.tz*along
        return sample(sheet,nx,nz)
      }
      const [l,r]=tips
      const A=depth(l,0),B=depth(r,0)
      const edge=max(A,B,depth(s.p,-.298),depth(s.p,.34),.73*depth(s.p,.658))
      const seek=min(.37,max(.5*(A+B),edge-.049))*weight
      const rate=seek>body?62:17.8
      body=clamp(body+(seek-body)*-Math.expm1(-rate*dt),max(0,seek-.038),.37)
      const leg=amount=>clamp(amount*weight,body-.058,body+.056)
      left=leg(A);right=leg(B)
    }else{
      body*=a||s.knock?0:exp(-26*dt)
      if(body<.0005)body=0
      left=right=body
    }
    clock.leg[0]=left;clock.leg[1]=right;clock.last=body
    clock.deflection=max(clock.deflection,body)
    if(!body&&!left&&!right)return
    for(let i=0;i<birdBones;i++){
      let lift=body
      if(i>=70)lift=i<78?left:right
      else if(i>=51&&i<=56){
        const leg=i<54?left:right
        lift=body+(leg-body)*((i-51)%3)*.5
      }
      skin[16*i+12]+=nx*lift
      skin[16*i+14]+=nz*lift
    }
  }
  return {panels,seat}
}
