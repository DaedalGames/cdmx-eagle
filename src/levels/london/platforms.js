import {cannon} from './cannon.js'

// Dress only the walking surfaces of the actual platform aprons. A
// parapet or a windowsill can use the same pale stone elsewhere.
export function apronStones(materials){
  const cut=materials.find(m=>m.name==='S.E.R.   /   Coping')?.id
  return (chunk,blob)=>{
    if(cut==null||chunk.name!=='rail.platforms.0')return 0
    const p=new Float32Array(blob,0,chunk.nv*10)
    const bytes=new Int8Array(blob,0,chunk.nv*40)
    const tags=new Int16Array(blob,0,chunk.nv*20)
    const indices=new Uint32Array(blob,40*chunk.nv,chunk.ne)
    const [x,z]=cannon.origin,[c,s]=cannon.axis
    let count=0
    for(let i=0;i<indices.length;i+=3){
      const a=indices[i]
      if(tags[a*20+14]!==cut||bytes[a*40+13]<125)continue
      const b=indices[i+1],d=indices[i+2],e=indices[i+5]
      if(indices[i+3]!==a||indices[i+4]!==d)throw Error('Unpaired S.E.R. platform strip')
      i+=3
      const strip=[a,b,d,e]
      const along=strip.map(v=>(p[v*10]-x)*c+(p[v*10+2]-z)*s)
      const across=strip.map(v=>(p[v*10]-x)*s-(p[v*10+2]-z)*c)
      const w0=across[3]-across[0],w1=across[2]-across[1]
      if(w0<.43||w1<.43||Math.max(w0,w1)>21||along[1]<along[0]||
         Math.abs(along[0]-along[3])+Math.abs(along[1]-along[2])>.005)
        throw Error('Check the surveyed coping')
      // Keep a constant brick gauge along changing track widths.
      for(const [j,id] of strip.entries()){
        const width=j===0||j===3?w0:w1
        p[id*10+4]=along[j]
        p[id*10+5]=j<2?0:width
        tags[id*20+15]=Math.round(1000*width)
        tags[id*20+17]=6200
      }
      count++
    }
    return count
  }
}
