import {writeJitter} from '../../native/jitter.js'
import {vertexPages} from '../../native/vertex-pages.js'
import {mat4,vec3} from 'gl-matrix'
import {attributes as birdData,solarProjection} from '../../native/optics.js'
import {profiler} from '../../native/device.js'
import {furnaceSize,integrateInterface} from '../../native/furnace.js'
import reflectance from '../../native/shaders/reflectance.wgsl?raw'
import dielectric from '../../native/shaders/dielectric.wgsl?raw'
import phase from '../../native/shaders/phase.wgsl?raw'
import limits from '../../native/shaders/air-limit.wgsl?raw'
import stratum from './stratum.wgsl?raw'
import airCode from './morning.wgsl?raw'
import {footprints,streetWidth} from './footpaths.js'
import {production} from './people.js'
import {materialLibrary} from './stock.js'
import {morning} from './vault.js'
import common from './frame.wgsl?raw'
import shapes from './shape.wgsl?raw'
import light from './helios.wgsl?raw'
import reconstruction from '../../native/shaders/temporal.wgsl?raw'
import film from './emulsion.wgsl?raw'

const buffers=(stride,entries)=>[{arrayStride:stride,attributes:entries.map(([offset,format],shaderLocation)=>({offset,format,shaderLocation}))}]
const cityData=buffers(16,[[0,'uint16x4'],[8,'snorm8x4'],[12,'unorm8x4']])
const bodyData=buffers(8,[[0,'unorm8x4'],[4,'unorm8x4']])
const sampler=(device,mode='clamp-to-edge')=>device.createSampler({minFilter:'linear',magFilter:'linear',mipmapFilter:'linear',addressModeU:mode,addressModeV:mode})
const target=view=>({view,loadOp:'clear',storeOp:'store'})
const zbuf=(view,v)=>({view,depthClearValue:v,depthLoadOp:'clear',depthStoreOp:'store'})
const jitter=[[0,-1/6],[-.25,1/6],[.25,-7/18],[-.375,-1/18],[.125,5/18],[-.125,-5/18],[.375,1/18],[-.4375,7/18]]
function lightView(center,dir,span,n,range) {
  return solarProjection(center,span/2,range/2,n,dir)
}
function planes(m) {
  return [[3,0,1],[3,0,-1],[3,1,1],[3,1,-1],[3,2,-1],[2,2,0]].map(([a,b,k])=>{
    const p=[0,4,8,12].map(i=>m[a+i]+m[b+i]*k)
    const d=Math.hypot(...p.slice(0,3))
    return p.map(x=>x/d)
  })
}
function inside(ps,x,y,z,r){for(const p of ps)if(x*p[0]+y*p[1]+z*p[2]+p[3]<-r)return false;return true}
export async function streetPasses(g,stock,decode) {
  const {canvas}=g
  const {device,context,buffer,tex,shader,group,layout,pipelineLayout,info,format}=g
  const timing=profiler(g)
  const {guide,city,bird,light:key}=stock
  const frame=new Float32Array(144)
  const globals=buffer('Sun and lens',frame.byteLength,GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST)
  const [geom,illum,post,art,airModule,weather]=await Promise.all([
    shader('Form and shadow',common+shapes),shader('Morning light',common+stratum+phase+reflectance+dielectric+light),
    shader('Lens and exposure',common+stratum+reconstruction+film),materialLibrary(g,stock,decode),
    shader('Dust in the portico',common+stratum+phase+limits+airCode),morning(g,stock,globals)
  ])
  const V=GPUShaderStage.VERTEX,F=GPUShaderStage.FRAGMENT,U=GPUBufferUsage
  const uniform=[V|F,'uniform'],ro=[V,'read-only-storage'],flt=[F,'float'],depthRead=[F,'depth'],linear=[F,'filtering']
  const rigLayout=layout('Shared rig',[uniform,ro,ro,[F,'float',{viewDimension:'2d-array'}],[F,'float',{viewDimension:'2d-array'}],linear,ro,ro,ro,flt])
  const litLayout=layout('Surface and air',[uniform,flt,flt,flt,depthRead,depthRead,depthRead,depthRead,[F,'comparison'],flt,linear,flt,[F,'read-only-storage'],[F,'float',{viewDimension:'3d'}],flt])
  const C=GPUShaderStage.COMPUTE
  const airLayout=layout('Street atmosphere',[[C,'uniform'],[C,'depth'],[C,'depth'],[C,'depth'],[C,'comparison'],
    [C,'write-only',{format:'rgba16float',viewDimension:'3d'}],[C,'float'],[C,'filtering'],[C,'float']])
  const options=new URLSearchParams(globalThis.location?.search)
  const dust=options.get('dust')==='off'?0:1
  const raw=options.get('reconstruction')==='off'
  const days=options.get('weather')
  const climate=key.weather
  frame.set([...climate.offset,...climate.wind,climate.scale,climate.density,climate.phase,climate.beam,
    ...climate.ambient,days==='still'?0:1,...climate.tone,days==='clear'?0:1],128)
  const trail=device.createTexture({label:'Street levels and foot traffic',size:[streetWidth,streetWidth],
    format:'rg8unorm',usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST})
  device.queue.writeTexture({texture:trail},footprints(stock.people),{bytesPerRow:streetWidth*2},[streetWidth,streetWidth])
  const filmLayout=layout('Reconstruction',[uniform,flt,flt,flt,linear,[F,'float',{viewDimension:'3d'}],depthRead])
  const gpu=(label,layout,vertex,fragment,depthStencil)=>device.createRenderPipelineAsync({label,layout:pipelineLayout(layout),vertex,fragment,depthStencil})
  const program=(module,entryPoint,buffers=[],constants={})=>({module,entryPoint,buffers,constants})
  const fragment=(module,entryPoint,...formats)=>({module,entryPoint,targets:formats.map(format=>({format}))})
  const layer=(name,vs,fs,buffers)=>gpu(name,rigLayout,program(geom,vs,buffers),fragment(geom,fs,'rgba8unorm','rgba8unorm','rgba16float','rgba8unorm'),{format:'depth32float',depthCompare:'greater',depthWriteEnabled:true})
  const shadow=(plane,bird)=>gpu('Sun '+plane+' '+(bird?'wings':'walls'),rigLayout,program(geom,bird?'eagleDepth':'cityDepth',bird?birdData:cityData,{plane}),bird?fragment(geom,'quill'):undefined,{format:'depth32float',depthCompare:'less',depthWriteEnabled:true,depthBias:1,depthBiasSlopeScale:.87})
  const silhouettes=plane=>gpu('Citizens • shadow '+plane,rigLayout,program(geom,'playerDepth',bodyData,{plane}),undefined,{format:'depth32float',depthCompare:'less',depthWriteEnabled:true,depthBias:1,depthBiasSlopeScale:.87})
  const [cityPipe,eaglePipe,night,integrate,display,sd0,sd1,sd2,eq0,eq2,bodyPipe,pass0,pass1,airPipe]=await Promise.all([
    layer('Marble and pigment','city','masonry',cityData),layer('Golden eagle','eagle','plumage',birdData),
    gpu('Light and air',litLayout,program(illum,'canvas'),fragment(illum,'expose','rgba16float')),
    gpu('Temporal resolve',filmLayout,program(post,'canvas'),fragment(post,'accumulate','rgba16float')),
    gpu('AgX',filmLayout,program(post,'canvas'),fragment(post,'grade',format)),
    shadow(0,false),shadow(1,false),shadow(2,false),shadow(0,true),shadow(2,true),layer('The people','players','dyed',bodyData),silhouettes(0),silhouettes(1),
    device.createComputePipelineAsync({label:'Eye-ray integrals',layout:pipelineLayout(airLayout),compute:{module:airModule,entryPoint:'integrateAir'}})])
  // Keep mesh indices local and instances lightable independently. The vertex
  // and index pages both reuse the island's geometry packer. There is no copy
  // of the city to rearrange when the device exposes a smaller buffer limit.
  const upload=(label,ranges,bytes,usage,stride,limit=device.limits.maxBufferSize)=>{
    const pages=vertexPages(ranges,[],[bytes],limit,stride)
    return pages.map(({streams},i)=>buffer(label+' '+i,streams[0],usage))
  }
  const vertices=city.meshes.map(([v,nv])=>({v,nv}))
  const indices=city.meshes.map(([,,v,nv])=>({v,nv}))
  const cityV=upload('Streets',vertices,stock.v,U.VERTEX,city.stride)
  const cityE=upload('Street topology',indices,stock.e,U.INDEX,4)
  const quills=bird.map(o=>({v:buffer(o.name,o.v,U.VERTEX),e:buffer(o.name,o.e,U.INDEX),n:o.count}))
  const poses=buffer('Original Eagle pose pairs',guide.rig.palette.byteLength*2,U.STORAGE|U.COPY_DST)
  const receivers=[]
  let written=0
  if(city.version!==2||city.stride!==16)throw Error('Wrong stone layout')
  const matrices=new Float32Array(city.draws.length*24),params=new Uint32Array(matrices.buffer)
  city.draws.forEach((draw,i)=>{
    const mesh=city.meshes[draw[0]], n=mesh[1]
    const at=i*24
    matrices.set(draw.slice(8,20),at)
    receivers.push({v:written,nv:n})
    matrices.set(mesh.slice(5,8),at+16)
    matrices.set(mesh.slice(8,11),at+20)
    written+=n
  })
  if(written*4!==stock.radiance.byteLength)throw Error('Light and stone disagree')
  const radiance=upload('Diffuse transport',receivers,stock.radiance,U.STORAGE,4,device.limits.maxStorageBufferBindingSize)
  receivers.forEach((r,i)=>{
    // WGSL vertex_index includes baseVertex, relative to the bound page.
    params[i*24+12]=r.vertexOffset-vertices[city.draws[i][0]].vertexOffset
  })
  const objects=buffer('Marble placements',matrices,U.STORAGE)
  info.geometry={vertices:city.nv,triangles:city.ne/3,pages:[cityV.length,cityE.length,radiance.length]}
  const interfaceLight=new Float32Array(furnaceSize*furnaceSize*4)
  integrateInterface(interfaceLight)
  const furnace=buffer('Visible microsurfaces',interfaceLight,U.STORAGE)
  const cast=production(stock.people,buffer,U,g,planes,inside,stock.folkV,stock.folkE,stock.gestures)
  const fabric=sampler(device,'repeat')
  const bindings=radiance.map(light=>group('Shape',rigLayout,[globals,objects,poses,art.plumage,art.stuff,fabric,light,cast.samples,cast.instances,art.masonry]))
  const rig=bindings[0]
  const cmp=device.createSampler({compare:'less-equal',minFilter:'linear',magFilter:'linear'})
  const readSampler=sampler(device)
  const sizes=[2048,2048,1024]
  const sunlight=sizes.map((n,k)=>tex(['Portico','Hill','Primaries'][k],n,n,'depth32float'))
  let pages,width=0,height=0,seq=0,prevT=-100,oldBones=guide.rig.palette.slice(),oldCamera=mat4.create(),sample=0
  function size(w,h){
    if(width===w&&height===h)return
    width=w;height=h
    if(pages)for(const item of pages.all)item.destroy()
    const target=(name,format='rgba16float')=>tex(name,w,h,format)
    const ink=target('Pigment','rgba8unorm'),normal=target('Relief','rgba8unorm'),flow=target('Screen motion'),depth=target('Distance','depth32float')
    const incident=target('Indirect radiance','rgba8unorm')
    const colors=[ink,normal,flow,incident].map(q=>q.createView())
    const source=target('Linear light'),past=[target('Even'),target('Odd')]
    const nx=Math.min(54,Math.ceil(w/48)),ny=Math.min(33,Math.ceil(h/48))
    const medium=device.createTexture({label:'Integrated street light',dimension:'3d',format:'rgba16float',size:[nx*8,ny*8,80],
      usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.STORAGE_BINDING})
    const air=group('Criss-crossing shadows',airLayout,[globals,depth,sunlight[0],sunlight[1],cmp,medium,trail,readSampler,weather.disc])
    const mat=group('Sun visibility',litLayout,[globals,ink,normal,flow,depth,...sunlight,cmp,weather.dome,readSampler,incident,furnace,medium,weather.disc])
    const average=past.map(t=>group('Temporal history',filmLayout,[globals,source,t,flow,readSampler,art.look,depth]))
    const look=past.map(t=>group('Print',filmLayout,[globals,t,source,flow,readSampler,art.look,depth]))
    pages={colors,depth,source,past,mat,average,look,nx,ny,air,all:[ink,normal,flow,incident,depth,source,medium,...past]}
    prevT=-100
  }
  function drawCity(pass,pipe,m) {
    const ps=planes(m)
    pass.setPipeline(pipe)
    let n=0,calls=0,v=-1,e=-1,b=-1
    for(let i=0;i<city.draws.length;i++){
      const [idx,,x,y,z,r,lod,reach]=city.draws[i]
      if(!inside(ps,x,y,z,r+.22))continue
      if(lod){
        const row=city.draws[i],eye=guide.camera.position
        const near=(eye.x-row[20])**2+(eye.y-row[21])**2+(eye.z-row[22])**2<reach*reach
        if(near!==(lod===1))continue
      }
      const vertex=vertices[idx],index=indices[idx],light=receivers[i].vertexPage
      if(v!==vertex.vertexPage){v=vertex.vertexPage;pass.setVertexBuffer(0,cityV[v])}
      if(e!==index.vertexPage){e=index.vertexPage;pass.setIndexBuffer(cityE[e],'uint32')}
      if(b!==light){b=light;pass.setBindGroup(0,bindings[b])}
      pass.drawIndexed(index.nv,1,index.vertexOffset,vertex.vertexOffset,i);n+=index.nv;calls++
    }
    return [calls,n/3]
  }
  function wings(pass,pipe){
    pass.setPipeline(pipe);pass.setBindGroup(0,rig)
    for(const b of quills){
      pass.setVertexBuffer(0,b.v);pass.setIndexBuffer(b.e,'uint32');pass.drawIndexed(b.n)
    }
  }
  function draw(t,opts={}){
    size(canvas.width,canvas.height)
    const {camera,rig:{palette,root}}=guide
    const cut=opts.cut||t<prevT||Math.abs(t-prevT)>.17
    if(cut)sample=0
    const step=opts.fixedJitter??sample%8
    const delta=opts.sharp||raw?[0,0]:jitter[step]
    // The flight sees the ridges beyond the city. Keep the near limit
    // for the colonnades and preserve the full reversed depth range.
    camera.aspect=width/height;camera.far=42000;camera.near=.077
    camera.update(delta[0]*2/width,delta[1]*2/height)
    const focus=root.position.array(),eye=camera.position.array()
    const ahead=camera.getWorldDirection().array()
    const sh=[lightView(vec3.scaleAndAdd([],focus,ahead,11),key.sun,46,sizes[0],820),
      lightView(vec3.scaleAndAdd([],focus,ahead,62),key.sun,315,sizes[1],1050),
      lightView(focus,key.sun,3.03,sizes[2],5.71)]
    frame.set(camera.matrix);frame.set(camera.inverse,16);frame.set(cut?camera.matrix:oldCamera,32)
    for(let i=0;i<3;i++)frame.set(sh[i],48+16*i)
    frame.set([...eye,t,...key.sun,key.power,...key.tint,2**key.exposure,width,height,1/width,1/height,...focus,1,cut?t:prevT,sample%64,raw?-1:cut?0:1,cut?-1:step,
      height*.5/Math.tan(camera.fov*Math.PI/360),vec3.distance(eye,focus),camera.far,dust],96)
    writeJitter(camera,frame,124,!cut)
    g.write(globals,frame)
    g.write(poses,palette);g.write(poses,cut?palette:oldBones,palette.byteLength)
    cast.plan(t,cut?t:prevT,eye,sh,camera.matrix)
    oldBones.set(palette);oldCamera.set(camera.matrix);prevT=t
    timing.start(seq,t)
    const cmd=device.createCommandEncoder({label:'Sacra Via '+seq})
    weather.draw(cmd,timing,cut)
    let draws=[],people=[]
    for(let i=0;i<3;i++){
      const pass=cmd.beginRenderPass({label:'Shadow '+i,colorAttachments:[],depthStencilAttachment:zbuf(sunlight[i].createView(),1),...timing.mark('shadow'+i)})
      if(i<2)draws.push(drawCity(pass,[sd0,sd1,sd2][i],sh[i]))
      if(i<2)people.push(cast.draw(i,pass,i===0?pass0:pass1,rig))
      if(i!==1&&!opts.cityOnly)wings(pass,i===0?eq0:eq2)
      pass.end()
    }
    const out=pages
    const pass=cmd.beginRenderPass({label:'G-buffer',colorAttachments:out.colors.map(target),depthStencilAttachment:zbuf(out.depth.createView(),0),...timing.mark('opaque')})
    draws.push(drawCity(pass,cityPipe,camera.matrix));people.push(cast.draw(2,pass,bodyPipe,rig))
    if(!opts.cityOnly)wings(pass,eaglePipe)
    pass.end()
    function fill(name,texture,pipe,group){
      const layer=cmd.beginRenderPass({label:name,colorAttachments:[target(texture.createView())],...timing.mark(name)})
      layer.setPipeline(pipe);layer.setBindGroup(0,group);layer.draw(3);layer.end()
    }
    const bit=seq%2
    const volume=cmd.beginComputePass({label:'Airlight',...timing.mark('Airlight')})
    volume.setPipeline(airPipe)
    volume.setBindGroup(0,out.air)
    volume.dispatchWorkgroups(out.nx,out.ny)
    volume.end()
    fill('air',out.source,night,out.mat)
    fill('persistence',out.past[bit],integrate,out.average[1-bit])
    const final=context.getCurrentTexture()
    fill('display',final,display,out.look[bit])
    timing.resolve(cmd)
    if(opts.after)opts.after(cmd,final,format)
    device.queue.submit([cmd.finish()])
    timing.read();seq++;sample++;info.draws=draws;info.characters=people
    return final
  }
  return {draw,guide,device,format,info,g}
}
