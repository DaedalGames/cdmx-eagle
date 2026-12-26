import {register} from './register.js'
const {footplate,shadows}=register('fire-plate')
const gallery=register('gaselier')
// Three radiators move with the Stirling, sharing one register, one
// clock and the same occlusion on iron, vapour and suspended rain.


import {lampGain} from './lamp-light.js'
import {fireLamp} from './rail.js'

function page(field,i){
  const n=footplate.size
  return [field.width+(i%2)*n,gallery.belfry.height+Math.floor(i/2)*n,n,0]
}
export function fitFires(plan,field){
  if(field?.source!==footplate.source)throw Error('Wrong survey for Stirling fire')
  const lights=footplate.lights.map(({name,pos,radius,color,watts},i)=>({
    name,pos,radius,color,power:watts/lampGain,page:page(field,i),fire:true
  }))
  let count=0
  for(const a of plan.cast){
    if(a.rig!==footplate.rig)continue
    if(fireLamp(a)!==1||a.lamps.length!==2)throw Error('Missing grate on '+a.id)
    a.firebox=lights
    count++
  }
  if(!count)throw Error('No Stirling in survey')
}
export async function fireShadows(device,texture,field){
  const size=footplate.size,count=footplate.lights.length
  // Two 128 square pages fit in the unused foot of the belfry strip.
  // Keep the original texture dimensions and every other address.
  if(texture.width<field.width+2*size||
    texture.height<gallery.belfry.height+Math.ceil(count/2)*size)
    throw Error('Missing headroom for fire shadows')
  const bytes=typeof Uint8Array.fromBase64==='function'?Uint8Array.fromBase64(shadows):
    Uint8Array.from(atob(shadows),s=>s.charCodeAt(0))
  const stream=new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))
  const data=await new Response(stream).arrayBuffer()
  if(data.byteLength!==count*size*size*2)throw Error('Incomplete fire shadows')
  for(let i=0;i<count;i++){
    const [x,y]=page(field,i)
    device.queue.writeTexture({texture,origin:[x,y,0]},data,
      {bytesPerRow:2*size,offset:2*size*size*i},[size,size])
  }
}
