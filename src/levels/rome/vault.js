import {weatherLight} from '../../native/insolation.js'
import droplets from '../../native/shaders/droplets.wgsl?raw'
import eye from './frame.wgsl?raw'
import survey from './vault.wgsl?raw'

// The solar transmission table, cloud radiance and clear-air return are
// all derived from the same sun direction as the city's diffuse bake.
export async function morning(gpu,{light,mass,detail},uniform){
  const {device}=gpu
  const T=GPUTextureUsage
  if(detail.byteLength!==96**3*4)throw Error('Incomplete cloud detail')
  const eddy=device.createTexture({label:'Fine turbulence',dimension:'3d',size:[96,96,96],
    format:'rgba8unorm',usage:T.TEXTURE_BINDING|T.COPY_DST})
  device.queue.writeTexture({texture:eddy},detail,{bytesPerRow:384,rowsPerImage:96},[96,96,96])
  const parcel=device.createSampler({addressModeU:'repeat',addressModeV:'repeat',addressModeW:'repeat',minFilter:'linear',magFilter:'linear'})
  const point=device.createSampler({minFilter:'linear',magFilter:'linear'})
  const dome=device.createTexture({label:'Moving daylight',size:[2048,512],format:'rgba16float',
    usage:T.STORAGE_BINDING|T.TEXTURE_BINDING})
  const cmd=device.createCommandEncoder({label:'Sun path'})
  const [maps,pipeline]=await Promise.all([
    weatherLight(gpu,cmd,null,mass,light.weather.station,light.sun),
    gpu.shader('Sky over Rome',eye+droplets+survey).then(module=>
      device.createComputePipelineAsync({label:'Daylight field',layout:'auto',compute:{module,entryPoint:'survey'}}))
  ])
  const inputs=gpu.group('Illuminated droplets',pipeline.getBindGroupLayout(0),[
    uniform,maps.weather,parcel,eddy,point,maps.upper,dome
  ])
  device.queue.submit([cmd.finish()])
  maps.release()
  function draw(cmd,timing,full){
    const step=full?8:16
    const pass=cmd.beginComputePass({label:'Moving sky',...timing.mark('Weather')})
    pass.setPipeline(pipeline)
    pass.setBindGroup(0,inputs)
    pass.dispatchWorkgroups(dome.width/step,dome.height/step)
    pass.end()
  }
  return {dome,disc:maps.disc,draw}
}
