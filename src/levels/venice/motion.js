// Keep the shared launch and waterway closures in charge of IDs and timing.
// Call the moving and moored groups at their original positions in shipping().
export function boatMotion(channels, berths) {
  function place(list, launch, waterway) {
    for (const { x,z,yaw,kind,size,trace,speed,phase,style } of list) {
      const lane = trace ? waterway(trace) : null
      if (lane) lane.speed = speed
      const boat = launch(x,z,yaw,kind,size,lane,phase)
      for (const k of ['shot','berth','seed','costume','colour','paint'])
        if (Object.hasOwn(style,k)) boat[k] = style[k]
    }
  }
  return {
    channels: (waterway, launch) => place(channels, launch, waterway),
    berths: launch => place(berths, launch)
  }
}

const tau = 2*Math.PI
const smooth = u => u*u*u*(u*(u*6-15)+10)
const boatFields = ['x','z','a','angle','berth','costume','paint','phase','trace','riderCostume']
function mix(a,b,k,angle) {
  let d = b-a
  if (angle) d -= tau*Math.round(d/tau)
  return a + k*d
}

// Optional camera and bird data, sampled by the host's clock. The first
// authored frame is at t=0, with city traffic already six seconds in.
export function flight({ fps, duration, clockStart, keys, cadence, controls, light, traffic }) {
  if (fps !== 60 || duration !== 30 || keys.length !== fps*duration+1 || cadence.length !== keys.length)
    throw Error('Incomplete Rialto flight')
  const clamp = t => Math.min(duration, Math.max(0,t))
  function frameAt(seconds) {
    const raw = clamp(seconds)*fps
    // Preserve exact frame keys even when i / fps * fps rounds down.
    return Math.abs(raw-Math.round(raw)) < 1e-9 ? Math.round(raw) : raw
  }
  function sample(seconds) {
    const frame = frameAt(seconds)
    const i = Math.floor(frame), k = frame-i
    const a = keys[i], b = keys[Math.min(keys.length-1,i+1)]
    const row = {}
    for (const key of Object.keys(a)) {
      const value = a[key]
      row[key] = Array.isArray(value)
        ? value.map((v,j) => mix(v,b[key][j],k,key === 'angle'))
        : mix(value,b[key],k,key === 'yaw' || key === 'phase')
    }
    return row
  }
  function lightAt(seconds) {
    const t = clamp(seconds)
    let i = 0
    while (i < light.length-2 && light[i+1][0] <= t) ++i
    const [from,a] = light[i], [to,b] = light[i+1]
    const k = smooth((t-from)/(to-from))
    const values = {}
    for (const key in a) values[key] = mix(a[key],b[key],k,false)
    return values
  }
  // Pose ingredients for the existing raptor rig and camera. The host
  // continues to own the state, time step, rig update and camera history.
  function pose(seconds) {
    const t = clamp(seconds), frame = frameAt(t), i = Math.floor(frame)
    const { pos,yaw,pitch,bank,cam,angle,fov,vx,vy,vz,yawRate,speed,skim,wing,phase } = sample(t)
    const state = {
      vx,vy,vz,yaw,heading:-yaw,bank,glide:pitch,pitch,slope:pitch,speed,airspeed:speed,yawRate,
      skim,phase,strokePower:wing,cadence:mix(cadence[i],cadence[i+1]??cadence[i],frame-i,false),altitude:pos[1],floor:0,
      elapsed:t+clockStart,distance:t*17+46,near:1-smooth(Math.max(0,Math.min(1,(pos[1]-2)/7))),
      load:Math.min(1,.39*Math.abs(bank)+.5*wing),manual:false,tuck:0,turn:bank*1.1,flap:wing,
      gust:.11,shear:.08*Math.sin(t*1.68),liftG:1+.31*wing,heldTuck:0,compress:0,
      wallChoice:null,slide:null,plunge:0,brake:0,impact:0,brush:0,ceiling:Infinity,
      windowFold:0,armLift:0,alpha:.047
    }
    const position = [pos[0],pos[1]+.017*(1-skim)*Math.sin(1.72*t),pos[2]]
    const rotation = [pitch+.021*Math.sin(2.1*t)*(1-skim),yaw,bank]
    return { state, pos, root:{position,rotation}, camera:{position:cam,rotation:angle,fov}, light:lightAt(t) }
  }
  // Call on entry to the optional shot. The shared simulation owns each
  // boat and its lane. Restore only the fields staged by this flight.
  function stageTraffic(boats) {
    for (const {id,kind,change} of traffic) {
      const b = boats[id]
      if (!Number.isInteger(id) || Object.keys(change).some(k => !boatFields.includes(k)) ||
          b?.kind !== kind || (change.trace && b.lane?.trace.length !== change.trace.length) ||
          (change.riderCostume != null && !b.rider)) throw Error('Unexpected Rialto fleet')
    }
    const undo = []
    function set(obj,key,value) {
      const old = obj[key], own = Object.hasOwn(obj,key)
      undo.push(() => { if (own) obj[key] = old; else delete obj[key] })
      obj[key] = value
    }
    for (const {id,change} of traffic) {
      const b = boats[id]
      for (const [key,value] of Object.entries(change)) {
        if (key === 'trace') set(b,'lane',{ ...b.lane, trace:value })
        else if (key === 'riderCostume') set(b.rider,'costume',value)
        else set(b,key,value)
      }
    }
    return () => { for (const restore of undo.splice(0)) restore() }
  }
  return { fps, duration, clockStart, controls, sample, lightAt, pose, stageTraffic }
}
