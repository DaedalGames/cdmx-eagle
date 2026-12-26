// One sparse brick field for all static window radiance and the first
// diffuse return of gas and electric light. The field lives in game metres.
export function volumeData(payload){
 const lookup=[256,160,16],count=lookup.reduce((x,y)=>x*y,1)
 if(!payload)return {lookup:[1,1,1],table:new Uint16Array(1),extent:[1,1,1],data:new Uint8Array(4)}
 if(!(payload instanceof ArrayBuffer)||payload.byteLength<16+count*2)throw Error('Missing transport table')
 const header=new Uint32Array(payload,0,4)
 const [w,h,d,pages]=header
 const table=new Uint16Array(payload,16,count)
 const data=new Uint8Array(payload,16+count*2)
 if(!w||!h||!d||!pages||pages>65535||Math.max(w,h,d)>2048||w%9||h%18||d%9||w*h*d*4!==data.length||pages>w*h*d/1458)throw Error('Malformed light transport volume')
 const visited=new Uint8Array(pages+1)
 let filled=0
 for(const q of table)if(q){
   if(q>pages||visited[q])throw Error('Invalid transport brick')
   visited[q]=1
   filled++
 }
 if(filled!==pages)throw Error('Incomplete transport table')
 return {lookup,table,extent:[w,h,d],data}
}
export function reflectedWinter(device,payload){
 const {lookup,table,extent,data}=volumeData(payload)
 function texture(label,format,size,pixels,stride){
   const t=device.createTexture({label,size,format,dimension:'3d',usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST})
   device.queue.writeTexture({texture:t},pixels,{bytesPerRow:stride*size[0],rowsPerImage:size[1]},size)
   return t
 }
 return {occupancy:texture('Lamp and window blocks','r16uint',lookup,table,2),transport:texture('Street return','rgba8unorm',extent,data,4)}
}
