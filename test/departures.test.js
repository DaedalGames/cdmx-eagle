import {test} from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'

const page=readFileSync(new URL('../index.html',import.meta.url),'utf8')

test('The flight button has its own address across every city and the island map',()=>{
  const tags=new Map()
  for(const [,tag,id] of page.matchAll(/<([\w-]+)\b[^>]*?\sid=["']([^"']+)["']/gi)){
    assert.equal(tags.has(id),false,'Duplicate element id '+id)
    tags.set(id,tag)
  }
  assert.equal(tags.get('depart'),'button')
  assert.equal(tags.get('atlas'),'canvas')
})
