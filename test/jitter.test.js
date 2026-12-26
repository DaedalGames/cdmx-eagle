import test from 'node:test'
import assert from 'node:assert/strict'
import {vec4} from 'gl-matrix'
import {Camera} from '../src/native/math.js'
import {writeJitter} from '../src/native/jitter.js'

function project(camera,p) {
  const [x,y,,w]=vec4.transformMat4([],p,camera.matrix)
  return [.5+.5*x/w,.5-.5*y/w]
}
function sample(camera,point,frame,slot,x,y,valid=true) {
  camera.update()
  const centre=project(camera,point)
  camera.update(x*2/1920,y*2/1080)
  writeJitter(camera,frame,slot,valid)
  const at=project(camera,point)
  return {centre,at}
}
test('a moving point follows the physical view when the raster sample changes',()=>{
  for(const offset of [124,160]) {
    const camera=new Camera(), buffer=new Float32Array(220)
    for (const z of [-.3,-2,-17,-250,-1700]) {
      camera.position.set(0,0,0)
      const a=sample(camera,[0,.017,z,1],buffer,offset,.25,-7/18,false)
      camera.position.set(.03,.01,.1)
      const b=sample(camera,[.05,.003,z-.02,1],buffer,offset,-.375,-1/18)
      for (let k=0;k<2;k++){
        const motion=a.at[k]-b.at[k]
        const reprojected=b.centre[k]+motion+buffer[offset+k]
        assert.ok(Math.abs(a.centre[k]-reprojected)<1e-7)
      }
    }
  }
})
test('a camera cut discards the old sample and preserves the new one',()=>{
  const camera=new Camera(), frame=new Float32Array(10).fill(1)
  camera.update(-.002,.008)
  writeJitter(camera,frame,4,false)
  assert.deepEqual(frame,new Float32Array([1,1,1,1,0,0,.001,.004,1,1]))
  camera.update(.008,.002)
  writeJitter(camera,frame,4)
  assert.ok(Math.abs(frame[4]+.005)<1e-8)
  assert.ok(Math.abs(frame[5]+.003)<1e-8)
})
