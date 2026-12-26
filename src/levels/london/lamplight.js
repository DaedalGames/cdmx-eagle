import {gasMains} from './lighting-plan.js'
// The Christmas night flight into Cannon Street is seen from a wingspan
// away, so its surfaces get closer work than the rest of the survey. The
// parts and their switches are in night-parts.js.
export {lamplight,lamplightParts} from './night-parts.js'
// Brick swatches of the 1895 survey, by material number.
const bricks=[72,73,77,87,88,89,92,93,94,95,96,98,278,284,285,286,287,370,374,376,377,402,406,412,423,425,472,482,484,489,
  515,519,520,522,745,776,818,835,881,885,933,935,939,944,946,949,957,960]
const mask=(ids,words)=>{
  const bits=new Uint32Array(words)
  for(const id of ids)bits[id>>5]|=1<<(id&31)
  return Array.from(bits,n=>n+'u').join(',')
}
export const brickMask=()=>mask(bricks,31)
// Open lanterns on posts, brackets and gateways, by their fixed slot. The
// jets inside a shop keep to the throw of their enamel shades.
const lanterns=()=>gasMains.flatMap((l,i)=>
  /^(City|Bracket|Court|Gate)\s/.test(l.name)&&!/Interior/.test(l.name)||/^Wharves/.test(l.name)&&l.field===143?[i+10]:[])
export const lanternMask=()=>mask(lanterns(),3)
// Width of each lit display from its lamp to the left-hand wall, in metres.
// The lamp hangs 1.09 m behind the glass and the other wall stands .437 as
// far away in all of them.
const bays={'tiles 1':1.99,'venables 3':2.03,'venables 2':2.03,'hooper 2':1.77,'hooper 1':1.77,'rose 4':2.53,'printers 1':1.47,'nixon 1':2.31,
  'hanbury 1':2.18,'simmons 1':2.64,'hanbury 2':2.18,'pens 3':2.3,'pens 1':2.3,'post 1':1.89,'post 2':1.89,'cooper 1':1.6}
export function displayBays(){
  const slots=new Uint32Array(24);let lit=0
  for(const [i,{name}] of gasMains.entries()){
    if(!bays[name])continue
    // Two centimetres to a step, four lamps to a word, by fixed slot.
    slots[(i+10)>>2]|=Math.round(bays[name]*50)<<8*((i+10)&3);lit++
  }
  if(lit!==Object.keys(bays).length)throw Error('A lit shop has moved')
  return Array.from(slots,n=>n+'u').join(',')
}
// Lamps on the parapets of Southwark Bridge and its approach: east, height,
// south, then strength beside a street lantern's. test/east-lamps.test.js
// holds them to the survey.
export const parapet=[[328.76,11.02,-72.78,.126],[341.65,11.02,-70.08,.126],[322.84,12.43,-45.24,.126],[335.87,12.43,-42.32,.126],
  [315.96,13.89,-20.94,.126],[328.56,13.89,-16.47,.126],[305.22,14.11,-1.83,.119],[324.72,14.11,5.17,.119],
  [303.12,16.38,15.53,.505],[315.3,16.38,19.91,.505],[295.32,17.07,37.26,.126],[307.5,17.07,41.63,.126],
  [287.24,17.87,59.75,.126],[299.42,17.87,64.12,.126],[278.24,18.42,78.93,.505],[294.17,18.42,84.65,.505],
  [273.26,18.96,98.71,.126],[285.44,18.96,103.08,.126],[266.52,19.1,117.47,.126],[278.7,19.1,121.85,.126],
  [259.78,18.96,136.24,.126],[271.96,18.96,140.61,.126],[251.05,18.42,154.67,.505],[266.98,18.42,160.38,.505],
  [245.8,17.87,175.18,.126],[257.98,17.87,179.55,.126],[237.73,17.07,197.67,.126],[249.91,17.07,202.05,.126],
  [229.91,16.38,219.44,.505],[242.09,16.38,223.81,.505]]
// Every lamp that can draw a streak down a wet street, for the table in
// lamp-light.js: the lanterns by their fixed slot, the bridge from 128 on.
export const streetRow=()=>[...lanterns().map(id=>({id,at:gasMains[id-10].source})),...parapet.map(([x,y,z],i)=>({id:128+i,at:[x,y,z]}))]
