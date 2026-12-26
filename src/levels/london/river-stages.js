// Shared optical and material functions from Canelo. Assemble just the
// sections read by the survey edition, without fictional city constants.
import {atmospherePrograms} from './coal.js'
import {yardTransmission,stationOpal} from './north-light.js'
import {gasMovement,totalBurners,streetStart,yardStart,yard as lane,gasWidth,gasHeight,gasCount} from './lighting-plan.js'
import frame from './shaders/frame.wgsl?raw'
import rig from './shaders/rig.wgsl?raw'
import feather from './shaders/feather.wgsl?raw'
import pinion from './shaders/pinion.wgsl?raw' // night-steam
import {chapterBounds,stoneWalk} from './chapter-light.js'
import soakers from './shaders/soakers.wgsl?raw'
import portland from './shaders/portland.wgsl?raw'
import gaselier from './shaders/gaselier.wgsl?raw'
import belfry from './shaders/belfry.wgsl?raw'
import gallery from './shaders/gallery.wgsl?raw'
import {courtLighting} from './chandler.js'
import courtField from './shaders/court-field.wgsl?raw'
import vintry from './shaders/vintry.wgsl?raw'
import squall from './shaders/squall.wgsl?raw' // night-steam
import halo from './shaders/lens-halo.wgsl?raw' // night-steam
import paint from './shaders/paint.wgsl?raw' // night-steam
import vapour from './shaders/vapour-space.wgsl?raw'
import clerestory from './shaders/rooflight.wgsl?raw'
import arcSource from './shaders/brockie.wgsl?raw'
import photometry from './shaders/lantern.wgsl?raw'
import keel from './shaders/kestrel.wgsl?raw'
import lines from './shaders/running-lines.wgsl?raw' // night-steam
import cordage from './shaders/cordage.wgsl?raw'
import holly from './shaders/holly.wgsl?raw'
import glazing from './shaders/plate-glass.wgsl?raw'
import lowerLayer from './shaders/solar-veil.wgsl?raw'
import {upperSky,bankScale} from './skybank.js'
import hearth from './shaders/hearth-field.wgsl?raw'
import fall from './shaders/gasfall.wgsl?raw'
import {gasfallBounds} from './gasfall.js'
import london from './shaders/london.wgsl?raw'
import reflectance from '../../native/shaders/reflectance.wgsl?raw'
const stone=reflectance+london
import settled from './shaders/settled.wgsl?raw'
import {signalPlane} from './cannon.js'
import {closeWork} from './close-work.js'
import {highStone} from './high-stone.js' // lead
import tidalClip from './shaders/tidal-clip.wgsl?raw'
import traffic from './shaders/street-canopy.wgsl?raw'
import sash from './shaders/sash.wgsl?raw'
import yard from './shaders/yard.wgsl?raw'
import cast from './shaders/cast.wgsl?raw'
import optics from './shaders/water.wgsl?raw'
import spectrum from './shaders/thames-spectrum.wgsl?raw'
import rain from './shaders/shower.wgsl?raw'
import gutter from './shaders/gutter.wgsl?raw'
import {rainSpeed} from './projectors.js'
import river from './shaders/thames.wgsl?raw'
import {windProjection} from './wave-trains.js'
import ao from '../../native/shaders/contact.wgsl?raw'
import reconstruction from './shaders/temporal.wgsl?raw'
import temporal from './shaders/river-print.wgsl?raw'
import roadway from './shaders/cartglass.wgsl?raw'
import pavement from './shaders/wet-stone.wgsl?raw'
import film from './shaders/film.wgsl?raw'
import display from './shaders/river-film.wgsl?raw'
function select(code,a,b){
 const start=code.indexOf(a),end=code.indexOf(b,start)
 if(start<0||end<=start)throw Error('Missing shader section '+a)
 return code.slice(start,end)+'\n'
}
const arcTypes='struct Burner { clip:mat4x4f, pos:vec4f, energy:vec4f, }\n'
export const frameHeader='const lagoonEdition=false;\n'+arcTypes+select(frame,'struct Frame','fn upperWind')
  .replace(/bank:vec4f,.*/, 'bank:vec4f,\n  fittings:vec4f,\n  arc:array<Burner,'+totalBurners+'>,\n  gasLots:array<vec4u,'+gasCount/4+'>,\n  booking:vec4f,\n  keel:array<vec4f,3>,')
  .replace(/embers:vec4f,.*/, 'relativeRain:vec4f, // incoming velocity at the bird and its magnitude')
  .replace('var panorama:', 'var lampDepth:').replace('valleySun:mat4x4f','arcade:mat4x4f')
  .replace('contacts:array<vec4f,6>','boroughs:array<vec4f,6>')+photometry+keel+lines+clerestory+
  '\nconst yardTransmission:f32='+yardTransmission+';'+
  '\nconst opalTint=vec3f('+stationOpal.join(',')+');'+
  '\nconst yardStart:u32='+yardStart+'u;\nconst yardCount:u32='+lane.length+'u;\n'+
  '\nconst gasMovement:i32='+gasMovement+';\nconst streetStart:u32='+streetStart+'u;\n'+
  'const gasShape=vec2u('+gasWidth+'u,'+gasHeight+'u);\n'+arcSource
export const surfacePrograms=clip=>highStone(closeWork(surveyPrograms(clip)))
// Diagnostic re-read after the finished frame. The inspector compiles
// the exact same depth and contact functions as the optical pass.
export function airProbeSource(){
  return select(frameHeader,'struct Burner','@group(0) @binding(0)')+
    '@group(0) @binding(6) var<uniform> f:Frame;\n'+
    select(frameHeader,'const AIR_END','const luminance')+
    select(frameHeader,'fn square(','// Horizontal cells')+
    select(frameHeader,'fn viewDepth','struct Screen')+
    stoneWalk+
    select(temporal,'fn lastParcel','@fragment fn resolve').replaceAll('linearSampler','filterLinear')+
    select(reconstruction,'fn contactVis','// Lift half-resolution').replaceAll('ambient','contacts')
}
function surveyPrograms(clip=false){
  const header=frameHeader
  const city=clip?'enable clip_distances;\n'+header+tidalClip:
    header+'fn trimReflection(p:vec3f){if(waterlineDistance(p)<.0){discard;}}\n'
  const skin=select(rig,'struct Mesh','struct Pose')+select(rig,'fn skin(','struct Placed')
  const print=select(film,'fn oldPrint','fn lensFlux')
  const scattered=select(film,'fn lensFlux','\n}').replaceAll(/textureSampleLevel\((tight|mediumWide|wide|broad),smoothTex,p,0\.\)/g,(_,n)=>(n==='wide'||n==='broad'?'haloFlux(p,':'textureSampleLevel(flux,lensSampler,p,')+({tight:'0.',mediumWide:'1.42',wide:'2.87',broad:'4.'}[n])+')')+'}\n'+halo // night-steam: haloFlux
  const filter=select(reconstruction,'@group(1) @binding(0)','@group(1) @binding(6)')+select(reconstruction,'fn perceptual','fn reconstruct')
  const particle=select(optics,'fn castMirror','// Follow a transmitted ray').replaceAll('reflection,','mirrorColour,').replaceAll('textureDimensions(reflection)','textureDimensions(mirrorColour)').replaceAll('textureNumLevels(reflection)','textureNumLevels(mirrorColour)').replaceAll('bilinear,','smoothTex,')
  const perimeter=select(reconstruction,'struct Boundary','@fragment fn resolve')
  const accumulate=reconstruction.slice(reconstruction.indexOf('  var plume=textureLoad(rising,pos,0);'))
  return [
    ['Radiance, keratin and tide',city+skin+feather+pinion+chapterBounds+gaselier+belfry+gallery+portland+courtLighting+courtField+vintry+soakers+squall+upperSky+vapour+paint/*night-steam*/+cast+traffic+sash+yard+bankScale+lowerLayer+signalPlane+hearth+gasfallBounds+fall+stone+settled+roadway+gutter+cordage+glazing+particle+
      holly+river.replace('/* WIND_MOMENTS */',windProjection())+spectrum+
      rain.replace('/* RAIN_VECTOR */','vec3f('+rainSpeed.join(',')+')')],
    ['Horizon contacts',header+ao],
    ['Optical history',header+stoneWalk+filter+perimeter+pavement+temporal+accumulate],
    ['Emulsion',header+print+display+scattered],
    ...atmospherePrograms(header,select),
  ]
}
