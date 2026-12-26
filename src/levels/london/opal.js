// Reproject the actual screen into the two entrance lamps. Store its
// transmission in the two vacant quadrants below lamps 8 and 9. With
// the gable separate, a wall behind a bar still stops the entire beam.
import {penumbraCoefficients} from './screen-plane.js'
import code from './shaders/opal.wgsl?raw'

export async function opalProjection(gpu,width,atlas){
  const {device,group,tex,shader,buffer}=gpu
  const n=width/2
  const module=await shader('Gable transmission',code)
  const create=(entryPoint,targets,depthStencil)=>device.createRenderPipelineAsync({
    label:'Opal globe • '+entryPoint,layout:'auto',
    vertex:{module,entryPoint:'quad'},fragment:{module,entryPoint,targets},depthStencil
  })
  const [first,second]=await Promise.all([
    create('horizontal',[{format:'r16float'}]),
    create('vertical',[],{format:'depth32float',depthWriteEnabled:true,depthCompare:'always'})
  ])
  let disposable=null
  function record(cmd,lights,draw){
    const coeffs=buffer('Globe diameters',new Float32Array(lights.flatMap(penumbraCoefficients)),GPUBufferUsage.UNIFORM)
    const metal=tex('Gable bars',width,n,'depth32float')
    const soft=tex('Gable horizontal spread',width,n,'r16float')
    disposable=[metal,soft,coeffs]
    const raw=cmd.beginRenderPass({label:'Glazing bars',colorAttachments:[],depthStencilAttachment:{
      view:metal.createView(),depthClearValue:1,depthLoadOp:'clear',depthStoreOp:'store'}})
    for(const [index,light] of lights.entries()){
      raw.setViewport(index*n,0,n,n,0,1)
      raw.setScissorRect(index*n,0,n,n)
      raw.setBindGroup(0,light.view.header)
      draw(raw,light)
    }
    raw.end()
    const blur=cmd.beginRenderPass({label:'Arc width',colorAttachments:[{
      view:soft.createView(),loadOp:'clear',storeOp:'store'}]})
    blur.setPipeline(first)
    blur.setBindGroup(0,group('Bars',first.getBindGroupLayout(0),[metal,coeffs]))
    blur.draw(3)
    blur.end()
    const stamp=cmd.beginRenderPass({label:'Through the screen',colorAttachments:[],depthStencilAttachment:{
      view:atlas,depthLoadOp:'load',depthStoreOp:'store'}})
    stamp.setViewport(0,n,width,n,0,1)
    stamp.setScissorRect(0,n,width,n)
    stamp.setPipeline(second)
    stamp.setBindGroup(0,group('Bars and aperture',second.getBindGroupLayout(0),[metal,coeffs,soft]))
    stamp.draw(3)
    stamp.end()
  }
  function submitted(){
    if(disposable){
      for(const part of disposable)part.destroy()
      disposable=null
    }
  }
  return {record,submitted}
}
