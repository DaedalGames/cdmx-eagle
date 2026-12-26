import {decodeColumns} from './columns.js'
import {MeshoptDecoder as decode} from 'meshoptimizer/decoder'

// The same directory opens from disk on a Mac, or as an isolated, private
// HTML page. Each content-addressed script holds a single binary string.
// Drop it as soon as the texture or geometry loader owns the bytes.
const {prefix,editions,photos}=window.eagleLibrary
delete window.eagleLibrary
let opened=0,active=0
const waiting=[],inflight=new Map()
const base=location.protocol==='file:'?'./stock/':prefix
window.eagleVolume=(id,encoded)=>{
  const task=inflight.get(id)
  if(!task)return
  try{
    let data
    if(Uint8Array.fromBase64)data=Uint8Array.fromBase64(encoded)
    else {
      const str=atob(encoded)
      data=new Uint8Array(str.length)
      for(let i=0;i<str.length;i++)data[i]=str.charCodeAt(i)
    }
    opened+=data.byteLength
    task.resolve(data)
  }catch(e){task.reject(e)}
}
function pump(){
  while(waiting.length&&active<6) {
    const work=waiting.shift(),{hash,signal}=work
    if(signal.aborted){inflight.delete(hash);work.reject(signal.reason);continue}
    const element=document.createElement('script')
    const complete=()=>{
      work.reject(Error('Unable to open '+hash.slice(0,9)))
      element.remove()
      inflight.delete(hash)
      active--
      pump()
    }
    element.onload=element.onerror=complete
    element.async=true
    element.src=base+hash+'.js'
    active++
    document.head.append(element)
  }
}
function page(hash,signal) {
  const previous=inflight.get(hash)
  if(previous){
    // A cancellation may precede the next visit by less than one network
    // tick. The immutable page can be reassigned to the new reader. The
    // previous reader still checks its own signal after the await.
    if(previous.signal.aborted)previous.signal=signal
    return previous.done
  }
  const work={hash,signal}
  work.done=new Promise((resolve,reject)=>Object.assign(work,{resolve,reject}))
  inflight.set(hash,work)
  waiting.push(work)
  pump()
  return work.done
}
// Small-page storage belongs to one visit. Consumers receive an exact
// allocation so typed array alignment, transfer and buffer release are safe.
const visits=new WeakMap()
async function piece(ref,signal,key) {
  if(!Array.isArray(ref))return page(ref,signal)
  const [hash,offset,length,count]=ref
  let cache=visits.get(signal)
  if(!cache) {
    cache=new Map()
    visits.set(signal,cache)
    signal.addEventListener('abort',()=>cache.clear(),{once:true})
  }
  let item=cache.get(hash)
  if(!item) {
    if(cache.size>=10)cache.delete(cache.keys().next().value)
    cache.set(hash,item={done:page(hash,signal),seen:new Set()})
  }
  try {
    const bytes=await item.done
    signal.throwIfAborted()
    if(offset<0||offset+length>bytes.length)throw Error('Short volume')
    item.seen.add(key)
    if(item.seen.size===count)cache.delete(hash)
    return bytes.slice(offset,offset+length)
  } catch(error) {
    cache.delete(hash)
    throw error
  }
}
async function read(id,key,signal) {
  const table=editions[id],entry=table?.[key]
  if(!Array.isArray(entry))throw Error('Missing city file '+key)
  signal.throwIfAborted()
  const [size,codec,stored,...pages]=entry
  const parts=await Promise.all(pages.map(ref=>piece(ref,signal,key)))
  signal.throwIfAborted()
  if(parts.reduce((n,a)=>n+a.length,0)!==stored)throw Error('Truncated '+key)
  if(codec===null){
    if(size!==stored)throw Error('Wrong volume size for '+key)
    if(parts.length===1)return parts[0]
    const out=new Uint8Array(stored)
    let at=0
    for(const part of parts){out.set(part,at);at+=part.length}
    return out
  }
  const raw=await new Response(new Blob(parts).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer()
  signal.throwIfAborted()
  if(Array.isArray(codec)){
    if(raw.byteLength!==size)throw Error('Partial '+key)
    return decodeColumns(new Uint8Array(raw),...codec)
  }
  if(!codec){
    if(raw.byteLength!==size)throw Error('Incomplete '+key)
    return new Uint8Array(raw)
  }
  await decode.ready
  signal.throwIfAborted()
  const target=new Uint8Array(size),stride=Math.abs(codec),view=new DataView(raw)
  const restore=codec<0?decode.decodeIndexSequence:decode.decodeVertexBuffer
  let written=0
  for(let at=0;at<raw.byteLength;){
    const n=view.getUint32(at,true),len=view.getUint32(at+4,true)
    at+=8
    if(n%stride||!n||!len||n+written>target.byteLength)throw Error('Incomplete '+key)
    restore(target.subarray(written,written+n),n/stride,stride,new Uint8Array(raw,at,len))
    written+=n;at+=len
  }
  if(written!==size)throw Error('Not all of '+key+' opened')
  return target
}
export const content={cities:Object.keys(editions),read,photos,get opened(){return opened}}
