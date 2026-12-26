import {casementLeaves,latchStrike} from './casement-leaves.js'
// Thin, removable glass needs the actual scene behind it. Submit these
// leaves over the resolved opaque colour, with the same depth and lens
// as the eagle. The rails, hinges and locks remain solid scene objects.
import glassCode from './shaders/rulli.wgsl?raw'
export async function glassworks(gpu,city,header,globals,pipeline,targets,depth){
 const openings=[]
 for(const r of city.plan?.rooms||[]){
   if(r.screenStyle!=='glazing'||!r.screen)continue
   openings.push(...casementLeaves(r))
 }
 if(!openings.length)return null
 const stride=20,vertices=2*7*12*4*3
 const data=new Float32Array(openings.length*stride)
 const panes=gpu.buffer('Window planes and fractures',data,GPUBufferUsage.VERTEX|GPUBufferUsage.COPY_DST)
 const code=await gpu.shader('Glaziers at Rialto',header+glassCode)
 const layout=[{arrayStride:stride*4,stepMode:'instance',attributes:[0,1,2,3,4].map(i=>({shaderLocation:i,offset:i*16,format:'float32x4'}))}]
 const material=await pipeline('Leaded glass',code,gpu.pipelineLayout(globals),'paneVertex','leadCame',targets,depth,layout)
 return (pass,state,eye)=>{
   let n=0
   for(const r of openings){
     if((r.x-eye.x)**2+(r.y-eye.y)**2+(r.z-eye.z)**2>68**2)continue
     const e=latchStrike(state.screens?.get(r.id),r),age=e?state.elapsed-e.at:-1
     const i=stride*n++
     data.set([r.x,r.y,r.z,r.face,r.half,r.h,r.side,r.seed,r.floor,age,e?.force??0,e?.direction??0,
       e?.u??0,e?e.y-r.y:0,e?.across??0,e?.up??0,r.fold,0,0,0],i)
   }
   if(!n)return
   gpu.device.queue.writeBuffer(panes,0,data,0,stride*n)
   pass.setPipeline(material);pass.setVertexBuffer(0,panes);pass.draw(vertices,n)
 }
}
