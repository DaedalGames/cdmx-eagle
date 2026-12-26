// The taper meshes are exported as independent smooth and flat triangles.
// Find their connected components before season splitting. Weld coincident
// positions for this measurement only. Keep source topology and all poses.
export function candleBodies(blob,triangles){
  const numbers=new Float32Array(blob),lanes=new Int16Array(blob)
  const byPoint=new Map(),vertices=new Map()
  function root(node){
    let a=node
    while(a.parent!==a)a=a.parent
    node.parent=a
    return a
  }
  function vertex(i){
    if(vertices.has(i))return root(vertices.get(i))
    const p=numbers.subarray(i*10,i*10+3)
    const key=p.join(',')
    let record=byPoint.get(key)
    if(!record){
      record={}
      record.parent=record
      byPoint.set(key,record)
    }
    vertices.set(i,record)
    return root(record)
  }
  for(let i=0;i<triangles.length;i+=3){
    const a=vertex(triangles[i]),b=vertex(triangles[i+1]),c=vertex(triangles[i+2])
    c.parent=b.parent=a
  }
  const parts=new Map()
  for(const [i,node] of vertices){
    const tag=root(node)
    if(!parts.has(tag))parts.set(tag,[])
    parts.get(tag).push(i)
  }
  let bodies=0
  for(const group of parts.values()){
    const min=[Infinity,Infinity,Infinity],max=[-Infinity,-Infinity,-Infinity]
    for(const i of group)for(let k=0;k<3;k++){
      const v=numbers[10*i+k]
      min[k]=Math.min(min[k],v);max[k]=Math.max(max[k],v)
    }
    const centre=min.map((v,k)=>(v+max[k])*.5)
    const width=.5*Math.max(max[0]-min[0],max[2]-min[2])
    const height=max[1]-min[1]
    if(width<.001||width>.094||height<.002||height>.237)continue
    if(group.some(i=>lanes[20*i+17]!==0))continue
    for(const i of group){
      const q=10*i
      numbers[q+4]=width
      numbers[q+5]=numbers[q+1]-centre[1]
      lanes[20*i+15]=Math.round((numbers[q]-centre[0])*1e5)
      lanes[20*i+16]=Math.round((numbers[q+2]-centre[2])*1e5)
      lanes[20*i+17]=4096
    }
    bodies++
  }
  return bodies
}
