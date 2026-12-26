import test from 'node:test'
import assert from 'node:assert/strict'
import {flightSession,residency} from '../src/native/residency.js'

test('release affects only the resources of the selected city',()=>{
  const freed=[]
  const asset=label=>({destroy(){freed.push(label)}})
  const device={createBuffer:asset,createTexture:asset,createQuerySet:asset,
    submit(){assert.equal(this,device)}}
  const old=residency(device), live=residency(device)
  old.device.createBuffer('mesh')
  old.device.createTexture('depth')
  live.device.createTexture('sky')
  old.device.createQuerySet('timestamps')
  old.device.submit()
  assert.equal(old.size,3)
  old.release()
  assert.equal(old.size,0)
  old.release()
  assert.deepEqual(freed,['mesh','depth','timestamps'])
  assert.throws(()=>old.device.createBuffer('late'),{name:'AbortError'})
  assert.equal(live.size,1)
  live.release()
  assert.equal(freed.at(-1),'sky')
})

function session(load,close=()=>{}){
  const queue=new Set(), failures=[]
  const game=flightSession({load,close,request:f=>{queue.add(f);return f},cancel:f=>queue.delete(f),
    failure:e=>failures.push(e.message)})
  return {game,queue,failures,frame(){
    const copy=Array.from(queue)
    queue.clear()
    for(const f of copy)f(0)
  }}
}

test('a city switch stops the frame loop before the old resources are released',async()=>{
  const events=[]
  const {game,frame,queue}=session(({id})=>{
    events.push('open '+id)
    return {tick(){events.push('frame '+id)}}
  },({id,signal})=>{
    assert.equal(signal.aborted,true)
    events.push('close '+id)
  })
  const first=await game.select('rome')
  frame()
  const [late]=queue
  assert.equal(first,await game.select('rome'))
  const change=game.select('cdmx')
  late(1)
  assert.equal(queue.size,0)
  await change
  frame()
  assert.deepEqual(events,['open rome','frame rome','close rome','open cdmx','frame cdmx'])
  assert.equal(queue.size,1)
})

test('a superseded loader releases partial resources before the newest visit can draw',async()=>{
  let finish
  const started=[]
  const {game,frame,queue,failures}=session(async({id,signal})=>{
    started.push(id)
    if(id==='a')await new Promise(resolve=>{finish=resolve})
    signal.throwIfAborted()
    return {tick(){started.push('frame '+id)}}
  },async state=>{started.push('close '+state.id)})
  const a=game.select('a')
  await Promise.resolve()
  const b=game.select('b')
  assert.equal(b,game.select('b'))
  const c=game.select('c')
  finish()
  await Promise.all([a,b,c])
  frame()
  assert.deepEqual(started,['a','close a','c','frame c'])
  assert.equal(queue.size,1)
  assert.deepEqual(failures,[])
})

test('selecting a failed city again retries its load',async()=>{
  let attempts=0, closed=0
  const {game,failures}=session(()=>{
    if(++attempts===1)throw Error('missing geometry')
    return {ready:true}
  },()=>closed++)
  await game.select('rome')
  assert.deepEqual(failures,['missing geometry'])
  assert.equal((await game.select('rome')).ready,true)
  assert.equal(closed,1)
})
