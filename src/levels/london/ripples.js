import {rippleTrains} from './wave-trains.js'
import raw from './shaders/wave-trains.wgsl?raw'

// Put the three slope tiles into the spare channels of the turbulence
// target. This costs a draw alongside the live wakes. The water shader
// still fits the standard 16 sampled textures per fragment stage.
export async function atmosphericWaves(gpu){
  const {device,shader,buffer,layout,group,pipelineLayout}=gpu
  const trains=rippleTrains()
  const waves=buffer('Short-wave phases',trains.rows.byteLength,GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST)
  const table=layout('Wind and capillary modes',[[GPUShaderStage.FRAGMENT,'uniform'],[GPUShaderStage.VERTEX,'read-only-storage']])
  let data,field
  const program=await shader('Short dispersive waves',raw)
  const pipeline=await device.createRenderPipelineAsync({
    label:'Three bands of wind ripples',layout:pipelineLayout(table),
    vertex:{module:program,entryPoint:'waveCorners'},
    fragment:{module:program,entryPoint:'facets',targets:[
      {format:'rgba16float',writeMask:0},
      {format:'rgba16float',writeMask:GPUColorWrite.BLUE|GPUColorWrite.ALPHA}
    ]}
  })
  return function draw(pass,time,coverage,deferred){
    if(coverage!==field){
      field=coverage
      data=group('Tidal wind trains',table,[waves,field])
    }
    gpu.write(waves,trains.at(time))
    pass.setViewport(0,0,582,582,0,1)
    pass.setPipeline(pipeline);pass.setBindGroup(0,data);pass.draw(3,1,0,deferred?1:0)
  }
}
