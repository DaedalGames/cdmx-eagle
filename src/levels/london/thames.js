// Canelo Ports • London edition. Reuse the Eagle device, reversed depth,
// caster projections, 40 B meshes, motion history and print response. The
// current city exports already contain formed roofs, quays and traffic,
// replacing the old synthetic assembly and its precomputed coast textures.
import {mat4} from 'gl-matrix'
import {arcProjectors,arcFloats,depthLayers,bookingBase,base as arcBase,tugBase} from './arc-house.js'
import {wakeFrame} from './clink.js'
import {carbonLight} from './station-air.js' // night-steam
import {opalProjection} from './opal.js'
import {isolateScreen} from './screen-plane.js'
import {projectors,apertureJitter,reelSampling,slantRain,incidentRain} from './projectors.js'
import {cityClips,putCityMaps} from './city-sun.js'
import {STRIDE} from '../../native/materials.js'
import {surfaceProgramsFor} from './dressing.js'
import {roadClip} from './street-canopy.js'
import {reflectedPaving} from './cartway-mask.js'
import {streetView} from './cartway-mirror.js'
import {visibility,acrossWater} from './visibility1895.js'
import {detailTolerance} from './partitions.js'
import {raiseMirror} from './pound.js'
import {meterCourt} from './rooflight.js'
import {retainVisible} from './sill.js'
import {profiler} from '../../native/device.js'
import {lamps} from './lamp-light.js'
import {atmospherePass} from './coal.js'
import {gravityWaves} from './wakes.js'
import {pressureAnchor} from './fairway.js'
import {ropes} from './harbour.js'
import {mipCode} from './survey1895.js'
import {flightSearch,photographicLens} from './night-parts.js'
import {lensBands,widths} from './diffusion.js'
import settling from './shaders/settle.wgsl?raw'
import {surfacePrograms,frameHeader,airProbeSource} from './river-stages.js'
import {riverLight} from './river-light.js'
import {riverAperture} from './river-aperture.js'
import {birdBones} from '../../native/digits.js'
import {maxDrops,rainSight} from './rain-sight.js'
import {steamSpray,sprayFloats,sprayCount} from './steam-spray.js'
export {surfacePrograms}
const {max,min,round}=Math
const quad={vertex:'full'}
export const attributes=[{arrayStride:STRIDE,attributes:[
  {shaderLocation:0,offset:0,format:'float32x3'},
  {shaderLocation:1,offset:12,format:'snorm8x4'},
  {shaderLocation:2,offset:16,format:'float32x2'},
  {shaderLocation:3,offset:24,format:'unorm8x4'},
  {shaderLocation:4,offset:28,format:'sint16x4'},
  {shaderLocation:5,offset:36,format:'unorm8x4'}
]}]
const depthFormat='depth32float'
const writing={format:depthFormat,depthWriteEnabled:true,depthCompare:'less'}
const reversed={...writing,depthCompare:'greater'}
const background={...reversed,depthWriteEnabled:false,depthCompare:'greater-equal'}
const hdr={format:'rgba16float'},vectors={format:'rgba16float'}
const clear=texture=>({view:texture.createView({mipLevelCount:1}),loadOp:'clear',storeOp:'store'})
const clearDepth=(texture,depthClearValue=1)=>({view:texture instanceof GPUTexture?texture.createView():texture,depthClearValue,depthLoadOp:'clear',depthStoreOp:'store'})
const luminous=l=>l.power>0&&Number.isFinite(l.pos[0])
export async function renderer(gpu,meshes,images,camera,eagle,city,loading=()=>{},flightTape=null){
  const {device,tex,buffer,layout,pipelineLayout,group,shader,info}=gpu
  const timers=profiler(gpu)
  const V=GPUShaderStage.VERTEX,F=GPUShaderStage.FRAGMENT,C=GPUShaderStage.COMPUTE,vf=V|F
  const array={viewDimension:'2d-array'}
  const globals=layout('Camera, time and art',[[vf|C,'uniform'],[F,'float',array],[F|C,'float',array],[F,'filtering'],
    [F|C,'float'],[vf|C,'filtering'],[F,'read-only-storage'],[V,'read-only-storage'],[F|C,'read-only-storage'],[F,'float',array],[V,'read-only-storage'],[F|C,'read-only-storage'],[V,'read-only-storage'],[F|C,'float']])
  const light=layout('Sun and sky visibility',[[vf,'depth',array],[F,'depth'],[vf,'comparison'],[F,'depth'],null,[vf,'float',array],[F,'float'],[vf,'float',array],[F,'read-only-storage'],[F,'read-only-storage'],[V,'float',{viewDimension:'3d'}],[V,'filtering']])
  // Only expose the blockers for this pass. The full lighting group
  // would also sample the pressure field being written by the attachment.
  const rainCover=layout('Shelter at impact',[[V,'depth',array],null,[V,'comparison']])
  const lake=layout('Planar reflection',[[F,'float'],[F,'depth'],[F,'filtering'],[F,'float'],[F,'float'],[V,'read-only-storage']])
  const transmitted=layout('Behind the glazing',[[F,'float'],[F,'depth'],[F,'filtering']])
  const cordAir=layout('Cord air',[null,null,null,null,null,null,[F,'float',{viewDimension:'3d'}]])
  const ao=layout('Camera horizons',[[F,'depth']])
  const timeline=layout('Reprojection',[[F,'float'],[F,'depth'],[F,'float'],[F,'float'],[F,'float'],[F,'filtering'],[F,'float',{viewDimension:'3d'}],[F,'float'],[F,'float'],[F,'float'],[F,'depth']])
  const display=layout('Display',[[F,'float'],[F,'float'],[F,'filtering'],[F,'float'],[F,'float']])
  const clipped=device.features.has('clip-distances')
  const mirrorVertex=clipped?'tidalSlab':'slab'
  info.waterline=clipped?'clip':'fragment'
  const boost=info.boot
  const mark=k=>{if(boost)boost[k]=performance.now()}
  mark('compiler')
  const [mipModule,settled,world,contact,temporal,film,...weather]=await Promise.all([
    shader('Reflection footprint',mipCode),
    photographicLens()?shader('Glow round a flame',settling):null,
    ...surfacePrograms(clipped).map(([n,s])=>shader(n,s))
  ])
  mark('modules')
  const depthLayout=pipelineLayout(globals)
  const surfaceLayout=pipelineLayout(globals,light)
  const airLayout=pipelineLayout(globals,light,cordAir)
  // Keep the 3D wash out of the water layout, which already uses all
  // sixteen sampled textures on minimum WebGPU implementations.
  const airField=[F,'float',{viewDimension:'3d'}]
  const plate=layout('Weathered surfaces',[...Array(7).fill(null),airField,airField,[F,'uint',{viewDimension:'3d'}],
    airField,[F,'read-only-storage'],airField,[F,'read-only-storage']])
  // The eagle needs its quill shadow and the same street light as the
  // houses. The city never reads the quill shadow. Specialise this group
  // so neither draw exposes a seventeenth fragment texture.
  const feathers=layout('Feather weather', [...Array(6).fill(null),[F,'depth'],...Array(5).fill(null),[F,'float',{viewDimension:'3d'}]])
  const wingLayout=pipelineLayout(globals,light,feathers)
  const cityLayout=pipelineLayout(globals,light,plate)
  const lakeLayout=pipelineLayout(globals,light,lake)
  function pipeline(label,module,layout,vertex,entryPoint,targets,depthStencil,buffers,twoSided=false,constants){
    const surface=(vertex==='slab'||vertex==='tidalSlab')&&!twoSided
    return device.createRenderPipelineAsync({label,layout,vertex:{module,entryPoint:vertex,buffers,constants:constants?.materialSet&384?constants:undefined},fragment:entryPoint?{module,entryPoint,targets,constants}:undefined,
      primitive:{topology:'triangle-list',cullMode:surface?'back':'none',frontFace:entryPoint==='reflected'?'cw':'ccw'},depthStencil})
  }
  const slope={...writing,depthBias:1,depthBiasSlopeScale:1.11,depthBiasClamp:.00063}
  const directTargets=[hdr,vectors],reflectedTargets=[hdr]
  const surfaceTargets=[...directTargets,hdr,hdr]
  const finishesLayout=layout('Settled stone',[...Array(12).fill(null),[F,'float',{viewDimension:'3d'}],[F,'float'],[F,'float'],[F,'depth'],[F,'float']])
  const lightOnStone=pipeline('Light on settled stone',world,pipelineLayout(globals,light,finishesLayout),'full','gasImage',[hdr])
  const streets=Promise.resolve(meshes).then(async scene=>{
    mark('surfacesStart')
    // The cables add a live mesh. Include it before deriving the city's
    // complete set of material programs for both views.
    const updateTows=ropes(gpu,scene)
    const finishes=surfaceProgramsFor(scene.objects)
    function scenery(label,entry,outputs){
      return Promise.all(finishes.map(({bits,twoSided})=>pipeline(label+' · '+bits+(twoSided?' both':''),
        world,cityLayout,entry==='reflected'?mirrorVertex:'slab',entry,outputs,reversed,attributes,twoSided,{materialSet:bits})))
    }
    const impounded=!!scene.basins?.length
    const enclosed=impounded?Promise.all([
      pipeline('St Katharine waterline',world,depthLayout,'quayCut','lockDepth',surfaceTargets,reversed,attributes),
      pipeline('Reflection inside the gates',world,lakeLayout,'quayCut','retained',directTargets,
        {...reversed,depthCompare:'equal',depthWriteEnabled:false},attributes)
    ]):[]
    const [cityPass,mirrorPass,[dockDepth,dockLight]]=await Promise.all([
      scenery('London','street',surfaceTargets),
      scenery('Reflected city','reflected',reflectedTargets),
      enclosed
    ])
    mark('surfaces')
    return {scene,cityPass,mirrorPass,impounded,dockDepth,dockLight,updateTows}
  })
  const fixed=Promise.all([
    pipeline('Raking sun',world,depthLayout,'solarDepth',null,[],slope,attributes),
    pipeline('Golden eagle',world,wingLayout,'fly','wings',surfaceTargets,reversed,attributes),
    pipeline('Reflected eagle',world,wingLayout,'fly','echo',reflectedTargets,reversed,attributes),
    pipeline('Tideway',world,lakeLayout,'wetTile','thames',directTargets,reversed),
    pipeline('Clouds',world,surfaceLayout,'full','sky',directTargets,background),
    pipeline('Reflected sky',world,surfaceLayout,'full','cloud',reflectedTargets,background),
    pipeline('Horizon contact',contact,pipelineLayout(globals,ao),'full','contact',[{format:'rg16float'}]),
    pipeline('Reprojection',temporal,pipelineLayout(globals,timeline),'full','resolve',[hdr]),
    pipeline('Display',film,pipelineLayout(globals,display),'full','finish',[{format:gpu.format}]),
    pipeline('Shadow of the golden eagle',world,depthLayout,'shadeWing','vanes',[],slope,attributes)
  ])
  const high={operation:'max',srcFactor:'one',dstFactor:'one'}
  const roadColumns=pipeline('Traffic canopy',world,depthLayout,'roadScreen','roadHeight',
    [{format:'rg16float',blend:{color:high,alpha:high}}],undefined,attributes)
  const glassTarget={format:hdr.format,blend:{
    color:{operation:'add',srcFactor:'one',dstFactor:'one-minus-src-alpha'},
    alpha:{operation:'add',srcFactor:'one',dstFactor:'one-minus-src-alpha'}}}
  // The opaque colour stores the address of a reflection in alpha. An
  // intervening glass plate has already traced the view behind it, and
  // must retire that address, never interpolate it with glass opacity.
  const overPlate={format:hdr.format,blend:{color:glassTarget.blend.color,
    alpha:{operation:'add',srcFactor:'one',dstFactor:'zero'}}}
  const cordEnds=[{arrayStride:32,attributes:[
    {shaderLocation:0,offset:0,format:'float32x4'},{shaderLocation:1,offset:16,format:'float32x4'}]}]
  const add={operation:'add',srcFactor:'one',dstFactor:'one'}
  const spouts=[{...cordEnds[0],stepMode:'instance'}]
  const visibleDrops=rainSight()
  const exposureCells=buffer('Shower cells',4*maxDrops,GPUBufferUsage.VERTEX|GPUBufferUsage.COPY_DST)
  const cellFormat=[{arrayStride:4,stepMode:'instance',attributes:[{shaderLocation:0,offset:0,format:'uint32'}]}]
  // The original corner array repeats vertices 2 and 1 at indices 3
  // and 4. Keep exactly the same triangles and share those invocations.
  const corners=buffer('Rain quad',new Uint16Array([0,1,2,2,1,5]),GPUBufferUsage.INDEX)
  const emitters=[{arrayStride:sprayFloats*4,stepMode:'instance',attributes:[0,1,2,3].map(shaderLocation=>({
    shaderLocation,offset:shaderLocation*16,format:'float32x4'}))}]
  const rainAndGlass=Promise.all([
    pipeline('Raindrop pressure',world,pipelineLayout(globals,rainCover),'ringPatch','ringSlope',[{format:hdr.format,blend:{color:add,alpha:add}}]),
    pipeline('Rain at the shutter',world,airLayout,'dropTrail','exposeDrop',[glassTarget],background,cellFormat),
    pipeline('Water leaving the eaves',world,airLayout,'drainTrail','exposeDrop',[glassTarget],background,spouts),
    pipeline('Steamer spray',world,airLayout,'steamTrail','exposeDrop',[glassTarget],background,emitters),
    pipeline('Ship cordage',world,airLayout,'threadEnds','strand',[glassTarget],background,cordEnds),
    pipeline('Shop glazing',world,pipelineLayout(globals,light,transmitted),'slab','pane',[overPlate],background,attributes,true),
    pipeline('Glazing reflected in the river',world,surfaceLayout,mirrorVertex,'paneInRiver',[glassTarget],background,attributes,true),
    pipeline('Blown glass on the Stone Gallery',world,surfaceLayout,'glazedLamp','wetLamp',[glassTarget],background)
  ])
  const reflectionLevels=device.createRenderPipelineAsync({label:'Anisotropic reflection views',layout:'auto',vertex:{module:mipModule,entryPoint:'vertex'},fragment:{module:mipModule,entryPoint:'down',targets:[hdr]}})
  const blur=entryPoint=>settled&&device.createRenderPipelineAsync({label:'Lens '+entryPoint,layout:'auto',
    vertex:{module:settled,entryPoint:'vertex'},fragment:{module:settled,entryPoint,targets:[hdr]}})
  const trafficBounds=device.createComputePipelineAsync({label:'Street intervals',layout:'auto',compute:{module:world,entryPoint:'boundTraffic'}})
  const [
    {scene,cityPass,mirrorPass,impounded,dockDepth,dockLight,updateTows},maps,
    [castPass,playerPass,echoPass,waterPass,skybox,skyRef,aoPass,resolvePass,filmPass,wingCast],
    [rings,shower,release,spume,cords,panes,panesInRiver,lanternGlass],
    gasPass,columns,pyramid,settle,integrate,reduceTraffic
  ]=await Promise.all([
    streets,images,fixed,rainAndGlass,lightOnStone,roadColumns,reflectionLevels,
    blur('settle'),blur('integrate'),trafficBounds
  ])
  mark('pipelines')
  const lips=buffer('Runoff • nearby eaves',max(32,scene.runoff.capacity*4),GPUBufferUsage.VERTEX|GPUBufferUsage.COPY_DST)
  const spray=steamSpray(scene.traffic)
  const crests=buffer('Airborne water',spray.capacity*sprayFloats*4,GPUBufferUsage.VERTEX|GPUBufferUsage.COPY_DST)
  // The edge of the sensor cannot replicate the last hot sample over
  // several degrees of arc. A reflected extension preserves the power
  // captured by the sensor, even as a flame moves out of the picture.
  const edge=settle&&device.createSampler({minFilter:'linear',magFilter:'linear',addressModeU:'mirror-repeat',addressModeV:'mirror-repeat'})
  let levels=[],bloom=[],scattering=[]
  const software=info.architecture==='swiftshader'
  const params=new URLSearchParams(flightSearch())
  const controls={quality:+(params.get('quality')??(software?0:1)),aa:1,exposure:1,direct:1,indirect:1,
    debug:+(params.get('debug')||0),night:false,contact:1.834,sharpness:.082,shutter:.134,glow:.062,shafts:1,mist:1,vignette:.73,
    beams:params.has('station')?+(params.get('beams')??1):0,feathers:params.has('station')?+(params.get('feathers')??1):0,
    steam:params.has('station')?+(params.get('steam')??1):0,sky:params.has('station')&&scene.bank?+(params.get('sky')??1):0,haze:params.has('station')?+(params.get('haze')??1):0,gloss:params.has('station')?+(params.get('gloss')??1):0, // night-steam
    // The shutter opens about half a stop where dark water fills the view.
    iris:params.has('station')?+(params.get('iris')??1):0}
  const arcOn=params.get('arcs')!=='off'&&scene.plan.edition==='surveyZ'
  const frame=new Float32Array(312+arcFloats)
  const previous=mat4.create()
  const bones=new Float32Array(2*birdBones*16)
  const posed=buffer('Plumage • transformed joints',bones.byteLength,GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST)
  const actors=scene.traffic
  const placement=buffer('Hull poses',actors.rows,GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST)
  const cast=scene.troupe
  const gait=buffer('Londoners',cast.rows,GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST)
  const moving=scene.objects.filter(o=>o.live||o.moving)
  const {upload:uploadLights,gas,cells}=lamps(gpu,scene.plan.lights.concat(actors.lamps,cast.lamps,scene.aisles).filter(luminous),frame,actors.lamps)
  const shadowSize=controls.quality>0?2048:768
  const closeSize=controls.quality>0?2048:768
  const skySize=shadowSize
  const quillSize=controls.quality>0?768:384
  const shadows=[shadowSize,closeSize,skySize,quillSize].map((n,i)=>tex('Sun cascade '+i,n,n,depthFormat,i===1?GPUTextureUsage.COPY_DST:0,i===0?depthLayers:1))
  const districtViews=Array.from({length:depthLayers},(_,baseArrayLayer)=>shadows[0].createView({
    dimension:'2d',baseArrayLayer,arrayLayerCount:1
  }))
  const nearCity=tex('Near static masonry',closeSize,closeSize,depthFormat,GPUTextureUsage.COPY_SRC)
  const sample=reelSampling(flightTape)
  const project=projectors(shadowSize,closeSize,skySize,quillSize)
  const shadowFilter=device.createSampler({compare:'less-equal',minFilter:'linear',magFilter:'linear'})
  const streetSize=[512,1024,1536][controls.quality]
  const streetClip=mat4.create(),traffic=scene.objects.filter(o=>o.performers?.length)
  const canopy=tex('Upper and lower traffic',streetSize,streetSize,'rg16float')
  const roadLimits=buffer('Street intervals',64*64*4,GPUBufferUsage.STORAGE)
  const roadInput=group('Tiled street',reduceTraffic.getBindGroupLayout(0),[...Array(14).fill(null),canopy,roadLimits])
  const [air,wake,wetStreet,aperture]=await Promise.all([
    atmospherePass(gpu,globals,shadows,light,weather,scene,controls,maps,shadowFilter),
    gravityWaves(gpu,actors,scene.kelvin),
    reflectedPaving(gpu,globals,frameHeader),
    riverAperture(gpu,globals,frameHeader,scene.objects,scene.shelter,impounded)
  ])
  scene.kelvin=null
  mark('atmosphere')
  const weathered=group('Rain and oxidation',plate,[...Array(7).fill(null),maps.weathering,air.dischargeLight,
    maps.occupancy,maps.transport,scene.streets,maps.streetLight,air.trail])
  const sunlight=group('Solar transmission',light,[shadows[0],shadows[1],shadowFilter,shadows[2],null,wake.map,canopy,air.smog,air.incident,roadLimits,air.lightField,maps.filter])
  const barbs=group('Sky and street on the wing',feathers,[...Array(6).fill(null),shadows[3],...Array(5).fill(null),maps.streetLight])
  const impactCover=group('Shelter at impact',rainCover,[shadows[0],null,shadowFilter])
  const lowerSky=riverLight(gpu,scene.plan,city.land,scene.glow)
  frame.set(lowerSky.uniform,216)
  function makeView(label,pixels){
    const block=buffer(label+' • optics',frame.byteLength,GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST)
    const header=group(label,globals,[block,maps.atlas,maps.surface,maps.repeat,maps.lampDepth,maps.skySample,maps.pigment,posed,gas,maps.sky,placement,cells,gait,lowerSky.texture])
    function prepare(clip,pass,w=pixels,h=pixels,datum=0,road=null){
      frame.set(clip,0)
      mat4.invert(frame.subarray(16,32),clip)
      frame.set([w,h,pass],136)
      frame.set(frame.subarray(140,143),128)
      if(pass===2)frame[129]=2*datum-frame[141]
      if(road){
        if(pass===2)frame.set(road.eye,128)
        frame.set(road.bank,308)
      }else{
        frame[308]=datum;frame.fill(0,309,312)
      }
      gpu.write(block,frame)
    }
    return {header,prepare,block}
  }
  const arcs=arcProjectors(makeView,frame,shadowSize)
  const {screen,building}=isolateScreen(scene.objects,scene.plan)
  const opal=screen.length?await opalProjection(gpu,shadowSize,districtViews[7]):null
  frame[bookingBase+1]=opal?1:0
  const overhead=makeView('Gaslight occlusion',streetSize)
  const grade=streetView(),belowStreet=makeView('Street mirror'),pavement=makeView('Rain on setts')
  const windward=makeView('Rain shelter',shadowSize)
  const cityCasters=cityClips.map((clip,i)=>({
    clip,view:makeView(['Winter sun','Winter moon','Roof silhouettes'][i],shadowSize),valid:false
  }))
  const eye=makeView('Chase'),lakeEye=makeView('Mirror'),casters=[makeView('District',shadowSize),makeView('Near',closeSize),makeView('Overcast',skySize),makeView('Pinions',quillSize)]
  const dock=impounded?{level:scene.plan.pound.height,eye:makeView('Dock surface'),
    reflected:makeView('Dock mirror'),mirrorVP:mat4.create(),visible:visibility()}:null
  let sources, image={},paneGroup,cordGroup,mirrorGroup,contacts,inputs,displays
  let seq=0,history=0,lastTime=-1,night=false,index=0,first=true
  let meterField
  function resize(){
    for(const t of Object.values(image))t.destroy()
    image={}
    const w=gpu.canvas.width,h=gpu.canvas.height
    const scale=controls.quality>1?1:controls.quality===1?.81:.627
    const mw=max(16,round(w*scale)),mh=max(16,round(h*scale))
    image.color=tex('Direct radiance',w,h,hdr.format,scene.glass.length?GPUTextureUsage.COPY_SRC:0)
    image.velocity=tex('Optical flow',w,h)
    image.depth=tex('Camera distance',w,h,depthFormat)
    // The three images are overwritten after lighting, by the glazing
    // copy, the ropes and the smoke. Their contents never coexist.
    image.interior=tex('Through the plate',w,h,hdr.format,GPUTextureUsage.COPY_DST)
    if(scene.glass.length){
      paneGroup=group('Polished glass',transmitted,[image.interior,image.depth,maps.filter])
    }
    image.mirror=tex('Planar lake',mw,mh,hdr.format,0,1,5)
    const layer=baseMipLevel=>image.mirror.createView({baseMipLevel,mipLevelCount:1})
    levels=Array.from({length:4},(_,i)=>({view:layer(i+1),coarse:group('Reflection level '+i,pyramid.getBindGroupLayout(0),[layer(i),maps.filter])}))
    image.reflectedDepth=tex('Reflected distance',mw,mh,depthFormat)
    image.streetDepth=tex('Cartway distance',mw>>1,mh>>1,depthFormat)
    image.rising=tex('Coal screening',w,h)
    const medium=meterField=air.resize(image)
    image.cordage=tex('Optical rope coverage',w,h)
    sources=group('Receivers of gaslight',finishesLayout,[...Array(12).fill(null),maps.streetLight,image.rising,image.cordage,image.depth,image.interior])
    cordGroup=group('Atmosphere at each stay',cordAir,[null,null,null,null,null,null,medium])
    image.ambient=tex('Near contact',Math.ceil(w/2),Math.ceil(h/2),'rg16float')
    image.t0=tex('History A',w,h);image.t1=tex('History B',w,h)
    mirrorGroup=group('Planar water',lake,[image.mirror,image.reflectedDepth,maps.filter,wake.view,wake.churn,aperture.field])
    wetStreet.resize(image.depth,image.color)
    aperture.resize(image.depth)
    aperture.pound?.resize(image.depth,image.velocity)
    contacts=group('Contact visibility',ao,[image.depth])
    const streetMirror=image.mirror.createView({baseMipLevel:1})
    inputs=[image.t1,image.t0].map(last=>group('Prior samples',timeline,[image.color,image.depth,image.velocity,image.ambient,last,maps.filter,medium,image.rising,image.cordage,streetMirror,image.streetDepth]))
    image.flux=tex('Lens diffusion',max(16,w>>1),max(16,h>>1),hdr.format,0,1,5)
    const fluxLayer=baseMipLevel=>image.flux.createView({baseMipLevel,mipLevelCount:1})
    bloom=[image.t0,image.t1].map(t=>Array.from({length:5},(_,i)=>{
      const bind=p=>group('Emulsion '+i,p.getBindGroupLayout(0),[i?fluxLayer(i-1):t,maps.filter])
      const odd=((w>>i)|(h>>i))&1
      return {view:fluxLayer(i),coarse:bind(pyramid),area:odd&&integrate?bind(integrate):null}
    }))
    if(settle)scattering=lensBands(gpu,image,settle,edge)
    displays=[image.t0,image.t1].map(t=>group('Photographic print',display,[t,image.velocity,maps.filter,image.flux,image.cordage]))
    history=0
  }
  resize()
  const collect=visibility(),cordsInView=visibility()
  function drawCity(pass,program,clip,fixed=false,preselected=null,indirect=null,offset=0){
    const surface=program===cityPass||program===mirrorPass
    let selected=surface?null:program,previous=null,cursor=0
    if(selected)pass.setPipeline(selected)
    const records=preselected||collect(scene.objects,clip,night,false,fixed,program!==castPass)
    for(const {o,pages,firstInstance,instances} of records){
      if(o!==previous){
        const target=surface?program[o.surfaceProgram]:program
        if(target!==selected){pass.setPipeline(target);selected=target}
        pass.setVertexBuffer(0,o.vertex);pass.setIndexBuffer(o.index,'uint32');previous=o
      }
      if(!pages){
        if(indirect)pass.drawIndexedIndirect(indirect,offset+20*cursor++)
        else pass.drawIndexed(o.ne,instances,o.first||0,0,firstInstance)
        info.draws++;info.triangles+=instances*o.ne/3
      }else for(const {first,count} of pages){
        if(indirect)pass.drawIndexedIndirect(indirect,offset+20*cursor++)
        else pass.drawIndexed(count,instances,first,0,firstInstance)
        info.draws++;info.triangles+=instances*count/3
      }
    }
  }
  function translucent(cmd,clip,mirror=false,lens=mirror?lakeEye:eye,across=null){
    const list=collect(scene.glass,clip,night,true,false,true,false,0,across)
    const lines=cordsInView(scene.wires,clip,night,false,false,true,false,0,across)
    const color=mirror?image.mirror:image.color,depth=mirror?image.reflectedDepth:image.depth
    const begin=(label,view,loadOp)=>{
      const pass=cmd.beginRenderPass({label,colorAttachments:[{view,loadOp,storeOp:'store'}],
        depthStencilAttachment:{view:depth.createView(),depthReadOnly:true},...timers.mark(label)})
      pass.setBindGroup(0,lens.header);pass.setBindGroup(1,sunlight)
      return pass
    }
    function drawCordage(pass){
      if(!lines.length)return
      pass.setPipeline(cords);pass.setBindGroup(2,cordGroup)
      for(let i=lines.length-1;i>=0;i--){
        const {o,firstInstance,instances}=lines[i]
        const model=o.wires
        pass.setVertexBuffer(0,model.vertex)
        pass.draw(6*model.count,instances,0,firstInstance)
        info.draws++;info.triangles+=2*model.count*instances
      }
    }
    const lanterns=!mirror&&night&&maps.lampDepth.height>=6784&&Math.abs(frame[141]-72)<88&&
      (frame[140]+25.05)**2+(frame[142]+421.1)**2<12400
    if(list.length||(mirror&&lines.length)||lanterns){
      if(!mirror&&list.length)cmd.copyTextureToTexture({texture:color},{texture:image.interior},[color.width,color.height])
      const pass=begin(mirror?'Glazing and ropes mirror':'Glazing',color.createView({mipLevelCount:1}),'load')
      if(list.length){
        if(!mirror)pass.setBindGroup(2,paneGroup)
        drawCity(pass,mirror?panesInRiver:panes,clip,false,list)
      }
      if(mirror)drawCordage(pass)
      if(lanterns){
        pass.setPipeline(lanternGlass)
        pass.draw(24,16)
        info.draws++
        info.triangles+=128
      }
      pass.end()
    }
    if(!mirror){
      const pass=begin('Rope visibility',image.cordage.createView(),'clear')
      drawCordage(pass);pass.end()
    }
  }
  function drawBird(pass,mirror=false){
    if(!eagle.root.visible)return
    const detail=mirror?2:(controls.quality===0?2:controls.quality===1?1:0)
    const lod=scene.player.lods[detail]
    pass.setBindGroup(2,barbs)
    pass.setPipeline(mirror?echoPass:playerPass);pass.setVertexBuffer(0,scene.player.vertex)
    pass.setIndexBuffer(lod.index,'uint32');pass.drawIndexed(lod.ne)
    info.draws++;info.triangles+=lod.ne/3
  }
  function render(time,dt,state,options={}){
    if(image.color.width!==gpu.canvas.width||image.color.height!==gpu.canvas.height)resize()
    const c=camera.position,p=state.p
    const W=image.color.width,H=image.color.height
    const cut=options.cut||!history||time<lastTime||dt<0||Math.hypot(frame[140]-c.x,frame[141]-c.y,frame[142]-c.z)>6||night!==controls.night
    lastTime=time;night=controls.night
    const strike=arcs.illuminate(c,night&&arcOn,night&&scene.plan.edition==='surveyZ')
    frame[bookingBase+2]=strike?controls.beams:0 // night-steam
    frame[bookingBase+3]=night&&scene.plan.edition==='surveyZ'?Math.min(7,controls.feathers)+8*Math.min(7,Math.round(4*controls.sky))+64*Math.min(7,Math.round(4*controls.haze))+512*Math.min(7,Math.round(4*controls.gloss)):0 // night-steam: levels for pinion, squall, night-mist and paint
    carbonLight(frame,Math.min(1,frame[bookingBase+2])) // night-steam
    putCityMaps(frame,night)
    if(cut)history=0
    const {seed,phase}=sample(camera,time,dt,history,state.directed&&!state.manual)
    info.triangles=info.draws=0
    const jitter=controls.aa
    const focal=.5*H/Math.tan(camera.fov*Math.PI/360)
    frame.set(!history?[c.x,c.y,c.z,focal]:[frame[140],frame[141],frame[142],frame[152]],248)
    frame.set([focal,camera.near,camera.far,history?jitter:0],152)
    frame.set([controls.contact,controls.sharpness,controls.shutter,controls.glow],156)
    apertureJitter(camera,phase,W,H,jitter)
    const ox=-.5*camera.projection[8],oy=.5*camera.projection[9]
    frame.set([history?ox-frame[162]:0,history?oy-frame[163]:0,ox,oy],160)
    frame.set([.028,controls.shafts,1.,1.],168)
    const market=meterCourt(scene.roof,c,frame)
    const street=max(market,city.contacts.field.enclosure(c))
    info.hall=market
    info.enclosure=street
    frame.set([controls.mist,street,1.,1.],176)
    frame.set([0.,controls.vignette,1.,history?1:0],200)
    actors.update(time,!history)
    info.hulls=actors.detail(c,focal,controls.quality)
    wakeFrame(frame,tugBase,night&&scene.plan.sailing?actors.boats[4]:null)
    if(actors.moving){gpu.write(placement,actors.rows);updateTows()}
    frame[207]=controls.debug
    const {sun,mirrorVP,matrices,d,moves,zenith,shelter,rebase}=project(camera,p,night,first||cut,seed)
    const chart=pressureAnchor(c,d,.5*H/focal)
    frame.set([chart.x,chart.z,1.,scene.traffic.boats.length],172)
    slantRain(frame,matrices[4])
    incidentRain(frame,state)
    info.renewed=[moves,rebase,zenith]
    info.rainRenewed=shelter
    frame.set(!history?camera.matrix:previous,32);frame.set(matrices[0],48);frame.set(matrices[1],64);frame.set(matrices[2],80);frame.set(matrices[3],96)
    if(cast.members.length){
      roadClip(streetClip,frame,c,d,streetSize)
      info.cast=cast.update(time,!history,c,focal,controls.quality,camera.matrix,mirrorVP,matrices[1],streetClip,strike)
      gpu.write(gait,cast.rows)
    }
    // Fraction of the illuminated ground plane occupied by the river.
    // A low wing sees the nearby shore. The solid angle shrinks aloft.
    const water=lowerSky.sample(p.x,p.z,max(12,1.56*p.y))
    const metered=water*max(0,1-p.y/53)**2
    frame[204]=water*max(0,1-p.y/24)**2
    frame.set([1.,1.,1.,1.],244)
    const wet=state.manual?max(state.wet||0,.48*(state.wingDip||0)):0
    frame.set([state.manual?state.plunge||0:0,max(0,-p.y),wet,0],284)
    frame.set([+night,uploadLights(c,night,controls.quality)],212)
    frame.set(mirrorVP,112)
    // Optical noise and jitter share the same origin as temporal AA. Jumping
    // to a marked frame must not depend on earlier shots or the number of
    // times the game has been paused. Keep the profiler sequence monotonic.
    frame.set([c.x,c.y,c.z,time,...sun,phase,0,0,0,history?dt:0,c.x,c.y,c.z,controls.quality,p.x,p.y,p.z,state.skim||0,
     (night?3.116+.245*street+.484*market+1.9*controls.iris*metered:1.14+.632*street+.336*metered+1.333*market)*controls.exposure,controls.direct,controls.indirect,state.speed],128)
    // Single incident spectrum for stone, wet surfaces, the bird and
    // the air column. The winter sun remains warmer than the vault.
    // Clear-beam radiance. The moving water column supplies the actual
    // transmittance for the same direction in the air and on receivers.
    frame.set(night?[.316,.589,.846,0]:[7.57,5.985,4.527,0],304)
    if(history)bones.copyWithin(birdBones*16,0,birdBones*16)
    bones.set(eagle.display||eagle.palette)
    if(!history)bones.set(eagle.display||eagle.palette,birdBones*16)
    gpu.write(posed,bones)
    history++;timers.start(seq++,time)
    const cmd=device.createCommandEncoder({label:'Flight '+seq})
    const begin=(label,targets,depthStencilAttachment)=>cmd.beginRenderPass({label,colorAttachments:targets.map(clear),depthStencilAttachment,...timers.mark(label)})
    // Only the hull displacement is required by the wing pass. With
    // no pressure packets the old local map is invalid, even when the
    // camera has just crossed a bank or jumped from a busy anchorage.
    if(!wake.step(cmd,chart,time,1.,timers,aperture.field))frame[175]=0
    info.packets=wake.stats.count
    // One pass per fixed projection, including after a flight reset or
    // N-key round trip. The roof field excludes seasonal decoration in
    // both looks so it cannot depend on which flight was opened first.
    for(const i of [+night,2]){
      const field=cityCasters[i]
      if(field.valid)continue
      const {clip,view}=field
      view.prepare(clip,8+i)
      const pass=begin(['Basin sun','Basin moon','Basin roofs'][i],[],clearDepth(districtViews[1+i]))
      pass.setBindGroup(0,view.header)
      const selection=collect(scene.objects,clip,i===1,false,true,false)
      drawCity(pass,castPass,clip,true,selection)
      pass.end()
      field.valid=true
    }
    if(strike)arcs.cast(
      (label,layer)=>begin(label,[],clearDepth(districtViews[layer])),
      (pass,lamp,live)=>{
        const fabric=lamp.slot===2||lamp.slot===3?building:scene.objects
        const selection=collect(live?moving:fabric,lamp.matrix,true,false,!live,false,live)
        drawCity(pass,castPass,lamp.matrix,!live,selection)
        if(!live||!eagle.root.visible)return
        const [x,y,z]=lamp.p
        if((x-p.x)**2+(y-p.y)**2+(z-p.z)**2>(lamp.reach+2)**2)return
        const bird=scene.player.lods[2]
        if(!bird.ne)return
        pass.setPipeline(wingCast);pass.setVertexBuffer(0,scene.player.vertex)
        pass.setIndexBuffer(bird.index,'uint32');pass.drawIndexed(bird.ne)
        info.draws++;info.triangles+=bird.ne/3
      },
      opal?lights=>opal.record(cmd,lights,(pass,lamp)=>{
        const bars=collect(screen,lamp.matrix,true,false,true,false)
        drawCity(pass,castPass,lamp.matrix,true,bars)
      }):null
    )
    if(shelter){
      windward.prepare(matrices[4],11)
      const pass=begin('Rain shelter',[],clearDepth(districtViews[4]))
      pass.setBindGroup(0,windward.header)
      drawCity(pass,castPass,matrices[4],true)
      // A glass roof admits moonlight but intercepts the rain. The
      // glazing must only be opaque to the tilted precipitation field.
      if(night){
        const panes=collect(scene.glass,matrices[4],true,true,true,false)
        if(panes.length)drawCity(pass,castPass,matrices[4],true,panes)
      }
      pass.end()
    }
    for(let k=moves?0:1;k<=(zenith?2:1);k++){
      casters[k].prepare(matrices[k],3+k)
      if(k===1&&!rebase)continue
      const cast=begin(['District light','Near masonry','Zenith'][k],[],clearDepth(k===1?nearCity:k===0?districtViews[0]:shadows[k]))
      cast.setBindGroup(0,casters[k].header)
      drawCity(cast,castPass,matrices[k],true);cast.end()
    }
    cmd.copyTextureToTexture({texture:nearCity},{texture:shadows[1]},[closeSize,closeSize])
    const close=begin('Moving shadows',[],{view:shadows[1].createView(),depthLoadOp:'load',depthStoreOp:'store'})
    close.setBindGroup(0,casters[1].header)
    const live=collect(moving,matrices[1],night,false,false,false,true)
    drawCity(close,castPass,matrices[1],false,live)
    const silhouette=scene.player.lods[2]
    if(silhouette.ne){
      close.setPipeline(wingCast);close.setVertexBuffer(0,scene.player.vertex);close.setIndexBuffer(silhouette.index,'uint32')
      close.drawIndexed(silhouette.ne)
      info.draws++;info.triangles+=silhouette.ne/3
    }
    close.end()
    casters[3].prepare(matrices[3],6)
    const pinions=begin('Pinions',[],clearDepth(shadows[3]))
    if(eagle.root.visible){
      const model=scene.player.lods[controls.quality?1:2]
      pinions.setBindGroup(0,casters[3].header)
      pinions.setPipeline(wingCast)
      pinions.setVertexBuffer(0,scene.player.vertex)
      pinions.setIndexBuffer(model.index,'uint32');pinions.drawIndexed(model.ne)
      info.draws++;info.triangles+=model.ne/3
    }
    pinions.end()
    info.streetShadows=0
    if(traffic.length){
      const subjects=collect(traffic,streetClip,night,false,false,false,'footprint')
      if(subjects.length){
        frame[243]=1
        overhead.prepare(streetClip,7)
        const pass=cmd.beginRenderPass({label:'Traffic canopy',colorAttachments:[{...clear(canopy),clearValue:[-128,-128,-128,-128]}],...timers.mark('Traffic canopy')})
        pass.setBindGroup(0,overhead.header)
        const before=info.triangles
        drawCity(pass,columns,streetClip,false,subjects)
        info.streetShadows=info.triangles-before
        pass.end()
        if(night){
          const reduce=cmd.beginComputePass({label:'Traffic intervals',...timers.mark('Traffic intervals')})
          reduce.setPipeline(reduceTraffic)
          reduce.setBindGroup(0,roadInput)
          reduce.dispatchWorkgroups(64,64)
          reduce.end()
        }
      }
    }
    const castingSteam=arcs.atmosphere(air.discharge(c,time,camera.matrix,sun,controls.steam)) // night-steam: level
    eye.prepare(camera.matrix,1,W,H)
    if(c.y<16.){
      const pass=cmd.beginRenderPass({label:'Raindrop pressure',
        colorAttachments:[{view:wake.rain,loadOp:'clear',storeOp:'store'}],...timers.mark('Rain impact')})
      pass.setPipeline(rings);pass.setBindGroup(0,eye.header);pass.setBindGroup(1,impactCover)
      pass.setIndexBuffer(corners,'uint16')
      pass.drawIndexed(6,160*160)
      pass.end()
      info.draws++;info.triangles+=2*160*160
    }
    air.integrate(cmd,eye,timers,castingSteam||frame[bookingBase+2]*frame[arcBase]>0) // night-steam: or smoke
    const budget=detailTolerance(controls.quality)/focal
    const primary=collect(scene.objects,camera.matrix,night,false,false,true,false,budget)
    aperture.front(cmd,eye,camera,primary)
    const pools=dock&&c.y>dock.level?retainVisible(dock.visible(scene.basins,camera.matrix,night),c,dock.level,primary,camera.matrix,focal):null
    const front=begin('Opaque city',[image.interior,image.velocity,image.rising,image.cordage],clearDepth(image.depth,0))
    front.setBindGroup(0,eye.header);front.setBindGroup(1,sunlight);front.setBindGroup(2,weathered)
    drawCity(front,cityPass,camera.matrix,false,primary,aperture.opaque)
    drawBird(front)
    if(pools?.length)drawCity(front,dockDepth,camera.matrix,false,pools)
    front.end()
    const gas=begin('Light on settled stone',[image.color])
    gas.setPipeline(gasPass)
    gas.setBindGroup(0,eye.header);gas.setBindGroup(1,sunlight);gas.setBindGroup(2,sources)
    gas.draw(3)
    gas.end()
    // Only one mirror texture is resident. Render and consume the tide
    // before reusing its storage for the surface above the lock gates.
    // Distinct uniforms and indirect lists preserve both projections in
    // this single WebGPU submission, even when both levels are in frame.
    function renderMirror(clip,source,lens,control,level){
      // Reflections use a wider projection, a smaller render target,
      // and the water's optical footprint. Measure the projected level
      // in texels of the image that will actually reach the river.
      // From over the roofs the river is a strip half a mile off and shows the city only as broken glints. A coarser city
      // makes the same glints, and drawing it finely cost a third of the frame at its slowest moments.
      const aloft=max(0,min(1,(c.y-22)/20))
      const tolerance=budget*1.207*H/image.mirror.height*(1.52+4.6*aloft)
      const list=collect(scene.objects,clip,night,false,false,true,false,tolerance,acrossWater(c),9*aloft/focal)
      control.classify(cmd,source.header,list)
      lens.prepare(clip,2,image.mirror.width,image.mirror.height,level)
      const r=begin(level?'Dock reflection':'Reflection',[image.mirror],clearDepth(image.reflectedDepth,0))
      control.limit(r,lens.header)
      r.setBindGroup(0,lens.header);r.setBindGroup(1,sunlight);r.setBindGroup(2,weathered)
      drawCity(r,mirrorPass,clip,false,list,control.args)
      if(scene.player.mirrorVisible(clip,bones))drawBird(r,true)
      r.setPipeline(skyRef);r.draw(3);r.end()
      translucent(cmd,clip,true,lens,acrossWater(c))
      air.draw(cmd,lens,sunlight,image,timers,true)
      for(const {view,coarse} of levels){
        const pass=cmd.beginRenderPass({label:'River footprint',colorAttachments:[{view,loadOp:'clear',storeOp:'store'}]})
        pass.setPipeline(pyramid);pass.setBindGroup(0,coarse);pass.draw(3);pass.end()
      }
    }
    function surfacePass(label,lens){
      const pass=cmd.beginRenderPass({label,...timers.mark(label),
        colorAttachments:[image.color,image.velocity].map(t=>({view:t.createView(),loadOp:'load',storeOp:'store'})),
        depthStencilAttachment:{view:image.depth.createView(),depthLoadOp:'load',depthStoreOp:'store'}})
      pass.setBindGroup(0,lens.header);pass.setBindGroup(1,sunlight);pass.setBindGroup(2,mirrorGroup)
      return pass
    }
    renderMirror(mirrorVP,eye,lakeEye,aperture,0)
    wake.finish(cmd,timers,time,aperture.field)
    const worldPass=surfacePass('River and sky',eye)
    worldPass.setPipeline(waterPass);worldPass.draw(6,512)
    worldPass.setPipeline(skybox);worldPass.draw(3)
    worldPass.end()
    info.basinCount=pools?.length||0
    info.pound=false
    if(pools?.length){
      info.pound=true
      const raised=raiseMirror(dock.mirrorVP,mirrorVP,dock.level)
      frame.set(raised,112)
      dock.eye.prepare(camera.matrix,1,W,H,dock.level)
      renderMirror(raised,dock.eye,dock.reflected,aperture.pound,dock.level)
      const surface=surfacePass('Retained dock water',dock.eye)
      drawCity(surface,dockLight,camera.matrix,false,pools)
      surface.end()
    }
    // Reuse the finished river pyramid, starting at half resolution.
    // The kerb, passer-by and illuminated glass must be reflected even
    // when the source has just moved off the top of the direct view.
    const road=controls.quality>0&&controls.debug===0?grade(c,camera.matrix,city.land):null
    info.streetMirror=road?.bank[3]||0
    if(road){
      const w=image.streetDepth.width,h=image.streetDepth.height
      frame.set(road.clip,112)
      belowStreet.prepare(road.clip,2,w,h,0,road)
      pavement.prepare(camera.matrix,1,W,H,0,road)
      const list=collect(scene.objects,road.clip,night,false,false,true,false,budget*H/h*1.67)
      const nearby=list.filter(b=>b.d<112&&!b.o.name.startsWith('grade.'))
      const visible=wetStreet.classify(cmd,pavement.header,nearby)
      const pass=cmd.beginRenderPass({label:'Street reflection',...timers.mark('Street reflection'),
        colorAttachments:[{view:levels[0].view,loadOp:'clear',storeOp:'store'}],
        depthStencilAttachment:clearDepth(image.streetDepth,0)})
      pass.setBindGroup(0,belowStreet.header);pass.setBindGroup(1,sunlight);pass.setBindGroup(2,weathered)
      drawCity(pass,mirrorPass,road.clip,false,nearby,visible,4)
      if(scene.player.mirrorVisible(road.clip,bones))drawBird(pass,true)
      pass.setPipeline(skyRef);pass.draw(3)
      const glass=collect(scene.glass,road.clip,night,true).filter(b=>b.d<112)
      if(glass.length)drawCity(pass,panesInRiver,road.clip,false,glass)
      pass.end()
      for(let j=1;j<levels.length;j++){
        const {view,coarse}=levels[j]
        const blur=cmd.beginRenderPass({label:'Cartway footprint',colorAttachments:[{view,loadOp:'clear',storeOp:'store'}]})
        blur.setPipeline(pyramid);blur.setBindGroup(0,coarse);blur.draw(3);blur.end()
      }
    }
    translucent(cmd,camera.matrix)
    function fullscreen(label,dest,program,input,lens=eye){
      const pass=begin(label,[dest])
      pass.setPipeline(program);pass.setBindGroup(0,lens.header);pass.setBindGroup(1,input);pass.draw(3);pass.end()
    }
    air.draw(cmd,eye,sunlight,image,timers,false,frame[bookingBase+2]*frame[arcBase]) // night-steam
    fullscreen('Contact visibility',image.ambient,aoPass,contacts)
    fullscreen('Reconstruction',index?image.t1:image.t0,resolvePass,inputs[index],road?pavement:eye)
    // Cord coverage has now been resolved. Reuse its RGBA16F storage
    // for the shutter integral, leaving no drop in the next frame's
    // temporal history. The normal reversed depth hides occluded drops.
    {
      const pass=cmd.beginRenderPass({label:'Rain exposure',colorAttachments:[clear(image.cordage)],
        depthStencilAttachment:{view:image.depth.createView(),depthReadOnly:true},...timers.mark('Rain exposure')})
      pass.setPipeline(shower)
      pass.setBindGroup(0,eye.header);pass.setBindGroup(1,sunlight)
      pass.setBindGroup(2,cordGroup)
      const cellsInView=visibleDrops(camera,time)
      const drops=cellsInView.length
      gpu.write(exposureCells,cellsInView)
      pass.setVertexBuffer(0,exposureCells)
      pass.setIndexBuffer(corners,'uint16')
      pass.drawIndexed(6,drops)
      const wet=scene.runoff.collect(c)
      if(wet.length){
        gpu.write(lips,wet)
        pass.setPipeline(release)
        pass.setVertexBuffer(0,lips)
        pass.draw(36,wet.length/8)
        info.draws++;info.triangles+=12*(wet.length/8)
      }
      const sources=spray.collect(c,time)
      if(sources.length){
        const count=sources.length/sprayFloats
        gpu.write(crests,sources)
        pass.setPipeline(spume)
        pass.setVertexBuffer(0,crests)
        pass.draw(sprayCount*6,count)
        info.draws++;info.triangles+=2*sprayCount*count
      }
      pass.end()
      info.draws++;info.triangles+=2*drops
    }
    const emulsion=bloom[index]
    for(let i=0;i<(night&&settle?widths.length:emulsion.length);i++){
      const {view,coarse,area}=emulsion[i]
      const pass=cmd.beginRenderPass({label:'Emulsion',colorAttachments:[{view,loadOp:'clear',storeOp:'store'}]})
      pass.setPipeline(night&&area?integrate:pyramid);pass.setBindGroup(0,night&&area?area:coarse);pass.draw(3);pass.end()
    }
    if(night)for(const {view,bind} of scattering){
      const pass=cmd.beginRenderPass({label:'Lens spread',colorAttachments:[{view,loadOp:'clear',storeOp:'store'}]})
      pass.setPipeline(settle);pass.setBindGroup(0,bind);pass.draw(3);pass.end()
    }
    fullscreen('Print',gpu.context.getCurrentTexture(),filmPass,displays[index])
    index=1-index
    options.after?.(cmd,gpu.context.getCurrentTexture())
    timers.resolve(cmd);device.queue.submit([cmd.finish()]);timers.read()
    opal?.submitted()
    mat4.copy(previous,camera.matrix)
    first=false;info.frames=seq
  }
  return {render,resetHistory(){
    history=0
  },quality(n){controls.quality=n;resize()},controls,info,
    aperture,views:{eye,lakeEye,shadows,airProbeSource,get columns(){return meterField}},get image(){return image}}
}
