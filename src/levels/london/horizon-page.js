// Prepared indices share the original geometry and existing near-detail
// pages. The sidecar is derived data, separate from the survey asset list.
import {decodeColumns} from '../../native/columns.js'

export function unpackHorizon(raw,plan,edition){
 if(!(raw instanceof Uint8Array)||raw.byteOffset%4||raw.length<4||raw.length%4)throw Error('Invalid horizon page length')
 const bytes=new DataView(raw.buffer,raw.byteOffset).getUint32(0,true)
 const offset=4+Math.ceil(bytes/4)*4
 if(offset>raw.length)throw Error('Missing horizon directory')
 const meta=JSON.parse(new TextDecoder().decode(raw.subarray(4,4+bytes)))
 if(meta.version!==2||meta.edition!==edition||meta.chunks!==(plan.horizonLength??plan.chunks.length))throw Error('Horizon survey mismatch')
 const packed=raw.subarray(offset)
 const indices=packed.length?new Uint32Array(decodeColumns(packed,1,packed.length/4,2).buffer):new Uint32Array()
 const table=new Map()
 let at=0
 for(const [i,name,ne,n,day,night,md,mn] of meta.entries){
   const o=plan.chunks[i]
   if(!o||o.name!==name||o.ne!==ne||!Number.isInteger(i)||table.has(i)||!Number.isInteger(n)||n<0||n%3||at+n>indices.length)throw Error('Invalid horizon extent')
   for(let j=at;j<at+n;j++)if(indices[j]>=o.nv)throw Error('Horizon index leaves mesh')
   table.set(i,{ne,at,n,day,night,md,mn})
   at+=n
 }
 if(at!==indices.length)throw Error('Unclaimed horizon indices')
 function join(i,faces,near){
   const item=table.get(i)
   if(!item)return near
   table.delete(i)
   const {ne,at,n}=item,base=near?.index||faces
   if(faces.length!==ne||base.length<ne)throw Error('Horizon prefix changed')
   const index=n?new Uint32Array(base.length+n):base
   if(n){index.set(base);index.set(indices.subarray(at,at+n),base.length)}
   function page([first,count]){
     if(!Number.isInteger(first)||!Number.isInteger(count)||first<0||count<=0||first%3||count%3||
        first+count>(first<ne?ne:ne+n))throw Error('Invalid horizon range')
     return {first:first<ne?first:first+base.length-ne,count}
   }
   const day=item.day.map(page),night=item.night===null?day:item.night.map(page)
   const detail=near?.detail||{day:[],night:[]}
   if(item.md!==null){
     const near=item.md.map(page)
     detail.intermediate={day:near,night:item.mn===null?near:item.mn.map(page)}
   }
   detail.distant={day,night}
   return {index,detail}
 }
 function retire(i,incoming){
   const old=plan.chunks[i]
   if(!old||!incoming.replaces||incoming.replaces!==old.name||incoming.file===old.file)
     throw Error('Unmatched replacement horizon')
   table.delete(i)
 }
 function finish(){if(table.size)throw Error('Unused horizon entries')}
 return {join,retire,finish}
}

export async function horizonPage(plan,read){
  const packed=await read('1895/london/horizon.bin.gz')
  const bytes=new DataView(packed).getUint32(packed.byteLength-4,true)
  if(bytes===0||bytes>128*1024*1024)throw Error('Invalid horizon length')
  const stream=new Blob([packed]).stream().pipeThrough(new DecompressionStream('gzip'))
  const raw=new Uint8Array(await new Response(stream).arrayBuffer())
  if(raw.length!==bytes)throw Error('Horizon page is incomplete')
  return unpackHorizon(raw,plan,plan.edition)
}
