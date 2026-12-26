import {register} from './register.js'
const field=register('gasfall')
const thaw=register('thaw')
const lamps=register('wardlights')
const upper=register('high-streets')
const stone=register('masonry-light')
const hall=register('hall-light')
// The light of the streets in the air over them, and the smoke of the
// hearths, traced once from the survey by lab/gasfall.py. Four metre cells.






export const gasfallSize=field.size
const vec=a=>'vec3f('+a.map(x=>x.toFixed(4))+')'
export const gasfallBounds='const gasfallLow='+vec(field.origin)+';\nconst gasfallSpan='+vec(field.size.map(n=>n*field.metres))+
  ';\nconst gasfallScale='+vec(field.scale)+';\nconst thawOrigin='+vec(thaw.origin)+
  ';\nconst thawStep='+vec(thaw.step)+';\nconst thawSize='+vec(thaw.shape)+
  ';\nconst wardOrigin='+vec(lamps.origin)+';\nconst wardStep='+vec(lamps.step)+
  ';\nconst wardSize='+vec(lamps.shape)+';\nconst wardScale='+lamps.scale+
  ';\nconst highStreetOrigin='+vec(upper.origin)+
  ';\nconst highStreetStep='+vec(upper.step)+
  ';\nconst highStreetScale='+upper.scale+
  ';\nconst parishOrigin='+vec(stone.origin)+';\nconst parishStep='+vec(stone.step)+
  ';\nconst parishSize='+vec(stone.shape)+';\nconst parishSky='+stone.sky+
  ';\nconst parishScale='+stone.scale+';\nconst parishShift='+stone.offset.toFixed(4)+
  ';\nconst hallOrigin='+vec(hall.origin)+';\nconst hallStep='+vec(hall.step)+
  ';\nconst hallGrid='+vec(hall.cells)+';\nconst hallPage='+vec(hall.pages)+
  ';\nconst hallProjection=vec2f('+hall.radius+','+hall.scale+');\n'
export async function decode(encoded){
  const raw=typeof Uint8Array.fromBase64==='function'?Uint8Array.fromBase64(encoded):Uint8Array.from(atob(encoded),c=>c.charCodeAt(0))
  const page=new Uint8Array(await new Response(new Blob([raw]).stream().pipeThrough(new DecompressionStream('gzip'))).arrayBuffer())
  return page
}
export async function gasfallPixels(){
  const page=await decode(field.data)
  const [w,h,d]=field.size
  if(page.length!==4*w*h*d)throw Error('Incomplete field of street light')
  return page
}
// Every other journey holds one empty cell.
export async function streetFall(device,active){
  const size=active?field.size:[1,1,1]
  const [w,h,d]=size
  const [pixels,surfaces,snow,air,platform,sky]=active?
    await Promise.all([gasfallPixels(),decode(stone.data),decode(thaw.field),decode(lamps.data),decode(hall.data),decode(upper.data)]):[new Uint8Array(4)]
  // The street survey always reads level zero. Its first smaller
  // level is an independent volume of snow over the roofs. Pack a
  // quadrant in each channel, sharing edge samples at the seams.
  // The next level holds the incident light from all the parishes.
  // Three adjacent boxes share one filtered texture binding. The
  // two boxes alongside the snow receive light under the train shed.
  const texture=device.createTexture({label:'Street light and weather over the roofs',size:active?[3*w,h,d]:size,dimension:'3d',format:'rgba8unorm',mipLevelCount:active?3:1,
    usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST})
  device.queue.writeTexture({texture},pixels,{bytesPerRow:4*size[0],rowsPerImage:size[1]},size)
  if(active){
    for(const [mipLevel,shape,data] of [[1,thaw.shape,snow],[2,lamps.shape,air]]){
      const [w,h,d]=shape
      if(data.length!==4*w*h*d||shape.some((v,i)=>v!==(size[i]>>mipLevel)))throw Error('Check street volume '+mipLevel)
      device.queue.writeTexture({texture,mipLevel},data,{bytesPerRow:4*w,rowsPerImage:h},shape)
    }
    if(stone.shape.some((n,i)=>n!==size[i])||surfaces.length!==2*pixels.length)throw Error('Check the two wall illuminants')
    for(let i=0;i<2;i++){
      const page=surfaces.subarray(i*pixels.length,(i+1)*pixels.length)
      device.queue.writeTexture({texture,origin:[(i+1)*w,0,0]},page,{bytesPerRow:4*w,rowsPerImage:h},size)
    }
    const [across,height,length]=hall.pages
    const bytes=4*across*height*length
    if(platform.length!==2*bytes||hall.pages.some((v,i)=>v!==(size[i]>>1))||
      length!==hall.cells[0]||height*2-1!==hall.cells[1]||across!==2*hall.cells[2])throw Error('Check the two halves of the train shed')
    for(let i=0;i<2;i++){
      const page=platform.subarray(i*bytes,(i+1)*bytes)
      device.queue.writeTexture({texture,mipLevel:1,origin:[(i+1)*across,0,0]},page,{bytesPerRow:4*across,rowsPerImage:height},hall.pages)
    }
    // The two spare boxes beside the local lamp field store the
    // lower and upper halves of the light that leaves the streets.
    // They share a slice in height. Neither can bleed into the other.
    const [u,v,z]=upper.shape
    if(upper.shape.some((a,i)=>a!==lamps.shape[i])||sky.length!==8*u*v*z)throw Error('Check the light above the streets')
    device.queue.writeTexture({texture,mipLevel:2,origin:[u,0,0]},sky,{bytesPerRow:8*u,rowsPerImage:v},[2*u,v,z])
  }
  return texture
}
