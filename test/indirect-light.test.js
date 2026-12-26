import test from 'node:test'
import assert from 'node:assert/strict'
import {incidentLight} from '../src/levels/rome/people.js'

function layout() {
  const actor=(route,speed,start=0)=>[0,1,1,.1,start,0,0,0,route,speed]
  return {
    members:[actor(0,2),actor(-1,0),actor(0,-2),actor(0,2,1),actor(-1,0)],
    paths:[[0,0,0,1,1,0,1]],
    lighting:{count:6,fixed:4,routes:[[0,4,8]]},
    irradiance:Float32Array.from({length:6*24},(_,k)=>Math.floor(k/24)*100+k%24)
  }
}

test('The bounce field retains the direction, colour and height of each sample',()=>{
  const sample=incidentLight(layout())
  const x=new Float32Array(28).fill(-1)
  sample(0,0,x,2)
  assert.deepEqual([...x],[-1,-1,0,3,6,9,1,4,7,10,2,5,8,11,12,15,18,21,13,16,19,22,14,17,20,23,-1,-1])
  sample(1,100,x,0)
  assert.equal(x[0],400)
  sample(4,100,x,0)
  assert.equal(x[0],500)
})

test('Distance drives continuous incident light across both ends of a loop',()=>{
  const sample=incidentLight(layout())
  const x=new Float32Array(24)
  const first=(id,t)=>{sample(id,t,x,0);return x[0]}
  assert.equal(first(0,.5),50)
  assert.equal(first(3,0),50)
  assert.equal(first(2,.5),150)
  assert.equal(first(0,3.5),150)
  for(let t=-4;t<=4;t+=.125){
    assert.equal(first(0,t),first(2,-t))
    assert.equal(first(0,t),first(0,t+4))
  }
  assert.ok(Math.abs(first(0,4-1e-6)-first(0,4+1e-6))<.001)
})

test('Corrupt light fields fail before a GPU upload',()=>{
  const short=layout()
  short.irradiance=short.irradiance.subarray(1)
  assert.throws(()=>incidentLight(short),/Incomplete/)
  const offset=layout()
  offset.lighting.routes[0][0]=1
  assert.throws(()=>incidentLight(offset),/Invalid/)
  const missing=layout()
  missing.members[2][8]=1
  assert.throws(()=>incidentLight(missing),/Unknown/)
  const fewer=layout()
  fewer.members.pop()
  assert.throws(()=>incidentLight(fewer),/fixed/)
})
