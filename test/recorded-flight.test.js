import test from 'node:test'
import assert from 'node:assert/strict'
import {recordedFlight,recordedShots} from '../src/native/recorded-flight.js'
import {Camera,V3} from '../src/native/math.js'
import {gzipSync} from 'node:zlib'

function route() {
  const frames=[0,1,2,3].map(i=>({
    shot:i<2?'canal':'market',cut:i%2===0,dt:1/60,time:3+(1+i%2)/60,
    camera:{position:[i,2,6.1],rotation:[-.2,.1,0],fov:48},
    state:{p:[i,1,3.2],elapsed:(1+i%2)/60}
  }))
  const shots=['canal','market'].map((name,i)=>({name,first:2*i,end:2*i+2,
    start:[2*i,1,3.2,0,17],events:[{at:.02}]}))
  return {frames,shots}
}

test('Recorded viewpoints retain their cuts and only carry events already reached',()=>{
  const {frames}=recordedShots(route())
  assert.deepEqual(frames.map(f=>f.events.length),[0,1,0,1])
  const b=route()
  b.shots[1].first=1
  assert.throws(()=>recordedShots(b),/cut/)
  const c=route()
  c.frames[3].camera.rotation[1]=NaN
  assert.throws(()=>recordedShots(c),/transform/)
  const d=route()
  d.frames[2].camera.fov=180
  assert.throws(()=>recordedShots(d),/lens/)
  const e=route()
  e.frames[3].dt=Infinity
  assert.throws(()=>recordedShots(e),/sample/)
})

test('Only the review camera advances the recorded time and live city together',async()=>{
  const {signal}=new AbortController()
  const session={signal,read:async()=>gzipSync(JSON.stringify(route())),
    gpu:{canvas:{width:1600,height:900},info:{}},query:new URLSearchParams('subject=city')}
  let cuts=0,draws=0,poses=0
  const game={camera:new Camera(),eagle:{root:{visible:true}},view:{resetHistory(){cuts++}},
    life:{restart(){},update(){}},scene:{reset(){}},
    pilot:{state:{p:new V3()},reset(){},update(){},placeRecorded(){poses++}}}
  const ref=await recordedFlight(session,game,(dt,state,time)=>{
    assert.equal(game.camera.position.x,state.p.x)
    assert.equal(dt,1/60)
    assert.equal(time,3+state.elapsed)
    draws++
  })
  for(const i of [0,1,2,3,1])ref.step(i)
  assert.equal(cuts,3)
  assert.equal(draws,5)
  assert.equal(poses,5)
  assert.equal(game.eagle.root.visible,false)
  assert.equal(ref.report().shot,'canal')
  assert.throws(()=>ref.step(-1),/Outside/)
  assert.throws(()=>ref.step(4),/Outside/)
})
