import {register} from './register.js'
const bankManifest=register('bank')
const ceiling=register('ceiling')
const gallery=register('gaselier')
const sailing=register('sailing')
const furnishingPages=register('furnishings')
// WebGPU inputs from the same editable meshes and measured flight as Cycles.
// Vertex IDs, 40-byte stride, rig palette and feather grids stay in Eagle units.
import {reflectedWinter} from './hearth.js'
import {nightVolumes} from './hearth-cache.js'
import {streetFall} from './gasfall.js'
import {measureRolls,shellProfile} from './lead-rolls.js'
import {aisleMaterial,measureAisles,aisleLights,crownLight} from './choir-glass.js'


import {lightStone} from './portland.js'

import {openUpperRooms,pigments,laneMaterials,doorLight,winterFile} from './chandler.js'
import {keelFile,pilotHouse} from './clink.js'

import {lightCensus} from './city-air.js'

import {weatherVolume} from './weathering.js'

import {cordage,riggingRegister,takeRings} from './rigging.js'
import {dressRegister,surfaces,compartmentLight,textureDomain,surfaceBits,surfaceSet,surfaceCode,fixedYard} from './dressing.js'
import {traffic} from './harbour.js'
import {isPound} from './pound.js'
import {structuralMaterials,partitions} from './partitions.js'
import {rooflights} from './rooflight.js'
import {splashPoints} from './rainwater.js'
import {retainedWater} from './sill.js'
import {dockPanels} from './dock-cover.js'


import {rigidParts,troupe} from './players.js'
import {shelter} from './shelter.js'
import {horizonPage} from './horizon-page.js'
import {sections,bridgeBands} from './sections.js'

import {fireShadows} from './firebox.js'
import {projectCrossings} from './long-lights.js'
import {registerTow,towFittings,projectTow,markGuide,workingTows} from './tow-lights.js'
import {STRIDE} from '../../native/materials.js'
import {flightDetail} from '../../native/flight-detail.js'
import {wingPortal} from './wing-portal.js'
import {markSidelights} from './sidelights.js'
import {clockIron,galleryClock,eastCages} from './north-work.js'
import {openArcade,outriggers} from './north-wall.js'
import {hasYard} from './north-light.js'
import {luggage} from './north-post.js'
import {islandCrew} from './north-cab.js'

import {apronStones} from './platforms.js'
import {terminusLights,rehangScreen,lightHotel} from './terminus-light.js'
import {bridgeLamp} from './bridge-lamp.js'
import {openWarehouses,projectWarehouses,warehouseHeight} from './shell-house.js'
import {returnKerbs} from './junction.js'
import {openShops} from './vintry.js'
import {carriageMap} from './carriage.js'
import {parishIron} from './parish.js'
import {eastPosts} from './east-lamps.js' // night-lamplight
import {cornerBrick} from './corner-brick.js' // night-lamplight
import {gasMains} from './lighting-plan.js' // night-lamplight

export const root='1895/'
function workers(items,count,fn){
  let n=0
  return Promise.all(Array.from({length:Math.min(items.length,count)},async()=>{
    while(n<items.length){const i=n++;await fn(items[i],i)}
  }))
}
export async function playerGeometry(gpu,eagle,read){
  const list=Object.entries(eagle.models).sort((a,b)=>a[1].v-b[1].v)
  const V=new Uint8Array(STRIDE*list.reduce((s,[k,m])=>s+m.nv,0))
  const E=new Uint32Array(list.reduce((s,[k,m])=>s+m.ne,0))
  await Promise.all(list.map(async([name,m])=>{
    const [vb,ib]=await Promise.all([read('eagle/'+name+'.v'),read('eagle/'+name+'.e')])
    if(vb.byteLength!==m.nv*STRIDE||ib.byteLength!==m.ne*4)throw Error('Partial eagle '+name)
    V.set(new Uint8Array(vb),m.v*STRIDE)
    const f=new Uint32Array(ib)
    for(let i=0;i<f.length;i++)E[i+m.e]=f[i]+m.v
  }))
  const {extra,index}=flightDetail(eagle,V)
  const pages=[E]
  for(let level=1;level<=2;level++){
    const parts=Object.values(extra).filter(o=>o.variant===level)
    const idx=new Uint32Array(parts.reduce((n,p)=>n+p.ne,0))
    let start=0
    for(const p of parts){
      for(let i=0;i<p.ne;i++)idx[start++]=index[p.e+i]+p.v
    }
    pages.push(idx)
  }
  return {vertex:gpu.buffer('Golden eagle',V,GPUBufferUsage.VERTEX),mirrorVisible:wingPortal(V),
    lods:pages.map((p,i)=>({index:gpu.buffer('Golden eagle '+i,p,GPUBufferUsage.INDEX),ne:p.length}))}
}
// The offline builder and the development server must see the same
// seasonal index pages, seam tags, wire tags and spatial subdivisions.
export function architecture(plan){
  const register=dressRegister(plan.materials),cords=riggingRegister(plan.materials),shell=shellProfile(plan)
  const arched=aisleMaterial(plan)
  const apron=apronStones(plan.materials)
  const railway=terminusLights(plan)
  const iron=bridgeLamp(plan)
  return (chunk,blob)=>{
    const {faces,dressed,pages,hasGlass}=surfaces(chunk,blob,register)
    apron(chunk,blob)
    railway(chunk,blob)
    iron(chunk,blob)
    markSidelights(chunk,blob,plan)
    rigidParts(chunk,blob,plan)
    measureRolls(shell,chunk,blob)
    const aisles=aisleLights(measureAisles(arched,chunk,blob),chunk)
    const wire=takeRings(chunk,blob,cords)
    const split=pages||wire?null:sections(chunk,blob,faces)
    const bands=pages||wire||split?null:bridgeBands(chunk,blob,faces)
    return {faces,dressed,pages,hasGlass,wire,split,bands,aisles}
  }
}
export async function geometry(gpu,{read,plan,eagle,samples,kelvin,cast,tow,field,portland,veils,bank},progress=()=>{},contacts){
  const cache=await horizonPage(plan,read)
  if(tow)plan=openWarehouses(rehangScreen(plan,furnishingPages,cache),furnishingPages,cache)
  if(tow)plan=returnKerbs(plan,furnishingPages,cache)
  if(tow)plan=openUpperRooms(plan,furnishingPages,cache)
  const player=playerGeometry(gpu,eagle,read),blockers=shelter(plan)
  const basins=[],docks=retainedWater(plan),lightCourt=rooflights(plan),runoff=splashPoints(plan)
  const prepare=architecture(plan),illuminate=lightStone(portland)
  const aisles=[]
  const glow=lightCensus(plan),carriage=carriageMap(plan)
  const flags=new Uint8Array(plan.materials.length)
  for(const m of plan.materials)flags[m.id]=surfaceBits(m)
  const pieces=new Array(plan.chunks.length),structure=structuralMaterials(plan.materials)
  let count=0
  const openShed=tow&&hasYard()
  await workers(plan.chunks,5,async(entry,i)=>{
    const raw=await read(root+entry.file)
    if(raw.byteLength!==entry.nv*STRIDE+entry.ne*4)throw Error('Partial city geometry '+entry.name)
    const {chunk,blob}=openShed?openArcade(entry,raw,i,cache):{chunk:entry,blob:raw}
    const {name,nv,ne}=chunk
    if(plan.sailing&&chunk.rig===45)islandCrew(chunk,blob)
    if(tow)openShops(chunk,blob)
    contacts?.register(chunk,blob)
    docks.register(chunk,blob)
    lightCourt.register(chunk,blob)
    glow?.register(chunk,blob)
    carriage.register(chunk,blob,i)
    runoff.register(chunk,blob)
    if(isPound(chunk)){
      // These are water receivers. They cannot cast a solid shadow,
      // obstruct a shore lamp or show up inside their own reflection.
      const vertex=gpu.buffer(name+' • retained level',new Uint8Array(blob,0,nv*STRIDE),GPUBufferUsage.VERTEX)
      const index=gpu.buffer(name+' • bank cut',new Uint32Array(blob,nv*STRIDE,ne),GPUBufferUsage.INDEX)
      basins.push({...chunk,vertex,index})
      pieces[i]=[]
      progress(++count/pieces.length)
      return
    }
    blockers.register(chunk,blob)
    const {faces,dressed,pages,hasGlass,wire,split,bands,aisles:lights}=prepare(chunk,blob)
    const cathedral=illuminate(chunk,blob)
    if(lights.length)aisles[i]=lights
    const wires=cordage(gpu,chunk,wire)
    const vertex=gpu.buffer(name+' • points',new Uint8Array(blob,0,nv*STRIDE),GPUBufferUsage.VERTEX)
    let scale=null
    if(!split&&!bands){
      const near=partitions(chunk,blob,faces,pages,structure)
      scale=chunk.replaces?near:cache.join(i,faces,near)
    }
    const index=gpu.buffer(name+' • indices',scale?.index||faces,GPUBufferUsage.INDEX)
    const item={...chunk,vertex,index,cathedral,dressed,pages,hasGlass,wires,bands,detailLevels:scale?.detail,
      dockPanels:plan.pound&&!split&&!pages&&!wire&&!bands&&!scale?dockPanels(chunk,blob,plan.materials):null,
      yard:fixedYard(chunk,blob),surfaceBits:surfaceSet(chunk,blob,flags)}
    pieces[i]=split?split.map(s=>({...item,...s})):item
    progress(++count/pieces.length)
  })
  cache.finish()
  const objects=pieces.flat()
  if(tow){
    for(const kit of workingTows(plan)){
      const {chunk,blob}=await towFittings(kit)
      contacts?.register(chunk,blob)
      markGuide(chunk,blob,plan,kit)
      const {faces,dressed,pages,hasGlass}=prepare(chunk,blob)
      const vertex=gpu.buffer('Tow lamp • bronze and glass',new Uint8Array(blob,0,chunk.nv*STRIDE),GPUBufferUsage.VERTEX)
      const index=gpu.buffer('Tow lamp • indices',faces,GPUBufferUsage.INDEX)
      objects.push({...chunk,vertex,index,dressed,pages,hasGlass,yard:fixedYard(chunk,blob),surfaceBits:surfaceSet(chunk,blob,flags)})
    }
    // Separate static objects keep the earlier horizon register intact.
    // They participate in free flight, local shadows and the river camera.
    const added=[...furnishingPages] // night-lamplight: one more piece joins the row at vintry.flags
    if(openShed)added.push(outriggers(),clockIron(),eastCages(plan.lights),...luggage())
    for(const piece of added){
      if(!plan.sailing&&piece.name.startsWith('wherry.'))continue
      if(piece.replaces||(!plan.sailing&&piece.name.startsWith('parish.')))continue
      const blob=piece.blob||await read(root+piece.file)
      const {nv,ne,name}=piece
      if(blob.byteLength!==nv*STRIDE+ne*4)throw Error('Partial new geometry '+name)
      if(openShed&&name==='booking.clock')added.push(galleryClock(piece,blob))
      cornerBrick(piece,blob) // night-lamplight
      if(piece.name==='vintry.flags'){
        const pattern=gasMains.find(l=>l.name==='City  8')
        const posts=eastPosts(piece,blob,pattern)
        if(posts)added.push(posts)
        if(plan.sailing)added.push(parishIron(piece,blob,pattern))
      }
      contacts?.register(piece,blob)
      if(!piece.wherry)glow?.register(piece,blob)
      blockers.register(piece,blob)
      runoff.register(piece,blob)
      const {faces,dressed,pages,hasGlass,wire,split,bands,aisles:lights}=prepare(piece,blob)
      if(lights.length)aisles.push(lights)
      const vertex=gpu.buffer(name+' • points',new Uint8Array(blob,0,nv*STRIDE),GPUBufferUsage.VERTEX)
      const index=gpu.buffer(name+' • triangles',faces,GPUBufferUsage.INDEX)
      const item={...piece,vertex,index,dressed,pages,hasGlass,bands,
        wires:cordage(gpu,piece,wire),yard:fixedYard(piece,blob),surfaceBits:surfaceSet(piece,blob,flags)}
      if(split)objects.push(...split.map(s=>({...item,...s})))
      else objects.push(item)
    }
  }
  if(tow)lightHotel(objects)
  const fleet=traffic(objects,tow?registerTow(plan,field):plan,samples)
  const castOnStage=troupe(objects,plan,cast,fleet)
  contacts?.ready(fleet,castOnStage)
  basins.sort((a,b)=>a.name.localeCompare(b.name))
  gpu.info.impoundments=basins.map(docks.close)
  const road=carriage.finish()
  gpu.info.sills=road.byteLength
  const streets=gpu.buffer('Reflected fronts and carriage ruts',road,GPUBufferUsage.STORAGE)
  return {objects,basins,glow,veils,bank,streets,aisles:aisles.flat(),roof:lightCourt.finish(),runoff:runoff.finish(),wires:objects.filter(o=>o.wires),shelter:blockers.finish(),glass:objects.filter(o=>o.hasGlass),player:await player,plan,traffic:fleet,kelvin,troupe:castOnStage}
}
export const mipCode=`
@group(0) @binding(0) var src:texture_2d<f32>;
@group(0) @binding(1) var samp:sampler;
struct V{@builtin(position) p:vec4f,@location(0) uv:vec2f};
@vertex fn vertex(@builtin(vertex_index) i:u32)->V{
  let uv=vec2f(f32(i&1u)*2.,f32(i&2u));
  return V(vec4f(uv*vec2f(2.,-2.)-vec2f(1.,-1.),0.,1.),uv);
}
@fragment fn down(v:V)->@location(0) vec4f{
  return textureSampleLevel(src,samp,v.uv,0.);
}
// Opaque architectural paint leaves alpha unused. Use it to carry the
// second moment of tangent-plane slopes. Filtering two ordinary maps
// then retains the roughness lost when opposite normals converge.
@group(0) @binding(2) var relief:texture_2d<f32>;
fn reliefPower(at:vec2i)->f32{
  let slope=2.*textureLoad(relief,at,0).xy-1.;
  return min(1.,dot(slope,slope));
}
@fragment fn grain(v:V)->@location(0) vec4f{
  let rgb=textureSampleLevel(src,samp,v.uv,0.).rgb;
  let p=vec2i(v.p.xy)*2;
  let energy=reliefPower(p)+reliefPower(p+vec2i(1,0))+reliefPower(p+vec2i(0,1))+reliefPower(p+vec2i(1,1));
  return vec4f(rgb,1.-.25*energy);
}
// Store the mean transmission lost to the nonlinear lamp mask. This
// preserves the integral of light through the authored glazing bars
// across subsequent reductions. The full resolution pixel is opaque.
fn loss(at:vec2i)->f32{
  let t=textureLoad(relief,at,0).b;
  return t-pow(t,1.42);
}
@fragment fn panes(v:V)->@location(0) vec4f{
  let p=vec2i(v.p.xy)*2;
  let glass=loss(p)+loss(p+vec2i(1,0))+loss(p+vec2i(0,1))+loss(p+vec2i(1,1));
  return vec4f(textureSampleLevel(src,samp,v.uv,0.).rgb,1.-.5*glass);
}
`
export async function textures(gpu,{read,plan,field,tow},progress=()=>{}){
  const {device,buffer,group}=gpu
  const unique=new Map(),items=[['eagle/plumage.webp','eagle/trace_plumage.webp'],['eagle/down.webp','eagle/trace_down.webp']]
  const winter= tow ? await read(root+winterFile) : null
  const spec=pigments(plan.materials.length,winter)
  const paneLight=compartmentLight(plan.materials)
  for(const m of plan.materials){
    const a=m.id*24
    if(m.tile&&!unique.has(m.tile)){
      unique.set(m.tile,items.length)
      items.push([root+m.tile,root+(m.surface||m.tile),m.surface?(m.town>=0?3:2):0])
    }
    const slot=m.tile?unique.get(m.tile):-1
    const uv=textureDomain(m)
    const metres=m.metres||[1,1,1]
    const scale=m.albedo?.map((v,i)=>m.color[i]/Math.max(.003,v))??m.color
    const coat=surfaceCode(m)
    const source=paneLight[m.id]*crownLight(m)
    const emitted=source===1?m.emission:m.emission.map(c=>c*source)
    spec.set([...m.color,m.rough,...emitted,m.metal,...m.dayEmission,m.wet,
      ...metres,slot,...scale,uv,m.patina?-m.patina:m.soot||0,m.relief||0,m.town??-1,coat],a)
  }
  // A final linear page for the outer surface of the rain. Keep the
  // original albedo and normal atlas indices stable in every edition.
  if(tow)items.push([null,null,0],[null,null,0],[null,null,0],[null,root+gallery.film.file,0])
  const pigment=buffer('Victorian matter',spec,GPUBufferUsage.STORAGE)
  const query=new URLSearchParams(location.search)
  const size=query.get('atlas')==='draft'?512:1024
  const dims=[size,size,items.length],levels=1+Math.log2(size)
  const volume=(label,format)=>device.createTexture({label,format,size:dims,mipLevelCount:levels,
    usage:GPUTextureUsage.COPY_DST|GPUTextureUsage.RENDER_ATTACHMENT|GPUTextureUsage.TEXTURE_BINDING})
  const atlas=volume('Measured streets and feathers','rgba8unorm-srgb')
  const surface=volume('Roughness and ash','rgba8unorm')
  const filter=device.createSampler({magFilter:'linear',minFilter:'linear',mipmapFilter:'linear'})
  const repeat=device.createSampler({magFilter:'linear',minFilter:'linear',mipmapFilter:'linear',addressModeU:'repeat',addressModeV:'repeat',addressModeW:'repeat',
    maxAnisotropy:gpu.info.architecture==='swiftshader'?1:4})
  const skySample=device.createSampler({magFilter:'linear',minFilter:'linear',mipmapFilter:'linear',addressModeU:'repeat'})
  const weathering=weatherVolume(device)
  const winterField=nightVolumes[plan.edition]
  const {occupancy,transport}=reflectedWinter(device,winterField?await read(winterField.file):null)
  const streetLight=await streetFall(device,!!plan.sailing)
  const module=await gpu.shader('Reduce the optical atlas',mipCode)
  const makeMip=(format,entryPoint='down')=>device.createRenderPipelineAsync({label:'Atlas reduction',layout:'auto',
    vertex:{module,entryPoint:'vertex'},fragment:{module,entryPoint,targets:[{format}]}})
  const pipelines=await Promise.all([makeMip(atlas.format),makeMip(surface.format),makeMip(atlas.format,'grain'),makeMip(atlas.format,'panes')])
  async function upload(dest,z,path,w,h){
    const blob=await read(path,'blob')
    const image=await createImageBitmap(blob,{premultiplyAlpha:'none',colorSpaceConversion:'none',resizeWidth:w,resizeHeight:h,resizeQuality:'high'})
    device.queue.copyExternalImageToTexture({source:image},{texture:dest,origin:[0,0,z],premultipliedAlpha:false},[w,h])
    image.close()
  }
  const litRows=tow?warehouseHeight(field):field?.height||1
  const keel=tow&&plan.sailing?200:0
  const rows=litRows+keel+(tow?1840:0)
  const ring=tow?gallery.belfry.width:0
  const lampDepth=device.createTexture({label:'Flame distances',size:[(field?.width||1)+ring,rows],format:'r16float',
    usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST})
  if(field){
    let pixels=await read(field.file)
    if(pixels.byteLength!==field.width*field.height*2)throw Error('Incomplete lamp shadow map')
    await projectCrossings(pixels,field)
    if(tow){
      const [high,low]=workingTows(plan)
      await projectTow(pixels,field,high)
      pixels=await projectWarehouses(pixels,field)
      if(low)await projectTow(pixels,field,low)
    }
    device.queue.writeTexture({texture:lampDepth},pixels,{bytesPerRow:2*field.width},[field.width,litRows])
    if(tow){
      const rays=await read(root+gallery.light.file)
      const edge=640*field.width*2
      const height=gallery.belfry.height
      if(field.width!==5760||rows<height||rays.byteLength!==edge+height*ring*2)throw Error('Incomplete cathedral light field')
      if(keel)pilotHouse(device,lampDepth,await read(root+keelFile),litRows,workingTows(plan)[1])
      doorLight(device,lampDepth,litRows+keel,winter)
      laneMaterials(device,surface,items.length-4,size,winter)
      device.queue.writeTexture({texture:lampDepth,origin:[0,litRows+keel+1200,0]},rays,
        {bytesPerRow:2*field.width},[field.width,640])
      device.queue.writeTexture({texture:lampDepth,origin:[field.width,0,0]},rays,
        {offset:edge,bytesPerRow:2*ring},[ring,height])
      if(plan.sailing)await fireShadows(device,lampDepth,field)
    }
  }
  const vault=['clouds/london-west.png','clouds/1.png','clouds/london-stratus.png']
  if(tow)vault.push(root+ceiling.file)
  const sky=device.createTexture({label:'Winter clouds and the upper atmosphere',size:[2048,1024,vault.length],format:'rgba8unorm',
    usage:GPUTextureUsage.COPY_DST|GPUTextureUsage.RENDER_ATTACHMENT|GPUTextureUsage.TEXTURE_BINDING})
  await Promise.all(vault.map((path,i)=>upload(sky,i,path,2048,1024)))
  let loaded=0
  await workers(items,3,async([a,b,relief],layer)=>{
    await Promise.all([a&&upload(atlas,layer,a,size,size),b&&upload(surface,layer,b,size,size)])
    if(!b&&layer<items.length-2){progress(++loaded/items.length);return}
    const cmd=device.createCommandEncoder({label:'Downsample '+a})
    const slice=(t,l)=>t.createView({baseMipLevel:l,baseArrayLayer:layer,dimension:'2d',arrayLayerCount:1,mipLevelCount:1})
    for(const [j,t] of [atlas,surface].entries()){
      if(!a&&!j)continue
      for(let l=1;l<levels;l++){
        const grain=relief&&j===0&&l===1
        const pipeline=pipelines[grain?relief:j]
        const inputs=[slice(t,l-1),filter]
        if(grain)inputs.push(slice(surface,0))
        const pass=cmd.beginRenderPass({colorAttachments:[{view:slice(t,l),loadOp:'clear',storeOp:'store'}]})
        pass.setPipeline(pipeline);pass.setBindGroup(0,group('Downsample input',pipeline.getBindGroupLayout(0),inputs))
        pass.draw(3);pass.end()
      }
    }
    device.queue.submit([cmd.finish()])
    progress(++loaded/items.length)
  })
  return {atlas,surface,filter,repeat,skySample,sky,pigment,lampDepth,weathering,occupancy,transport,streetLight}
}
