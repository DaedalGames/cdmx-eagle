import {guide} from './guide.js'

export async function loadCity(read,player,progress=()=>{}) {
  let loaded=0
  async function bytes(name) {
    const a=await read(name)
    loaded+=a.byteLength;progress(loaded)
    return new Uint8Array(a.buffer??a,a.byteOffset??0,a.byteLength)
  }
  async function json(key){return JSON.parse(new TextDecoder().decode(await bytes(key)))}
  const [city,light,eagle,route]=await Promise.all(['rome/city','rome/light','eagle/bird','rome/route'].map(x=>json(x+'.json')))
  const atmosphere=async name=>{
    const raw=await bytes('art/'+name+'.bin.gz')
    const stream=new Blob([raw]).stream().pipeThrough(new DecompressionStream('gzip'))
    return new Uint8Array(await new Response(stream).arrayBuffer())
  }
  const [v,e,radiance,motion,matter,agx,bounce,mass,detail]=await Promise.all([
    ...['city.v','city.e','radiance.rgba','flight.f32','matter.rgba','agx.half','bounce.rgba'].map(x=>bytes('rome/'+x)),
    atmosphere('convection'),atmosphere('entrainment')
  ])
  if(city.nv*city.stride!==v.length||city.ne*4!==e.length)throw Error('Incomplete city mesh')
  if(!bounce.length||bounce.length%16384||bounce.length>4096*16384)throw Error('Invalid surface lighting')
  const flight=new Float32Array(motion.buffer,motion.byteOffset,route.count*route.stride)
  const bird=await Promise.all(Object.entries(eagle.models).map(async ([name,data])=>{
    const [v,e]=await Promise.all(['v','e'].map(ext=>bytes('eagle/'+name+'.'+ext)))
    return {name,v,e,count:data.ne}
  }))
  const feathers=await Promise.all(['plumage','down','trace_plumage','trace_down'].map(name=>bytes('eagle/'+name+'.webp')))
  const [people,folkV,folkE,gestures,field]=await Promise.all([
    json('rome/citizens.json'),bytes('rome/folk.v'),bytes('rome/folk.e'),bytes('rome/motion.bin'),
    bytes('rome/irradiance.f32')
  ])
  people.irradiance=new Float32Array(field.buffer,field.byteOffset,field.byteLength/4)
  return {people,folkV,folkE,gestures,city,light,eagle,route,flight,v,e,radiance,bounce,mass,detail,matter,agx,bird,feathers,guide:guide(route,flight,player(eagle.models.wings))}
}
export async function materialLibrary(g,stock,decode) {
  const {device,tex,shader}=g
  const {matter,agx}=stock
  const layers=(n,w,h,depth,fmt='rgba8unorm')=>device.createTexture({label:n,size:[w,h,depth],format:fmt,mipLevelCount:Math.floor(Math.log2(w))+1,usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.RENDER_ATTACHMENT|GPUTextureUsage.COPY_DST})
  const plumage=layers('Barbs and down',1536,1536,4)
  const stuff=layers('Stone, timber and plaster',768,768,7)
  const masonry=tex('Surface irradiance',4096,stock.bounce.byteLength/16384,'rgba8unorm',GPUTextureUsage.COPY_DST)
  const look=device.createTexture({label:'AgX • display transform',dimension:'3d',format:'rgba16float',size:[64,64,64],usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST})
  const upload=(target,data,w,h,depth,pitch=4,z=0)=>device.queue.writeTexture({texture:target,origin:[0,0,z]},data,{bytesPerRow:w*pitch,rowsPerImage:h},[w,h,depth])
  upload(masonry,stock.bounce,4096,stock.bounce.byteLength/16384,1)
  upload(look,agx,64,64,64,8)
  upload(stuff,matter,768,768,7)
  await Promise.all(stock.feathers.map(async (bytes,i)=>{
    if(decode){
      const data=await decode(bytes)
      upload(plumage,data,1536,1536,1,4,i)
    }else{
      const img=await createImageBitmap(new Blob([bytes],{type:'image/webp'}),{colorSpaceConversion:'none',premultiplyAlpha:'none'})
      device.queue.copyExternalImageToTexture({source:img},{texture:plumage,origin:[0,0,i],premultipliedAlpha:false},[1536,1536])
      img.close()
    }
  }))
  const m=await shader('Minification',`
    @group(0) @binding(0) var t:texture_2d<f32>;
    @group(0) @binding(1) var s:sampler;
    struct Out { @builtin(position) p:vec4f, @location(0) uv:vec2f }
    @vertex fn vs(@builtin(vertex_index) idx:u32)->Out{
      let p=vec2f(f32((idx<<1u)&2u),f32(idx&2u));
      return Out(vec4f(p*vec2f(2.,-2.)+vec2f(-1.,1.),0.,1.),p);
    }
    @fragment fn fs(i:Out)->@location(0) vec4f{return textureSample(t,s,i.uv);}
  `)
  const mip=device.createRenderPipeline({layout:'auto',vertex:{module:m,entryPoint:'vs'},fragment:{module:m,entryPoint:'fs',targets:[{format:'rgba8unorm'}]}})
  const s=device.createSampler({minFilter:'linear',magFilter:'linear'})
  const cmd=device.createCommandEncoder()
  for(const texture of [plumage,stuff]){
    for(let i=0;i<texture.depthOrArrayLayers;i++){
      const layer=level=>texture.createView({dimension:'2d',baseMipLevel:level,mipLevelCount:1,baseArrayLayer:i,arrayLayerCount:1})
      for(let k=1;k<texture.mipLevelCount;k++){
        const pass=cmd.beginRenderPass({colorAttachments:[{view:layer(k),loadOp:'clear',storeOp:'store'}]})
        const set=device.createBindGroup({layout:mip.getBindGroupLayout(0),entries:[{binding:0,resource:layer(k-1)},{binding:1,resource:s}]})
        pass.setPipeline(mip);pass.setBindGroup(0,set);pass.draw(3);pass.end()
      }
    }
  }
  device.queue.submit([cmd.finish()])
  return {plumage,stuff,look,masonry}
}
