// A locomotive can coast, brake, stop, or back into a siding. Rotation of
// wheels and coupling rods is a function of signed distance along the rails.
// Use the same 10 Hz (or exported rate) root keys as rendering and collision.
// Integrating once avoids a different valve position after a seek or pause.
const {min,max,hypot,floor}=Math
// The moving light and the plume share one draught and wheel clock.
// Never integrate a random walk between frames. A replay, takeover or
// seek into the cab must see the same embers beneath the same exhaust.
export const engineSeed=id=>(51.6+id*37.417)%63.7
export const draught=(t,seed)=>1+.167*Math.cos(t*4.47+seed)+.096*Math.sin(t*7.626-seed)
export function fireLamp(a){
  if(a.kind!=='rail'||!a.funnels?.length)return -1
  return (a.lamps||[]).findIndex(l=>l.pos[0]<0&&l.pos[1]>1.44&&l.pos[1]<1.96&&Math.abs(l.pos[2])<.06)
}
// The same bed of coal seen from above the doors. It fills the cab, the lip of the roof and the steam that rolls over it.
export function coalGlow(a){
  const lamps=a.lamps||[],j=fireLamp(a)
  if(j<0)return lamps
  if(a.firebox)return [lamps[0],...a.firebox]
  const {page,...coal}=lamps[j]
  return [...lamps,{...coal,name:'Glow over the coal',pos:[-2.95,2.72,0],radius:.34,power:.78*coal.power}]
}
export const meanDraught=4.36
export function coalFire(id,time,wheel){
  const seed=engineSeed(id)
  // A little air drawn under the grate at each stroke. The bed of
  // coal integrates much more slowly than the air through the nozzle.
  const bed=.53*(draught(time-.15,seed)-1)+.062*Math.sin(9.83*time+seed)
  const beat=.023*Math.sin(8*Math.PI*wheel-.93)
  return meanDraught*(1+bed+beat)
}
// The full carriage register includes the guard's red tail lamp.
// Only the centred roof burners bound a passenger compartment.
export function saloonLamps(actor){
  if(actor.kind!=='rail'||actor.funnels?.length)return []
  return (actor.lamps||[]).filter(l=>l.pos[1]>2.8&&l.pos[1]<3.1&&Math.abs(l.pos[2])<.01)
}
export function lampBays(actor){
  const lamps=saloonLamps(actor)
  if(lamps.length<2)return []
  return actor.lamps.map(l=>{
    const j=lamps.indexOf(l)
    if(j<0)return 0
    const neighbour=lamps[j+1]||lamps[j-1]
    return .5*Math.abs(neighbour.pos[0]-l.pos[0])
  })
}
export function wheelTravel(a,walk,roots,clip){
  const phase=a.phase??0
  if(a.pose)return ()=>phase
  const {metresPerCycle:pitch}=a
  const {actors,frames,fps}=walk
  const end=(frames-1)/fps
  if(pitch==null){
    const rate=a.rate??clip.rate
    return time=>phase+rate*min(max(time,0),end)
  }
  if(!Number.isFinite(pitch)||Math.abs(pitch)<.001)throw Error('Invalid running wheel travel on '+a.id)
  const table=new Float64Array(frames)
  table[0]=phase
  const stride=12*actors
  let i=12*a.track
  for(let key=1;key<frames;key++,i+=stride){
    const j=i+stride
    // Midpoint tangent in world coordinates. The root +X axis is forward.
    const x=roots[i]+roots[j],y=roots[i+4]+roots[j+4],z=roots[i+8]+roots[j+8]
    const tx=roots[j+3]-roots[i+3],ty=roots[j+7]-roots[i+7],tz=roots[j+11]-roots[i+11]
    const length=hypot(x,y,z)
    if(!(length>.001))throw Error('Reversed rail tangent over one sample on '+a.id)
    table[key]=table[key-1]+(x*tx+y*ty+z*tz)/(length*pitch)
  }
  return time=>{
    const key=max(0,min(frames-1,time*fps)),k=floor(key)
    return table[k]+(key-k)*(table[min(frames-1,k+1)]-table[k])
  }
}
