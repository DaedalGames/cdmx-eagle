// Both London views use this one optical track. Euler extraction is the inverse
// of the native Camera.update Y-X-Z rotation, so handing off to the live chase
// does not need a different projection or a synthetic view matrix.
import {mat4,vec3,quat} from 'gl-matrix'
import {smooth} from '../../native/math.js'
import {resumeLens} from '../../native/passage.js'
import {neckShift} from './neck-pose.js'
import {handoff} from '../../native/soaring.js'
import {birdBones} from '../../native/digits.js'
import {clamp} from '../../flight.js'
const {asin,atan2,hypot,atan,PI}=Math
const stride=(birdBones+1)*12, dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
function affine(m,a,i,t,start){
  for(let j=0;j<12;j++){
    const k=i+j
    m[(j%4)*4+(j>>2)]=a[k]+(a[k+start]-a[k])*t
  }
  return m
}
const mix=(a,b,f)=>a+f*(b-a)
export function compose(film,baked,cam,eagle,pilot){
  const {track,frames,fps}=film
  if(track.length!==frames||baked.length!==frames*stride)throw Error('Incomplete London flight and 86-bone action')
  const root=mat4.create(),joint=mat4.create()
  const bones=Array.from({length:birdBones},(_,i)=>eagle.palette.subarray(i*16,i*16+16))
  const V=(a,b,f)=>[mix(a[0],b[0],f),mix(a[1],b[1],f),mix(a[2],b[2],f)]
  const state=pilot.state
  let current=0
  const entry=eagle.palette.slice(),visual=entry.slice()
  const from=quat.create(),to=quat.create(),scale=vec3.create(),anchor=vec3.create()
  const launch=Array.from({length:birdBones},(_,i)=>entry.subarray(i*16,i*16+16))
  const articulated=Array.from({length:birdBones},(_,i)=>visual.subarray(i*16,i*16+16))
  const origin=vec3.create(),lift=new Float64Array(3)
  let span=1,transfer=false
  function display(){
    if(!state.manual)return eagle.display=eagle.palette
    const adapted=transfer?smooth(0,.32,state.elapsed):1
    const centre=[state.p.x,state.p.y,state.p.z]
    // The original Canelo solver owns the full pose and the conservative
    // reach of the claws. Fit the rig to the same measured wingspan as
    // the rehearsal without changing the moving collision frame.
    for(let i=0;i<birdBones;i++){
      const m=bones[i],q=articulated[i],a=launch[i]
      if(adapted<1){
        mat4.getRotation(from,a);mat4.getRotation(to,m)
        quat.normalize(from,from);quat.normalize(to,to)
        quat.slerp(to,from,to,adapted)
        mat4.getScaling(scale,m);vec3.scale(scale,scale,span)
        for(let k=0;k<3;k++)anchor[k]=centre[k]+mix(a[12+k]-origin[k],(m[12+k]-centre[k])*span,adapted)
        mat4.fromRotationTranslationScale(q,to,anchor,scale)
      }else{
        for(let j=0;j<12;j++)q[j]=m[j]*span
        for(let k=0;k<3;k++)q[12+k]=centre[k]+(m[12+k]-centre[k])*span
        q[15]=1
      }
    }
    // The directed pose already contains the lift. Blend just the
    // manual contribution during handover. The controller's own palette
    // remains authoritative for contact and cannot accumulate offsets.
    neckShift(lift,bones[0],bones[57],state,span)
    for(let k=0;k<3;k++)articulated[57][12+k]+=lift[k]*span*adapted
    return eagle.display=visual
  }
  function pose(frame){
    current=clamp(frame,1,frames)
    const i=Math.min(frames-2,Math.floor(current-1)),u=current-1-i
    const s=track[i],t=track[i+1]
    const eye=V(s.eye,t.eye,u),up=V(s.up,t.up,u),d=V(s.view,t.view,u),p=V(s.pos,t.pos,u),aim=V(s.aim,t.aim,u)
    const yaw=atan2(-d[0],-d[2]),pitch=atan2(d[1],hypot(d[0],d[2]))
    const right=[Math.cos(yaw),0,-Math.sin(yaw)]
    const u0=[-right[2]*Math.sin(pitch),Math.cos(pitch),right[0]*Math.sin(pitch)]
    const roll=atan2(-dot(right,up),dot(u0,up))
    cam.position.set(...eye);cam.rotation.set(pitch,yaw,roll)
    cam.fov=2*atan(.5*Math.max(20.25,36/cam.aspect)/mix(s.lens,t.lens,u))*180/PI
    state.p.set(...p)
    state.yaw=atan2(-aim[0],-aim[2]);state.pitch=asin(clamp(aim[1],-1,1))
    state.glide=state.pitch;state.bank=mix(s.bank,t.bank,u)
    state.speed=mix(s.speed,t.speed,u);state.elapsed=(current-1)/fps
    state.phase=mix(s.phase,t.phase,u);state.strokePower=mix(s.stroke,t.stroke,u)
    state.load=mix(s.load,t.load,u);state.altitude=p[1];state.manual=false;state.directed=true
    eagle.root.position.copy(state.p);eagle.root.rotation.set(state.pitch,state.yaw,state.bank)
    eagle.root.visible=true
    eagle.display=eagle.palette
    const j=stride*i
    affine(root,baked,j,u,stride)
    for(let b=0;b<birdBones;b++){
      affine(joint,baked,j+12+b*12,u,stride)
      mat4.multiply(bones[b],root,joint)
    }
    return state
  }
  function free(frame=current){
    const {p,speed,yaw,pitch,bank,phase,strokePower,load}=pose(frame)
    const eye=cam.position.clone(),rotation=cam.rotation.clone(),fov=cam.fov
    const d=eye.clone().sub(p)
    transfer=true;entry.set(eagle.palette);origin.set(p.array())
    span=hypot(root[0],root[1],root[2])
    pilot.reset(...p.array(),yaw,speed)
    // The Blender performance has a continuously increasing phase. The
    // native stroke solver expects one turn and starts its own time at zero.
    Object.assign(state,{firstDive:false,phase:phase%(2*PI),strokePower,load,pitch,bank,slope:pitch,
      glide:pitch,directed:false,airStart:(film.epoch??0)+(current-1)/fps})
    pilot.update(0,state.elapsed,{},false,0)
    cam.position.copy(eye);cam.rotation.copy(rotation);cam.fov=fov
    // Seed Canelo's native chase springs from the shot's actual boom.
    resumeLens(state,cam,d)
    eagle.display=entry
    return state
  }
  function place(site){
    // No rail velocity, camera boom or launch-pose blend at a local
    // departure. Start the actual pilot with the same measured wingspan.
    pose(site.frame)
    span=hypot(root[0],root[1],root[2]);transfer=false
    pilot.reset(...site.pos,site.yaw,site.speed)
    Object.assign(state,{firstDive:false,reelArm:0,load:1,airStart:(current-1)/fps})
    handoff(state)
    pilot.update(0,state.airStart,{},true,0)
    display()
    return state
  }
  return {pose,free,place,display,frames,fps,film,get frame(){return current}}
}
