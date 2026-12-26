// Unroll the two roof shoulders in their own coordinates. The wider
// bay is the one above Upper Thames Street. One glass quad extends
// across eight small sheets between the real glazing bars.
import {railStation,cannon} from './cannon.js'
const foot=.3048,rise=60*foot,half=190.3333333333*foot/2
const length=680*foot,pitch=33.5*foot,broad=35.125*foot
const radius=(rise**2+half**2)/(2*rise)
const first=Math.asin(11*foot/radius),last=Math.atan2(half,radius-rise)
const cant=Math.atan(.0198),c=Math.cos(cant),s=Math.sin(cant)
const abut=(length-19*pitch-broad)/2
const ribs=Array.from({length:21},(_,i)=>abut+i*pitch+(i>11?broad-pitch:0))
export function sheetCorner(x,y,z,east){
  const along=railStation([x,y,z])-110.43
  const left=(x-cannon.origin[0])*cannon.axis[1]-(z-cannon.origin[1])*cannon.axis[0]+4.364
  const u=along*c+left*s
  const t=(along*s-left*c)*(east?1:-1)
  const angle=Math.asin(t/radius)
  const v=(angle-first)*28/(last-first)
  const h=12.5156+45*foot+.856+rise-radius+Math.cos(angle)*radius+.302
  const bay=ribs.findIndex(r=>Math.abs(r-u)<.001)
  if(bay<0||!Number.isFinite(v)||v<-.001||v>18.001||Math.abs(v-Math.round(v))>.001||Math.abs(y-h)>.001)
    throw Error('Roof survey differs from the curved glazing register')
  return [8*bay,Math.round(v)]
}
export function fitSheets(chunk,p,lights){
  const east=chunk.name==='rail.canopy.1.0.0'
  if(!east&&chunk.name!=='rail.canopy.-1.0.0')return []
  if(lights.length!==1280)throw Error('Incomplete roof course')
  return lights.map(a=>{
    const k=(a-14)/2
    return [k,...sheetCorner(p[k],p[k+1],p[k+2],east)]
  })
}
