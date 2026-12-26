// Inspect an earlier flight at the exact recorded viewpoints while the city,
// crowd, light transport and the live player's rig run in the current game.
import {V3} from './math.js'

export function recordedShots({shots,frames}) {
  if(!Array.isArray(frames)||!frames.length||!Array.isArray(shots))throw Error('Empty flight')
  let first=0
  for(const shot of shots){
    if(shot.first!==first||!Number.isInteger(shot.end)||!Array.isArray(shot.events)||
      !(shot.end>first&&shot.end<=frames.length))throw Error('Invalid flight cut')
    for(let i=first;i<shot.end;i++){
      const f=frames[i]
      if(f?.shot!==shot.name||f.cut!==(i===first)||!Number.isFinite(f.time)||!Number.isFinite(f.dt)||!(f.dt>0))
        throw Error('Incomplete flight sample')
      if(!(f.camera?.fov>0&&f.camera.fov<180))throw Error('Invalid camera lens')
      for(const v of [f.camera.position,f.camera.rotation,f.state.p]){
        if(!Array.isArray(v)||v.length!==3||!v.every(Number.isFinite))throw Error('Malformed flight transform')
      }
      f.events=shot.events.filter(e=>e.at<=f.state.elapsed)
    }
    first=shot.end
  }
  if(first!==frames.length)throw Error('Trailing flight samples')
  return {shots,frames}
}

export async function recordedFlight(session,game,paint) {
  const {read,gpu,signal,query}=session
  const {device,info,format,canvas}=gpu
  const {pilot,life,scene,eagle,camera,view}=game
  const {state}=pilot
  const bytes=await read('cdmx/flight.json.gz')
  const body=new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'),{signal})
  const {shots,frames}=recordedShots(await new Response(body).json())
  signal.throwIfAborted()
  let previous=-1
  const step=(i,opts={})=>{
    if(!Number.isInteger(i)||i<0||i>=frames.length) throw RangeError('Outside recorded flight')
    const sample=frames[i],{time,dt}=sample
    if(sample.cut||i!==previous+1||opts.cut){
      const shot=shots.find(q=>i>=q.first&&i<q.end)
      life.restart()
      life.update(3,0,camera,state,true)
      pilot.reset(...shot.start)
      state.firstDive=true
      pilot.update(.016,3,{},false,0)
      scene.reset()
      life.update(3,0,camera,state)
      view.resetHistory()
    }
    previous=i
    const {p,...air}=sample.state
    state.p.set(...p)
    Object.assign(state,air,{focusRate:sample.focus,moments:sample.events.slice()})
    pilot.placeRecorded(dt,time)
    eagle.root.visible=query.get('subject')!=='city'
    camera.position.set(...sample.camera.position)
    camera.rotation.set(...sample.camera.rotation)
    camera.fov=sample.camera.fov
    camera.updateProjectionMatrix()
    paint(dt,state,time,sample.primary?new V3(...sample.primary):undefined,opts)
  }
  return {step,engine:{device,info,format},guide:{camera,rig:eagle,route:{count:frames.length,fps:60}},
    report:()=>({city:'cdmx',canvas:[canvas.width,canvas.height],frame:previous,
      t:frames[previous]?.time,shot:frames[previous]?.shot,
      device:{vendor:info.vendor,architecture:info.architecture,description:info.description,
        features:info.requested,errors:info.errors,draws:info.draws},log:{frames:[],errors:session.errors}})}
}
