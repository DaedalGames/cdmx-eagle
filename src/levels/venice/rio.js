// Original patch UVs and Cycles transport at San Pantalon and Rialto.
// Bind only on the first Venice load. The same geometry contributes to
// both eyes, the depth buffer, temporal reprojection and water refraction.
import {imageReader} from './assets.js'
import {venetian} from './edition.js'
import {lostHull} from '../../native/wreck.js'
import {rioActors} from './rio-actors.js'
import {markLinen,linenMotion} from './rio-linen.js'
import {siteFrame,sitePiles,siteConstants,chartRanges} from './rio-chart.js'
import {breakBoats,casts} from './rio-wood.js'
import {markPiles,markCords,woodMotion} from './rio-piles.js'
import {stoneCourse,arrises} from './volta.js'
import {separateLights} from './rio-glass.js'
import {fineLayers} from './rio-grain.js'
import code from './shaders/rio.wgsl?raw'
import lights from './shaders/rio-glass.wgsl?raw'
import stone from './shaders/volta.wgsl?raw'
import grain from './shaders/rio-grain.wgsl?raw'

import {decodeRio,decodeMetres} from './rio-buffers.js'
export {decodeRio}
const direct=[{format:'rgba16float'},{format:'rgba16float'},{format:'rg32uint'},{format:'rg32uint'}]
const formats=[{arrayStride:16,attributes:[
  {shaderLocation:0,offset:0,format:'sint16x4'},
  {shaderLocation:1,offset:8,format:'unorm16x2'},
  {shaderLocation:2,offset:12,format:'snorm8x4'}]},
  {arrayStride:4,attributes:[{shaderLocation:3,offset:0,format:'sint16x2'}]}]
const attachment=t=>({view:t.createView({mipLevelCount:1}),loadOp:'load',storeOp:'store'})
async function geometry(gpu,bytes,city,base,boats){
  let {vertex,index,nv,ne,width,pages,meta}=decodeRio(bytes)
  if(!meta.grain?.length)for(let i=15;i<vertex.length;i+=16)vertex[i]=0
  const chart=siteFrame(meta)
  const {slots,posts}=sitePiles(chart,city.timber?.piles)
  markPiles(posts,meta,vertex,index,chart)
  markLinen(meta,vertex,index)
  const clear=separateLights(meta,vertex,index)
  const panes=clear&&gpu.buffer('Mappa · crown glass',clear,GPUBufferUsage.INDEX)
  let metres=meta.grain?.length?decodeMetres(await city.level.expand(base+'-uv.gz'),meta.mesh,nv):null
  stoneCourse(meta,vertex,index,metres)
  const pieces=breakBoats(boats,meta,vertex,index,metres,chart)
  const ties=markCords(posts,meta,vertex,index,pieces?.ships,chart)
  ;({vertex,index,metres,nv,ne}=arrises(meta,vertex,index,metres))
  const vb=gpu.buffer('Bora · metres and charts',vertex,GPUBufferUsage.VERTEX)
  const ib=gpu.buffer('Bora · triangles',index,GPUBufferUsage.INDEX)
  let timber=null,fibre=null
  if(pieces){
    timber=gpu.buffer('Rio · broken ribs and load',pieces.vertices,GPUBufferUsage.VERTEX)
    fibre=gpu.buffer('Rio · metres on the cut faces',pieces.grain,GPUBufferUsage.VERTEX)
    pieces.bytes=pieces.vertices.byteLength+pieces.grain.byteLength
    pieces.vertices=pieces.grain=null
  }
  return {vb,ib,nv,ne,width,pages,meta,pieces,timber,fibre,metres,ties,panes,ng:clear?.length||0,chart,slots}
}
export async function canalSet(gpu,globals,frame,city){
  if(!venetian)return null
  // An independent depth layer for moving people, ships, feathers
  // and the player. None of the static proxy walls can occlude a
  // Cycles surface a second time. Both canal eyes read this layer.
  const size=1536
  const travel={size,depth:gpu.tex('Sun across the shops',size,size,'depth32float'),
    sampler:gpu.device.createSampler({compare:'less-equal',minFilter:'linear',magFilter:'linear'}),
    frame:gpu.buffer('Living cast · projection',312*4,GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST)}
  const sets=[]
  for(const base of city.level.baked.canals){
    const key=base.split('.').at(-1)
    sets.push(await loadCanal(gpu,globals,frame,city,base,key,travel,sets[0]?.detail))
  }
  if(!sets.length)return null
  function paint(...args){for(const s of sets)s(...args)}
  paint.travel=travel
  paint.lights=(...args)=>{for(const s of sets)s.lights?.(...args)}
  return paint
}
async function loadCanal(gpu,globals,frame,city,base,key,travel,shared){
  const {expand}=city.level,load=imageReader(city.level)
  const {device,shader,layout,pipelineLayout,group,info}=gpu
  const F=GPUShaderStage.FRAGMENT
  const surface=layout('Bora · path pages',[[F,'float',{viewDimension:'2d-array'}],[F,'filtering'],
    [GPUShaderStage.VERTEX,'uniform'],[F,'float',{viewDimension:'2d-array'}],[F,'filtering'],
    [F,'depth'],[F,'comparison'],[F,'uniform']])
  const setup=pipelineLayout(globals,surface)
  const boats=city.plan[key+'Boats']
  const {vb,ib,nv,ne,width,pages,meta,pieces,timber,fibre,metres,ties,panes,ng,chart,slots}=
    await geometry(gpu,await expand(base+'.gz'),city,base,boats)
  if(city.plan[key]&&meta.mesh!==city.plan[key])throw Error('Canal mesh and contact plan differ for '+key)
  if((key==='rialto')!==!!meta.site)throw Error('Wrong basis for '+key)
  const {capacity:maxPiles,fragments:fragmentCount}=chart
  const scale=meta.logScale??16
  if(!Number.isInteger(scale)||scale<1||scale>4096)throw Error('Invalid light curve')
  const curve=`const rioCurve=vec2f(${Math.log2(4*scale+1).toFixed(10)},${(1/scale).toFixed(12)});\n`
  const module=await shader(chart.name+' · Cycles transport',frame+curve+siteConstants(chart)+code+lights+grain+stone)
  function pipeline(label,entryPoint,targets,depthWriteEnabled=true){
    return device.createRenderPipelineAsync({label,layout:setup,
      vertex:{module,entryPoint:'rioVertex',buffers:formats},
      fragment:{module,entryPoint,targets},
      primitive:{topology:'triangle-list',cullMode:'none'},
      depthStencil:{format:'depth32float',depthWriteEnabled,depthCompare:'greater'}})
  }
  const blend={color:{srcFactor:'src-alpha',dstFactor:'one-minus-src-alpha'},alpha:{srcFactor:'zero',dstFactor:'one'}}
  const trans=[{...direct[0],blend},{...direct[1],writeMask:0}]
  const pipelines=Promise.all([
    pipeline('Bora · eye','rioEye',direct),pipeline('Bora · water','rioMirror',direct.slice(0,1)),
    pipeline('Mappa · sky in the glass','rioCrystal',trans,false),
    pipeline('Mappa · reflected glass','rioCrystalMirror',trans.slice(0,1),false)])
  const submit=chartRanges(meta,chart,pieces?.ships)
  let berths
  const table=device.createTexture({label:'Bora · diffuse transport',size:[width,width,pages],format:'rgba8unorm',
    usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST|GPUTextureUsage.RENDER_ATTACHMENT})
  for(let i=0;i<pages;i++){
    const bit=await load(base+i+'.webp')
    if(bit.width!==width||bit.height!==width)throw Error('Wrong size for Bora page '+i)
    device.queue.copyExternalImageToTexture({source:bit},{texture:table,origin:[0,0,i]},[width,width,1])
    bit.close()
  }
  const filter=device.createSampler({magFilter:'linear',minFilter:'linear'})
  const actors=rioActors(meta.site,chart)
  const ends=actors.data.length+maxPiles*12
  const linen=meta.site?null:linenMotion()
  const linenAt=ends+ties.length,offset=linenAt+32
  const stage=new Float32Array(offset+fragmentCount*24)
  const core=stage.subarray(0,offset),stock=stage.subarray(0,ends)
  stage.set(ties,ends)
  const ribs=pieces&&casts(pieces,chart)
  let exposed=null
  let last=-1
  const poses=gpu.buffer('Rio · shoulders, gaze and timber',stage.byteLength,GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST)
  const detail=await fineLayers(gpu,base,meta,nv,vb,metres,shared,city.level)
  const textures=group('Bora · light charts',surface,[table.createView({dimension:'2d-array'}),filter,poses,detail.view,detail.sampler,
    travel.depth,travel.sampler,travel.frame])
  const [eye,mirror,crystal,inWater]=await pipelines
  info[key]={source:meta.mesh,triangles:ne/3,glass:ng/3,vertices:nv,objects:meta.records.length,pages,width,layers:meta.grain?.length||0,
    splinters:pieces?.parts||0,broken:0,ribBytes:pieces?.bytes||0}
  function draw(cmd,header,image,camera,reflected,state,time,clip){
    const dx=camera.x-chart.ox,dz=camera.z-chart.oz
    if(dx*dx+dz*dz>360000&&camera.y<55)return
    if(!reflected){
      stage.set(actors.write(time,state.p))
      woodMotion(stock,actors.data.length,state,last,slots)
      linen?.(stage,linenAt,state,last)
      if(!berths&&city.boats?.length){
        berths=new Map(city.boats.filter(b=>pieces?.ships.has(b.rioName)).map(b=>[b.rioName,b]))
        for(const b of berths.values())b.rioArt=pieces?.ships.has(b.rioName)
      }
      exposed=ribs?.(stage,offset,state,last,time)
      info[key].broken=exposed?.length||0
      last=state.elapsed
      gpu.write(poses,exposed?.length?stage:core)
    }
    const pass=cmd.beginRenderPass({
      label:chart.name+(reflected?' · canal':' · main'),
      colorAttachments:(reflected?[image.mirror]:[image.color,image.velocity,image.material,image.facets]).map(attachment),
      depthStencilAttachment:{view:(reflected?image.reflectedDepth:image.depth).createView(),depthLoadOp:'load',depthStoreOp:'store'}
    })
    pass.setPipeline(reflected?mirror:eye)
    pass.setBindGroup(0,header);pass.setBindGroup(1,textures)
    pass.setVertexBuffer(1,detail.stream)
    pass.setVertexBuffer(0,vb);pass.setIndexBuffer(ib,'uint32')
    // After impact omit just the lost hull, its cargo and lines from
    // both views. Split bodies keep the same light charts. Times are
    // compared against the current flight clock, including replay seeks.
    info[key][reflected?'waterTriangles':'eyeTriangles']=submit(pass,clip,k=>{
      if(!berths||!state?.wrecks?.size)return false
      const boat=berths.get(k)
      return boat&&lostHull(state,boat)
    })
    if(reflected&&panes){
      pass.setPipeline(inWater)
      pass.setIndexBuffer(panes,'uint32')
      pass.drawIndexed(ng)
    }
    if(exposed?.length){
      pass.setVertexBuffer(0,timber);pass.setVertexBuffer(1,fibre)
      for(const h of exposed)pass.draw(h.count,1,h.start)
    }
    pass.end()
  }
  // The eye must see the resolved sky and canal through the transoms.
  if(panes)draw.lights=(pass,header,c)=>{
    if((c.x+923.5)**2+(c.z-257)**2>128**2)return
    pass.setPipeline(crystal)
    pass.setBindGroup(0,header);pass.setBindGroup(1,textures)
    pass.setVertexBuffer(1,detail.stream)
    pass.setVertexBuffer(0,vb);pass.setIndexBuffer(panes,'uint32')
    pass.drawIndexed(ng)
  }
  draw.detail=detail
  return draw
}
