import {register} from './register.js'
const stroke=register('stroke')
const extent=register('stroke-extent')
const fluting=register('fluting')
const spin=register('north-spin')
// Pressure, mixing and condensation over eight turns of the Stirling.
// One solution in wheel coordinates. The light, shadows, local weather
// and air-to-eye integral are evaluated at the moving engine every step.




import {locationOf} from './harbour.js'
import {draught,engineSeed} from './rail.js'
import {decode} from './gasfall.js'
import {railStation} from './cannon.js'
import {smooth} from '../../native/math.js'
import {wind} from './stack-profiles.js'

const keys=stroke.period/stroke.step
const [length,across,height]=[stroke.grid[0],...stroke.dims.slice(1)].map(n=>n*stroke.pitch)
const corner=stroke.offset.map(n=>-(n+.5)*stroke.pitch)
// A 1 MiB field of rotating air, sampled in locomotive coordinates.
// Thirteen periods fit exactly in one repetition of the eight wheel turns.
export async function steamDetail(device){
  const pixels=await decode(spin.data)
  const size=spin.n
  if(size!==64||pixels.length!==4*size**3||Math.abs(13*spin.repeat-stroke.pitch*stroke.period)>1e-8)
    throw Error('Unregistered steam motion')
  const texture=device.createTexture({label:'Fine motion in steam',dimension:'3d',size:[size,size,size],format:'rgba8unorm',
    usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST})
  device.queue.writeTexture({texture},pixels,{bytesPerRow:4*size,rowsPerImage:size},[size,size,size])
  return texture
}
export async function flowRows(){
  const data=await decode(stroke.data)
  const p=new Uint32Array(data.buffer,data.byteOffset,data.byteLength/4)
  const end=keys*stroke.rows
  if(stroke.dims.join()!=='160,56,64'||stroke.grid.join()!=='192,64,64'||keys!==128||stroke.bits!==8||
      stroke.rows!==56*64||stroke.step!==2||stroke.range.join()!=='1.3,1.6'||
      p.length!==stroke.words||(p[0]&0xffffff)!==end+1||p[end]!==p.length)throw Error('Incomplete exhaust cycle')
  return p
}
export async function chargeWords(rows){
  const [material,domain]=await Promise.all([decode(fluting.data),decode(extent.data)])
  if(material.length!==160*56*64||fluting.scale!==.0025||fluting.pitch!==stroke.pitch||
    fluting.grid.join()!==stroke.dims.join())throw Error('Incomplete condensation material')
  const header=keys*16*4
  if(domain.length!==header+80*28*32/8||extent.stroke!==stroke.sha256||
    extent.material!==fluting.sha256)throw Error('Pressure sweep out of date')
  const reach=Array.from({length:keys},(_,i)=>new Float32Array(domain.buffer,domain.byteOffset+i*64,16))
  // Sixteen neighbourhoods share a workgroup. All lanes must
  // participate in the reduction, even in the last workgroup.
  const padded=Math.ceil(extent.count/16)*16
  const start=rows.length+1+padded
  const words=new Uint32Array(start+material.length/4)
  words.set(rows)
  words[rows.length]=padded
  let n=rows.length+1
  for(let i=header;i<domain.length;i++){
    const mask=domain[i]
    if(mask)for(let bit=0;bit<8;bit++)if(mask&(1<<bit))words[n++]=(i-header)*8+bit
  }
  if(n!==rows.length+1+extent.count)throw Error('Incomplete pressure sweep')
  words.fill(0xffffffff,n,start)
  new Uint8Array(words.buffer,start*4).set(material)
  return {words,groups:padded/16,strokeAt:writeStroke.bind(null,reach)}
}
function writeStroke(reach,troupe,m,p,t,values,at,coverage){
  const pose=new Float32Array(12)
  troupe.rootAt(m,t,pose)
  const path=m.wheel(t)
  const travel=m.wheel(t+.05)<m.wheel(Math.max(0,t-.05))?-1:1
  const back=-travel/Math.hypot(pose[0],pose[8])
  const mouth=locationOf(pose,p)
  const seed=engineSeed(m.a.id)
  const pressure=.55+.45*draught(t,seed)
  const phase=travel*path*16
  const first=Math.floor(phase)
  const breeze=1-.792*smooth(93,128,railStation(mouth))
  // A negative age identifies the solved volume. Its two values say
  // which way the locomotive faces along the axis of the discharge.
  values.set([...mouth,seed,pose[0]*back,pose[8]*back,length,across,
    height,...corner,1/length,1/across,1/height,t,
    first&(keys-1),phase-first,pressure,travel-2,
    wind[0]*breeze,.64,wind[1]*breeze,coverage],at)
  values.set(reach[first&(keys-1)],at+24)
}
