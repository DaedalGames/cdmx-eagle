import {journey,sizeCanvas} from './journey.js'
import {flight,heights} from '../flight.js'

// The guide and manual pilot occupy the same city and observe the same clock.
// The river level supplies a camera path, moving geometry and its own epoch.
export function crew(session,wings,build) {
  const {camera,eagle}=session.player(wings)
  sizeCanvas(session,camera)
  const ground=heights()
  const city=build(ground)
  const pilot=flight(city,ground,camera,eagle,{instinct:true})
  return {camera,eagle,ground,city,pilot}
}

export function resumeLens(state,camera,d) {
  const {rotation,fov,aspect}=camera
  state.reelArm=Math.hypot(d.x,d.y,d.z)
  state.resumeEye={mode:0,aspect,camYaw:rotation.y,camPitch:rotation.x,camBank:rotation.z,
    railRoll:rotation.z,orbit:0,look:0,fov,arm:1,theta:Math.atan2(d.x,d.z),phi:Math.atan2(d.y,Math.hypot(d.x,d.z)),
    gaze:rotation.x,heading:rotation.y,omega:0,rise:0,dive:0,squeeze:0,descent:0,centre:0,shoulder:0,
    vertical:0,horizontal:0,branchYaw:0,branchLift:0,overhead:0}
}

export function passage(session,crew,scenery,sequence,loads) {
  const {pilot,camera,eagle,city}=crew
  const {device,format,info}=session.gpu
  const {fps,count,chapters,epoch,opening=0}=sequence
  const {state}=pilot
  let previous
  const toCity=t=>t+epoch
  const guide={
    camera,rig:eagle,route:{fps,count,chapters,opening},
    duration:(count-1)/fps,
    at:()=>[...state.p.array(),state.yaw,state.pitch,state.bank,state.speed],
    seek(t){
      previous=undefined
      scenery.resetHistory()
      sequence.seek(t)
    },
    pose(dt,t){sequence.pose(t,dt)}
  }
  const controls={
    state,
    take(t){sequence.take(t)},
    step(dt,t,input){
      const now=toCity(t)
      sequence.before?.(now)
      pilot.update(dt,now,input,true,0)
      sequence.after?.(dt)
    },
    beat:pilot.beat
  }
  const view={device,format,info,controls:scenery.controls,
    draw(at,options) {
      const now=toCity(at)
      const dt=previous===undefined||options.cut ? 1/fps : Math.max(0,now-previous)
      previous=now
      sequence.paint?.(now,dt,state)
      scenery.render(now,dt,state,options)
    }}
  return journey(session,{guide,view,flight:controls,loads,world:{stats:()=>sequence.stats?.()}})
}
