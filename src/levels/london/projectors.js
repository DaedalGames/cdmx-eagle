import {register} from './register.js'
const weather=register('bank')
// The game and the geometric coverage check use the same eye, river and
// three static light projections. The close and district maps advance on
// different travel thresholds. A cut or a change of look renews both.
import {mat4,vec3} from 'gl-matrix'

const {max,round,abs}=Math
export const dayAxis=[.874,.247,.418]
// Advection shared with smoke, mist, impact rings and rain in flight.
// The shelter field looks upwind along the falling drops.
export const rainSpeed=[2.48,-8.12,1.59]
const upwind=vec3.normalize(vec3.create(),rainSpeed.map(n=>-n))
// Velocity towards the arriving rain in world metres/second. Guided shots
// encode the flight tangent as pitch and yaw. Free flight has a separate
// velocity slope and side slip, even when the head stays on the target.
// Avoid previous-frame deltas so a seek or a camera cut cannot wet a wing.
export function incidentRain(frame,state){
  const az=state.yaw+(state.manual?(state.slip??0):0)
  const el=state.manual?(state.slope??state.pitch):state.pitch
  const along=state.speed*Math.cos(el)
  const x=-along*Math.sin(az)-rainSpeed[0]
  const y=state.speed*Math.sin(el)-rainSpeed[1]
  const z=-along*Math.cos(az)-rainSpeed[2]
  frame[300]=x;frame[301]=y;frame[302]=z;frame[303]=Math.hypot(x,y,z)
}
export function slantRain(frame,m){
  for(let row=0;row<3;row++)for(let j=0;j<4;j++)frame[288+4*row+j]=m[4*j+row]
}
const day=vec3.normalize(vec3.create(),dayAxis)
// Through the moving opening above the river. City maps, close
// shadows and the stored cloud integral use one incident direction.
export const moonAxis=weather.moon
const moon=vec3.normalize(vec3.create(),moonAxis)
function sunClip(center,half,range,pixels,light=day){
  const m=mat4.create(),p=mat4.create(),eye=vec3.scaleAndAdd(vec3.create(),center,light,range)
  mat4.lookAt(m,eye,center,[0,1,0])
  // Quantize only the coordinates on the light's image plane. Depth remains
  // continuous when the camera is banking or gaining altitude.
  const step=2*half/pixels
  for(const i of [12,13])m[i]=round(m[i]/step)*step
  mat4.orthoZO(p,-half,half,-half,half,0,range*2)
  return mat4.multiply(m,p,m)
}

function halton(index,base){
  let f=1,n=0
  while(index>0){
    f/=base;n+=(index%base)*f;index=Math.floor(index/base)
  }
  return n
}
export function apertureJitter(camera,history,W,H,jitter=1){
  camera.update((halton(history%16+1,2)-.5)*2*jitter/W,(halton(history%16+1,3)-.5)*2*jitter/H)
}
// The guided camera may start at any sample. Rebuild the same
// shadow centres it would have retained from an uncut flight. There is
// one schedule for both looks. It never supplies poses to a free pilot.
function leaveDistrict(c,previous){
  return Math.hypot(c.x-previous[0],c.z-previous[2])>46||abs(c.y-previous[1])>42
}
function leaveNear(x,y,z,previous){
  return Math.hypot(x-previous[0],y-previous[1],z-previous[2])>5.55
}
// The old roof maps have over 90 m of margin. Do not rebuild the
// district, zenith and upwind maps on one submission. At night, update
// the latter two as the eye travels 0.62 m and 1.29 m past the crossing.
// Both use the identical snapped origins as before. Distance rather than
// a frame counter keeps a held view, repeated preroll and free flight in
// agreement. A seek restores all three origins in the first exposure.
function roofStage(x,y,z,ward){
  const r2=(x-ward[0])**2+(y-ward[1])**2+(z-ward[2])**2
  return r2>1.29**2?2:r2>.62**2?1:0
}
export function reelSampling(film){
  let ward,near,roof,rain,base=0,entry=null
  const moments=film?.track.map(({eye,view},index)=>{
    const [x,y,z]=eye
    const [u,v,w]=view
    const k=14/Math.hypot(u,v,w)
    const a=x+k*u,b=y+k*v,c=z+k*w
    if(!ward||leaveDistrict({x,y,z},ward))ward=vec3.fromValues(x,y,z)
    const level=roofStage(x,y,z,ward)
    if(!roof||level>=1)roof=ward
    if(!rain||level>=2)rain=ward
    if(!near||leaveNear(a,b,c,near))near=vec3.fromValues(a,b,c)
    return {ward,near,roof,rain,index}
  })
  function match(camera,time){
    if(!moments)return null
    const f=(time-(film.epoch??0))*film.fps,i=round(f)
    if(abs(f-i)>.0001||!moments[i])return null
    const {eye,view}=film.track[i]
    const c=camera.position,d=camera.getWorldDirection()
    if(Math.hypot(c.x-eye[0],c.y-eye[1],c.z-eye[2])>.0001)return null
    if(Math.hypot(d.x-view[0],d.y-view[1],d.z-view[2])>.0001)return null
    return moments[i]
  }
  return function sample(camera,time,dt,history,directed){
    if(history===0){
      base=0;entry=directed?match(camera,time):null
      return {seed:entry,phase:0}
    }
    // Preserve the first exposure and multi-sample still sequence. On
    // forward motion align aperture, haze and grain to the source film,
    // then advance once per submission, including handover to free flight.
    if(dt>0&&entry&&directed){
      // A preroll clamped to frame 1 may expose that pose many times.
      // Discard its extra phase only when forward travel first resumes.
      const aligned=match(camera,time)
      base=(aligned?.index??entry.index+1)-history
      entry=null
    }
    return {seed:null,phase:base+history}
  }
}
export function projectors(shadowSize=2048,closeSize=2048,skySize=2048,quillSize=768){
  const mirrorVP=mat4.create(),reflection=mat4.fromScaling(mat4.create(),[1,-1,1])
  const nearCentre=vec3.create(),centre=vec3.create(),matrices=[]
  let pendingRoof=false,pendingRain=false
  return function project(camera,p,night,cut,seed=null){
    const c=camera.position,reset=cut||!matrices.length
    const sun=night?moon:day
    mat4.multiply(mirrorVP,camera.matrix,reflection)
    for(let k=0;k<16;k+=4){mirrorVP[k]/=1.207;mirrorVP[k+1]/=1.207}
    const moves=reset||leaveDistrict(c,centre)
    if(moves){
      if(reset&&seed)vec3.copy(centre,seed.ward)
      else vec3.set(centre,c.x,c.y,c.z)
      const [x,y,z]=centre
      matrices[0]=sunClip([x,max(13,y*.39),z],218,620,shadowSize,sun)
      pendingRoof=pendingRain=true
    }
    const level=night?roofStage(c.x,c.y,c.z,centre):2
    const zenith=reset||(pendingRoof&&level>=1)
    const shelter=reset||(pendingRain&&level>=2)
    if(zenith){
      const start=reset&&night&&seed?.roof?seed.roof:centre
      matrices[2]=sunClip([start[0],18,start[2]],168,380,skySize,[.001,.99996,.0089])
      pendingRoof=start!==centre&&start!==seed.ward
    }
    if(shelter){
      const start=reset&&night&&seed?.rain?seed.rain:centre
      matrices[4]=sunClip([start[0],max(17.,start[1]*.54),start[2]],141,300,shadowSize,upwind)
      pendingRain=start!==centre&&start!==seed.ward
    }
    const d=camera.getWorldDirection()
    // Lock the static projection until its filter margin is consumed.
    // Dynamic casters are composited into a fresh copy for every instant.
    const nx=c.x+d.x*14,ny=c.y+d.y*14,nz=c.z+d.z*14
    const rebase=reset||leaveNear(nx,ny,nz,nearCentre)
    if(rebase){
      if(reset&&seed)vec3.copy(nearCentre,seed.near)
      else vec3.set(nearCentre,nx,ny,nz)
      matrices[1]=sunClip(nearCentre,38,229,closeSize,sun)
    }
    // A 3.36 m crop at the player's light-space position resolves the
    // stacked vanes. The large near map still casts onto streets and water.
    matrices[3]=sunClip([p.x,p.y,p.z],1.68,4,quillSize,sun)
    return {sun,mirrorVP,matrices,d,moves,zenith,shelter,rebase}
  }
}
