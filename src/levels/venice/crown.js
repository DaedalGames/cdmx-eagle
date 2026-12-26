// Crown tiles have their own curvature, overlaps and end gaps. The flight
// model owns the smooth ridge. Sample only the clay over that exact line,
// on the two contact points, after the pose has been solved.
import {birdBones} from '../../native/digits.js'
import {onRidge} from './instep.js'
const {floor,abs,min,max,exp}=Math
const clamp=(v,a,b)=>max(a,min(v,b))
const smooth=(a,b,x)=>{const t=clamp((x-a)/(b-a),0,1);return t*t*(3-2*t)}
const tile=(x,z)=>x*4096+z
const library=new WeakMap()
const crownName=/^E\/coppi\/colmo\//
const cell=4

// Keep the positions and indices of a kit only once. Retaining a view of
// the original compressed district here would keep the whole city alive.
function clay(m,part){
  if(!m||m.from||!crownName.test(m.name)||m.nv>=65536)return
  const {vertices,indices,v0,e0}=part
  const data=new Float32Array(vertices.buffer,vertices.byteOffset,vertices.byteLength/4)
  const xyz=new Float32Array(m.nv*3)
  for(let i=0;i<m.nv;i++){
    const j=m.v-v0+i,k=3*i
    if(vertices[j*40+27]!==74)return
    xyz[k]=data[j*10];xyz[k+1]=data[j*10+1];xyz[k+2]=data[j*10+2]
  }
  const ids=Uint16Array.from(indices.subarray(m.e-e0,m.e-e0+m.ne))
  return {xyz,ids}
}
export function roofCaps(pack,part){
  const {names,values,bounds,count}=pack.extensionDraws[0]
  const models=names.map(name=>clay(pack.models[name],part))
  if(!models.some(Boolean))return
  const cells=new Map(),size=17
  let kept=0,largest=0,bytes=0
  for(const m of models)if(m){
    bytes+=m.xyz.byteLength+m.ids.byteLength
    largest=max(largest,m.xyz.length)
  }
  const local=new Float64Array(largest)
  const valid=k=>models[bounds[k+6]]&&bounds[k+4]===0&&(bounds[k+7]&1)&&bounds[k+3]<cell
  for(let i=0;i<count;i++)if(valid(i*8))kept++
  const data=new Float32Array(kept*size)
  for(let i=0,n=0;i<count;i++){
    const k=i*8
    if(!valid(k))continue
    const s=size*n++
    data.set(bounds.subarray(k,k+4),s)
    data[s+4]=bounds[k+6]
    data.set(values.subarray(20*i,20*i+12),s+5)
    const key=tile(floor(data[s]/cell),floor(data[s+2]/cell))
    let group=cells.get(key)
    if(!group){group=[];cells.set(key,group)}
    group.push(s)
  }
  const stats={caps:kept,bytes:bytes+data.byteLength+local.byteLength,queries:0,rays:0,hits:0,marks:0,
    visual:[0,0],body:0}
  // Intersect the upward half-line with each local triangle. Work
  // relative to the two nails before multiplying by the object matrix.
  function height(x,z,base){
    if(!Number.isFinite(x+z+base))return
    stats.queries++
    const a=floor(x/cell),b=floor(z/cell)
    let best=.008
    for(let u=a-1;u<=a+1;u++)for(let v=b-1;v<=b+1;v++){
      const page=cells.get(tile(u,v))
      if(!page)continue
      for(const s of page){
        const dx=data[s]-x,dz=data[s+2]-z,r=data[s+3]+.016
        if(dx*dx+dz*dz>r*r||abs(data[s+1]-base)>r+.211)continue
        const {xyz,ids}=models[data[s+4]]
        const o=s+5,px=data[o+3]-x,py=data[o+7]-base,pz=data[o+11]-z
        stats.rays++
        for(let i=0;i<xyz.length;i+=3){
          const a=xyz[i],b=xyz[i+1],c=xyz[i+2]
          local[i]=px+data[o]*a+data[o+1]*b+data[o+2]*c
          local[i+1]=py+data[o+4]*a+data[o+5]*b+data[o+6]*c
          local[i+2]=pz+data[o+8]*a+data[o+9]*b+data[o+10]*c
        }
        for(let j=0;j<ids.length;j+=3){
          const A=ids[j]*3,B=ids[j+1]*3,C=ids[j+2]*3
          const ax=local[A],bx=local[B],cx=local[C]
          if(ax<0&&bx<0&&cx<0||ax>0&&bx>0&&cx>0)continue
          const az=local[A+2],bz=local[B+2],cz=local[C+2]
          if(az<0&&bz<0&&cz<0||az>0&&bz>0&&cz>0)continue
          const det=ax*(bz-cz)+bx*(cz-az)+cx*(az-bz)
          if(abs(det)<1e-10)continue
          const p=(bx*cz-cx*bz)/det,q=(cx*az-ax*cz)/det
          if(p<0||q<0||p+q>1)continue
          const y=p*local[A+1]+q*local[B+1]+(1.-p-q)*local[C+1]
          if(y>best&&y<.203)best=y
        }
      }
    }
    if(best>.008){stats.hits++;return base+best}
  }
  function place(e){
    if(!onRidge(e))return e
    const d=e.tread??.084
    const a=height(e.x+d*e.tz,e.z-d*e.tx,e.y)
    const b=height(e.x-d*e.tz,e.z+d*e.tx,e.y)
    if(a==null&&b==null)return e
    const y=.5*((a??b)+(b??a))
    stats.marks++
    return {...e,y,crown:y-e.y}
  }
  // Apply only to the renderer's private current palette. Keep the
  // preceding fitted palette for temporal reprojection and feather motion.
  let body=0,last=-1
  function seat(skin,tips,state){
    stats.visual[0]=stats.visual[1]=stats.body=0
    const t=state?.elapsed
    if(!Number.isFinite(t)||!tips||tips.length!==2){last=-1;body=0;return}
    const dt=t-last
    if(dt<0||dt>.102||t<.03)body=0
    last=t
    const r=state.slide
    let left,right,weight=0
    if(r?.roof&&r.ny>.98&&state.skate>.235){
      const a=tips[0],b=tips[1]
      left=height(a.x,a.z,r.plane)
      right=height(b.x,b.z,r.plane)
      if(left!=null||right!=null){
        const gap=.003
        weight=smooth(.228,.667,state.skate)
        const A=clamp((left??right)+gap-a.y,0,.197)*weight
        const B=clamp((right??left)+gap-b.y,0,.197)*weight
        const target=.5*(A+B)
        // Let the two legs take up differences at the overlaps. Only the
        // lower frequency component reaches the trunk and the wing roots.
        const rise=dt<0||dt>.102?1.:1-exp(-44.*max(0,dt))
        body=clamp(body+(target-body)*rise,max(0,target-.024),target+.024)
        left=A;right=B
      }
    }
    if(!weight){
      if(body<=.0002||r&&!r.roof){body=0;return}
      body*=exp(-19.*clamp(dt,0,.106))
      left=right=body
    }
    stats.visual[0]=left;stats.visual[1]=right;stats.body=body
    for(let i=0;i<birdBones;i++){
      let add=body
      if(i>=70)add=i<78?left:right
      else if(i>=51&&i<=56){
        const leg=i<54?left:right
        const joint=(i-51)%3
        add=joint===0?body:joint===1?body+.5*(leg-body):leg
      }
      skin[16*i+13]+=add
    }
  }
  return {height,seat,place,stats}
}
export function bindCaps(gpu,pack,part){
  const fit=roofCaps(pack,part)
  if(fit)library.set(gpu,fit)
  else library.delete(gpu)
  return fit
}
export function sitOnCaps(gpu,skin,talons,state){
  library.get(gpu)?.seat(skin,talons,state)
}
