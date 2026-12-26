import test from 'node:test'
import assert from 'node:assert/strict'
import {canalImages} from '../src/levels/venice/canal-images.js'

async function withDecoder(decode,check){
  const before=Object.getOwnPropertyDescriptor(globalThis,'createImageBitmap')
  globalThis.createImageBitmap=decode
  try{await check()}
  finally{
    if(before)Object.defineProperty(globalThis,'createImageBitmap',before)
    else delete globalThis.createImageBitmap
  }
}

test('read compressed pages together and release each expanded image before decoding another',async()=>{
  const decoded=[],sent=[]
  let open=0,pending=0,peak=0
  const level={async read(id){
    peak=Math.max(peak,++pending)
    await new Promise(done=>setImmediate(done))
    pending--
    return new Uint8Array([id])
  }}
  await withDecoder(async blob=>{
    assert.equal(open,0)
    open++
    decoded.push(new Uint8Array(await blob.arrayBuffer())[0])
    return {close(){open--}}
  },()=>canalImages(level,11,i=>i,(im,i)=>sent.push(i)))
  assert.equal(peak,4)
  assert.equal(open,0)
  assert.deepEqual(sent,Array.from({length:11},(_,i)=>i))
  assert.deepEqual(decoded,sent)
})

test('switching mid-decode or rejecting an upload closes even the last image',async()=>{
  for(const cancel of [true,false]){
    const request=new AbortController()
    const level={signal:request.signal,read:async()=>new Uint8Array([2])}
    let closed=0,uploaded=0
    await withDecoder(async()=>{
      if(cancel)request.abort(Error('changed city'))
      return {close(){closed++}}
    },()=>assert.rejects(canalImages(level,6,i=>i,()=>{
      uploaded++
      throw Error('bad layer')
    }),cancel?/changed city/:/bad layer/))
    assert.equal(closed,1)
    assert.equal(uploaded,cancel?0:1)
  }
})
