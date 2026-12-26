import {crew,passage,resumeLens} from '../../native/passage.js'
import {playerModels} from '../../native/island.js'
import {loadLevel} from './index.js'
import {roomFields} from './room-flux.js'
import {geometry,textures} from './assets.js'
import {buildCity,inhabitants} from './city.js'
import {instances} from './scene.js'
import {favours} from './favours.js'
import {renderer,canalBanks} from './canals.js'

export async function visit(session) {
  const {gpu,progress,signal}=session
  const begin=performance.now()
  const level=await loadLevel({...session,progress:(v,label)=>progress(v*.1,label)})
  const loads={plan:performance.now()-begin}
  level.radiance=roomFields(level.baked.layers)
  const [pack,track]=await Promise.all([
    geometry(gpu,level,n=>progress(.1+n*.24,'Raising the palaces')),
    level.motion.flight()
  ])
  loads.geometry=performance.now()-begin
  signal.throwIfAborted()
  const scene=instances(pack)
  const team=crew(session,pack.models.wings,ground=>buildCity(scene,ground,level))
  const {camera,eagle,pilot,ground,city}=team
  const life=inhabitants(scene,city,ground)
  const player=playerModels(scene)
  const flowers=favours(scene,city,eagle)
  const {state}=pilot
  const [,x,y,z,yaw,,speed]=level.spawn
  pilot.reset(x,y,z,yaw,speed)
  loads.scene=performance.now()-begin
  const [maps,banks]=await Promise.all([
    textures(gpu,pack,level,n=>progress(.34+.35*n,'Setting the glass and marble'))
      .then(result=>{loads.materials=performance.now()-begin;return result}),
    canalBanks(gpu,city)
      .then(result=>{loads.banks=performance.now()-begin;return result})
  ])
  signal.throwIfAborted()
  progress(.76,'Opening the Grand Canal')
  const view=await renderer(gpu,scene,maps,camera,eagle,city,banks,(text,v)=>progress(v,text))
  loads.lighting=performance.now()-begin
  signal.throwIfAborted()
  const {fps,clockStart,duration}=track
  const original={...view.controls,...level.tuning}
  let restore
  function pose(t,dt) {
    const key=track.pose(t)
    Object.assign(state,key.state)
    state.p.set(...key.pos)
    Object.assign(view.controls,key.light)
    eagle.root.visible=true
    eagle.root.position.set(...key.root.position)
    eagle.root.rotation.set(...key.root.rotation)
    eagle.update(dt,{...state,time:t+clockStart,above:[0,0]})
    camera.fov=key.camera.fov
    camera.position.set(...key.camera.position)
    camera.rotation.set(...key.camera.rotation)
  }
  function seek(t) {
    if(!restore)restore=track.stageTraffic(city.boats)
    Object.assign(view.controls,original,track.controls)
    const key=track.sample(t)
    pilot.reset(...key.pos,key.yaw,key.speed)
    pose(t,1/fps)
  }
  function take(t) {
    restore?.()
    restore=null
    Object.assign(view.controls,original)
    const {pos,yaw,pitch,speed,bank,phase}=track.sample(t)
    const fov=camera.fov
    pilot.reset(...pos,yaw,speed)
    state.p.set(...pos)
    Object.assign(state,{firstDive:false,pitch,glide:pitch,slope:pitch,bank,phase:phase%(Math.PI*2),airStart:t+clockStart})
    camera.fov=fov
    resumeLens(state,camera,camera.position.clone().sub(state.p))
  }
  function paint(now,dt,state){
    scene.reset()
    life.update(now,dt,camera,state)
    scene.damage(state,camera.position,dt)
    flowers(state,camera)
    // The canal flight has no active race. Navigation owns the race gates.
    player(eagle,[])
  }
  const sequence={fps,epoch:clockStart,count:1+Math.round(fps*duration),seek,pose,take,paint,
    chapters:[['The Grand Canal',0],['Rialto',6],['Across the rooftops',20]],
    stats:()=>({boats:city.boats.length,starts:level.plan.starts.length,districts:gpu.info.geometry.districts})}
  return passage(session,team,view,sequence,loads)
}
