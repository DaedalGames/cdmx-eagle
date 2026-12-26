import {kelvin} from './kelvin.js'
import {impulse} from '../../native/gravity.js'
import raw from './shaders/dispersal.wgsl?raw'
import code from './shaders/wakes.wgsl?raw'
import {course} from './waterline.js'
const {max,abs,round}=Math
export async function gravityWaves(gpu,traffic,source){
  const boats=traffic.boats
  const {device,buffer,tex,layout,group,pipelineLayout,shader}=gpu
  const C=GPUShaderStage.COMPUTE,V=GPUShaderStage.VERTEX,F=GPUShaderStage.FRAGMENT
  const data=buffer('Radial pressure response',impulse(.343,4.75),GPUBufferUsage.STORAGE)
  const atlas=device.createTexture({label:'Wake packets',format:'rgba16float',size:[128,256,95],
    usage:GPUTextureUsage.STORAGE_BINDING|GPUTextureUsage.TEXTURE_BINDING})
  const packets=layout('Integrate pressure',[[C,'read-only-storage'],[C,'write-only',{format:'rgba16float',viewDimension:'2d-array'}]])
  const initial=group('Hydrodynamic lookup',packets,[data,atlas])
  const blend={operation:'add',srcFactor:'one',dstFactor:'one'}
  const wakes=layout('Waves',[[V,'read-only-storage'],[F,'float',{viewDimension:'2d-array'}],[F,'filtering']])
  const [train,solve]=await Promise.all([shader('Hull interaction',code),shader('Dispersive gravity waves',raw)])
  const [draw,init]=await Promise.all([
    device.createRenderPipelineAsync({label:'Bow and stern',layout:pipelineLayout(wakes),
      vertex:{module:train,entryPoint:'corner'},
      fragment:{module:train,entryPoint:'pressure',targets:[{format:'rgba16float',blend:{color:blend,alpha:blend}},
        {format:'rgba16float',writeMask:0}]}}),
    device.createComputePipelineAsync({label:'Integrate a translating pressure patch',layout:pipelineLayout(packets),compute:{module:solve,entryPoint:'integrate'}})
  ])
  const values=new Float32Array(Math.max(1,boats.length)*41*8)
  const traces=buffer('Eight seconds of shipping',values.byteLength,GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST)
  const binding=group('Thames trajectories',wakes,[traces,atlas,device.createSampler({minFilter:'linear',magFilter:'linear'})])
  const map=tex('Gravity waves and shower impulses',768,768,'rgba16float',GPUTextureUsage.COPY_SRC,2)
  const layer=baseArrayLayer=>map.createView({baseArrayLayer,arrayLayerCount:1,dimension:'2d'})
  const view=layer(0)
  const rain=layer(1)
  const systems=await kelvin(gpu,traffic,source,blend)
  let first=true
  const stats={count:0,hulls:0}
  function submit(cmd,timers,time,coverage,deferred){
    const clear=view=>({view,loadOp:'clear',storeOp:'store'})
    const pass=cmd.beginRenderPass({label:'Moving pressure and wind waves',
      colorAttachments:[clear(view),clear(systems.rough)],...timers.mark('Wakes')})
    if(stats.count){
      pass.setPipeline(draw);pass.setBindGroup(0,binding);pass.draw(6,stats.count)
    }
    systems.draw(pass,stats.hulls,time,coverage,deferred)
    pass.end()
  }
  function step(cmd,c,time,amplitude,timers,coverage,fleet=boats){
    const x=round(c.x*8)/8,z=round(c.z*8)/8
    if(first&&boats.length){
      const integrate=cmd.beginComputePass({label:'Response to moving pressure',...timers.mark('Gravity LUT')})
      integrate.setPipeline(init);integrate.setBindGroup(0,initial)
      integrate.dispatchWorkgroups(16,32,95);integrate.end()
      first=false
    }
    let count=0
    if(c.y<93&&amplitude>0){
      for(const b of fleet){
        if(max(abs(b.pose[3]-x),abs(b.pose[11]-z))>123)continue
        count=course(b,time,x,z,values,count,traffic.poseAt)
      }
    }
    if(count)gpu.write(traces,values.subarray(0,8*count))
    stats.count=count
    stats.hulls=systems.prepare(c,time)
    if(!count&&!stats.hulls)return false
    submit(cmd,timers,time,coverage,false)
    return true
  }
  // When neither vessel field can reach this square, wait for this
  // frame's water mask. The wind bands still animate the distant river.
  // A view over a dry street never needs those fragment invocations.
  function finish(cmd,timers,time,coverage){
    if(!stats.count&&!stats.hulls)submit(cmd,timers,time,coverage,true)
  }
  return {map,view,rain,step,finish,stats,churn:systems.churn}
}
