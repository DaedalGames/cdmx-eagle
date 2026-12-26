// Coordinate system of the river face in ironrail.hall. The gable has a
// horizontal skew of 0.0198. All normals point into the train shed.
import {cannon} from './cannon.js'

// rehangScreen transfers the survey name before visibility and drawing.
// Inspect the registered objects, never the pre-installation page name.
export function isolateScreen(objects,plan){
  const original='rail.river-gable.0'
  const page=plan.chunks.find(o=>o.replaces===original)
  if(!page)return {screen:[],building:objects}
  const screen=[],building=[]
  for(const o of objects){
    if(o.replaces===original&&o.name===original&&o.file===page.file)screen.push(o)
    else building.push(o)
  }
  if(!screen.length||building.some(o=>o.name===original))
    throw Error('Missing or duplicated Cannon Street gable in the shadow pass')
  return {screen,building}
}

const skew=.0198
const [u,v]=cannon.axis
export const inward=[u+skew*v,0,v-skew*u]
const dot=(a,b)=>a.reduce((k,x,i)=>k+x*b[i],0)
export function throughGate(p){
  const [x,z]=cannon.origin
  return dot(inward,[p[0]-x,p[1],p[2]-z])-110.43+skew*4.364
}
// A point on the projection ray is p + w*(forward + x*right + y*up).
// Reciprocal clip-w to a plane is affine in NDC. The fourth coefficient
// converts metres at the plane into fractions of the shadow tile.
export function penumbraCoefficients(light){
  const m=light.matrix
  const row=i=>[m[i],m[4+i],m[8+i]]
  const dist=throughGate(light.p)
  if(!(dist>1))throw Error('The globe must hang inside the screen')
  const slope=i=>-dot(inward,row(i))/(dot(row(i),row(i))*dist)
  // The central, nearly direct component is separate in brockie.wgsl.
  // Standard deviation of the projected diffuse part of a 229 mm globe.
  return [slope(0),slope(1),-dot(inward,row(3))/dist,.229*.385*.5*Math.hypot(...row(0))]
}
