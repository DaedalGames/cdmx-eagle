import assert from 'node:assert/strict'
import test from 'node:test'
import {streetPrograms} from '../src/levels/london/dressing.js'

test('both London views start with the survey, bind in mesh order and compile each program once',async()=>{
  const calls=[]
  let finish
  const pending=new Promise(resolve=>{finish=resolve})
  const pass=streetPrograms(pending,(bits,both)=>{
    const name=bits+(both?' both':'')
    calls.push(name)
    return Promise.resolve(['direct '+name,'reflection '+name])
  })
  // No geometry has arrived. The known scene should already be compiling.
  assert.equal(calls.length,12)
  const stone={surfaceBits:0},walls={surfaceBits:1,yard:true},mirror={surfaceBits:1,moving:true}
  const light={surfaceBits:1,illuminated:true,doubleSided:true},church={surfaceBits:1,cathedral:true}
  const frames=[walls,mirror,light,stone,church,{...stone},{...light}]
  finish(frames)
  const result=await pass
  assert.deepEqual(frames.map(x=>x.surfaceProgram),[0,1,2,3,4,3,2])
  const expected=['513','1 both','319 both','0','131']
  assert.deepEqual(result.cityPass,expected.map(key=>'direct '+key))
  assert.deepEqual(result.mirrorPass,expected.map(key=>'reflection '+key))
  assert.equal(calls.length,12)
  assert.equal(new Set(calls).size,12)
})

test('a new two-sided material receives its exact specialization in both views',async()=>{
  let count=0
  const glass={surfaceBits:43,doubleSided:true}
  const result=await streetPrograms([glass,{...glass}],(bits,both)=>{
    count++
    return [[bits,both],[bits,both]]
  })
  assert.equal(count,13)
  assert.deepEqual(result.cityPass,[[43,true]])
  assert.deepEqual(result.mirrorPass,[[43,true]])
})

test('bad London imports and shader failures reject the load',async()=>{
  await assert.rejects(streetPrograms([{name:'unknown'}],()=>[0,1]),/Missing surface set/)
  await assert.rejects(streetPrograms(Promise.reject(Error('cancelled')),()=>[0,1]),/cancelled/)
  await assert.rejects(streetPrograms([{surfaceBits:0}],bits=>
    bits===0?Promise.reject(Error('compile failed')):[0,1]),/compile failed/)
})
