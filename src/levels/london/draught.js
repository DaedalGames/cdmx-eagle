import {register} from './register.js'
const sheet=register('soot-field')
// A stationary field of sources in surveyed city coordinates. Its
// four bands are different distances downwind, not copies at times.

import {smooth} from '../../native/math.js'
import {decode} from './gasfall.js'
const {origin,extent,knots,wind}=sheet
const edge=[8,36]
const ends=[-72,407]
const [x,z]=wind
const along=(x,z)=>.430*(x+25.05)+.903*(z+421.1)
const line=p=>Math.min(p[0]-origin[0],origin[0]+extent[0]-p[0],
  p[2]-origin[2],origin[2]+extent[2]-p[2])
// Existing outlying sources cross into the atmospheric integral at
// the edge of the surveyed area. Neither sightline nor clock can
// switch a chimney from one representation to the other.
export function deposited(p){
  const t=along(p[0],p[2])
  return smooth(...edge,Math.min(line(p),t-ends[0],ends[1]-t))
}
const axes=v=>'vec'+v.length+'f('+v.map(n=>n.toFixed(8)).join(',')+')'
export const draughtChart=[
  ['coalOrigin',axes(origin)],['coalSpan',axes(extent)],['coalKnots',axes(knots)],
  ['coalPitch',sheet.scale.toString()],['coalGain',sheet.gain.toFixed(8)],['coalWind',axes([x,.35,z])],
  ['coalSide',axes([-z/Math.hypot(x,z),0,x/Math.hypot(x,z)])],
  ['coalEnds',axes(ends)],['coalFeather',axes(edge)]
].map(([key,value])=>'const '+key+'='+value+';\n').join('')

export async function windLayers(device,active){
  const n=sheet.noiseShape
  const upload=async(label,shape,src,channels)=>{
    const size=active?shape:[1,1,1]
    const [w,h,d]=size
    const data=active?await decode(src.data):new Uint8Array(channels)
    if(data.length!==w*h*d*channels)throw Error('Incomplete '+label)
    let rgba=data
    if(channels===3){
      rgba=new Uint8Array(4*w*h*d)
      for(let i=0,j=0;i<data.length;i+=3,j+=4){
        rgba[j]=data[i];rgba[j+1]=data[i+1];rgba[j+2]=data[i+2]
      }
    }
    const texture=device.createTexture({label,size,dimension:'3d',format:'rgba8unorm',
      usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST})
    device.queue.writeTexture({texture},rgba,{bytesPerRow:4*w,rowsPerImage:h},size)
    return texture
  }
  return Promise.all([upload('Winter grates',sheet.shape,sheet.flow,4),upload('Moving air above the grates',[n,n,n],sheet.noise,3)])
}
