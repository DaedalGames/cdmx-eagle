// The older array of 160 × 160 cells stopped just west of the central
// district. Preserve its memory footprint and dielectric table. Give the
// lagoon 16 m cells and skip smoke entirely for non-smoking wick lights.
import {venetian} from './edition.js'
export const lampMetres=venetian?16:10
export function oilCells(city,scale=lampMetres){
  const cells=160
  const bins=Array.from({length:cells*cells},()=>[])
  function insert(x,y,z,k){
    if(!Number.isFinite(x+y+z+k)||!k)throw Error('Invalid oil emitter')
    const reach=Math.abs(k)*5.9
    const along=t=>Math.floor(t/scale)+cells/2
    for(let i=along(x-reach);i<=along(x+reach);i++)for(let j=along(z-reach);j<=along(z+reach);j++){
      if(i<0||j<0||i>=cells||j>=cells)continue
      bins[i+j*cells].push(x,y,z,k)
    }
  }
  for(const [x,y,z,k,kind] of city.smoke){
    if(k<.47&&kind!=='embers')continue
    insert(x,y,z,k)
  }
  // Negative size tells the shader this is a lamp without a bowl of coals.
  for(const [x,y,z,r] of city.plan?.wicks??[])insert(x,y,z,-r)
  if(venetian)for(const [x,y,z,r] of city.level.film.lights)insert(x,y,z,-r)
  const header=new Float32Array(bins.length*4+bins.reduce((n,q)=>n+q.length,0))
  let first=bins.length*4
  for(let i=0;i<bins.length;i++){
    header[i*4]=first*.25
    header.set(bins[i],first)
    first+=bins[i].length;header[i*4+1]=first*.25
  }
  return header
}
