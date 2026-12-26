// Measured texture coordinates use a second stream so the pose, glass,
// contact and boat indices never change when fine detail is enabled.
import {imageReader} from './assets.js'

import {decodeMetres} from './rio-buffers.js'
export {decodeMetres}
export async function fineLayers(gpu,base,meta,nv,vb,metres,shared,level){
  const {expand}=level,load=imageReader(level)
  const {device}=gpu
  const count=meta.grain?.length||0
  let table,stream=vb
  if(count){
    const uv=metres??decodeMetres(await expand(base+'-uv.gz'),meta.mesh,nv)
    stream=gpu.buffer('San Pantalon · Metres UV',uv,GPUBufferUsage.VERTEX)
  }
  if(shared&&count&&shared.names?.join()===meta.grain.join()){
    return {stream,sampler:shared.sampler,view:shared.view,names:shared.names}
  }
  const levels=count?7:1
  for(let i=0;i<Math.max(1,count);i++){
    const bit=count?await load(base+'-texture'+(i+1)+'.webp'):null
    try{
      const size=bit?.height??1
      if(!table)table=device.createTexture({
        label:'San Pantalon · scanned grain',
        size:[size,size,Math.max(count,1)],format:'rgba8unorm',mipLevelCount:levels,
        usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST|GPUTextureUsage.RENDER_ATTACHMENT})
      if(!bit)break
      if(size!==table.height||bit.width*2!==size*3)throw Error('Unexpected grain size '+i)
      // Side-by-side mip chain. Browser decoding is bounded to one
      // material at any time, with no GPU readback or online fetch.
      let y=0
      for(let j=0;j<levels;j++){
        const w=size>>j
        device.queue.copyExternalImageToTexture({source:bit,origin:[j?size:0,y]},
          {texture:table,mipLevel:j,origin:[0,0,i]},[w,w,1])
        if(j)y+=w
      }
    }finally{bit?.close()}
  }
  const sampler=device.createSampler({addressModeU:'repeat',addressModeV:'repeat',
    magFilter:'linear',minFilter:'linear',mipmapFilter:'linear',maxAnisotropy:4})
  return {stream,sampler,names:meta.grain,view:table.createView({dimension:'2d-array'})}
}
