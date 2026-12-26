import {register} from './register.js'
const transfer=register('portland')
const veils=register('veils')
// Three unorm channels live in the unused rim bytes of the 34 cathedral
// meshes. The layout follows the very same vertex order used for the
// weathering probe. The real clock and running rig remain independent.


export const portlandFile=transfer.file
export const veilsFile=veils.file
// Mip 0 contains light from the windows, mip 1 contains the returns
// of two much larger sources outside the west front. Mip 2 is the local
// density of spray around 16 gas lamps at four times. The fields have
// separate world bounds and are filtered within one integer level.
export function chapterAir(device,raw){
  const size=raw?veils.shape:[1,1,1]
  const levels=raw?[size,size.map(n=>n>>1),size.map(n=>n>>2)]:[size]
  const pixels=raw?new Uint8Array(raw):new Uint8Array(4)
  const bytes=([w,h,d])=>4*w*h*d
  if(pixels.length!==levels.reduce((a,b)=>a+bytes(b),0))throw Error('Incomplete gaslight volume')
  const field=device.createTexture({label:'Sanctuary light',size,dimension:'3d',format:'rgba8unorm',
    mipLevelCount:levels.length,usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST})
  let offset=0
  levels.forEach((extent,mipLevel)=>{
    const [w,h]=extent
    device.queue.writeTexture({texture:field,mipLevel},pixels,{offset,bytesPerRow:4*w,rowsPerImage:h},extent)
    offset+=bytes(extent)
  })
  return field
}

export function lightStone(raw){
  if(!raw)return ()=>false
  const {count,parts}=transfer
  if(raw.byteLength!==3*count)throw Error('Incomplete cathedral light field')
  const field=new Uint8Array(raw)
  return function place(chunk,blob){
    const loc=parts[chunk.name]
    if(!loc)return false
    const [offset,n]=loc
    if(n!==chunk.nv||offset+n>count||blob.byteLength!==40*chunk.nv+4*chunk.ne){
      throw Error('Cathedral light field is out of register on '+chunk.name)
    }
    const vertices=new Uint8Array(blob)
    for(let i=offset,j=36;i<offset+n;i++,j+=40){
      vertices[j]=field[i]
      vertices[j+1]=field[i+count]
      vertices[j+2]=field[i+2*count]
    }
    return true
  }
}
