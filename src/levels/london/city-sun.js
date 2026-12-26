// Fixed, orthographic coverage for the London basin. Light-space pixels
// stay on the same masonry when the player turns or the local maps move.
// The longer sunlight footprint is foreshortened along the winter beam.
import {mat4,vec3} from 'gl-matrix'
import {dayAxis,moonAxis} from './projectors.js'

function profile(direction,width,height,reach){
  const centre=[795,31,65]
  const axis=vec3.normalize(vec3.create(),direction)
  const eye=vec3.scaleAndAdd(vec3.create(),centre,axis,reach)
  const view=mat4.lookAt(mat4.create(),eye,centre,axis[1]===1?[0,0,-1]:[0,1,0])
  const p=mat4.orthoZO(mat4.create(),-width,width,-height,height,0,2*reach)
  return mat4.multiply(p,p,view)
}
// Layers 1 and 2 cast daylight and moonlight. The overhead layer sees
// the underlying architecture common to both seasons. No moving object
// can be part of the cached geometry.
export const cityClips=[
  profile(dayAxis,1920,677,3584),
  profile(moonAxis,1920,1595,3584),
  profile([0,1,0],2180,1600,256)
]
// Two affine maps occupy the six vec4s reserved for the old contact
// splashes. Their coefficients are copied from the actual raster clips.
export function putCityMaps(frame,night){
  for(let i=0;i<2;i++){
    const m=cityClips[i?2:+night]
    for(let row=0;row<3;row++)for(let j=0;j<4;j++)
      frame[256+12*i+4*row+j]=m[4*j+row]
  }
}
