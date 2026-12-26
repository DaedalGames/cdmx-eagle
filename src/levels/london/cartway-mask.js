// The street camera fits a plane to the ground below the eye. A railway,
// roof or deck may hide every receiver on that plane. Test the actual
// eye image and reject entire draws on the GPU before processing vertices.
// This is independent of the camera route and needs no visibility history.
const coverage=`
struct Draw {length:u32, instances:u32, first:u32, offset:i32, base:u32}
struct Street {visible:atomic<u32>, draws:array<Draw>}
@group(1) @binding(0) var depth:texture_depth_2d;
@group(1) @binding(1) var surfaceKey:texture_2d<f32>;
@group(1) @binding(2) var<storage,read_write> street:Street;
@compute @workgroup_size(8,8)
fn paving(@builtin(global_invocation_id) id:vec3u){
  let pixel=vec2i(id.xy);
  if(any(id.xy>=textureDimensions(depth))){return;}
  // Only horizontal tags call the street camera. The later glazing pass
  // can retire a tag. It can never add a new horizontal receiver.
  if(textureLoad(surfaceKey,pixel,0).a>-.5){return;}
  let z=textureLoad(depth,pixel,0);
  let d=viewDepth(z);
  if(d>107.){return;}
  let p=projectBack((vec2f(id.xy)+.5)/f.screen.xy,z);
  let grade=f.bank.x+dot(p.xz-f.focus.xz,f.bank.yz);
  // Bound the widest night lobe (.92 * (1 + .058*d)) with extra room
  // for interpolation. The daytime aperture is a subset of this.
  if(abs(p.y-grade)<1.+.055*d){atomicStore(&street.visible,1u);}
}
@compute @workgroup_size(64)
fn filterDraws(@builtin(global_invocation_id) id:vec3u){
  if(id.x<arrayLength(&street.draws)&&atomicLoad(&street.visible)==0u){
    street.draws[id.x].instances=0u;
  }
}
`
export async function reflectedPaving(gpu,globals,header){
  const {device,shader,group,buffer,layout,pipelineLayout}=gpu
  const module=await shader('Wet ground in view',header+coverage)
  const C=GPUShaderStage.COMPUTE,U=GPUBufferUsage
  const input=layout('Street aperture',[[C,'depth'],[C,'float'],[C,'storage']])
  const plan=pipelineLayout(globals,input)
  const [test,strip]=await Promise.all(['paving','filterDraws'].map(entryPoint=>
    device.createComputePipelineAsync({label:entryPoint,layout:plan,compute:{module,entryPoint}})))
  let depth,color,bindings,args,data
  function resize(z,c){
    depth=z;color=c
    bindings=null
  }
  function classify(cmd,header,records){
    let n=0
    for(const item of records)n+=item.pages?.length??1
    if(!n)return null
    if(!data||data.length<1+5*n){
      args?.destroy()
      data=new Uint32Array(1+5*2**Math.ceil(Math.log2(n)))
      args=buffer('Reflections in the wet street',data.byteLength,U.COPY_DST|U.INDIRECT|U.STORAGE)
      bindings=null
    }
    bindings??=group('Paving in view',input,[depth,color,args])
    let k=1
    for(const {o,pages,firstInstance,instances} of records){
      if(pages){
        for(const {count,first} of pages){
          data[k]=count;data[k+1]=instances;data[k+2]=first;data[k+4]=firstInstance;k+=5
        }
      }else{
        data[k]=o.ne;data[k+1]=instances;data[k+2]=o.first||0;data[k+4]=firstInstance;k+=5
      }
    }
    gpu.write(args,data.subarray(0,k))
    const pass=cmd.beginComputePass({label:'Street reflection receivers'})
    pass.setBindGroup(0,header);pass.setBindGroup(1,bindings)
    pass.setPipeline(test);pass.dispatchWorkgroups(Math.ceil(depth.width/8),Math.ceil(depth.height/8))
    pass.setPipeline(strip);pass.dispatchWorkgroups(Math.ceil(n/64));pass.end()
    return args
  }
  return {resize,classify}
}
