// Everything in the shed shares this skew grid in metres. The shed was
// turned relative to the straight approach on the river viaduct.
import {lamplight} from './night-parts.js'
import {railPoint,railStation,cannon} from './cannon.js'
export function hasYard(search){
  return lamplight(search).includes('lanterns')
}
const skew=.0198,c=1/Math.hypot(1,skew),s=skew*c
export const shedPoint=(u,v,y)=>railPoint(u*c-v*s,v*c+u*s,y)
export function onShedGrid(p){
  const u=railStation(p)
  const v=(p[0]-cannon.origin[0])*cannon.axis[1]-(p[2]-cannon.origin[1])*cannon.axis[0]
  return [u*c+v*s,v*c-u*s,p[1]]
}
export const eastFace=-35.06505,westFace=21.96664,wallGauge=2.222
export const arches=Array.from({length:20},(_,i)=>{
  const pitch=10.2108
  const a=111.5983+i*pitch+(i>11?.4953:0)
  const b=a+pitch+(i===11?.4953:0)
  const mid=.5*(a+b)
  return {a,b,centres:[mid-2.811,mid,mid+2.811]}
})
// Jacketed carbon arcs in the goods lane. Above them, three silvered
// reflectors fixed to the stock-iron lantern throw their light down
// through the real glazing and curved trusses. Powers are in source
// coordinates per steradian, before transmission through the glass.
export const arcTint=[.654,.888,1.198],yardTransmission=.622
// Direct fishtail power is measured at the source. The luminous
// sidewalls carry the remainder through old ground amber glass.
export const stationOpal=[.273,.207,.141]
export function arcSpectrum(energy,slot,modern=true){
  const weigh=v=>.2126*v[0]+.7152*v[1]+.0722*v[2]
  const tint=modern?arcTint:[.87,1.,1.16]
  // The three short pendants between the roofs and the engine carry
  // smaller carbons. The broad cab shade used to overwhelm the bars
  // cast by the ventilator gallery, especially above the chimney.
  // The near-side brake lamp points at the platform. The reflected
  // light follows the rain on the black water tank as it passes.
  const gain=modern?([1.55,1.55,1.55,1.55,.398,.672,.154,.853,.853,.853][slot]??.853):1.55
  const y=gain*weigh(energy)/weigh(tint)
  return tint.map(v=>v*y)
}
const wall=[
  [4,3.53,4.56,20.81, .73,17.7,278,71],
  // Fixed to a service mast at the north end of the sixth bay. The
  // narrow cone crosses the upper bank of lights below the ventilators.
  [6,-.5231,5.313,28.19,-.748,18.33,963,31.],
].map(([bay,drift,length,height,turn,focus,watts,field],i)=>{
  const pier=arches[bay].a
  const u=pier+drift,v=eastFace-wallGauge-length
  const source=shedPoint(u,v,height),aim=shedPoint(u+turn,eastFace+12.,focus)
  const energy=arcTint.map(x=>x*watts)
  return {name:'Goods lane '+(i+1),source,aim,energy,field,reach:37.,pier,u,v,height}
})
const roof=[
  [4,-2.72,-13.32,48.28,134.1,-23.40,17.6,4641,29.],
  [7,-1.31,-12.00,47.60,164.9,-24.21,18.9,3860,18.4],
  // Look down the road from the river end through three lanes of roof
  // glass. The intervening ribs fall across the exhaust in turn.
  [5,-.8923,-13.52,47.6,185.37,-23.7,18.87,6840,15.35],
].map(([bay,drift,v,height,x,y,z,watts,field],i)=>{
  const pier=arches[bay].a
  const u=pier+drift
  const source=shedPoint(u,v,height),aim=shedPoint(x,y,z)
  const energy=arcTint.map(k=>k*watts)
  return {name:'Ventilator gallery '+(i+1),source,aim,energy,field,reach:56.,pier,u,v,height,roof:true}
})
export const yardFires=wall.concat(roof)
