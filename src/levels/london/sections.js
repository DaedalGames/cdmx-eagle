// The survey keeps some continuous meshes in one chunk. A ground plane
// crossing both banks would enter every frustum. Walk local cells in Morton
// order and emit contiguous draw ranges sharing the exact vertex buffer.
const {min,max,floor}=Math
function spread(a){
 a=(a|(a<<8))&0x00ff00ff
 a=(a|(a<<4))&0x0f0f0f0f
 a=(a|(a<<2))&0x33333333
 return (a|(a<<1))&0x55555555
}
export function cutSize(o){
 if(o.pages||o.instances||o.actors||o.performers||o.ne<15000)return 0
 if(o.name.startsWith('grade.'))return 96
 if(o.name.startsWith('quays.'))return 65
 if(o.name.startsWith('letters.'))return 12
 if(o.name.startsWith('masonry.'))return 17
 if(o.name.startsWith('street.'))return 27
 if(o.name.startsWith('model.')&&o.ne>130000)return 13
 return 0
}
export function sections(chunk,blob,faces){
 const spacing=cutSize(chunk)
 if(!spacing)return null
 const origin=chunk.min,n=faces.length
 const v=new Float32Array(blob,0,chunk.nv*10)
 const groups=new Map()
 const cells=new Uint32Array(n/3)
 const inv=1/(spacing*3)
 for(let i=0;i<n;i+=3){
  const a=10*faces[i],b=10*faces[i+1],c=10*faces[i+2]
  const x=max(0,floor((v[a]+v[b]+v[c]-3*origin[0])*inv))
  const z=max(0,floor((v[a+2]+v[b+2]+v[c+2]-3*origin[2])*inv))
  const id=spread(x)|(spread(z)<<1)
  cells[i/3]=id
  const g=groups.get(id)
  if(g)g.count+=3
  else groups.set(id,{id,count:3,start:0})
 }
 const order=[...groups.values()].sort((a,b)=>a.id-b.id)
 const runs=[]
 let at=0,head=0
 const maxCount=spacing>=60?10500:15000
 for(const g of order){
  g.start=at
  if(at-head>=maxCount*.65||at>head&&at-head+g.count>=maxCount*1.75){
   runs.push([head,at]);head=at
  }
  at+=g.count
 }
 runs.push([head,n])
 if(runs.length===1)return null
 const sorted=new Uint32Array(n)
 for(let i=0;i<n;i+=3){
  const g=groups.get(cells[i/3])
  sorted[g.start++]=faces[i];sorted[g.start++]=faces[i+1];sorted[g.start++]=faces[i+2]
 }
 faces.set(sorted)
 return extents(runs,v,faces)
}
function extents(runs,v,faces){
 return runs.map(([first,end],i)=>{
  const lo=[Infinity,Infinity,Infinity],hi=[-Infinity,-Infinity,-Infinity]
  for(let j=first;j<end;j++){
   const a=10*faces[j]
   for(let k=0;k<3;k++){
    lo[k]=min(lo[k],v[a+k]);hi[k]=max(hi[k],v[a+k])
   }
  }
  return {min:lo,max:hi,first,ne:end-first,part:i}
 })
}

// A clearance under a crossing can be only a few metres wide. The original
// draw for an offscreen abutment still included the whole viaduct, especially
// expensive when the near light map is renewed. Walk the longest axis in
// order. The camera can keep one contiguous interval and one draw per mesh.
export function bridgeBands(o,blob,faces){
 if(o.pages||o.instances||o.actors||o.performers||o.ne<15000||!/^(rail|iron|adelaide|tower)\./.test(o.name))return null
 const size=i=>o.max[i]-o.min[i]
 let axis=size(1)>size(0)?1:0
 if(size(2)>size(axis))axis=2
 const length=size(axis),bins=min(96,Math.ceil(length/8.5))
 if(bins<2)return null
 const p=new Float32Array(blob,0,o.nv*10),x=o.min[axis]*3,scale=bins/(length*3)
 const slots=new Uint8Array(faces.length/3),cursor=new Uint32Array(bins)
 for(let i=0;i<faces.length;i+=3){
  const y=p[faces[i]*10+axis]+p[faces[i+1]*10+axis]+p[faces[i+2]*10+axis]
  const bucket=max(0,min(bins-1,floor((y-x)*scale)))
  slots[i/3]=bucket;cursor[bucket]+=3
 }
 const runs=[]
 let offset=0
 for(let j=0;j<bins;j++){
  const next=offset+cursor[j]
  if(next>offset)runs.push([offset,next])
  cursor[j]=offset;offset=next
 }
 if(runs.length<2)return null
 const sorted=new Uint32Array(faces.length)
 for(let i=0;i<faces.length;i+=3){
  const j=slots[i/3],k=cursor[j]
  sorted[k]=faces[i];sorted[k+1]=faces[i+1];sorted[k+2]=faces[i+2]
  cursor[j]+=3
 }
 faces.set(sorted)
 // Triangles are assigned by centroid. Bounds still contain all three
 // original vertices, including long chords crossing several intervals.
 return extents(runs,p,faces)
}
