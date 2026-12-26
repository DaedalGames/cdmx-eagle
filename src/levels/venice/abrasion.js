import {projectedTraces} from './reveals.js'
import code from './shaders/abrasion.wgsl?raw'
import {capacity,rubPath} from './rub-path.js'

// Draw on the same linear, pre-atmosphere attachment as the wet film.
// No extra full-frame render pass. No uploads or draws on clear flights.
export async function abrasion(gpu,globals,frame,pipeline){
  const F=GPUShaderStage.FRAGMENT,V=GPUShaderStage.VERTEX
  const region=gpu.layout('Contacted surfaces',[[V|F,'uniform'],[F,'depth'],[F,'uint'],[F,'float']])
  const module=await gpu.shader('Lime and timber abrasions',frame+code.replace('RUB_CAPACITY',String(capacity)))
  const blend={color:{operation:'add',srcFactor:'src-alpha',dstFactor:'one-minus-src-alpha'},
    alpha:{operation:'add',srcFactor:'zero',dstFactor:'one'}}
  const brush=await pipeline('Scored surfaces',module,gpu.pipelineLayout(globals,region),
    'sweepBound','disturb',[{format:'rgba16float',blend}])
  const store=new Float32Array(16*capacity)
  const records=gpu.buffer('Visible face marks',store.byteLength,GPUBufferUsage.UNIFORM|GPUBufferUsage.COPY_DST)
  let group
  return {
    setup(image){group=gpu.group('Collision material',region,[records,image.depth,image.facets,image.color])},
    mark(pass,header,state,eye,controls){
      const n=controls.abrasion!==0?rubPath(store,projectedTraces(gpu,state),eye):0
      gpu.info.faceMarks=n
      if(n===0)return
      gpu.write(records,store.subarray(0,n*16))
      pass.setPipeline(brush)
      pass.setBindGroup(0,header)
      pass.setBindGroup(1,group)
      pass.draw(6,n)
    }
  }
}
