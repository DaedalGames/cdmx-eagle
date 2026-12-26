// Shared registration from geo/cannon.json, in Eagle east, up, south.
// The overhead signal cabin straddles the next transverse row of shafts
// north of the middle opening. Its trusses begin 4.883 m above railhead.
const foot=.3048
const length=Math.hypot(.30517,.9523)
const span=147.5*foot
const station=span*.5
export const railGrade=s=>-8*foot/12*Math.min(1,(s/(span*1.5+130*foot))**2)
const grade=railGrade(station)
export const cannon={
  origin:[426.304,179.737],axis:[.30517/length,-.9523/length],station,
  steel:12.7188+grade+4.883,
}
export function railStation(p){
  return (p[0]-cannon.origin[0])*cannon.axis[0]+(p[2]-cannon.origin[1])*cannon.axis[1]
}
export const signalPlane=`
const cannonOrigin=vec2f(${cannon.origin.join(',')});
const stationAxis=vec2f(${cannon.axis.join(',')});
const signalStation=${station};
const signalSteel=${cannon.steel};
`
// Positive transverse distance is upriver. A route position can be used
// unchanged for a camera, a smoke probe or a reviewer beside the tracks.
export function railPoint(s,t,h){
  const [x,z]=cannon.origin,[a,b]=cannon.axis
  return [x+s*a+t*b,h,z+s*b-t*a]
}
