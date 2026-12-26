import {register} from './register.js'
const town=register('gas-mains')
const court=register('court')
const barrow=register('holly')
const cases=register('workshop')
const windows=register('fanlight')
const wharves=register('wharf-office')
const hall=register('booking')
// The independent registers describe surveyed lamps and the projectors
// placed during the Blender build. Keep the unchanging slot index shared
// by every shader and every shadow pass.







import {yardFires,hasYard} from './north-light.js'
import {eastLamps} from './east-lamps.js' // night-lamplight

// 8 m square cells from the west of Queenhithe to the south end of
// Queen Street Place. Keep the station out of the gas lookup rectangle.
// The six lanterns further east need eight more columns, still short of the arcs. night-lamplight
export const gasWidth=eastLamps.length?34:26,gasHeight=20,gasCount=gasWidth*gasHeight
const order=({source:[east,,south]})=>east+Math.min(0,-south-110)
// A fishtail gives light both into the room and out through the glass.
// The second frustum comes from the same globe and uses the same colour.
// Keep the throw close to the two returns.
// Mirror the horizontal bearing alone so the enamel shade stays above it.
function inward(face,pitch,strength,reach){
  const [x,y,z]=face.source
  const dx=x-face.aim[0],dz=z-face.aim[2]
  const distance=1.18,scale=distance/Math.hypot(dx,dz)
  return {...face,name:face.name+'   /   Interior',aim:[x+dx*scale,y-distance*pitch,z+dz*scale],
          energy:face.energy.map(c=>c*strength),reach,field:151}
}
const bracket=town.find(l=>l.name==='Bracket  foundry')
// The opal lamp beside the shutter sees the enamel fascia too. The
// mounting plate itself interrupts its light at the upper moulding.
const foundry=[...windows,inward(windows[0],.44,.497,4.807),inward(windows[1],.395,.238,4.323),
               inward(bracket,.476,.22,4.406)]
// The cross hall is in the continuous range following the last Brockie
// lamp, independent of the street lookup table and of the arc switch.
export const streetStart=10+hall.length
export const gasMains=hall.concat([...town,...court,...barrow,...cases,...foundry,...eastLamps].sort((a,b)=>order(a)-order(b)),
  [...wharves].sort((a,b)=>a.source[2]-b.source[2]))
// Keep every town and booking index fixed. A final strip of the same
// atlas holds the five exterior lights, beyond the gas cell register.
export const yard=hasYard()?yardFires:[]
export const yardStart=10+gasMains.length
export const totalBurners=yardStart+yard.length
export const gasMovement=9+Math.ceil((totalBurners-10)/16)
if(yard.length>5)throw Error('All sixteen steam projections are in use')
// Gas cells pack a half-open interval in two octets. Preserve both end
// points when another street opens, including a span across a layer seam.
if(totalBurners>255||!gasMains.length)throw Error('Invalid street light range')
