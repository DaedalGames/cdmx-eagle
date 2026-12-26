import {register} from './register.js'
const deck=register('bank')
// Each horizontal slice is a repeating XZ field. The first holds the
// integrated beam. The next forty hold mass and scattered moonlight.

import upper from './shaders/cloud-light.wgsl?raw'
export const upperSky=upper+`
// Two openings in the high cloud. These directions also define
// the elongated highlights in the wet lead and the eagle's coat.
const winterSilver=vec3f(.441,.687,1.);
const westRift=vec3f(.57549898,.70710678,.4108539);
const wardRift=vec3f(.0718566,.70710678,.7034463);
const ludgateLight=.34*winterSilver;
const roofsLight=.115*winterSilver;
// Light behind the lower bank. The colder, deeper mass lies over
// the cathedral and softens towards the edge of the Square Mile.
fn highFieldPower(p:vec3f)->f32{
  let cover=1.-smoothstep(31.,113.,length(p.xz-walkCentre.xz));
  let west=(1.-smoothstep(-121.,-70.,p.x))*(1.-smoothstep(-330.,-198.,p.z));
  let north=1.-smoothstep(-387.,-330.,p.z);
  return mix(.95,1.3,west+(1.-west)*north*(1.-cover))-.497*cover;
}
fn highFieldReach(p:vec3f)->f32{
  return (1.-smoothstep(-127.,51.,p.z))*(1.-smoothstep(145.,249.,p.x));
}
fn westRiftShare(p:vec3f)->f32{
  return 1.-smoothstep(76.,156.,length(p.xz-vec2f(-99.59,-393.25)));
}
`
const [nx,nz,levels]=deck.shape
const scalar=x=>Number(x).toFixed(7)
export const bankScale='const scudBase='+scalar(deck.base)+';\n'+
 'const scudSpan='+scalar((levels-1)*deck.step)+';\n'+
 'const scudVolume='+scalar(deck.pitch*nx)+';\n'+
 'const scudDepth='+scalar(levels)+';\n'+
 'const scudDensity='+scalar(deck.scale)+';\n'+
 'const scudVelocity=vec2f('+deck.wind.map(scalar)+');\n'
export function stormBank(gpu,globals,raw,wind,sampler){
  const {device,layout,pipelineLayout,group}=gpu
  const size=raw?deck.shape:[1,1,1]
  const pixels=raw?new Uint8Array(raw):new Uint8Array(2)
  if(nx!==nz||pixels.length!==size[0]*size[1]*size[2]*2)throw Error('Incomplete cloud bank')
  const cloud=device.createTexture({label:'Winter sky in eight metre columns',dimension:'3d',
    format:'rg8unorm',size,usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST})
  device.queue.writeTexture({texture:cloud},pixels,{bytesPerRow:2*size[0],rowsPerImage:size[1]},size)
  const filter=device.createSampler({magFilter:'linear',minFilter:'linear',addressModeU:'repeat',addressModeV:'repeat'})
  const F=GPUShaderStage.FRAGMENT
  const open=Array(14).fill(null)
  open[5]=[F,'float',{viewDimension:'3d'}]
  open[6]=[F,'filtering']
  const field=layout('Cloud mass and daylight',[...open,[F,'float',{viewDimension:'3d'}],[F,'filtering']])
  open[5]=wind;open[6]=sampler
  const bind=group('Above the chimneys',field,[...open,cloud,filter])
  return {bind,layout:pipelineLayout(globals,field)}
}
