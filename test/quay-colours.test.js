import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {gunzipSync} from 'node:zlib'
import {districtArt} from '../src/native/district-art.js'
import {districts} from '../src/native/basin-districts.js'
import {landColours} from '../src/native/quay-colours.js'
import {heights} from '../src/flight.js'

test('The orchard approach is open and the cloth, pole, bounds and cover share a landing',()=>{
  const pack={models:{}}
  for(const file of districts){
    const b=gunzipSync(readFileSync(new URL('../public/'+file,import.meta.url)))
    districtArt(pack,b.buffer.slice(b.byteOffset,b.byteOffset+b.byteLength),0,0)
  }
  const ground=heights()
  const art=pack.extensionDraws.find(q=>q.names.includes('bank_sill'))
  const {values:v,bounds:b,names,count}=art
  const mast=names.indexOf('bank_sill')
  const moved=[]
  for(let i=0;i<count;i++){
    if(b[i*8+6]===mast&&Math.abs(v[20*i+11]-247.934)<.001)moved.push(i,i+1)
  }
  assert.equal(moved.length,2)
  const oldV=v.slice(),oldB=b.slice()
  landColours(ground,pack.extensionDraws)
  for(const i of moved){
    oldV[20*i+11]+=19
    oldB[8*i+2]+=19
  }
  assert.deepEqual(v,oldV)
  assert.deepEqual(b,oldB)
  assert.equal(ground.cover.query([],10.93,7.88,248.14,1.2).length,0)
  assert.equal(ground.at(10.93,247.934),0)
  let total=0
  for(let i=0;i<count;i++)if(b[i*8+6]===mast){
    const k=i*20,x=v[k+3],z=v[k+11]
    const pole=ground.cover.query([],x,4,z,.01)
    assert.ok(pole.some(q=>q.kind==='post'&&q.round&&q.x===x&&q.z===z))
    const [u,y,w]=[v[k+23],v[k+27],v[k+31]]
    const silk=ground.cover.query([],u,y-1,w,.01)
    assert.ok(silk.some(q=>q.kind==='cloth'&&q.x===u&&q.z===w))
    assert.ok(ground.at(u,w)>y)
    total++
  }
  assert.equal(total,10)
  // Detect malformed art before pairing a cloth with another post.
  b[8*moved[1]+6]=mast
  assert.throws(()=>landColours(heights(),pack.extensionDraws),/Unpaired/)
})
