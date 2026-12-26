// Droplets leave the bow wave, wheel floats or screw race. One short
// record describes each source. Droplet histories use the same motion
// clock as the wheels and continue correctly after jumps in the film.
import {hullFamily} from './harbour.js'

export const sprayFloats=16
export const sprayCount=384
export const floatStep=Math.PI/6
export const wheelRate=3.4323
export const clearAngle=Math.PI-Math.asin(1.024/1.407)

export function steamSpray(traffic){
  const bodies=traffic.boats.filter(b=>b.drive>0&&b.funnels?.length)
  const capacity=Math.max(1,bodies.reduce((n,b)=>n+2+Math.max(1,b.wheels?.length||0),0))
  const data=new Float32Array(capacity*sprayFloats),old=new Float32Array(12)
  function collect(c,t){
    if(c.y>42)return data.subarray(0,0)
    let k=0
    for(const b of bodies){
      const m=b.pose,pace=b.pace??1
      if(pace<.04)continue
      if(Math.max(Math.abs(m[3]-c.x),Math.abs(m[11]-c.z))>46+.5*b.length)continue
      const clock=traffic.service?.clock(b.id,t)??t
      const period=.228
      traffic.poseAt(b.id,Math.max(0,t-period),old)
      const length=Math.hypot(m[0],m[8]),x=m[0]/length,z=m[8]/length
      const dt=Math.max(.01,Math.min(period,t))
      const paddle=hullFamily(b.kind)==='paddle'
      const halfWidth=paddle?2.25:.5*b.beam
      const add=(kind,u,v,r,seed)=>{
        // Position and velocity at the contact point include the turn
        // of the hull. Ground speed and speed through water can differ.
        const a=m[3]+m[0]*u+m[2]*v,d=m[11]+m[8]*u+m[10]*v
        const ds=Math.hypot(a-c.x,d-c.z,c.y)
        if(ds>44)return
        const vx=(a-old[3]-old[0]*u-old[2]*v)/dt
        const vz=(d-old[11]-old[8]*u-old[10]*v)/dt
        const blade=(clock*wheelRate-clearAngle)/floatStep
        data.set([a,d,x,z,vx,vz,b.drive*pace,clock,kind,r,seed+11*b.id,pace,
          blade,pace*wheelRate/floatStep,b.length,halfWidth],k)
        k+=sprayFloats
      }
      for(const side of [-1,1])add(0,.5*b.length,0,side,side+2)
      if(paddle){
        for(const [u,y,v] of b.wheels){
          // A float exits on the aft side. The axle and release phase
          // match the twelve blades modelled in ships/shipshop/paddle.py.
          add(2,u-Math.sqrt(1.407**2-y**2),v,Math.sign(v),Math.sign(v)+6)
        }
      }else add(1,-.5*b.length,0,1,4)
    }
    return data.subarray(0,k)
  }
  return {capacity,collect}
}
