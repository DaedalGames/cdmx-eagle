import {register} from './register.js'
const {crossing,rays}=register('crossing-light')


// A positive w is the scale of a moving lamp. A negative one is the
// horizon distance of an extended, stationary shadow page. The pages
// and the register are derived from the same list of surveyed lights.
export function crossingLights(plan,field){
  if(field?.source!==crossing.source)return
  if(field.size!==crossing.size||field.lamps!==plan.lights.length)
    throw Error('Crossing light map does not match the city')
  for(const id of crossing.keys){
    const lamp=plan.lights[id]
    if(!lamp.page||lamp.mount||lamp.page[3]!==0)throw Error('Missing fixed mantle '+id)
    lamp.page[3]=-crossing.limit
  }
}
export async function projectCrossings(pixels,field){
  if(field.source!==crossing.source)return
  const payload=typeof Uint8Array.fromBase64==='function'?Uint8Array.fromBase64(rays):Uint8Array.from(atob(rays),c=>c.charCodeAt(0))
  const stream=new Blob([payload]).stream().pipeThrough(new DecompressionStream('gzip'))
  const delta=new Uint16Array(await new Response(stream).arrayBuffer())
  const atlas=new Uint16Array(pixels),{size,cols,width}=field
  if(size!==crossing.size||delta.length!==crossing.keys.length*size*size||
    atlas.length!==width*field.height)throw Error('Incomplete crossing light field')
  let pos=0,written=0
  for(const id of crossing.keys){
    const start=Math.floor(id/cols)*size*width+(id%cols)*size
    for(let row=0;row<size;row++){
      let k=start+row*width
      for(let col=0;col<size;col++,k++){
        const word=delta[pos++]
        if(word===0)continue
        if(atlas[k]>=word)throw Error('Invalid ray extension for lamp '+id)
        atlas[k]=word
        written++
      }
    }
  }
  if(written!==crossing.literals)throw Error('Missing crossing light rays')
}
