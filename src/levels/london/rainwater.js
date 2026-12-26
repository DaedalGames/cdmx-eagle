// Runoff from the actual downslope edges of Welsh slate, folded lead
// and the coping of Rennie's parapets. Metric coordinates survive cuts,
// changes of illumination, mesh simplification and travel off the film.
import {textureDomain} from './dressing.js'
import {STRIDE} from '../../native/materials.js'

const {abs,floor,hypot,imul,max,min,round}=Math
const cell=24, span=21, stream=8
function hash(x){
  x=imul(x^(x>>>16),0x7feb352d)
  x=imul(x^(x>>>15),0x846ca68b)
  return ((x^(x>>>16))>>>0)/4294967296
}
const address=(x,z)=>x+65536*z
export function splashPoints(plan){
  const tags=new Uint8Array(plan.materials.length)
  for(const m of plan.materials){
    if(m.dayOnly||m.nightOnly)continue
    if(abs(textureDomain(m))===3)tags[m.id]=1
    else if(/lead gutters|eaves and rainwater/i.test(m.name))tags[m.id]=2
    else if(/^Rennie\s*\/\s*Dartmoor ashlar/.test(m.name))tags[m.id]=3
  }
  const cells=new Map()
  function register(part,blob){
    if(part.actors||part.performers||part.instances||part.max[1]<4)return
    const vertices=part.nv*STRIDE
    const face=new Uint32Array(blob,vertices,part.ne)
    const data=new Float32Array(blob,0,vertices/4)
    const normals=new Int8Array(blob,0,vertices)
    const ids=new Uint16Array(blob,0,vertices/2)
    function edge(a,b,c,kind){
      const x=data[a],y=data[a+1],z=data[a+2]
      const u=data[b]-x,v=data[b+2]-z,rise=data[b+1]-y
      // At a lower edge of a pitch, the opposite vertex is uphill.
      // On a coping stone take only the long outer arris, not the
      // diagonal from the triangulator or a joint between two blocks.
      if(y<4||abs(rise)>.057||u*u+v*v<.64)return
      const l=hypot(u,v),dx=data[c]-x,dz=data[c+2]-z
      const across=(dx*v-dz*u)/l,alt=abs(across),height=data[c+1]-y
      if(kind===1){
        if(abs(rise)>.012||height<.126||alt<.36||height<alt*.099||height>alt*2.)return
      }else{
        if(abs(height)>.067||alt<.048||alt>.72||l<alt*2.)return
        if(kind===3&&(alt<.524||alt>.645||y<11.5))return
        const along=(dx*u+dz*v)/l
        if(min(abs(along),abs(l-along))>.036*alt)return
      }
      const k=(across<0?1:-1)/l,nx=k*v,nz=-k*u
      // Select a sparse, irregular series of collection points. Give
      // each its own phase, independent of asynchronous load order.
      const id=imul(round(37*x),1031897)^imul(round(79*y),93241)^imul(round(37*z),826777)
      const n=max(1,round(l/(kind===1?1.742:1.111)))
      for(let m=0;m<n;m++){
        // Intact guttering carries most runoff to a downpipe. Only a
        // small fraction of joints shed a visible string of droplets.
        const spill=hash(id+6947*m+103)
        if(spill>(kind===1?.092:kind===2?.047:.201))continue
        const seed=hash(id+6947*m)
        const t=(m+.084+.832*hash(id+6947*m+13))/n
        const lip=kind===1?.172:.047
        const px=x+t*u+lip*nx,pz=z+t*v+lip*nz
        const key=address(floor(px/cell),floor(pz/cell))
        if(!cells.has(key))cells.set(key,[])
        cells.get(key).push([px,y+rise*t-.038,pz,seed,nx,nz,kind,min(1.,alt*.26)])
      }
    }
    for(let i=0;i<face.length;i+=3){
      const start=face[i],kind=tags[ids[start*20+14]]
      if(!kind||normals[start*STRIDE+13]<47)continue
      const a=start*10,b=face[i+1]*10,c=face[i+2]*10
      edge(a,b,c,kind);edge(b,c,a,kind);edge(c,a,b,kind)
    }
  }
  function finish(){
    // Keep the order of overlapping droplets deterministic, including
    // after a jump between distant manual departures.
    const bins=new Map()
    for(const [k,items] of cells){
      items.sort((a,b)=>a[3]-b[3]||a[0]-b[0]||a[1]-b[1]||a[2]-b[2])
      bins.set(k,new Float32Array(items.flat()))
    }
    cells.clear()
    let capacity=0
    const needed=new Map()
    for(const [k,part] of bins){
      for(let u=-1;u<=1;u++)for(let v=-1;v<=1;v++){
        const neighbour=k+address(u,v)
        const size=(needed.get(neighbour)||0)+part.length
        needed.set(neighbour,size)
        capacity=max(capacity,size)
      }
    }
    const points=new Float32Array(capacity)
    function collect(eye){
      const i=floor(eye.x/cell),j=floor(eye.z/cell)
      let end=0
      for(let x=i-1;x<=i+1;x++)for(let z=j-1;z<=j+1;z++){
        const part=bins.get(address(x,z))
        if(!part)continue
        for(let a=0;a<part.length;a+=stream){
          const dx=part[a]-eye.x,dy=part[a+1]-eye.y,dz=part[a+2]-eye.z
          if(dx*dx+dz*dz+dy*dy>span*span)continue
          for(let k=0;k<stream;k++)points[end++]=part[a+k]
        }
      }
      return points.subarray(0,end)
    }
    return {collect,bins,capacity}
  }
  return {register,finish}
}
