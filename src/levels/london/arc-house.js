import {register} from './register.js'
const arcs=register('brockie')
// The lamp register is shared with the Blender fittings. Source and aim are
// longitudinal, transverse and height at the working tide, all in metres.
import {mat4} from 'gl-matrix'
import {railPoint,cannon} from './cannon.js'

import {gasMains as mains,yard,yardStart,gasMovement,totalBurners,streetStart,gasWidth,gasHeight,gasCount} from './lighting-plan.js'

export const base=312
export const stride=24
// The gas branch has its own sheet and fixed tile placement. No lamp may
// move between atlas tiles when a foreground wall disappears from view.
export const lotTable=base+4+stride*totalBurners
export const bookingBase=lotTable+gasCount
export const tugBase=bookingBase+4
export const arcFloats=tugBase+12-base
export const depthLayers=gasMovement+Math.ceil((totalBurners-10)/64)
export const frames=arcs.map(({name,source,aim,field,reach,energy},slot)=>{
  const p=railPoint(...source),target=railPoint(...aim)
  const view=mat4.lookAt(mat4.create(),p,target,[0,1,0])
  const matrix=mat4.perspectiveZO(mat4.create(),Math.PI*field/180,1,.54,reach)
  mat4.multiply(matrix,matrix,view)
  return {name,p,matrix,energy,reach,slot}
})
function project({name,source,aim,field,reach,energy},i){
  const view=mat4.lookAt(mat4.create(),source,aim,[0,1,0])
  const matrix=mat4.perspectiveZO(mat4.create(),Math.PI*field/180,1,.291,reach)
  mat4.multiply(matrix,matrix,view)
  return {name,p:source,matrix,energy,reach,slot:frames.length+i}
}
export const lamps=mains.map(project)
export const yardLamps=yard.map((l,i)=>project(l,mains.length+i))
// A conservative disk-to-square test with a one metre rim. Keep a single
// interval per square. The lamp order follows the street round the bend.
export function gasCells(){
  const bounds=new Uint32Array(gasCount)
  for(let j=0;j<gasHeight;j++)for(let i=0;i<gasWidth;i++){
    const x=164+i*8,z=-140+j*8
    let a=totalBurners,b=0
    for(const {p,reach,slot} of lamps){
      if(slot<streetStart)continue
      const dx=Math.max(0,Math.abs(p[0]-x)-4)
      const dz=Math.max(0,Math.abs(p[2]-z)-4)
      if(dx*dx+dz*dz>(reach+1)**2)continue
      a=Math.min(a,slot)
      b=Math.max(b,slot+1)
    }
    bounds[j*gasWidth+i]=b?(a|(b<<8)):0
  }
  return bounds
}
// Independent depth squares. The quarter-resolution live map contains
// the actual moving train, eagle and station traffic. Comparing both on
// the same ray avoids redrawing the entire station in ten passes per frame.
export function port(slot,moving,width){
  if(slot>=10){
    const k=slot-10,across=moving?8:4,span=width/across
    return {layer:moving?gasMovement+(k>>6):9+(k>>4),x:k%across*span,y:Math.floor(k/across)%across*span,span}
  }
  const across=moving?4:2,span=width/across
  return {layer:moving?8:5+(slot>>2),x:slot%across*span,y:Math.floor(slot/across)%across*span,span}
}
export function arcProjectors(makeView,uniform,width){
  if(frames.length!==10||frames.length+lamps.length+yardLamps.length!==totalBurners||width%8)throw Error('Cannon Street and Vintry atlas dimensions')
  new Uint32Array(uniform.buffer,uniform.byteOffset+4*lotTable,gasCount).set(gasCells())
  const lights=[...frames,...lamps,...yardLamps].map(l=>{
    const at=base+4+stride*l.slot
    uniform.set(l.matrix,at)
    uniform.set([...l.p,l.reach*l.reach,...l.energy,1/(l.reach*l.reach)],at+16)
    return {...l,view:makeView(l.name,l.slot>=10?width*.25:width*.5)}
  })
  const blocks=[
    {start:0,end:10,per:4,first:5,live:8,name:'Station'},
    {start:10,end:totalBurners,per:16,first:9,live:gasMovement,name:'Vintry'}
  ]
  const control=uniform.subarray(base,base+4)
  control.set([0,width,0,0])
  const terminus=uniform.subarray(bookingBase,bookingBase+4)
  terminus.fill(0)
  const prior=new Set()
  function illuminate(camera,active,gas=false){
    const x=camera.x-cannon.origin[0],z=camera.z-cannon.origin[1]
    const s=x*cannon.axis[0]+z*cannon.axis[1]
    const t=x*cannon.axis[1]-z*cannon.axis[0]
    // Keep every lamp that can transmit light into the local atmosphere.
    // Fade the whole projection in world space at the far visibility limit.
    const distance=Math.hypot(Math.max(0,-s,s-320),Math.max(0,Math.abs(t)-38),camera.y-16)
    const level=active?Math.min(1,Math.max(0,(418-distance)/116)):0
    control[0]=level*level*(3-2*level)
    const radius=Math.hypot(Math.max(0,191-camera.x,camera.x-322),Math.max(0,-123-camera.z,camera.z+75),camera.y-9)
    // The bridge approach runs south at right angles to the market.
    // Keep the existing far limit of the market at the station hall.
    const approach=Math.hypot(Math.max(0,307-camera.x,camera.x-348),Math.max(0,-82-camera.z,camera.z+2),camera.y-11)
    const v=gas?Math.min(1,Math.max(0,(211-radius)/81,(182-approach)/68)):0
    control[3]=v*v*(3-2*v)
    const d=Math.hypot(s-311,Math.max(0,Math.abs(t)-24),camera.y-16)
    const k=gas?Math.min(1,Math.max(0,(232-d)/81)):0
    terminus[0]=k*k*(3-2*k)
    return control[0]+control[3]+terminus[0]>0
  }
  function cast(begin,draw,projectScreen){
    const render=(pass,l,live)=>{
      const {x,y,span}=port(l.slot,live,width)
      pass.setViewport(x,y,span,span,0,1)
      pass.setScissorRect(x,y,span,span)
      pass.setBindGroup(0,l.view.header)
      draw(pass,l,live)
    }
    // No per-frame light choice. Slot, projection and all four borders
    // remain the same under a seek, slow banking or a reverse approach.
    for(const {start,end,per,first,live,name} of blocks){
      if(!(start===0?control[0]:(control[3]+terminus[0]+yard.length*control[0])))continue
      const active=i=>i<10||!!(i>=yardStart?control[0]:i<streetStart?terminus[0]:control[3])
      for(let i=start;i<end;i++){
        if(!prior.has(first)||active(i))lights[i].view.prepare(lights[i].matrix,12)
      }
      if(!prior.has(first)){
        for(let i=start,k=first;i<end;i+=per,k++){
          const pass=begin(name+' fabric '+k,k)
          for(let j=i;j<Math.min(i+per,end);j++)render(pass,lights[j],false)
          pass.end()
        }
        if(start===0&&projectScreen)projectScreen([lights[2],lights[3]])
        prior.add(first)
      }
      for(let i=start,k=live;i<end;i+=64,k++){
        let pass
        for(let j=i;j<Math.min(i+64,end);j++)if(active(j)){
          pass??=begin(name+' movement',k)
          render(pass,lights[j],true)
        }
        pass?.end()
      }
    }
  }
  function atmosphere(plumes){
    // Exhaust is regenerated on each seek. No optical depth from the
    // previous flight may be visible if this exposure has no locomotive.
    control[2]=control[0]>0?plumes:0
    return control[2]>0
  }
  return {illuminate,cast,atmosphere}
}
