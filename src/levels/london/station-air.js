import {register} from './register.js'
const arcs=register('brockie')
// Host for the beams in the train shed. Bounds, scale and sample count.
// The pass exists only while an arc's cone of light is inside the lens.
import source from './shaders/station-air.wgsl?raw'
import wreath from './shaders/wreath.wgsl?raw'
import {frames,base,stride as lampFloats} from './arc-house.js'
import {signalPlane} from './cannon.js'
import {arcSpectrum} from './north-light.js'
import {yard} from './lighting-plan.js'

import {railPoint,railStation,cannon} from './cannon.js'
export {wreath}
export const stationAir=space=>signalPlane+space+wreath+source
// Smallest sphere around each spherical sector, including the mouth
// of the narrow reflectors fixed to the ridge of the roof.
const shades=arcs.concat(yard).map(({source,aim,field,reach},i)=>{
  const p=i<arcs.length?railPoint(...source):source,q=i<arcs.length?railPoint(...aim):aim
  const d=Math.hypot(...q.map((v,i)=>v-p[i])),half=.5*Math.PI*field/180
  // Narrow roof lamps include the tip of their cone. A sphere about
  // the base alone would cull the bright end when turning underneath.
  const broad=half>=Math.PI/4
  const centre=broad?reach*Math.cos(half):.5*reach/Math.cos(half)
  return {c:p.map((v,i)=>v+(q[i]-v)/d*centre),r:broad?reach*Math.sin(half):centre}
})
export const beamCount=frames.length+yard.length
// An open carbon arc is far whiter than gas. Keep each lamp's own output,
// give it the crater's colour, and repay what its smoke takes on average.
const carbons=frames.map(({energy,slot})=>arcSpectrum(energy,slot,yard.length>0))
export function carbonLight(frame,level){
  for(const {energy,slot} of frames){
    const at=base+4+lampFloats*slot+20
    for(let k=0;k<3;k++)frame[at+k]=energy[k]+(carbons[slot][k]-energy[k])*level
  }
}
// Screen rectangle of all lit cones as [x0,y0,x1,y1] in [0,1], or null.
// A camera inside, or a sphere across the near plane, takes the frame.
export function beamBounds(clip,eye){
  let box=null
  for(const {c,r} of shades){
    const w=clip[3]*c[0]+clip[7]*c[1]+clip[11]*c[2]+clip[15]
    if(w<-r)continue
    if(Math.hypot(c[0]-eye.x,c[1]-eye.y,c[2]-eye.z)<r*1.8)return [0,0,1,1]
    if(w<r+.5)return [0,0,1,1]
    const lo=[1,1],hi=[-1,-1]
    for(let k=0;k<8;k++){
      const p=[c[0]+(k&1?r:-r),c[1]+(k&2?r:-r),c[2]+(k&4?r:-r)]
      const h=clip[3]*p[0]+clip[7]*p[1]+clip[11]*p[2]+clip[15]
      if(h<=.5)return [0,0,1,1]
      for(let a=0;a<2;a++){
        const x=(clip[a]*p[0]+clip[4+a]*p[1]+clip[8+a]*p[2]+clip[12+a])/h
        lo[a]=Math.min(lo[a],x);hi[a]=Math.max(hi[a],x)
      }
    }
    if(lo[0]>=1||lo[1]>=1||hi[0]<=-1||hi[1]<=-1)continue
    const q=[(lo[0]+1)/2,(1-hi[1])/2,(hi[0]+1)/2,(1-lo[1])/2].map(v=>Math.min(1,Math.max(0,v)))
    box=box?[Math.min(box[0],q[0]),Math.min(box[1],q[1]),Math.max(box[2],q[2]),Math.max(box[3],q[3])]:q
  }
  return box
}
// The gas lanterns that stand on the platforms, as position, reach and light in the air.
const poolReach=4.4,poolGain=.13
export function platformWicks(lights){
  const [a,b]=cannon.axis,out=[]
  for(const l of lights){
    const s=railStation(l.pos),t=(l.pos[0]-cannon.origin[0])*b-(l.pos[2]-cannon.origin[1])*a+4.364
    if(l.mount||l.dayOnly||!(l.power>0)||s<92||s>318||Math.abs(t)>31||l.pos[1]<13||l.pos[1]>20)continue
    const e=l.power*1.51/(4*Math.PI)*poolGain
    out.push(...l.pos,poolReach,l.color[0]*e,l.color[1]*e,l.color[2]*e,0)
  }
  return new Float32Array(out)
}
export async function stationAirPass(gpu,globals,module,{shadow,sampler,smog,eddies,eddyTap,trail,optics,quality,lights=[]}){
  const {device,layout,group,pipelineLayout,tex,buffer}=gpu
  const F=GPUShaderStage.FRAGMENT,V=GPUShaderStage.VERTEX
  const stride=[4,2,2][quality.quality],taps=[2,3,10][quality.quality] // most samples a lamp gets on one ray
  const constants={stride,taps}
  const slots=layout('Beams in the shed',[[F,'depth'],[F,'depth',{viewDimension:'2d-array'}],[F,'comparison'],[F,'float',{viewDimension:'2d-array'}],
    [F,'float',{viewDimension:'3d'}],[F,'filtering'],[F,'read-only-storage'],[F,'filtering'],[F,'float'],[V|F,'read-only-storage']])
  const plan=pipelineLayout(globals,slots)
  const one={operation:'add',srcFactor:'one',dstFactor:'one'}
  const make=(label,entryPoint,blend,shape='wide')=>device.createRenderPipelineAsync({label,layout:plan,vertex:{module,entryPoint:shape,constants},
    fragment:{module,entryPoint,constants,targets:[{format:'rgba16float',blend}]}})
  const keep={operation:'add',srcFactor:'zero',dstFactor:'one'} // a pool leaves the ray's length alone
  const [trace,settle,lay,pool]=await Promise.all([make('Beams through the ironwork','traceBeams'),make('Beams settled','settleBeams'),make('Beams over the scene','layBeams',{color:one,alpha:one}),
    make('Gaslight in the air','poolLight',{color:one,alpha:keep},'poolQuad')])
  const wicks=platformWicks(lights),lanterns=wicks.length/8
  const posts=buffer('Platform lanterns',Math.max(32,wicks.byteLength),GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST)
  if(lanterns)gpu.write(posts,wicks)
  let target,still,blank,marching,settling,laying,area=null
  function resize(image){
    target?.destroy();still?.destroy()
    blank??=tex('No beams yet',1,1)
    const w=Math.ceil(image.depth.width/stride),h=Math.ceil(image.depth.height/stride)
    target=tex('Beams',w,h);still=tex('Beams settled',w,h)
    const inputs=beams=>group('Beam inputs',slots,[image.depth,shadow,sampler,smog,eddies,eddyTap,trail,optics,beams,posts])
    marching=inputs(blank);settling=inputs(target);laying=inputs(still)
  }
  function scissor(pass,w,h){
    const x=Math.max(0,Math.floor(area[0]*w)-2),y=Math.max(0,Math.floor(area[1]*h)-2)
    pass.setScissorRect(x,y,Math.min(w,Math.ceil(area[2]*w)+2)-x,Math.min(h,Math.ceil(area[3]*h)+2)-y)
  }
  function trace_(cmd,eye,timers,clip,camera,level){
    area=level>0?beamBounds(clip,camera):null
    if(!area)return false
    const pass=cmd.beginRenderPass({label:'Beams',colorAttachments:[{view:target.createView(),loadOp:'clear',storeOp:'store'}],...timers.mark('Beams')})
    scissor(pass,target.width,target.height)
    pass.setPipeline(trace);pass.setBindGroup(0,eye.header);pass.setBindGroup(1,marching);pass.draw(3)
    if(lanterns){pass.setPipeline(pool);pass.draw(6,lanterns)}
    pass.end()
    const calm=cmd.beginRenderPass({label:'Beams settled',colorAttachments:[{view:still.createView(),loadOp:'clear',storeOp:'store'}],...timers.mark('Beams settled')})
    scissor(calm,still.width,still.height)
    calm.setPipeline(settle);calm.setBindGroup(0,eye.header);calm.setBindGroup(1,settling);calm.draw(3);calm.end()
    return true
  }
  function lay_(pass,eye,image){
    if(!area)return
    scissor(pass,image.rising.width,image.rising.height)
    pass.setPipeline(lay);pass.setBindGroup(0,eye.header);pass.setBindGroup(1,laying);pass.draw(3)
  }
  return {resize,trace:trace_,lay:lay_}
}
