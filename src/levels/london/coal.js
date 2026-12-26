import {yard} from './lighting-plan.js'
import {signalPlane} from './cannon.js'
import {plumeBank,width,height,depth} from './blastpipe.js'
import {flowRows,chargeWords,steamDetail} from './valve-gear.js'
import exhaust from './shaders/blastpipe.wgsl?raw'
import rolling from './shaders/exhaust.wgsl?raw' // night-steam
import exchange from './shaders/billows.wgsl?raw'
import cocks from './shaders/cocks.wgsl?raw' // night-steam
import {lowSteam,jetSlots} from './lowsteam.js' // night-steam
import space from './shaders/vapour-space.wgsl?raw'
import funnel from './shaders/funnel.wgsl?raw'
import steamLayer from './shaders/steam-layer.wgsl?raw'
import {sources,plumeWindow} from './emission.js'
import {airSlices} from './lamp-light.js'
import {airCells} from '../../native/incense.js'
import {windLayers,draughtChart} from './draught.js'
import draught from './shaders/draught.wgsl?raw'
import thermal from '../../native/shaders/copalli.wgsl?raw'
import weather from '../../native/shaders/weather.wgsl?raw'
import atmosphere from './shaders/airlight.wgsl?raw'
import lampField from './shaders/lamp-field.wgsl?raw'
import lowerLayer from './shaders/solar-veil.wgsl?raw'
import {upperSky,bankScale,stormBank} from './skybank.js'
import skyLayer from './shaders/sky-column.wgsl?raw'
import deck from './shaders/sky-volume.wgsl?raw'
import project from './shaders/plume-column.wgsl?raw'
import {chapterAir} from './portland.js'
import {chapterBounds} from './chapter-light.js'
import hearth from './shaders/hearth-field.wgsl?raw'
import winter from './shaders/fires.wgsl?raw'
import fall from './shaders/gasfall.wgsl?raw'
import {gasfallBounds} from './gasfall.js'
import scattering from './shaders/vespers.wgsl?raw'
import gaselier from './shaders/gaselier.wgsl?raw'
import belfry from './shaders/belfry.wgsl?raw'
import {drift,courtLighting} from './chandler.js'
import courtField from './shaders/court-field.wgsl?raw'
import nightAir from './shaders/vintry-air.wgsl?raw'
import column from './shaders/december.wgsl?raw'
import coal from './shaders/coal.wgsl?raw'
import stock from './shaders/smuts.wgsl?raw'
import {stationAir,stationAirPass,wreath} from './station-air.js' // night-steam
import mist from './shaders/night-mist.wgsl?raw' // night-steam
import lane from './shaders/pool-lane.wgsl?raw' // night-steam
import walk from './shaders/high-walk.wgsl?raw' // night-steam
const {max,ceil}=Math

export function atmospherePrograms(header,select){
  // Source slots retain the original Particle layout with an extra field
  // for the velocity of the vessel emitting a column of smoke.
  const input=select(weather,'struct Particle','fn flightPoint')
    .replace('style:vec4f','drift:vec4f,style:vec4f')
  const volume=select(thermal,'@group(1) @binding(2)','// The fire phase')+
    select(thermal,'fn vortex(','fn smokeLight(')
  const parcels=select(thermal,'fn parcel(','fn incense(')
    .replace('let lag=(1.+.48*h/rise)*h/rate;','let lag=h/rate;')
    .replace('(.097+2.77*cloud)','(.453+1.62*cloud)')
    .replace('*.319+wave.xz*1.09+pulse*.357','*.237+wave.xz*.91+pulse*.331')
  const light=select(atmosphere,'@group(1) @binding(1)','@group(1) @binding(5)')
    .replace('streetLight:texture_depth_2d;', 'streetLight:texture_depth_2d_array;')+
    select(atmosphere,'fn scattering','@group(1) @binding(7)')
  const columns=column+`
fn shedGas(p:vec3f)->f32{
  if(f.booking.z<=0.){return 1.;}
  let d=p.xz-vec2f(426.304,179.737);
  let s=dot(d,vec2f(.30517,-.95230));let t=dot(d,vec2f(-.95230,-.30517))+4.364;
  return 1.-.58*min(1.,f.booking.z)*f.fittings.x*smoothstep(70.,104.,s)*(1.-smoothstep(318.,340.,s))*(1.-smoothstep(36.,46.,abs(t)));
}
`
  return [
    ['December haze',header+light+bankScale+lowerLayer+deck+upperSky+skyLayer+chapterBounds+gaselier+belfry+scattering+courtLighting+courtField+nightAir.replace('/* PLOOM */',drift)+hearth+gasfallBounds+fall+winter+columns+draughtChart+draught+mist+lane+lampField],
    ['Coal smoke',header+input+volume+coal+parcels+signalPlane+space+funnel+steamLayer+gasfallBounds+fall+stock+bankScale+lowerLayer+project+cocks+walk], // night-steam: cocks
    ['Condensing exhaust',header+signalPlane+space+wreath+exhaust+rolling+gasfallBounds+fall+exchange],
    ['Beams in the train shed',header+stationAir(space)], // night-steam
  ]
}
export async function atmospherePass(gpu,globals,shadows,field,programs,scene,quality,maps,shadowSampler){
  const optics=maps.filter
  const {device,layout,group,pipelineLayout,tex,buffer}=gpu
  const C=GPUShaderStage.COMPUTE,F=GPUShaderStage.FRAGMENT,V=GPUShaderStage.VERTEX
  const [wind,sampler]=airCells(gpu)
  const lightField=chapterAir(device,scene.veils)
  const [air,plumes,steam,shed]=programs
  const shelves=layout('Solar atmosphere',[[C,'float',{viewDimension:'2d-array'}],[C,'depth',{viewDimension:'2d-array'}],[C,'depth'],[C,'comparison'],[C,'write-only',{format:'rgba16float',viewDimension:'3d'}],[C,'float',{viewDimension:'3d'}],[C,'filtering'],[C,'depth'],[C,'storage'],[C,'float',{viewDimension:'3d'}],
    [C,'uint',{viewDimension:'3d'}],[C,'float',{viewDimension:'3d'}],[C,'read-only-storage'],[C,'storage'],[C,'float',{viewDimension:'3d'}],
    [C,'float',{viewDimension:'3d'}],[C,'float',{viewDimension:'3d'}]])
  const three=[F,'float',{viewDimension:'3d'}]
  const sourcesLayout=layout('Crowded hearths',[[V|F,'read-only-storage'],[F,'depth'],[V|F,'float',{viewDimension:'3d'}],[V|F,'filtering'],three,[F,'filtering'],three,[V|F,'read-only-storage'],[F,'read-only-storage'],three])
  const sampleVolume=[C,'float',{viewDimension:'3d'}]
  const writeVolume=[C,'write-only',{viewDimension:'3d',format:'rgba16float'}]
  const kettles=layout('Vapour transfer',[[C,'read-only-storage'],sampleVolume,[C,'filtering'],
    [C,'depth',{viewDimension:'2d-array'}],[C,'comparison'],[C,'write-only',{viewDimension:'3d',format:'rgba16float'}],[C,'float',{viewDimension:'3d'}],[C,'filtering'],
    [C,'write-only',{viewDimension:'2d',format:'rgba16float'}],[C,'read-only-storage'],
    sampleVolume,writeVolume,sampleVolume,sampleVolume])
  const vessel=pipelineLayout(globals,kettles)
  const blend={color:{operation:'add',srcFactor:'src-alpha',dstFactor:'one-minus-src-alpha'},alpha:{operation:'add',srcFactor:'one',dstFactor:'one-minus-src-alpha'}}
  const sum={operation:'add',srcFactor:'one',dstFactor:'one'}
  const smogSize=[512,1024,1536][quality.quality]
  const incident=buffer('Light reaching the eagle',12*16,GPUBufferUsage.STORAGE)
  const smog=tex('Flue, stratus and steam',smogSize,smogSize,'rgba16float',GPUTextureUsage.STORAGE_BINDING,3)
  const layer=baseArrayLayer=>smog.createView({dimension:'2d',baseArrayLayer,arrayLayerCount:1})
  const plumesAt=layer(0),cloudsAt=layer(1),throughAt=layer(2)
  const airLayout=pipelineLayout(globals,shelves)
  const weather=stormBank(gpu,globals,scene.bank,wind,sampler)
  const skyPipeline=(label,entryPoint)=>device.createRenderPipelineAsync({label,layout:weather.layout,
    vertex:{module:air,entryPoint:'full'},fragment:{module:air,entryPoint,targets:[{format:'rgba16float'}]}})
  const [boil,radiate,castSteam,arrive,scatter,combine,measure,kindle,integrator,smoke,deposition,stratus,exposure]=await Promise.all([
    device.createComputePipelineAsync({label:'Discharge from the blastpipe',layout:vessel,compute:{module:steam,entryPoint:'boil'}}),
    device.createComputePipelineAsync({label:'Shadow through steam',layout:vessel,compute:{module:steam,entryPoint:'radiate'}}),
    device.createComputePipelineAsync({label:'Measured steam transmission',layout:vessel,compute:{module:steam,entryPoint:'transmit'}}),
    device.createComputePipelineAsync({label:'First scatter in moving steam',layout:vessel,compute:{module:steam,entryPoint:'arrive'}}),
    device.createComputePipelineAsync({label:'Light between billows',layout:vessel,compute:{module:steam,entryPoint:'scatterSteam'}}),
    device.createComputePipelineAsync({label:'Return light into the sight line',layout:vessel,compute:{module:steam,entryPoint:'gatherSteam'}}),
    device.createComputePipelineAsync({label:'Opposing lights on wet feathers',layout:airLayout,compute:{module:air,entryPoint:'sumHearths'}}),
    device.createComputePipelineAsync({label:'Light along each flue',layout:airLayout,compute:{module:air,entryPoint:'flueLight'}}),
    device.createComputePipelineAsync({label:'Integrate illuminated winter haze',layout:airLayout,compute:{module:air,entryPoint:'integrateAir'}}),
    device.createRenderPipelineAsync({label:'Advect chimney smoke',layout:pipelineLayout(globals,sourcesLayout,field),vertex:{module:plumes,entryPoint:'plume'},
      fragment:{module:plumes,entryPoint:'coal',targets:[{format:'rgba16float',blend}]}}),
    device.createRenderPipelineAsync({label:'Plume optical depth',layout:pipelineLayout(globals,sourcesLayout),
      vertex:{module:plumes,entryPoint:'castPlume'},fragment:{module:plumes,entryPoint:'plumeMoments',
       targets:[{format:'rgba16float',blend:{color:sum,alpha:sum}}]}}),
    skyPipeline('Shared winter sunlight','stratusLight'),
    scene.bank?skyPipeline('Backlit rain cloud','bankExposure'):null
  ])
  const edges=layout('Steam reach',[...Array(12).fill(null),[F,'float'],[F,'float']])
  const [march,mask]=await Promise.all([
    device.createRenderPipelineAsync({label:'Free steam',layout:pipelineLayout(globals,sourcesLayout),
      vertex:{module:plumes,entryPoint:'plume'},fragment:{module:plumes,entryPoint:'steamRay',targets:[{format:'rgba16float'},{format:'rg16float'}]}}),
    device.createRenderPipelineAsync({label:'Steam at solid edges',layout:pipelineLayout(globals,sourcesLayout,edges),
      vertex:{module:plumes,entryPoint:'plume'},fragment:{module:plumes,entryPoint:'maskedSteam',targets:[{format:'rgba16float',blend}]}})
  ])
  let smokeData
  const layers=await windLayers(device,!!scene.plan.sailing)
  const fill=sources(scene),slots=new Float32Array(16*(384+fill.stacks+fill.engines+jetSlots)) // night-steam: jets
  let white=0
  const live=buffer('Coal and steam emissions',slots.byteLength,GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST)
  // Eight samples of radiance + first moment on each sheared axis.
  const spill=buffer('Street light on smoke',slots.byteLength/64*8*32,GPUBufferUsage.STORAGE)
  const [domain,spindrift]=await Promise.all([
    fill.engines?flowRows().then(chargeWords):{words:4,groups:0},
    fill.engines&&yard.length?steamDetail(device):wind
  ])
  const cycle=buffer('No 202 exhaust cycle',domain.words,GPUBufferUsage.STORAGE)
  const steamGroups=domain.groups
  const bank=plumeBank(fill.engines,domain.strokeAt)
  const trail=buffer('Stack discharge history',bank.data.byteLength,GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST)
  const kettle=(label,levels=1)=>device.createTexture({label,dimension:'3d',format:'rgba16float',mipLevelCount:levels,
    size:[width,height,depth*max(levels,fill.engines)],
    usage:GPUTextureUsage.STORAGE_BINDING|GPUTextureUsage.TEXTURE_BINDING})
  const condensed=kettle('Condensation'),dischargeLight=kettle('Scattering per metre',2)
  const layer3D=baseMipLevel=>dischargeLight.createView({baseMipLevel,mipLevelCount:1})
  const lit=layer3D(0)
  // Integrate the directional part on a coarser lattice. The first
  // order stays sharp on the full grid. The same two full grids take
  // turns holding density and the light travelling towards the eye.
  // Energy and direction occupy the first two depth ranges of one
  // filtered volume. The even return is also the angular solution for
  // wet paint. It lives directly under the full-resolution sight ray.
  const coarse=label=>device.createTexture({label,dimension:'3d',format:'rgba16float',
    size:fill.engines?[width/2,height/2,depth]:[1,1,1],
    usage:GPUTextureUsage.STORAGE_BINDING|GPUTextureUsage.TEXTURE_BINDING})
  const first=coarse('First order'),odd=coarse('Odd return'),even=layer3D(1)
  const pots=(label,out,source,to=odd,from=first,base=first)=>group(label,kettles,
    [trail,wind,sampler,shadows[0],shadowSampler,out,source,optics,throughAt,cycle,maps.streetLight,to,from,base])
  const furnace=pots('Blastpipe',condensed,wind),light=pots('Steam',lit,condensed)
  const intake=pots('First scatter',condensed,lit,first,odd,odd)
  const outgoing=pots('First return',condensed,lit)
  const toEven=pots('Even return',condensed,lit,even,odd)
  const toOdd=pots('Odd return',condensed,lit,odd,even)
  const receive=pots('Radiance to the eye',lit,condensed,odd,even)
  // night-steam: beams from the ten arcs, traced at half resolution
  const jets=await device.createRenderPipelineAsync({label:'Low steam',layout:pipelineLayout(globals,sourcesLayout,field),
    vertex:{module:plumes,entryPoint:'jet'},fragment:{module:plumes,entryPoint:'whiteSteam',targets:[{format:'rgba16float',blend}]}})
  const gaslights=await device.createRenderPipelineAsync({label:'Gaslight on the high footway',layout:pipelineLayout(globals,sourcesLayout),
    vertex:{module:plumes,entryPoint:'highWalk'},fragment:{module:plumes,entryPoint:'gaslight',targets:[{format:'rgba16float',blend:{color:sum,alpha:sum}}]}})
  const beams=await stationAirPass(gpu,globals,shed,{shadow:shadows[0],sampler:shadowSampler,smog,eddies:wind,eddyTap:sampler,
    trail,optics,quality,lights:scene.plan.lights})
  let lens
  let medium,sky,sourcesHere,sourcesThere,count=0
  function resize(image){
    medium?.destroy()
    const stride=[12,8,6][quality.quality]
    const w=max(4,ceil(image.depth.width/stride)),h=max(4,ceil(image.depth.height/stride))
    medium=device.createTexture({label:'Air columns',dimension:'3d',format:'rgba16float',size:[w,h,airSlices(quality.quality)],
      usage:GPUTextureUsage.STORAGE_BINDING|GPUTextureUsage.TEXTURE_BINDING})
    sky=group('Day and night mixing',shelves,[smog,shadows[0],shadows[1],shadowSampler,medium,wind,sampler,shadows[2],incident,lightField,maps.occupancy,maps.transport,live,spill,maps.streetLight,...layers])
    const resources=depth=>group('Plume bounds',sourcesLayout,[live,depth,wind,sampler,medium,optics,lit,trail,spill,spindrift])
    sourcesHere=resources(image.depth);sourcesThere=resources(image.reflectedDepth)
    const w2=ceil(image.depth.width/2),h2=ceil(image.depth.height/2)
    image.exhaust=tex('Exhaust radiance',w2,h2)
    image.support=tex('Exhaust reach',w2,h2,'rg16float')
    smokeData=group('Steam and reach',edges,[...Array(12).fill(null),image.exhaust,image.support])
    beams.resize(image) // night-steam
    return medium
  }
  function discharge(c,time,clip,sun,dense=0){
    const visible=plumeWindow(clip,sun,c)
    lens={clip,eye:c,wet:dense>0&&quality.night} // night-steam
    bank.begin(dense) // night-steam
    count=fill(c,time,slots,visible,[67,176,341][quality.quality],quality.night?bank:null)
    white=dense>0&&quality.night?lowSteam(scene.troupe,c,time,visible,slots,count):0 // night-steam
    if(count+white)gpu.write(live,slots.subarray(0,16*(count+white)))
    if(bank.count)gpu.write(trail,bank.data)
    return bank.count
  }
  function integrate(cmd,eye,timers,castingSteam){
    {
      const bank=cmd.beginRenderPass({label:'Light through upper clouds',colorAttachments:[
        {view:cloudsAt,loadOp:'clear',storeOp:'store'}],...timers.mark('Cloud transmission')})
      bank.setViewport(0,0,smogSize/2,smogSize/2,0,1)
      bank.setPipeline(stratus);bank.setBindGroup(0,eye.header);bank.setBindGroup(1,weather.bind)
      bank.draw(3)
      if(exposure&&quality.night&&quality.sky>=.875){
        // The lower half of layer one had no contents. The panorama
        // shares its storage and binding with the light on the ground.
        bank.setViewport(0,smogSize/2,smogSize,smogSize*5/16,0,1)
        bank.setPipeline(exposure);bank.draw(3)
      }
      bank.end()
    }
    if(bank.count||castingSteam){ // night-steam: smoke at the arcs needs no engine
      const plume=cmd.beginComputePass({label:'Saturated exhaust',...timers.mark('Blastpipe')})
      plume.setBindGroup(0,eye.header)
      if(bank.count){
        plume.setPipeline(boil);plume.setBindGroup(1,bank.solved?light:furnace)
        plume.dispatchWorkgroups(width/8,height/4,depth*bank.count/4)
      }
      plume.setBindGroup(1,bank.solved?intake:light)
      if(bank.count>Number(bank.solved)){
        plume.setPipeline(radiate)
        plume.dispatchWorkgroups(width/8,height/4,depth*(bank.count-Number(bank.solved))/4)
      }
      if(castingSteam){
        plume.setPipeline(castSteam)
        // Ten pendant arcs, the eye, two brackets and three roof lamps.
        plume.dispatchWorkgroups(smogSize/32,smogSize/32,yard.length?11+yard.length:bank.count?11:10)
      }
      if(bank.solved){
        plume.setPipeline(arrive)
        plume.dispatchWorkgroups(steamGroups)
        plume.setPipeline(scatter)
        for(const transfer of [outgoing,toEven,toOdd,toEven]){
          plume.setBindGroup(1,transfer)
          plume.dispatchWorkgroups(Math.ceil(steamGroups/8))
        }
        plume.setPipeline(combine);plume.setBindGroup(1,receive)
        plume.dispatchWorkgroups(steamGroups+width*height*depth/128*(bank.count-1))
      }
      plume.end()
    }
    gpu.info.blastpipes=bank.count
    gpu.info.chimneys=count
    const ink=cmd.beginRenderPass({label:'Smoke and the low sun',colorAttachments:[
      {view:plumesAt,loadOp:'clear',storeOp:'store'}],...timers.mark('Coal transmission')})
    if(count){
      ink.setPipeline(deposition);ink.setBindGroup(0,eye.header);ink.setBindGroup(1,sourcesHere)
      ink.draw(6*10,count)
    }
    ink.end()
    const pass=cmd.beginComputePass({label:'Integrate atmosphere',...timers.mark('Air columns')})
    pass.setPipeline(measure)
    pass.setBindGroup(0,eye.header);pass.setBindGroup(1,sky)
    pass.dispatchWorkgroups(1)
    if(count&&quality.night){
      pass.setPipeline(kindle)
      pass.dispatchWorkgroups(1,count)
    }
    pass.setPipeline(integrator)
    pass.dispatchWorkgroups(ceil(medium.width/8),ceil(medium.height/8));pass.end()
  }
  function draw(cmd,eye,light,image,timers,mirror=false,level=0){
    if(mirror&&(!count||lens.eye.y>36))return // from that height the river shows no smoke
    const lit=!mirror&&beams.trace(cmd,eye,timers,lens.clip,lens.eye,level) // night-steam
    const solved=mirror?-1:fill.solved
    if(solved>=0){
      const project=cmd.beginRenderPass({label:'Free steam',colorAttachments:[
        {view:image.exhaust.createView(),loadOp:'clear',storeOp:'store'},
        {view:image.support.createView(),loadOp:'clear',storeOp:'store',clearValue:[65000,0,0,0]}],...timers.mark('Free steam')})
      project.setPipeline(march);project.setBindGroup(0,eye.header);project.setBindGroup(1,sourcesHere)
      project.draw(6,1,0,solved)
      project.end()
    }
    const target=mirror?image.mirror:image.rising
    const pass=cmd.beginRenderPass({label:'Soot on the wind',colorAttachments:[{view:target.createView({mipLevelCount:1}),loadOp:mirror?'load':'clear',storeOp:'store'}],...timers.mark(mirror?'Soot mirror':'Soot')})
    if(count){
      pass.setPipeline(smoke);pass.setBindGroup(0,eye.header);pass.setBindGroup(1,mirror?sourcesThere:sourcesHere)
      pass.setBindGroup(2,light)
      if(solved<0)pass.draw(6,count)
      else{
        // Preserve the back-to-front sort even between two crossing plumes.
        if(solved)pass.draw(6,solved)
        pass.setPipeline(mask);pass.setBindGroup(2,smokeData)
        pass.draw(6,1,0,solved)
        if(solved+1<count){pass.setPipeline(smoke);pass.setBindGroup(2,light);pass.draw(6,count-solved-1,0,solved+1)}
      }
    }
    if(white&&!mirror){ // night-steam
      pass.setPipeline(jets);pass.setBindGroup(0,eye.header);pass.setBindGroup(1,sourcesHere);pass.setBindGroup(2,light)
      pass.draw(6,white,0,count)
    }
    if(lens.wet&&!mirror){pass.setPipeline(gaslights);pass.setBindGroup(0,eye.header);pass.setBindGroup(1,sourcesHere);pass.draw(6,5)} // night-steam
    if(lit)beams.lay(pass,eye,image) // night-steam
    pass.end()
  }
  return {resize,discharge,integrate,draw,smog,incident,lightField,dischargeLight,trail}
}
