import {register} from './register.js'
const veils=register('veils')
const attic=register('attic')
const lamps=register('gaselier')
// Shared world-space light sources and bounds for shading, clouds and reconstruction.



import walk from './shaders/stone-walk.wgsl?raw'

const yard=veils.yard
const fixed=a=>a.map(x=>x.toFixed(7)).join(',')
const bells=lamps.belfry
const belfry=Object.entries({ringersSouth:bells.centres[0],ringersNorth:bells.centres[1]})
  .map(([name,[x,y,z]])=>'const '+name+'=vec2f('+fixed([x,z])+');\n').join('')+
  'const ringHeight='+bells.centres[0][1].toFixed(4)+';\n'+
  'const ringerGas=vec3f('+fixed(bells.colour)+');\n'+
  'const ringerRadius='+bells.radius.toFixed(5)+';\n'+
  'const ringerHaze='+bells.haze.toFixed(7)+';\n'+
  'const ringer=array<vec4f,24>('+bells.lights.map(({point,watts})=>
    'vec4f('+fixed([...point,watts/(4*Math.PI)])+')').join(',')+');\n'
const emitters=yard.sources.map(({centre,power})=>'vec4f('+fixed([...centre,power])+')')
const axes=yard.sources.map(({centre,aim,radius})=>{
  const d=aim.map((x,i)=>x-centre[i])
  return 'vec4f('+fixed([...d.map(x=>x/Math.hypot(...d)),radius])+')'
})
// Keep the light positions, bay numbering and gallery centre identical
// for the material, air solver and reconstruction of the last ray segment.
export const stoneWalk='const cloister=array<vec4f,16>('+lamps.lights.map(l=>
    'vec4f('+[...l.point,l.watts/(4*Math.PI)].map(x=>x.toFixed(6))+')').join(',')+');\n'+walk
export const chapterBounds=belfry+'const vesperMin=vec3f('+veils.origin.map(x=>x.toFixed(4))+');\n'+
  'const vesperSize=vec3f('+veils.shape.map(x=>(x*veils.metres).toFixed(4))+');\n'+
  'const yardMin=vec3f('+fixed(yard.origin)+');\n'+
  'const yardSize=vec3f('+fixed(yard.extent)+');\n'+
  'const yardColour=vec3f('+fixed(yard.colour)+');\n'+
  'const yardScale='+(1/yard.gain).toFixed(7)+';\n'+
  'const yardSource=array<vec4f,2>('+emitters+');\n'+
  'const yardAxis=array<vec4f,2>('+axes+');\n'+
  'const atticAxis=vec2f('+[attic.radius,attic.height].map(x=>x.toFixed(4))+');\n'+
  'const atticHalf=vec2f('+[attic.width,attic.rise].map(x=>(x*.5).toFixed(4))+');\n'+
  'const atticLight=array<f32,32>('+attic.levels.map(x=>x.toFixed(5))+');\n'+
  'const cloisterGas=vec3f('+lamps.rgb.map(x=>x.toFixed(5))+');\n'+
  'const highKey=vec3f('+lamps.moon.direction.map(x=>x.toFixed(7))+');\n'+
  'const highLight=vec3f('+lamps.moon.rgb.map(x=>(x*lamps.moon.energy).toFixed(6))+');\n'+
  'const triforiumGas=vec3f('+lamps.triforium[0].rgb.map(x=>x.toFixed(6))+');\n'+
  'const triforiumSize='+lamps.triforium[0].radius.toFixed(6)+';\n'+
  'const triforium=array<vec4f,8>('+lamps.triforium.map(l=>
    'vec4f('+[...l.point,l.watts/(4*Math.PI)].map(x=>x.toFixed(6))+')').join(',')+');\n'+
  'const blownPane=vec4f('+lamps.glass.shape.flat().map(x=>x.toFixed(5))+');\n'+
  stoneWalk
