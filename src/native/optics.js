import {mat4,vec3} from 'gl-matrix'
import {STRIDE} from './materials.js'

export const attributes=[{arrayStride:STRIDE,attributes:[
  {shaderLocation:0,offset:0,format:'float32x3'},
  {shaderLocation:1,offset:12,format:'snorm8x4'},
  {shaderLocation:2,offset:16,format:'float32x2'},
  {shaderLocation:3,offset:24,format:'unorm8x4'},
  {shaderLocation:4,offset:28,format:'sint16x4'},
  {shaderLocation:5,offset:36,format:'unorm8x4'}
]}]

export function solarProjection(center,half,range,pixels,light){
  const m=mat4.create(),p=mat4.create(),eye=vec3.scaleAndAdd(vec3.create(),center,light,range)
  mat4.lookAt(m,eye,center,[0,1,0])
  // Quantize only the coordinates on the light's image plane. Depth remains
  // continuous when the camera is banking or gaining altitude.
  const step=2*half/pixels
  for(const i of [12,13])m[i]=Math.round(m[i]/step)*step
  mat4.orthoZO(p,-half,half,-half,half,0,range*2)
  return mat4.multiply(m,p,m)
}
