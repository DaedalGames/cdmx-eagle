import test from 'node:test'
import assert from 'node:assert/strict'
import {STRIDE} from '../src/native/materials.js'
import {vertexPages} from '../src/native/vertex-pages.js'
import {visibilityRanges} from '../src/native/levels.js'

const geometry=(n,pad=4)=>new Uint8Array(new ArrayBuffer(STRIDE*n+pad+8),pad,STRIDE*n)
test('Overlapping aliases and extra seam vertices share a page. A large district can cross several.',()=>{
  const v=[geometry(4),geometry(2),geometry(0),geometry(22,104),geometry(6)]
  let k=0
  for(const stream of v)for(let i=0;i<stream.length;i++)stream[i]=k++%251
  const ranges=[[31,3],[0,4],[2,2],[6,2],[8,6],[13,5],[18,1],[19,9],[29,2]]
  const models=ranges.map(([v,nv],id)=>({id,v,nv}))
  const pages=vertexPages(models,v.slice(0,3),v.slice(3),10*STRIDE+39)
  assert.deepEqual(pages.map(p=>p.end),[8,18,28,34])
  assert.deepEqual(pages.map(p=>p.streams.reduce((n,b)=>n+b.byteLength,0)),pages.map(p=>p.bytes))
  assert.deepEqual(pages.flatMap(p=>p.streams.flatMap(a=>[...a])),v.flatMap(a=>[...a]))
  for(const [id,m] of models.entries()){
    const bank=pages[m.vertexPage]
    assert.equal(bank.start+m.vertexOffset,ranges[id][0])
    assert.equal(m.v,ranges[id][0])
    assert.ok(m.v+m.nv<=bank.end)
  }
})
test('An indirect draw and both of its split passes use the local base and retain absolute indices',()=>{
  const models=[{id:0,v:0,nv:7,e:0,ne:6,capacity:12},{id:1,v:7,nv:5,e:6,ne:12,capacity:4},
    {id:2,v:12,nv:3,e:18,ne:21,opaqueLength:12,capacity:17}]
  vertexPages(models,[geometry(7)],[geometry(8)],10*STRIDE)
  const {slots,count}=visibilityRanges(models)
  assert.equal(count,33)
  assert.deepEqual([...slots],[6,0,0,0,0,12,0,6,0,12,21,0,18,5,16,12,0,18,5,16,9,0,30,5,16])
})
test('Model overlap can force an error instead of silently severing a material group',()=>{
  assert.throws(()=>vertexPages([{v:0,nv:4},{v:2,nv:4}],[],[geometry(6)],5*STRIDE),/Model exceeds/)
  assert.throws(()=>vertexPages([],[geometry(6)],[],5*STRIDE),/Shared sculpture/)
  assert.throws(()=>vertexPages([{v:4,nv:2}],[geometry(5)],[],5*STRIDE),/Invalid vertex range/)
})

test('Separate stone, triangle and illumination streams keep instance addressing across a page change',()=>{
  for(const stride of [4,16]) {
    const ranges=[{v:0,nv:6},{v:6,nv:16},{v:22,nv:4},{v:26,nv:9}]
    const stream=new Uint8Array(35*stride+32).subarray(16,16+35*stride)
    stream.forEach((_,k)=>{stream[k]=k%251})
    const pages=vertexPages(ranges,[],[stream],17*stride,stride)
    assert.deepEqual(pages.map(p=>p.end),[6,22,35])
    for(const item of ranges) {
      const [bytes]=pages[item.vertexPage].streams
      assert.equal(bytes.buffer,stream.buffer)
      assert.deepEqual(bytes.subarray(item.vertexOffset*stride,(item.vertexOffset+item.nv)*stride),
        stream.subarray(item.v*stride,(item.v+item.nv)*stride))
    }
    assert.throws(()=>vertexPages([],[],[stream.subarray(1)],17*stride,stride),/Incomplete/)
  }
})
