// Both indirect passes use the actual camera's depth pyramid. In play, no
// asynchronous readback or delayed visibility guess is used. Diagnostics
// can request the genuine post-cull draw counts after a review capture.
import {waterMask} from './water-mask.js'
import {thickness} from './visibility.js'
import depthField from '../../native/shaders/depth-field.wgsl?raw'
import select from './shaders/river-aperture.wgsl?raw'
const {min,max,ceil}=Math
function quantity(o){
 const pieces=max(1,o.pages?.day.length||0,o.pages?.night.length||0)
 return max(1,o.bounds?.length||0)*pieces
}
async function groups(gpu,globals,module,maximum,field,river){
 const {device,layout,pipelineLayout,group,buffer}=gpu
 const C=GPUShaderStage.COMPUTE,U=GPUBufferUsage
 const label=river?'Reflected':'Street'
 const args=buffer(label+' draw arguments',maximum*20,U.STORAGE|U.INDIRECT|U.COPY_SRC)
 const rows=new Float32Array(4+maximum*12),indices=new Uint32Array(rows.buffer)
 const spans=buffer(label+' extents',rows.byteLength,U.STORAGE|U.COPY_DST)
 const demand=layout(label+' bounds',[[C,'read-only-storage'],[C,'read-only-storage'],[C,'storage']])
 const input=group(label+' aperture',demand,[field,spans,args])
 const reduce=await device.createComputePipelineAsync({label:label+' coverage',layout:pipelineLayout(globals,demand),
   compute:{module,entryPoint:river?'selectRiver':'selectCity'}})
 let count=0
 function include(o,firstInstance,instances,first,length){
  const a=4+12*count++
  if(o.bounds){
   const start=firstInstance-o.base,end=start+instances
   for(let k=0;k<3;k++){
    let lo=Infinity,hi=-Infinity
    for(let i=start;i<end;i++){
     lo=min(lo,o.bounds[i].min[k]);hi=max(hi,o.bounds[i].max[k])
    }
    rows[a+k]=lo;rows[a+4+k]=hi
   }
  }else{
   rows.set(o.min,a);rows.set(o.max,a+4)
  }
  indices[a+3]=length;indices[a+7]=first;indices[a+8]=firstInstance;indices[a+9]=instances
 }
 function classify(cmd,header,records){
   count=0
   for(const {o,firstInstance,instances,pages} of records){
    if(pages)for(const page of pages)include(page.min?page:o,firstInstance,instances,page.first,page.count)
    else include(o,firstInstance,instances,o.first||0,o.ne)
   }
   if(count>maximum)throw Error(label+' list exceeds object count')
   if(!count)return
   indices[0]=count
   gpu.write(spans,rows.subarray(0,4+count*12))
   const pass=cmd.beginComputePass({label:label+' visibility'})
   pass.setPipeline(reduce);pass.setBindGroup(0,header);pass.setBindGroup(1,input)
   pass.dispatchWorkgroups(ceil(count/64));pass.end()
 }
 async function measure(){
   const data=buffer('Read visible '+label,64+20*count,U.COPY_DST|U.MAP_READ)
   const cmd=device.createCommandEncoder()
   if(river)cmd.copyBufferToBuffer(field,43520*4,data,0,64)
   if(count)cmd.copyBufferToBuffer(args,0,data,64,20*count)
   device.queue.submit([cmd.finish()])
   await data.mapAsync(GPUMapMode.READ)
   const view=new Uint32Array(data.getMappedRange())
   let triangles=0,inputTriangles=0,draws=0,wet=0
   if(river)for(let i=0;i<16;i++)for(let n=view[i];n;n&=n-1)wet++
   for(let i=0;i<count;i++){
    const a=16+5*i
    triangles+=view[a]*view[a+1]/3
    inputTriangles+=indices[7+12*i]*indices[13+12*i]/3
    if(view[a+1])draws++
   }
   data.unmap();data.destroy()
   return {inputDraws:count,inputTriangles,draws,triangles,wet:river?wet:undefined}
 }
 return {args,classify,measure}
}
export async function riverAperture(gpu,globals,header,objects,shelter=null,raised=false){
 const maximum=objects.reduce((n,o)=>n+quantity(o),1)
 const [occluders,module]=await Promise.all([thickness(gpu,depthField,shelter?.data||new Float32Array(8)),
   gpu.shader('Current silhouettes',header+select)])
 if(shelter)shelter.data=null
 const field=occluders.pyramid
 const [mask,city,mirror]=await Promise.all([waterMask(gpu,header,globals,field),
  groups(gpu,globals,module,maximum,field,false),groups(gpu,globals,module,maximum,field,true)])
 // The two reflected views are submitted in one command buffer. Keep
 // separate indirect lists, since queue.writeBuffer precedes all draws.
 let pound
 if(raised){
   const U=GPUBufferUsage
   const storage=gpu.buffer('Dock footprint',(43520+17+512)*4,U.STORAGE|U.COPY_DST|U.COPY_SRC)
   const [cover,draws]=await Promise.all([waterMask(gpu,header,globals,storage,undefined,true),
     groups(gpu,globals,module,maximum,storage,true)])
   pound={args:draws.args,measure:draws.measure,limit:cover.limit,resize:cover.resize,
     classify(cmd,eye,records){cover.generate(cmd,eye);draws.classify(cmd,eye,records)}}
 }
 let draw,active=0
 function front(cmd,eye,camera,records){
  draw??=occluders.scope('Stone shelters',eye.block)
  draw(cmd,pass=>{
    active=shelter.draw(camera.matrix,camera.position,(first,count)=>pass.drawIndexed(36,count,0,0,first))
  })
  city.classify(cmd,eye.header,records)
 }
 function classify(cmd,header,records){
   mask.generate(cmd,header);mirror.classify(cmd,header,records)
 }
 async function street(){
  return {...await city.measure(),blockers:active}
 }
 return {pound,args:mirror.args,opaque:city.args,field,front,classify,measure:mirror.measure,street,resize:mask.resize,limit:mask.limit}
}
