import {register} from './register.js'
const lanes=register('coach')
// The upper city has rectangular, UV-mapped fronts, one per property.
// Intersect the reflected ray with those actual walls on the GPU. Recover
// the bay at the hit with the same paired material maps as the direct view.
// An empty cell costs one fetch. No copy of the window images is needed.

const x0=-480,z0=-864,width=192,depth=128,step=12
const {min,max,floor,hypot,abs}=Math
function cells(a,b,x,z,pad,put){
  const radius=pad+.037
  const left=max(0,floor((min(a,x)-x0-radius)/step)),right=min(width-1,floor((max(a,x)-x0+radius)/step))
  const top=max(0,floor((min(b,z)-z0-radius)/step)),bottom=min(depth-1,floor((max(b,z)-z0+radius)/step))
  const dx=x-a,dz=z-b
  const limit=(abs(dx)+abs(dz))*(step*.5+radius)
  for(let j=top;j<=bottom;j++)for(let i=left;i<=right;i++){
    const distance=dz*(x0+(i+.5)*step-a)-dx*(z0+(j+.5)*step-b)
    if(abs(distance)<=limit)put(i+j*width)
  }
}
export function carriageMap(plan){
  if(!plan.sailing)return {register(){},finish:()=>new Float32Array(4)}
  const front=new Uint8Array(plan.materials.length)
  for(const m of plan.materials)if(m.town>=0)front[m.id]=1
  const batches=[]
  function register(chunk,blob,index){
    if(!chunk.name.startsWith('ward.')||chunk.max[0]<x0||chunk.max[2]<z0||
      chunk.min[0]>x0+width*step||chunk.min[2]>z0+depth*step)return
    const f=new Float32Array(blob,0,chunk.nv*10),m=new Int16Array(blob,0,chunk.nv*20)
    const triangles=new Uint32Array(blob,chunk.nv*40,chunk.ne)
    const list=[]
    for(let i=0;i<triangles.length;i+=3){
      const id=m[triangles[i]*20+14]
      if(!front[id])continue
      // Each quad has exactly one bottom edge. It is horizontal
      // and runs towards the next bay. The third corner is above it.
      const a=triangles[i]*10,b=triangles[i+1]*10,c=triangles[i+2]*10
      const bottom=f[a+1],eave=f[c+1]
      if(bottom!==f[b+1]||eave<=bottom||f[b]!==f[c]||f[b+2]!==f[c+2])continue
      const dx=f[b]-f[a],dz=f[b+2]-f[a+2]
      const run=hypot(dx,dz)
      if(run<.01)continue
      list.push(f[a],f[a+2],bottom,eave,dx/run,dz/run,run,id,
        f[a+4],f[a+5],(f[b+4]-f[a+4])/run,(f[c+5]-f[a+5])/(eave-bottom))
    }
    batches[index]=list
  }
  function finish(){
    const bins=new Array(width*depth)
    const get=k=>bins[k]??(bins[k]={faces:[],paths:[]})
    let length=4*(1+bins.length)
    for(const list of batches)if(list){
      for(let i=0;i<list.length;i+=12){
        const a=list[i],b=list[i+1],run=list[i+6]
        const piece=list.slice(i,i+12)
        cells(a,b,a+run*list[i+4],b+run*list[i+5],.05,key=>{
          get(key).faces.push(piece)
          length+=12
        })
      }
    }
    // A survey chord keeps its place on the whole street. Blending the
    // last and first metres at a bend keeps the bond and glints continuous.
    let px,pz,s=0,route=0
    for(const [a,b,x,z,w] of lanes){
      if(a!==px||b!==pz){s=0;route++}
      const len=hypot(x-a,z-b)
      const path=[a,b,(x-a)/len,(z-b)/len,len,w,s,route]
      s+=len;px=x;pz=z
      cells(a,b,x,z,hypot(w+.62,1.48),key=>{get(key).paths.push(path);length+=8})
    }
    const data=new Float32Array(length)
    data.set([x0,z0,width,depth])
    let cursor=bins.length+1
    for(let i=0;i<bins.length;i++)if(bins[i]){
      const first=cursor
      for(const p of bins[i].faces){data.set(p,cursor*4);cursor+=3}
      const edge=cursor
      for(const p of bins[i].paths){data.set(p,cursor*4);cursor+=2}
      data.set([first,edge,cursor,step],4*(1+i))
    }
    if(cursor*4!==length||cursor>=16777216)throw Error('Invalid carriageway table')
    return data
  }
  return {register,finish}
}
