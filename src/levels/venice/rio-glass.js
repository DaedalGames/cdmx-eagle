// The long hall is open through the house. Only its real lights and
// hourglass transmit. Other houses have opaque backing at this distance.
// Leave the index ranges of moving people, timber and boats untouched.
export function separateLights(meta,vertex,index){
  const clear=[]
  if(!meta.records.some(([name])=>name==='w9388 · habiti'))return null
  const points=new Int16Array(vertex.buffer,vertex.byteOffset,vertex.byteLength/2)
  for(const [name,group,from,count] of meta.records){
    if(group!=='03'||!/^w9388 · (?:[48] · opening lights|habiti)$/.test(name))continue
    let write=from
    for(let i=from;i<from+count;i+=3){
      const a=index[i],b=index[i+1],c=index[i+2]
      const k=a*8
      if(((points[k+3]>>3)&15)===1){
        const u=b*8,v=c*8
        const x=(points[k]+points[u]+points[v])/1536-8.94815
        const y=(points[k+1]+points[u+1]+points[v+1])/1536-.31536
        const z=(points[k+2]+points[u+2]+points[v+2])/1536
        // Project triangle centres onto the measured cross axis.
        if(z>5.52&&z<9.69&&Math.abs(.994596*x+.103828*y)<2.51){
          clear.push(a,b,c)
          continue
        }
      }
      index[write++]=a
      index[write++]=b
      index[write++]=c
    }
    if(write<from+count)index.fill(index[from],write,from+count)
  }
  return clear.length?new Uint32Array(clear):null
}
