import {venetian} from './edition.js'
// Nested fields remain in fixed map coordinates through camera cuts and
// high-speed passes. Probe areas also generate the shading constants.
// Three slabs seed the second bounce. The finished fields have a fourth
// slab for the quadratic part of the directional sky transfer.
export const zones=[
  {name:'Island',origin:venetian?[-1090,-1100,-.6]:[-1580,-1520,-.6],span:venetian?2304:2672,rise:55,grid:[960,28],width:576,slices:15,seed:[416,13]},
  {name:'Precinct',origin:venetian?[-82,-102,-.6]:[-101,-110,-.6],span:206,rise:56,grid:[384,160],width:224,slices:100,seed:[144,68]},
  {name:'Trade',origin:venetian?[124,300,-.6]:[-127,-306,-.6],span:300,rise:46,grid:[576,48],width:288,slices:26,seed:[224,20]},
  {name:'North',origin:venetian?[-466,320,-.6]:[-1092,-672,-.6],span:352,rise:74,grid:[544,104],width:336,slices:68,seed:[192,39]}
]

// Camera-independent clip for the same x,z,height prism that injection
// samples. Give the raster edge, branch swing and articulated cornices
// room. The depth range follows WebGPU's [0,1] convention.
export function volumeClip({origin:[x,z,y],span,rise},pad=1.5){
  const h=rise+2*pad,w=span+2*pad
  return new Float32Array([
    2/w,0,0,0, 0,0,-1/h,0, 0,-2/w,0,0,
    -1-2*(x-pad)/w,1+2*(z-pad)/w,(y+rise+pad)/h,1
  ])
}
