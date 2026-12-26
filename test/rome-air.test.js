import test from 'node:test'
import assert from 'node:assert/strict'
import {footprints,streetWidth} from '../src/levels/rome/footpaths.js'

function field(members=[],paths=[],routes=[]) {
  const b=footprints({members,paths,lighting:{routes}})
  return (x,y)=>{
    const index=2*(Math.floor(x)+576+streetWidth*(Math.floor(y)+512))
    return [b[index]/255,b[index+1]/255*64-16]
  }
}

test('the road haze stays on the actual grade of the walking route',()=>{
  const road=[-170,25,0,100,2,-.01,1]
  const loop=[0,212,2*(100+2*Math.PI)]
  const walker=[0,1,1,.2,16,0,0,0,0,1]
  const press=field([walker,walker,walker,walker],[road],[loop])
  const light=field([walker],[road],[loop])
  const [m,h]=press(-155,25)
  assert.ok(m>light(-155,25)[0] && h< -7)
  assert.ok(press(-90,25)[1]>h+2)
  assert.equal(press(-155,-25)[0],0)
  assert.equal(press(-208,25)[0],0)
  assert.equal(field([],[road],[loop])(-155,25)[0],0)
  assert.throws(()=>field([walker],[road],[[0,0,0]]),/path length/)
})

test('dust lifts near shops but never from the audience or edges of the city',()=>{
  const vendor=[0,1,1,0,26,13,7,0,-1,0,[],'Forum']
  const seated=vendor.slice()
  seated[11]='Cavea'
  const trace=field([vendor])
  assert.ok(trace(26,13)[0]>0)
  assert.ok(Math.abs(trace(26,13)[1]-7)<.14)
  assert.equal(field([seated])(26,13)[0],0)
  assert.equal(trace(-576,20)[0],0)
  assert.equal(trace(0,511)[0],0)
  assert.throws(()=>field([[0,1,1,0,NaN,13,7,0,-1]]),/dust source/)
})
