import {register} from './register.js'
const reach=register('clink')
// Measurements from the mounted fittings, in survey metres. Keep the
// original mantle name and depth page with each rebuilt burner. A glass
// with a new aim or position needs a new visibility measurement.

export const keelFile=reach.file
export function atTheSteps(lights){
  const lamps=lights.slice()
  for(const p of reach.lights){
    const i=lights.findIndex(l=>Math.abs(l.pos[0]-p.pos[0])<.0002&&
      Math.abs(l.pos[2]-p.pos[2])<.0002&&Math.abs(l.pos[1]-p.pos[1])<.0002)
    if(i<0||lamps[i]!==lights[i])throw Error('Missing London mooring light '+p.pos)
    lamps[i]={...lights[i],color:p.color,radius:p.radius,power:p.power}
  }
  return lamps
}
export function pilotHouse(device,texture,raw,rows,kit){
  if(kit?.fitting.sha256!==reach.lighting||raw.byteLength!==5760*200*2||rows!==6144)
    throw Error('Missing measured light in the short tug')
  device.queue.writeTexture({texture,origin:[0,rows,0]},raw,{bytesPerRow:11520},[5760,200])
}
export function wakeFrame(frame,start,boat){
  if(boat?.id===reach.actor&&boat.kind==='tug_low'){
    frame.set(boat.pose,start)
  }else{
    // No corresponding boat in daytime or the very short route.
    frame[start+3]=9000
  }
}
