import {atmosphericWaves} from './ripples.js'
import {pressureFields} from './waterline.js'
import {hullFamily} from './harbour.js'
import raw from './shaders/kelvin.wgsl?raw'
const {abs,min,max,round}=Math
export async function kelvin(gpu,traffic,source,blend){
  const churn=gpu.tex('Wash and wind slopes',768,768,'rgba16float')
  const rough=churn.createView()
  const [air,ships]=await Promise.all([atmosphericWaves(gpu),source?pressure(gpu,traffic,source,blend):null])
  function draw(pass,n,time,coverage,deferred){
    if(n)ships.draw(pass,n)
    air(pass,time,coverage,deferred)
  }
  return {churn,rough,draw,prepare:ships?.prepare||(()=>0)}
}

async function pressure(gpu,traffic,source,blend){
  const {device,buffer,shader,layout,group,pipelineLayout}=gpu
  const {layers,width,height,image}=source
  const field=device.createTexture({label:'Vessel pressure systems',format:'rgba8unorm',size:[width,height,layers.length],
    usage:GPUTextureUsage.COPY_DST|GPUTextureUsage.TEXTURE_BINDING})
  if(image.byteLength!==width*height*layers.length*4)throw Error('Incomplete 16-bit wake field')
  device.queue.writeTexture({texture:field},image,{bytesPerRow:width*4,rowsPerImage:height},[width,height,layers.length])
  const entries=pressureFields(traffic.boats,layers)
  const data=new Float32Array(entries.length*16)
  const motions=buffer('Vessels over water',data.byteLength,GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST)
  const V=GPUShaderStage.VERTEX,F=GPUShaderStage.FRAGMENT
  const waveLayout=layout('Waterline and exposed trail',[[V|F,'read-only-storage'],[F,'float',{viewDimension:'2d-array'}],[F,'filtering']])
  const bind=group('Bow, counter and paddle wash',waveLayout,[motions,field,device.createSampler({minFilter:'linear',magFilter:'linear'})])
  const program=await shader('Kelvin cusp',raw)
  const pipeline=await device.createRenderPipelineAsync({label:'Vessel wakes',layout:pipelineLayout(waveLayout),
    vertex:{module:program,entryPoint:'wakeCorner'},fragment:{module:program,entryPoint:'wakeField',targets:['rgba16float','rgba16float'].map(format=>({format,blend:{color:blend,alpha:blend}}))}})
  function prepare(c,time){
    const x=round(c.x*8)/8,z=round(c.z*8)/8
    let n=0
    if(c.y<95)for(const {l,i,actor} of entries){
      const m=actor.pose
      if(max(abs(m[3]-x),abs(m[11]-z))>54+l.span)continue
      const powered=actor.funnels?.length?(hullFamily(actor.kind)==='paddle'?2:1):0
      const wake=actor.pace??1
      if(wake<.0001)continue
      data.set([m[3]-x,m[11]-z,m[0],m[8],l.origin,l.span,l.breadth,i,l.width/width,l.height/height,wake*wake,powered,
        actor.length,actor.beam,Math.abs(actor.drive),(traffic.service?.clock(actor.id,time)??time)+(actor.id%19)*.723],n++*16)
    }
    if(n)gpu.write(motions,data.subarray(0,n*16))
    return n
  }
  function draw(pass,n){
    pass.setPipeline(pipeline);pass.setBindGroup(0,bind);pass.draw(6,n)
  }
  return {prepare,draw}
}
