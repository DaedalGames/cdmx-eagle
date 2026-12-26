// Retained water sits above the tide behind each sill. Use the exact rendered
// triangles for both support and camera clearance, including the passages
// alongside the tongue. The open river datum under them remains zero.
import {streetGrade} from './grade.js'
export const isPound=chunk=>/^dock\.pound\.decor(?:\.|$)/.test(chunk.name)
export const affectsFlight=chunk=>chunk.collision!==false||isPound(chunk)
export function poundSurvey(plan){
  const level=plan.pound?.height
  const polygons=[]
  const source=plan.chunks?.filter(isPound)??[]
  if(!source.length&&!plan.pound)return null
  if(!source.length||!Number.isFinite(level)||level<=0)throw Error('Missing dock surface or height')
  function register(chunk,blob){
    if(chunk.actors||chunk.instances||chunk.performers||chunk.ne%3||!chunk.nv||
       Math.abs(chunk.min[1]-level)>.001||Math.abs(chunk.max[1]-level)>.001)throw Error('Dock water must be level in world space')
    const points=new Float32Array(blob,0,chunk.nv*10)
    for(let i=0;i<points.length;i+=10)if(!(Math.abs(points[i+1]-level)<.001))throw Error('Uneven dock surface')
    polygons.push(streetGrade(chunk,blob))
  }
  function ready(){
    if(polygons.length!==source.length)throw Error('Incomplete dock surface')
  }
  function water(x,z){
    for(const m of polygons)if(m.land(x,z)>0)return level
    return 0
  }
  function lens(p,dx,dy,dz,r,reach){
    if(Math.min(p.y,p.y+dy*reach)>level+r+.05)return reach
    for(const m of polygons)reach=m.lens(p,dx,dy,dz,r,reach)
    return reach
  }
  return {register,ready,water,lens,level}
}
// The ordinary mirror matrix has already been padded for wave slopes.
// Reflecting through y=h instead of y=0 changes only its translation.
export function raiseMirror(out,river,h){
  out.set(river)
  for(let k=0;k<4;k++)out[12+k]=river[12+k]-2*h*river[4+k]
  return out
}
