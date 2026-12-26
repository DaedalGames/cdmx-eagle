import {writeJitter} from '../../native/jitter.js'
import {canalSet} from './rio.js'
import {castSun,vesproLight} from './rio-chart.js'
import {glassworks} from './glass.js'
import {skySurvey} from '../../native/sky-cache.js'
import {waterContact} from '../../native/water-contact.js'
import {lakeSpectrum} from './lake-spectrum.js'
import {windAndDepth} from './lee.js'
import {sunReturn} from '../../native/sun-return.js'
import {convection} from '../../native/convection.js'
import {climate} from './climate.js'
import {bendHistory} from '../../native/boughs.js'
import quillCode from '../../native/shaders/ruffle.wgsl?raw'
import recoveryCode from '../../native/shaders/recovery.wgsl?raw'
import {smooth} from '../../native/math.js'
import clothCode from '../../native/shaders/fabric.wgsl?raw'
import buoyancy from '../../native/shaders/buoyancy.wgsl?raw'
import {waterline} from './swell.js'
import likenessCode from '../../native/shaders/likeness.wgsl?raw'
import {wetting} from '../../native/dew.js'
import {refocus} from './refocus.js'
import depthFieldCode from '../../native/shaders/depth-field.wgsl?raw'
import {waterMask} from '../../native/water-mask.js'
import {patina} from './traces.js'
import {footlights} from './grounding.js'
import {transport,boundaries} from './transport.js'
import {incident,compass,sunlight} from './surface-light.js'
import pathCode from '../../native/shaders/surface-light.wgsl?raw'
import compassCode from '../../native/shaders/compass.wgsl?raw'
import {gravityWaves} from './wakes.js'
import {bladeContact} from '../../native/blade.js'
import {canal,canalWGSL} from './canal.js'
import {bathymetry} from './bathymetry.js'
import {mat4,vec3} from 'gl-matrix'
import {attributes,solarProjection} from '../../native/optics.js'
import {profiler} from '../../native/device.js'
import {indirect, EYE,MIRROR,WORLD,DISTRICT,NEAR,PLUME,ROOFS,HIGHLANDS} from './scene.js'
import {splitLight} from '../../native/split-light.js'
import splitCode from './shaders/split-light.wgsl?raw'
import {visibilityBuffer} from '../../native/visibility-buffer.js'
import visibilityCode from '../../native/shaders/visibility-buffer.wgsl?raw'
import cullCode from './shaders/cull.wgsl?raw'
import boatCode from '../../native/shaders/oar.wgsl?raw'
import flowCode from '../../native/shaders/passers.wgsl?raw'
import actorCode from './shaders/actors.wgsl?raw'
import {dust} from '../../native/footdust.js'
import kitchenCode from '../../native/shaders/cooking.wgsl?raw'
import {millCode} from '../../native/ranges.js'
import tradeCode from '../../native/shaders/trade.wgsl?raw'
import frameHeader from './shaders/frame.wgsl?raw'
import skyIrradiance from '../../native/shaders/skydome.wgsl?raw'
import dyersCode from '../../native/shaders/dyers.wgsl?raw'
import rigCode from './shaders/rig.wgsl?raw'
import featherCode from './shaders/feather.wgsl?raw'
import relayCode from '../../native/shaders/relay.wgsl?raw'
import sunlightSource from './shaders/light.wgsl?raw'
import reflectance from '../../native/shaders/reflectance.wgsl?raw'
import dielectric from '../../native/shaders/dielectric.wgsl?raw'
import {lampMetres} from './candles.js'
const sunlightCode='const lampMetres='+lampMetres.toFixed(1)+';\n'+reflectance+dielectric+sunlightSource
import highlandCode from './shaders/uplands.wgsl?raw'
import terradoCode from './shaders/terrado.wgsl?raw'
import pavingCode from './shaders/lajas.wgsl?raw'
import clipping from '../../native/shaders/clipped.wgsl?raw'
import alphaCode from './shaders/coverage.wgsl?raw'
import baseColor from './shaders/world.wgsl?raw'
import citySurface from './shaders/city-material.wgsl?raw'
import cityFit from './shaders/city-fit.wgsl?raw'
const glassCode='const venetianGlass='+(venetian?'true':'false')+';\n'+'const venetianPalette='+(new URLSearchParams(globalThis.location?.search||'').get('palette')==='off'?'false':'true')+';\n'
const colorCode=baseColor.replace('fn shade(',glassCode+citySurface+'\nfn shade(')
import portableCode from './shaders/portable.wgsl?raw'
import {surfaceChoice,launchSurfaces} from '../../native/surface-launch.js'
import skyCode from '../../native/shaders/skylight.wgsl?raw'
import lakeOptics from './shaders/lake-optics.wgsl?raw'
import currentCode from './shaders/mill-current.wgsl?raw'
import waterCode from './shaders/water.wgsl?raw'
import rioWaves from './shaders/rio-water.wgsl?raw'
import grandWaves from './shaders/grand-water.wgsl?raw'
import immersionBase from './shaders/immersion.wgsl?raw'
import {venetian} from './edition.js'
const immersionCode='const tidalRiver='+(venetian?'false':'true')+';\n'+immersionBase
import bedCode from '../../native/shaders/lake-floor.wgsl?raw'
import shoalCode from '../../native/shaders/lake-life.wgsl?raw'
import fishCode from '../../native/shaders/silversides.wgsl?raw'
import {silverFish,shoalLayout} from './silversides.js'
import {atmosphere,lamps} from './weather.js'
import {cameraSpray} from '../../native/bow-spray.js'
import {cinema} from '../../native/composite.js'
import {lagoonLight} from './lagoon-light.js'
import {lakeReflection} from '../../native/lake-filter.js'
import {driftingLeaves,surfaceLitterCode} from '../../native/drifting-leaves.js'

import {sunBank} from './sun-bank.js'
const sun=sunlight(globalThis.location?.search)
// The water and cloud passes cannot see buildings from their inside.
// Keep their original uniform prefix, as in the depth-only passes.
const frameCode='const lagoonEdition='+(venetian?'true':'false')+';\n'+frameHeader+skyIrradiance
const {max,min,round,abs}=Math
const quad={vertex:'full'}
const depthFormat='depth32float'
const writing={format:depthFormat,depthWriteEnabled:true,depthCompare:'less'}
const reversed={...writing,depthCompare:'greater'}
const background={...reversed,depthWriteEnabled:false,depthCompare:'greater-equal'}
const hdr={format:'rgba16float'},vectors={format:'rgba16float'}
const clear=texture=>({view:texture.createView({mipLevelCount:1}),loadOp:'clear',storeOp:'store'})
const clearDepth=(texture,depthClearValue=1)=>({view:texture instanceof GPUTexture?texture.createView():texture,depthClearValue,depthLoadOp:'clear',depthStoreOp:'store'})
const wetSun=vec3.fromValues(.75019*sun[0],Math.sqrt(1-.75019**2*(1-sun[1]**2)),.75019*sun[2])
function sunClip(center,half,range,pixels,light=sun){
  return solarProjection(center,half,range,pixels,light)
}

// Generate identical modules for play and offline validation. Both
// resource limits can be compiled without building the city.
function surfacePrograms(lightCode,wetLight,compact,clip,late=false,materials='full'){
  // In the compact layout only hull wetness moves to vertex frequency.
  // All lake pixels still trace the same moving wave field.
  const meniscus=compact?
    'fn hullEdge(v:Placed)->f32{return waves(v.p.xz,distance(f.eye.xyz,v.p)).z;} fn hullLine(v:VS,d:f32)->f32{return v.rim.x;}' :
    'fn hullEdge(v:Placed)->f32{return 0.;} fn hullLine(v:VS,d:f32)->f32{return waves(v.p.xz,d).z;}'
  const rig=likenessCode+dyersCode+rigCode+cityFit+meniscus
  const shared=frameCode+canalWGSL+rig+lightCode+featherCode+highlandCode+pavingCode+terradoCode+alphaCode+immersionCode
  function materialCode(masked){
    if(materials==='split')return colorCode+splitCode
    if(materials!=='portable')return colorCode
    const start=colorCode.indexOf('fn shade('),end=colorCode.indexOf('struct Film {',start)
    if(start<0||end<start)throw Error('Missing material fragment boundary')
    const cover='fn portableCoverage(v:VS){'+(masked?'checkCoverage(v);':'')+'}\n'
    return colorCode.slice(0,start)+cover+portableCode+'\n'+colorCode.slice(end)
  }
  const prefix=materials==='portable'?'Portable · ':materials==='split'?'Split · ':''
  const modules=[
    [prefix+'Direct radiance, shadows and poses',shared+relayCode+'fn rejectPixel(a:bool){ if(a){discard;} }\n'+materialCode(true)],
    [prefix+'Opaque city',(clip?'enable clip_distances;\n':'')+shared+'fn rejectPixel(a:bool){}\n'+materialCode(false)+(clip?clipping:'')+(late?visibilityCode:'')],
    ['Sky visibility',frameCode+skyCode],
    ['Lake',frameCode+wetLight+canalWGSL+immersionCode+lakeOptics+rioWaves+grandWaves+(venetian?'fn raceFacet(w:vec4f,q:vec2f,d:f32,dx:vec2f,dy:vec2f)->vec4f{return w;}':currentCode)+waterCode+bedCode+shoalCode+fishCode+surfaceLitterCode(venetian?1:2)]
  ]
  return {rig,modules}
}

// Each canal has independent measured UVs and Cycles light charts.
// They share a camera layout with the rest of the city, but do not
// need to wait for the general material atlas, wakes or reflections.
export async function canalBanks(gpu,city){
  const {device,layout}=gpu
  const V=GPUShaderStage.VERTEX,F=GPUShaderStage.FRAGMENT,C=GPUShaderStage.COMPUTE
  const vf=V|F
  const array={viewDimension:'2d-array'}
  // Limit visibility to the stages that actually sample each resource.
  // Portable WebGPU guarantees 16 fragment textures. The water pipeline
  // spends four of those slots on reflected and transmitted colour/depth.
  const compact=device.limits.maxSampledTexturesPerShaderStage<20
  // hullLine -> waves -> pierWave reads the first mip of the
  // coast atlas (10). Give it the same stage visibility as the other
  // wave fields. Compact devices evaluate the whole chain in the vertex
  // shader, so the opaque fragment count still fits sixteen slots.
  const waveStage=compact?V:vf
  const frameSlots=[[vf|C,'uniform'],[F,'float',array],[F,'float',array],[F,'filtering'],[F|C,'float'],[vf|C,'filtering'],
    [vf,'uniform'],[waveStage,'float'],[waveStage,'float'],[vf,'filtering'],[waveStage,'float'],[waveStage,'float'],[F,'read-only-storage']]
  const globals=layout('Camera, time and art',frameSlots)
  const waterFrame=layout('Lake camera',frameSlots.map((entry,i)=>i===1||i===2?null:[4,7,8,10,11].includes(i)?[vf|C,'float']:[6,9].includes(i)?[vf|C,entry[1]]:entry))
  const painted=await canalSet(gpu,globals,frameCode,city)
  return {compact,frameSlots,globals,waterFrame,painted}
}

export async function renderer(gpu,scene,maps,camera,eagle,city,banks,loading=()=>{}){
  const {device,tex,buffer,layout,pipelineLayout,group,shader,info}=gpu
  const {roomCode,openRoomCode,chartFloats,writeCharts}=city.level.radiance
  const wetLight=boundaries+pathCode+compassCode+openRoomCode+sunlightCode
  const lightCode=boundaries+pathCode+compassCode+roomCode+sunlightCode
  const timers=profiler(gpu)
  const [radiance,lakeField,gravity]=await Promise.all([
    lakeReflection(gpu,maps.filter),
    canal(gpu,eagle,city,scene.pack.models.wings.tips,sun[1]),
    gravityWaves(gpu,city.boats)
  ])
  const shore=bathymetry(gpu,city)
  const surface={...waterline(gpu,lakeField.water,gravity,shore),buoyancy}
  loading('Stirring the crowds',.8)
  const draws=await indirect(gpu,scene,cullCode,boatCode+likenessCode+actorCode+recoveryCode+tradeCode+millCode+kitchenCode,depthFieldCode,city.occluders,flowCode,surface,clothCode,quillCode)
  const {compact,frameSlots,globals,waterFrame,painted}=banks
  const V=GPUShaderStage.VERTEX,F=GPUShaderStage.FRAGMENT,C=GPUShaderStage.COMPUTE
  const array={viewDimension:'2d-array'}
  const field=[F,'float',{viewDimension:'3d'}]
  const sunSlots=[[F,'depth',array],[F,'depth'],[F,'depth'],[F,'depth'],[F,'comparison'],null,[F,'float'],[F,'filtering'],
    field,field,field,[F,'read-only-storage'],field,[F,'float'],[F,'float'],[F,'read-only-storage'],[F,'depth'],field,[F,'read-only-storage']]
  const direct=slots=>slots.map((entry,i)=>i<8||i===12||i===16?entry:null)
  const lakeLight=layout('Sun and sky visibility',direct(sunSlots))
  const light=layout('Sun, sky and indirect radiance',sunSlots)
  info.hullSamples=compact?'vertex':'fragment'
  const lake=layout('Planar reflection',[[F,'float'],[F,'depth'],[F,'float'],[F,'depth']])
  const skyLayout=layout('Horizon integration',[[C,'depth'],[C,'depth'],[C,'write-only',{format:'rgba16float'}]])
  const clip=device.features.has('clip-distances')
  const late=info.lighting==='late'?visibilityBuffer(gpu,globals,draws.materials,light):null
  const query=globalThis.location?.search
  const choice=surfaceChoice(info,query)
  const selectSplit=new URLSearchParams(query).get('materials')==='split'
  const initial=late?(choice==='portable'?choice:'full'):selectSplit?'split':choice
  // Reuse the district surface slot. The split pass already finished
  // evaluating that texture before it needs the incident-light chart.
  const cityOnly=slots=>slots.map((entry,i)=>i===14?null:entry)
  const solved=initial==='split'?layout('Light after materials',cityOnly(sunSlots)):null
  const stack=solved?splitLight(gpu,frameSlots,globals,draws.materials,solved,lakeLight):null
  info.materials=initial
  const {rig,modules}=surfacePrograms(lightCode,wetLight,compact,clip,!!late,initial)
  const [world,solid,sky,water]=await Promise.all(modules.map(([name,source])=>shader(name,source)))
  const depthLayout=pipelineLayout(globals,draws.materials)
  loading('Casting light and shadow',.853)
  const surfaceLayout=pipelineLayout(globals,draws.materials,light)
  const lakeLayout=pipelineLayout(waterFrame,draws.materials,lakeLight,lake)
  const skyboxLayout=pipelineLayout(globals)
  function pipeline(label,module,layout,vertex,entryPoint,targets,depthStencil,buffers){
    return device.createRenderPipelineAsync({label,layout,vertex:{module,entryPoint:vertex,buffers},fragment:{module,entryPoint,targets},
      primitive:{topology:'triangle-list',cullMode:'none'},depthStencil})
      .catch(cause=>{
        const failure=Error(label+' · '+cause.message,{cause})
        failure.reason=cause.reason
        throw failure
      })
  }
  const slope={...writing,depthBias:1,depthBiasSlopeScale:1.11,depthBiasClamp:.00063}
  const reflectedSun=new URLSearchParams(globalThis.location?.search).get('relay')!=='0'
  const fluxTargets=[{format:'r32uint'}]
  const directTargets=[hdr,vectors,{format:'rg32uint'},{format:'rg32uint'}]
  const reflectedTargets=[hdr]
  const lit={...reversed,depthWriteEnabled:false,depthCompare:'always'}
  const equal={...reversed,depthCompare:'equal',depthWriteEnabled:false}
  const surfaces=launchSurfaces(info,async materials=>{
    let city=world,stone=solid
    if(materials!==initial){
      loading('Refining the daylight',.87)
      const retry=surfacePrograms(lightCode,wetLight,compact,clip,!!late,materials).modules.slice(0,2)
      const pair=await Promise.all(retry.map(([name,source])=>shader(name,source)))
      city=pair[0];stone=pair[1]
    }
    const layered=materials==='split'
    const opaqueTargets=layered?stack.targets:late?.targets??directTargets
    const mirrorTargets=layered?stack.targets:late?.targets??reflectedTargets
    const selected=(label,vertex,opaque,entry,targets,depth=reversed)=>pipeline(label,late||opaque?stone:city,surfaceLayout,vertex,
      late?opaque?'recordSurface':'recordStrands':layered?'atlasPaint':entry,targets,depth,attributes)
    const cover=(label,targets)=>!late&&pipeline(label,stone,surfaceLayout,'vertex','fibreTest',
      targets.map(t=>({...t,writeMask:0})),reversed,attributes)
    const resolve=(entry,targets,hills=false)=>layered&&pipeline(entry,stone,hills?stack.highland:stack.config,'full',entry,targets,lit)
    const citySurface=selected('Sunlit city','vertex',false,'opaque',opaqueTargets)
    const strands=!late&&selected('Visible fibres','vertex',true,'opaque',opaqueTargets,equal)
    const stencil=cover('Fibre coverage',opaqueTargets)
    return {
      'Opaque city':selected('Opaque city','vertex',true,'opaque',opaqueTargets),
      'Opaque reflections':clip&&selected('Opaque reflections','clipToLake',true,'reflected',mirrorTargets),
      'Sunlit city':citySurface,
      'City mirror':layered?citySurface:selected('City mirror','vertex',false,'reflected',mirrorTargets),
      'Visible fibres':strands,
      'Sunlit fibre reflections':layered?strands:!late&&selected('Sunlit fibre reflections','vertex',true,'reflected',mirrorTargets,equal),
      'Fibre coverage':stencil,
      'Reflected fibre coverage':layered?stencil:cover('Reflected fibre coverage',mirrorTargets),
      'Resolve city':late&&pipeline('Resolve city',stone,late.config,'full','lightSurface',directTargets,lit),
      'Resolve mirror':late&&pipeline('Resolve mirror',stone,late.config,'full','lightReflection',reflectedTargets,lit),
      'Town light':resolve('lightTown',directTargets),
      'Wing light':resolve('lightWing',directTargets),
      'Highland light':resolve('lightHills',directTargets,true),
      'Town reflection':resolve('mirrorTown',reflectedTargets),
      'Wing reflection':resolve('mirrorWing',reflectedTargets),
      'Highland reflection':resolve('mirrorHills',reflectedTargets,true)
    }
  })
  const [[earlyMain,earlyMirror,main,mirror,edgeLighting,lakeLighting,edgeMask,lakeMask,wideEye,wideMirror,...solvers],solidFlux,maskedFlux,earlyDepth,shadow,terrain,skybox,skyRef,waterPass,composite,air,fieldGI,grounding,streets,bounce,bedPass]=await Promise.all([
    surfaces,
    reflectedSun?pipeline('Diffuse reflectors',world,depthLayout,'sunlightVertex','sunSolid',fluxTargets,slope,attributes):null,
    reflectedSun?pipeline('Perforated reflectors',world,depthLayout,'sunlightVertex','sunCutout',fluxTargets,slope,attributes):null,
    device.createRenderPipelineAsync({label:'Solid depth',layout:depthLayout,
      vertex:{module:solid,entryPoint:'depthOnly',buffers:attributes},depthStencil:slope}),
    pipeline('Shadow casting',world,depthLayout,'shadowVertex','shadowDepth',[],slope,attributes),
    pipeline('Height cache',world,depthLayout,'shadowVertex','shadowDepth',[],writing,attributes),
    pipeline('Sky',world,skyboxLayout,'full','sky',[hdr,vectors],background),
    pipeline('Mirrored sky',world,skyboxLayout,'full','mirrorSky',[hdr],background),
    pipeline('Tidal water',water,lakeLayout,'lakeVertex','lake',[hdr,vectors],reversed),
    cinema(gpu,globals,frameCode,pipeline,timers,{city,maps},lagoonLight),
    atmosphere(gpu,globals,lakeLight,frameCode,wetLight,pipeline,reversed,city),
    transport(gpu,globals,draws.materials,attributes,frameCode+canalWGSL,rig),
    footlights(gpu,globals,frameCode,draws.cast,scene),
    patina(gpu,city,scene),
    device.createComputePipelineAsync({label:'Static sky + bounce',layout:pipelineLayout(globals,skyLayout),compute:{module:sky,entryPoint:'integrate'}}),
    pipeline('Lake bed',water,lakeLayout,'full','floorOfLake',[hdr,vectors],reversed)
  ])
  const split=info.materials==='split'?stack:null
  const stages=split??late
  const opaqueTargets=stages?.targets??directTargets
  const mirrorTargets=stages?.targets??reflectedTargets
  const gradeMain=split?solvers.slice(0,3):wideEye
  const gradeMirror=split?solvers.slice(3):wideMirror
  if(split)info.lighting='split'
  const mix={operation:'add',srcFactor:'src-alpha',dstFactor:'one-minus-src-alpha'}
  const hazeColour={color:mix,alpha:{operation:'add',srcFactor:'zero',dstFactor:'one'}}
  const hazeVector={color:mix,alpha:{operation:'max',srcFactor:'one',dstFactor:'one'}}
  const glazing=await glassworks(gpu,city,frameCode,globals,pipeline,
    [{...hdr,blend:hazeColour},{...vectors,blend:hazeVector}],{...reversed,depthWriteEnabled:false})
  const fish=silverFish(gpu,city,eagle)
  const litter=await driftingLeaves(gpu,water,waterFrame,lakeLayout,pipeline,[hdr,vectors],reversed,
    pipelineLayout(waterFrame,draws.materials,lakeLight),stages?mirrorTargets:null)
  const [waterGarden,schools,flotsam]=await Promise.all([
    pipeline('Submerged roots',water,lakeLayout,'macrophyte','stipule',[hdr,vectors],reversed),
    pipeline('Canal silversides',water,lakeLayout,'shoalVertex','silverScale',[hdr,vectors],reversed,shoalLayout),
    pipeline('Waterborne flecks',water,lakeLayout,'marineSnow','fleck',
      [{...hdr,blend:hazeColour},{...vectors,blend:hazeVector}],{...reversed,depthWriteEnabled:false})
  ])
  const leaves=[]
  for(let j=0;j<12;j++)for(let k=0;k<7;k++){
    const n=j*16+k*2
    leaves.push(n,n+1,n+2,n+1,n+3,n+2)
  }
  const ribbon=buffer('Tapering ribbons',new Uint16Array(leaves),GPUBufferUsage.INDEX)
  const primaryPeel=[edgeMask,edgeLighting],secondaryPeel=[lakeMask,lakeLighting]
  loading('Casting light and shadow',.93)
  const contact=await bladeContact(gpu,lakeField.water,draws.cast.bones,air,surface)
  const dew=await wetting(gpu,draws.quills,surface,air,contact.cursor,scene.pack.models.wings)
  const pavement=await dust(gpu,draws.cast,scene.company,air)
  air.dustCursor=pavement.cursor
  // Visibility settings reproduce the independent comparison stages.
  // 1 uses the camera hulls, 2 adds lake coverage, 3 the crossing depth,
  // 4 the mirror hulls and 5 the dry depth mask. In 6 the last two
  // are reserved for higher viewpoints where they can reject more city.
  // Fibre mode 1 splits the closest hair, straw and flight feathers, 2
  // also splits vegetation. The latter costs more on the canal.
  const controls={soot:1,thermals:1,airWork:Number(new URLSearchParams(query).get('airwork')??2),districtAir:sun[1]>.6?.738:.612,skyCache:new URLSearchParams(query).get('skycache')==='off'?0:1,exposure:1.07,direct:1.146,indirect:1.027,quality:1,actors:.792,pose:1,receivers:1,bundles:1,early:2,visibility:6,casters:1,plume:2,fibres:1,reflectedFibres:1,wear:1,aa:1,contact:2.069,sharpness:.213,shutter:.078,glow:.027,meter:.836,vignette:.486,grounding:1,
    gi:1,sky:.974,bounce:1.367,bias:1,penumbra:1.281,foreground:1,decorrelate:1,garments:1,shafts:1,aerosol:.614,grade:.556,
    ripples:.893,reedWater:1.556,reflectivity:1,fetch:1,refraction:1,wetStone:1,rebound:1.4,skylake:1.58,mist:1,horizon:1,fog:0,solar:1,panorama:1,
    localLight:1,returnLight:.677,thinness:1.061,visualize:0,contactRay:1,skin:1,cloth:1,shape:1,lamps:1,embers:1,inner:1,showInner:0,templeGI:1,marketGI:1,northGI:1,wakes:1.358,swirl:.518,paving:1,depthCuts:1,sediment:1,waterWear:1}
  Object.assign(controls,{floating:1,barbs:1,gloss:1.254,passage:1.918,billow:1})
  Object.assign(controls,{grade:4,glow:.036,exposure:1.144,sharpness:.194,shutter:.183,sky:.958,bounce:1.274})
  if(sun[1]>.6)Object.assign(controls,{mist:.762,aerosol:.459,sky:1.043,bounce:1.321})
  Object.assign(controls,sun[1]>.6?{direct:2.281,indirect:1.107,exposure:.523,penumbra:1.39,glow:.054}:
    {direct:1.801,indirect:1.143,exposure:sun[1]>.26?.751:.879,penumbra:1.29,glow:.051,
     aerosol:.526,sky:1.093,bounce:1.39})
  if(venetian&&vesproLight(sun)){
    Object.assign(controls,{direct:1.623,indirect:1.116,exposure:.684,penumbra:1.284,
      glow:.061,mist:.919,aerosol:.593,sky:1.043,bounce:1.309})
  }
  // Venice playable look (17 Dec): the film's verified low-sun stock as game defaults.
  // ?look=base restores the previous defaults for A/B. Cinematic-only shutter stays at the game value.
  const lookQuery=new URLSearchParams(globalThis.location?.search||'').get('look')
  if(lookQuery!=='base')Object.assign(controls,{exposure:.74,meter:.675,direct:2.6,indirect:.75,penumbra:1.29,
    sky:.6,bounce:3.6,mist:1.15,aerosol:.62,glow:.048,fog:.7,ripples:.85,reflectivity:.993,solar:1.1,reedWater:1.086,
    rebound:1.3,districtAir:.7,wakes:1.463,swirl:.671,gloss:1.026,sharpness:.136,vignette:.532,plume:2,visibility:4})
  // Dev A/B: ?ctl=ripples:1.3,sky:.8 overrides individual controls.
  for(const kv of (new URLSearchParams(globalThis.location?.search||'').get('ctl')||'').split(',')){const [k,v]=kv.split(':');if(k&&k in controls&&isFinite(+v))controls[k]=+v}
  info.sun=Array.from(sun)
  const survey=skySurvey()
  const frame=new Float32Array(312)
  sunBank(frame,sun,venetian?'venice':'london')
  // Optional weather-front translation in metres (u,v), e.g. ?cloud=120,-80.
  const drift=new URLSearchParams(globalThis.location?.search||'').get('cloud')??(lookQuery==='base'?null:'150,-300')
  if(drift){const [du,dv]=drift.split(',').map(Number);if(Number.isFinite(du)&&Number.isFinite(dv)){frame[308]+=du;frame[309]+=dv}}
  const sprayContact=cameraSpray(info)
  const chambers=new Float32Array(chartFloats)
  const chartBuffer=buffer('Nearby buildings',chambers.byteLength,GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST)
  const sensor=info.display==='buffer'&&new URLSearchParams(location.search).get('sensor')==='linear'?{frame:new Float32Array(frame.length)}:null
  const rakingLight=sunClip([0,20,0],7340,9180,4096)
  frame.set(rakingLight,180)
  let foregroundBlend=0
  const previous=mat4.create(),mirrorVP=mat4.create()
  const reflection=mat4.fromScaling(mat4.create(),[1,-1,1])
  const cached=mat4.create()
  mat4.lookAt(cached,[0,112,0],[0,0,0],[0,0,-1])
  mat4.multiply(cached,mat4.orthoZO(mat4.create(),-768,768,-768,768,0,128),cached)
  const lights=[sunClip([0,12,0],782,1230,4096),null,null,null]
  // The two immutable 4096-square shadow maps share an array. Render
  // straight to its slices so no copy or duplicate atlas is needed.
  const fixed=tex('Banks and city shadows',4096,4096,depthFormat,0,2)
  function makeView(label,mask,pixels=0,slice=-1,skyCaster=null){
    const subset=draws.view(label,mask,skyCaster?.reach,skyCaster?.guard)
    const local=mask===NEAR&&pixels===2048||mask===DISTRICT
    const size=reflectedSun?pixels:1
    const flux=local?tex('Reflected sun',size,size,'r32uint',GPUTextureUsage.COPY_SRC):null
    const relay=local&&reflectedSun
    const uniform=buffer(label+' frame',frame.byteLength,GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST)
    const {grid,windView,wakeView,sampler}=lakeField.water
    const frameData=[uniform,maps.material,maps.physical,maps.trilinear,maps.sky,maps.skySampler,
      grid,windView,wakeView,sampler,shore,gravity.map,chartBuffer]
    const header=group(label,globals,frameData)
    const lakeHeader=mask===EYE?group('Lake camera',waterFrame,frameData.map((data,i)=>i===1||i===2?null:data)):null
    const depth=slice>=0?fixed.createView({dimension:'2d',baseArrayLayer:slice,arrayLayerCount:1}):
      pixels?tex(label,pixels,pixels,depthFormat):null
    const inv=mat4.create()
    function prepare(cmd,clip,bias=1,cut=10000){
      const eye=camera.position
      frame.set(clip,0);frame.set(mat4.invert(inv,clip),16)
      frame[129]=mask===MIRROR?-eye.y:eye.y
      frame[136]=mask===MIRROR?image.mirror.width:image.color.width
      frame[137]=mask===MIRROR?image.mirror.height:image.color.height
      frame[138]=mask
      gpu.write(uniform,frame)
      const coverage=mask===MIRROR&&eye.y<.24?0:controls.visibility===6&&eye.y<3.87?3:controls.visibility
      subset.classify(cmd,clip,eye,bias,cut,coverage,(pixels||frame[137])*controls.actors,controls.casters,controls.plume,controls.pose,
        controls.receivers&&mask===NEAR&&(pixels===2560||skyCaster)?camera.matrix:null,skyCaster?.axis??sun)
    }
    // Only the binding and indirect commands are invariant. Instance IDs,
    // shape counts, joint palettes, cascades and the frame block all change
    // between executions, without re-recording hundreds of JS calls.
    const peel=mask===EYE?primaryPeel:secondaryPeel
    let commands,sorted,grouped,strands,leaves
    const early=mask===EYE?earlyMain:mask===MIRROR?earlyMirror:relay?solidFlux:mask===NEAR?earlyDepth:null
    const colour=mask===EYE||mask===MIRROR
    const pipeline=mask===EYE?main:mask===MIRROR?mirror:mask===ROOFS?terrain:relay?maskedFlux:shadow
    function issue(pass,solids,divide,layer=0){
      if(!solids)pass.setPipeline(pipeline)
      pass.setBindGroup(0,header)
      if(colour)pass.setBindGroup(2,sunGroup)
      subset.draw(pass,solids,pipeline,divide,layer?peel:null,layer>1)
    }
    function bundleFor(solids,divide,layer=0){
      const colorFormats=(mask===EYE?opaqueTargets:mask===MIRROR?mirrorTargets:relay?fluxTargets:[]).map(t=>t.format)
      const bundle=device.createRenderBundleEncoder({label,colorFormats,depthStencilFormat:depthFormat})
      issue(bundle,solids,divide,layer)
      return [bundle.finish({label})]
    }
    function record(){
      commands=bundleFor()
      if(early){sorted=bundleFor(early);grouped=bundleFor(early,true)}
      if(colour&&early&&!late){strands=bundleFor(early,true,1);leaves=bundleFor(early,true,2)}
    }
    function draw(pass){
      const divide=controls.early>1
      const layer=divide&&early&&colour&&!late?(mask===EYE?controls.fibres:controls.reflectedFibres):0
      if(commands&&controls.bundles){
        const set=layer===2?leaves:layer===1?strands:divide?grouped:sorted
        pass.executeBundles(controls.early&&set?set:commands)
      }else issue(pass,controls.early&&early,divide,layer)
    }
    function cast(cmd,clip,bias=1,extent=0){
      prepare(cmd,clip,bias)
      const pass=cmd.beginRenderPass({label,colorAttachments:relay?[clear(flux)]:[],depthStencilAttachment:clearDepth(depth),...timers.mark(label)})
      if(extent)pass.setViewport(0,0,extent,extent,0,1)
      draw(pass)
      pass.end()
    }
    if(mask===NEAR&&pixels===2048&&painted){
      // Reuse the local cascade's posed vertices and visibility bins.
      // The live transport layer fits inside the existing 48 m cull.
      // Keep the sun azimuth of each scene in the original Blender file.
      const {depth,frame:live,size}=painted.travel
      const rows=[...frameData]
      rows[0]=live
      const liveHeader=group('Raking light · projection',globals,rows)
      const motions=subset.bins.filter(m=>m.behavior===1||m.behavior===8||m.behavior===9||
        m.name.startsWith('E/street/')||m.name.startsWith('E/launch/')||m.name.startsWith('Camera/')||m.name.startsWith('E/flight'))
      const bundle=device.createRenderBundleEncoder({label:'Moving cast',colorFormats:[],depthStencilFormat:depthFormat})
      bundle.setPipeline(shadow)
      bundle.setBindGroup(0,liveHeader)
      subset.draw(bundle,null,shadow,false,null,false,motions)
      const moving=bundle.finish()
      const values=new Float32Array(frame.length)
      painted.cast=(cmd,c,ahead)=>{
        const rialto=Math.hypot(c.x-4.445,c.z+13.245)<222
        if(!rialto&&Math.hypot(c.x+914.927,c.z-254.785)>222)return
        const axis=castSun(rialto,city.plan.andito)
        const centre=[c.x+ahead.x*10,Math.max(6,c.y+ahead.y*10),c.z+ahead.z*10]
        const projection=sunClip(centre,15.4,64,size,axis)
        values.set(frame);values.set(projection)
        values.set(mat4.invert(inv,projection),16)
        values.set(axis,132);values[138]=NEAR
        gpu.write(live,values)
        const pass=cmd.beginRenderPass({label:'Moving cast',colorAttachments:[],
          depthStencilAttachment:clearDepth(depth),...timers.mark('Moving cast')})
        pass.executeBundles([moving])
        pass.end()
      }
    }
    const lightingHeader=colour&&split?split.header(frameData):null
    return {subset,header,lightingHeader,lakeHeader,depth,flux,prepare,cast,record,draw}
  }
  const eye=makeView('Eye',EYE),lakeEye=makeView('Reflection',MIRROR)
  const [condition,marchSky,waveOptics,wet]=await Promise.all([
    climate(gpu,globals,frameCode,maps),
    convection(gpu,globals,frameCode,{maps},true),
    lakeSpectrum(gpu,globals,frameCode,maps),
    waterMask(gpu,frameCode,globals,eye.subset.blockers,mirrorTargets)
  ])
  const shadows=[makeView('Island',WORLD,4096,0),makeView('District',DISTRICT,3072),
    makeView('Local',NEAR,2048),makeView('Feather',PLUME,1024)]
  const waterlineView=makeView('Waterline',NEAR,1024)
  const [underHull,relayLight]=await Promise.all([
    waterContact(gpu,maps,waterlineView),sunReturn(gpu,globals,frameCode,maps,shadows)
  ])
  const fine=makeView('Foreground',NEAR,2560)
  // A large luminous patch high on the other side of the sky.
  // The solid angle of the actual buildings below it is resolved at
  // the eye. This view includes people, leaves and cloth in motion.
  const skyAxis=vec3.normalize(vec3.create(),[.571,1.,.444])
  // Exterior silhouette of the eye pyramid, swept up the sky axis.
  // The kernel spans at most 1.43*(1+1.27*.5*.36) metres plus one
  // depth texel. The taper allows a point .35 m behind that plane.
  // A 2.1 m guard encloses both. This view never lights the mirror.
  // Its farthest caster is within 104 m axially, 22 m on each side
  // and its origin within 23 m of the eye while the view is active.
  const softSky=makeView('Vault shadow',NEAR,1536,-1,{axis:skyAxis,reach:160,guard:2.1})
  const softProjection=buffer('Sky quadrature',64,GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST)
  const height=makeView('Rooflines',ROOFS,2048)
  const sierra=makeView('Valley relief',HIGHLANDS,4096,1)
  const occlusion=tex('Integrated irradiance',1536,1536,'rgba16float',GPUTextureUsage.STORAGE_BINDING)
  const irradiance=group('Sky input',skyLayout,[height.depth,shadows[0].depth,occlusion])
  const shadowSampler=device.createSampler({compare:'less-equal',minFilter:'linear',magFilter:'linear'})
  const caustic=await refocus(gpu,globals,frameCode,lakeField.water,shore,shadows,shadowSampler,gravity)
  const [basin,temple,market,north]=fieldGI.fields
  const lighting=[fixed,...shadows.slice(1).map(s=>s.depth),shadowSampler,null,occlusion,maps.filter,
    basin,temple,market,incident(gpu,scene.pack),caustic.field,shore,streets,lamps(gpu,city),fine.depth,north,compass(gpu,scene.pack)]
  const sunGroup=group('Direct and ambient',light,lighting)
  const solveGroup=split?group('Split incident lighting',solved,cityOnly(lighting)):sunGroup
  const waterLight=group('Lake atmosphere',lakeLight,direct(lighting))
  for(const view of [eye,lakeEye,shadows[1],shadows[2],shadows[3],fine,waterlineView,softSky])view.record()
  let first=true,seq=0,image=null,mirrorGroup,history=0,lastTime=-Infinity
  const resize=()=>{
    if(image)for(const target of Object.values(image))target.destroy()
    const w=gpu.canvas.width,h=gpu.canvas.height
    const q=controls.quality
    const scale=1 // exact film back, including supersampled plates
    const W=round(w*scale),H=round(h*scale)
    gpu.canvas.width=W;gpu.canvas.height=H
    camera.aspect=W/H;camera.updateProjectionMatrix()
    const frac=[.58,.89,1.125][q]
    const from=GPUTextureUsage.COPY_SRC,to=GPUTextureUsage.COPY_DST
    image={facets:tex('Optical interfaces',W,H,'rg32uint'),material:tex('Diffuse and surface direction',W,H,'rg32uint'),color:tex('Linear HDR',W,H,'rgba16float',from),velocity:tex('Motion',W,H,'rgba16float',sensor?from:0),
      underwater:tex('Lake transmission',W,H,'rgba16float',to),
      bedDepth:tex('Underwater depth',W,H,depthFormat,to),
      depth:tex('Depth',W,H,depthFormat,from),mirror:radiance.allocate(round(W*frac),round(H*frac)),
      reflectedDepth:tex('Reflected depth',round(W*frac),round(H*frac),depthFormat)}
    mirrorGroup=group('Reflected and transmitted rays',lake,[image.mirror,image.reflectedDepth,image.underwater,image.bedDepth])
    composite.setup(image,shadows,shadowSampler,shore,sensor?from:0,caustic.field,occlusion,streets,maps.cumulus,height.depth,sierra.depth,softSky.depth,softProjection,q)
    air.resize(image)
    grounding.resize(image,pavement,streets)
    wet.resize(image.depth)
    stages?.resize(image)
    history=0
    info.size=[W,H]
  }
  resize()
  // Immutable geometry has its own loading phase. Neither a clock tick
  // nor a gameplay update is needed to build the four irradiance fields.
  // Submit small independent batches and leave a gap for other GPU work.
  async function illuminate(){
    const start=performance.now()
    const batches=[]
    const encode=()=>device.createCommandEncoder({label:'Sky and indirect light'})
    async function submit(cmd,label){
      const begin=performance.now()
      device.queue.submit([cmd.finish()])
      await device.queue.onSubmittedWorkDone()
      batches.push([label,performance.now()-begin])
      if(batches.length%7===0)loading('Lighting the city',.931+.028*Math.min(1,batches.length/71))
      await new Promise(done=>setTimeout(done,5))
      return encode()
    }
    const c=camera.position
    frame.set(lights[0],48)
    frame.set([c.x,c.y,c.z,0,...sun,0,0,0,0,0,c.x,c.y,c.z,controls.quality],128)
    frame.set([controls.exposure,controls.direct,controls.indirect,0],148)
    frame.set([controls.gi,controls.sky,controls.bounce,controls.bias],164)
    frame.set([controls.mist,controls.fog,controls.solar,controls.panorama],176)
    let cmd=encode()
    sierra.cast(cmd,rakingLight,0)
    shadows[0].cast(cmd,lights[0],0)
    cmd=await submit(cmd,'Banks and city')
    height.cast(cmd,cached,0)
    cmd=await submit(cmd,'Roof heights')
    const fetch=await windAndDepth(gpu,globals,frameCode,cmd,height.header,maps,height.depth,shore)
    cmd=await submit(cmd,'Wind shelter and bed')
    fetch.destroy()
    cmd=await fieldGI.bake(cmd,height,shadows[0].depth,timers,submit)
    const pass=cmd.beginComputePass({label:'Skylight'})
    pass.setPipeline(bounce);pass.setBindGroup(0,height.header);pass.setBindGroup(1,irradiance)
    pass.dispatchWorkgroups(192,192);pass.end()
    await submit(cmd,'Skylight')
    fieldGI.release()
    info.lightBuild={batches,ms:performance.now()-start}
  }
  await illuminate()
  function render(time,dt,state,options={}){
    if(image.color.width!==gpu.canvas.width||image.color.height!==gpu.canvas.height)resize()
    if(options.cut)history=0
    const c=camera.position,p=state.p
    const jitter=controls.aa
    const W=image.color.width,H=image.color.height
    // A replay can seek without moving beyond a camera cut. Never sample
    // a future colour, contact shadow or feather pose after that seek.
    const cut=time<lastTime||dt<0||Math.hypot(frame[140]-c.x,frame[141]-c.y,frame[142]-c.z)>6
    lastTime=time
    if(cut)history=0
    // The preceding focal length and flight state matter for more than
    // the camera. A nearby shoot, a drying cloth and even a tapered quill
    // can change their shape in response to the lens or the bird.
    const focal=.5*H/Math.tan(camera.fov*Math.PI/360)
    if(history){
      frame.set([frame[140],frame[141],frame[142],frame[152],frame[144],frame[145],frame[146],frame[151]],248)
    }else frame.set([c.x,c.y,c.z,focal,p.x,p.y,p.z,state.speed],248)
    frame.set([focal,camera.near,camera.far,history?jitter:0],152)
    frame.set([controls.contact,controls.sharpness,controls.shutter,controls.glow],156)
    camera.update((halton((options.fixedJitter??history)%16+1,2)-.5)*2*jitter/W,(halton((options.fixedJitter??history)%16+1,3)-.5)*2*jitter/H)
    writeJitter(camera,frame,160)
    frame.set([controls.gi,controls.sky,controls.bounce,controls.bias],164)
    frame.set([controls.penumbra,controls.shafts,controls.aerosol,controls.grade],168)
    frame.set([controls.ripples,controls.reedWater,controls.reflectivity,controls.fetch],172)
    frame.set([controls.mist,controls.fog,controls.solar,controls.panorama],176)
    const refract=c.y<.36||state.plunge>.001?1:controls.quality?controls.refraction*Math.min(1,Math.max(0,(28-c.y)/11)):0
    const rebound=controls.quality?controls.rebound*Math.min(1,Math.max(0,(21-c.y)/11)):0
    frame.set([refract,controls.wetStone,rebound,controls.skylake],196)
    frame.set([controls.meter,controls.vignette,controls.wear,history?1:0],200)
    frame.set([controls.quality?controls.localLight:0,controls.returnLight,controls.thinness,controls.visualize],204)
    frame.set([controls.contactRay,controls.skin,controls.cloth,controls.shape],208)
    frame.set([controls.lamps,controls.embers,controls.inner,controls.showInner],212)
    frame.set([controls.templeGI,controls.marketGI,controls.wakes,controls.swirl],216)
    history++
    mat4.multiply(mirrorVP,camera.matrix,reflection)
    // Reflection rays travel outside the color camera, especially with
    // the lens just over a ripple. Pad the frustum, including culling.
    for(let k=0;k<16;k+=4){mirrorVP[k]/=1.207;mirrorVP[k+1]/=1.207}
    const ahead=camera.getWorldDirection()
    // In this take the city remains legible far below the chase camera.
    // Follow the sight line at altitude. The dynamic district includes the
    // boatmen and actors so their shadows must be solved at every sample.
    const reach=11+Math.min(100,Math.max(0,c.y-12)*1.12)
    lights[1]=sunClip([c.x+ahead.x*reach,Math.max(16,c.y*.19),c.z+ahead.z*reach],113,500,3072)
    lights[2]=sunClip([c.x+ahead.x*10,Math.max(6,c.y+ahead.y*10),c.z+ahead.z*10],24,160,2048)
    // Once submerged, use the same 3 mm shadow atlas for the refracted
    // beam and the bird's caustic shadow in the water column.
    let key=sun
    if(p.y<.013){
      key=vec3.lerp(vec3.create(),sun,wetSun,smooth(-.013,.339,-p.y))
      vec3.normalize(key,key)
    }
    lights[3]=sunClip(p.array(),1.51,3.2,1024,key)
    // A 3 mm light grid in the first few metres. Snap to the sun plane,
    // allow all near casters and blend with the district on wider shots.
    // Let the bird's own close projection carry the unbroken skyline.
    // Activate the extra cascade for roof skims, streets, temple orbits
    // and raised platforms. Ease both approaches and steep departures.
    const temple=Math.min(Math.hypot(c.x,c.z+43),Math.hypot(c.x+588,c.z-373.5))
    const proximity=Math.max(smooth(15.,8.,c.y),smooth(10.,5.,state.altitude),
      smooth(95.,56.,temple)*smooth(72.,59.,c.y))
    foregroundBlend=dt>0&&history>1?
      foregroundBlend+(proximity-foregroundBlend)*(1.-Math.exp(-17.4*dt)):proximity
    const focus=controls.quality&&foregroundBlend>.003?controls.foreground*foregroundBlend:0
    const origin=[c.x+ahead.x*2.69,c.y+ahead.y*2.69,c.z+ahead.z*2.69]
    const frontal=sunClip(origin,3.84,160,2560)
    frame.set(frontal,220)
    frame.set([focus,controls.decorrelate,controls.garments,controls.northGI],236)
    frame.set([controls.paving>.5?(scene.pack.civicMap??1):controls.paving,controls.depthCuts,controls.sediment,controls.waterWear],240)
    frame.set([controls.barbs,controls.gloss,controls.passage,controls.billow],244)
    bendHistory(frame,256,state,time)
    frame[280]=state.manual&&eagle.root.visible?1:0
    // Follow the release in world space, including on a paused take
    // or a seek. Camera history is independent of the foam source.
    frame[283]=0
    if(state.plunge>.38&&state.wet>.87&&state.vy>1.42&&p.y<.363&&p.y>-.29){
      const wash=smooth(-.29,.169,p.y)*smooth(1.42,9.7,state.vy)
      frame[281]=p.x+.006*state.vx
      frame[282]=p.z+.006*state.vz
      frame[283]=.798*wash
    }
    if(state.breach>0&&state.moments){
      for(let j=state.moments.length-1;j>=0;j--){
        const q=state.moments[j]
        const t=state.elapsed-q.at
        if(t>.63)break
        if(q.kind!=='breach'||t<0)continue
        const drift=.119*(1-Math.exp(-2.87*t))
        frame[281]=q.x+q.vx*drift
        frame[282]=q.z+q.vz*drift
        frame[283]=.74+.26*q.force
        break
      }
    }
    frame.copyWithin(288,284,288)
    frame.set([state.plunge||0,state.depth||0,state.wet||0,state.breach||0],284)
    if(history<=1)frame.copyWithin(288,284,288)
    writeCharts(chambers,c)
    gpu.write(chartBuffer,chambers)
    frame.set(first?camera.matrix:previous,32)
    for(let i=0;i<lights.length;i++)frame.set(lights[i],48+i*16)
    frame.set(mirrorVP,112)
    frame.set([c.x,c.y,c.z,time,...sun,seq,0,0,0,dt,c.x,c.y,c.z,controls.quality,p.x,p.y,p.z,state.skim,controls.exposure,controls.direct,controls.indirect,state.speed],128)
    const carry=history>1&&dt>=0&&dt<.147
    const fresh=survey(frame,camera,time,carry,controls.skyCache&&controls.quality<2,seq)
    frame[300]=controls.districtAir
    sprayContact(frame,state,c,controls.glassSpray!==0)
    timers.start(seq++,time)
    draws.update(eagle,state)
    const cmd=device.createCommandEncoder({label:'Flight '+seq})
    draws.quills.simulate(cmd,time,dt,state,controls.billow,history<=1,timers)
    gravity.step(cmd,c,time,controls.wakes,timers,state.replay?.boats)
    surface.update(c,controls.wakes,controls.fetch)
    lakeField.prepare(cmd,time,timers.mark('Wind').timestampWrites)
    dew.step(cmd,time,dt,history<=1)
    draws.animate(cmd,controls.garments,timers)
    lakeField.update(cmd,dt,time,camera,state,timers.mark('Water').timestampWrites,contact.dispatch)
    air.update(lakeField.sources,time,dt,state,eagle.vanes,eagle.palette,eagle.talons)
    pavement.move(cmd,dt,history<=1||dt>.106)
    shadows[1].cast(cmd,lights[1],1.)
    shadows[2].cast(cmd,lights[2])
    painted?.cast(cmd,c,ahead)
    shadows[3].cast(cmd,lights[3])
    if(focus>0)fine.cast(cmd,frontal)
    if(controls.quality>=1&&c.y<78.&&c.y>-.032){
      const direction=sunClip([c.x+11*ahead.x,c.y+11*ahead.y,c.z+11*ahead.z],22.,104,1536,skyAxis)
      gpu.write(softProjection,direction)
      softSky.cast(cmd,direction,.797)
    }
    if(controls.quality>=1&&rebound>0&&c.y<(controls.quality>=2?15.:8.5))underHull(cmd,camera,timers,controls.quality>=2)
    eye.prepare(cmd,camera.matrix,1,c.y<-.17?64:10000)
    if(sensor)sensor.frame.set(frame)
    air.shadow(cmd,eye.header,maps.sky,timers,controls.soot&&controls.thermals&&controls.districtAir&&controls.quality)
    waveOptics(cmd,eye.header,timers)
    litter.step(cmd,eye.lakeHeader,timers,controls.floating&&controls.quality&&Math.abs(c.y)<20.4)
    if(fresh){
      marchSky(cmd,eye.header,timers,carry,controls.quality>=2)
      condition(cmd,eye.header,timers)
    }
    if(rebound>0)caustic.draw(cmd,eye.header,timers,c.y<7.97||state.plunge>.001&&p.y<1.32)
    if(controls.quality&&reflectedSun)relayLight(cmd,eye.header,timers)
    if(!controls.airWork)composite.integrateLight(cmd,eye.header,image,0)
    const frameAttachments=[clear(image.color),clear(image.velocity),clear(image.material),clear(image.facets)]
    let worldPass=stages?stages.eye.begin(cmd,timers.mark('Coverage')):cmd.beginRenderPass({label:'Main camera',colorAttachments:frameAttachments,
      depthStencilAttachment:clearDepth(image.depth,0),...timers.mark('Scene')})
    eye.draw(worldPass)
    worldPass.end()
    if(stages)stages.eye.shade(cmd,eye,solveGroup,frameAttachments,timers.mark('Scene'),gradeMain,waterLight).end()
    if(painted)painted(cmd,eye.header,image,c,false,state,time,camera.matrix)
    if(controls.visibility>1&&c.y>=.24)wet.generate(cmd,eye.header)
    // A submerged mirror sees the near hulls, paddle blades and bird
    // against the bed. Nothing beyond attenuation distance survives.
    lakeEye.prepare(cmd,mirrorVP,1.32,c.y<-.014?27:10000)
    let r=stages?stages.mirror.begin(cmd,timers.mark('Mirror cover')):cmd.beginRenderPass({label:'Planar lake',colorAttachments:[clear(image.mirror)],
      depthStencilAttachment:clearDepth(image.reflectedDepth,0),...timers.mark('Reflection')})
    if(controls.visibility===5&&c.y>=.24||controls.visibility>=6&&c.y>=3.87)wet.limit(r,lakeEye.header)
    lakeEye.draw(r)
    if(c.y>=-.014)litter.mirror(r,eye,waterLight,true)
    if(stages){
      r.end()
      r=stages.mirror.shade(cmd,lakeEye,solveGroup,[clear(image.mirror)],timers.mark('Reflection'),gradeMirror,waterLight)
    }
    if(c.y>=-.014){r.setPipeline(skyRef);r.setBindGroup(0,lakeEye.header);r.draw(3);litter.mirror(r,eye,waterLight)}
    r.end()
    if(painted)painted(cmd,lakeEye.header,image,c,true,state,time,mirrorVP)
    radiance.resolve(cmd,timers)
    if(refract>0){
      // The hull, blade, wet stairs and rushes continue through the water.
      // Only split the tile pass within reach of visible submerged detail.
      const size=[W,H]
      cmd.copyTextureToTexture({texture:image.color},{texture:image.underwater},size)
      cmd.copyTextureToTexture({texture:image.depth},{texture:image.bedDepth},size)
    }
    worldPass=cmd.beginRenderPass({label:'Lake surface and spray',colorAttachments:
        [image.color,image.velocity].map(t=>({view:t.createView(),loadOp:'load',storeOp:'store'})),
        depthStencilAttachment:{view:image.depth.createView(),depthLoadOp:'load',depthStoreOp:'store'},
        ...timers.mark('Surface')})
    worldPass.setBindGroup(0,eye.lakeHeader);worldPass.setBindGroup(1,eye.subset.subset);worldPass.setBindGroup(2,waterLight)
    worldPass.setBindGroup(3,mirrorGroup)
    if(c.y<.36){
      worldPass.setPipeline(bedPass);worldPass.draw(3)
      worldPass.setPipeline(waterGarden);worldPass.setIndexBuffer(ribbon,'uint16')
      worldPass.drawIndexed(leaves.length,27*27)
    }
    if(c.y<.36||state.leaps?.length||state.creel?.length||state.p.y<1.45)fish(worldPass,schools,camera,state,cut?0:dt)
    if(c.y<.0)litter.draw(worldPass)
    worldPass.setPipeline(waterPass);lakeField.draw(worldPass)
    if(c.y>=.0)litter.draw(worldPass)
    if(c.y<.36){
      worldPass.setPipeline(flotsam);worldPass.draw(6,35*35*14)
    }
    worldPass.setPipeline(skybox);worldPass.setBindGroup(0,eye.header);worldPass.draw(3)
    painted?.lights?.(worldPass,eye.header,c)
    glazing?.(worldPass,state,c)
    worldPass.end()
    if(controls.grounding)grounding.draw(cmd,eye.header,image,timers,c)
    // Recycle the transmission texture after the lake pass. Only shots
    // close to the lake need a resolved background behind the spray.
    if(p.y<2.01||state.breach>0||state.plunge>0){
      cmd.copyTextureToTexture({texture:image.color},{texture:image.underwater},[W,H])
    }
    if(controls.airWork)composite.integrateLight(cmd,eye.header,image,controls.airWork)
    air.render(cmd,image,eye.header,waterLight,timers,controls.thermals)
    const linear=composite.draw(cmd,eye.header,image,controls,state,c)
    if(sensor){sensor.linear=linear;sensor.velocity=image.velocity}
    options.after?.(cmd,gpu.context.getCurrentTexture())
    timers.resolve(cmd)
    device.queue.submit([cmd.finish()])
    timers.read()
    mat4.copy(previous,camera.matrix)
    first=false;info.frames=seq
  }
  return {render,air,litter,sensor,get depth(){return image.depth},quills:draws.quills,meter:composite.meter,actors:draws.cast.bones,fabric:draws.cast.cloth,agents:draws.cast.agents,solved:draws.cast.solved,fieldGI,lakeField,contact,gravity,resetHistory(){history=0},quality(n){controls.quality=n;resize()},controls,info,views:{eye,lakeEye,shadows,height,fine}}
}

function halton(index,base){
  let f=1,n=0
  while(index>0){
    f/=base;n+=(index%base)*f;index=Math.floor(index/base)
  }
  return n
}
