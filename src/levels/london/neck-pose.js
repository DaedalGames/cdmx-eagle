// Retain the gaze solver's fixing direction. The neck can raise the eye
// about its base without lengthening. Use the same pivot, cornea centre,
// speed band and vertical response as the shared Blender action.
import {smooth} from '../../native/math.js'
const {sin,hypot,max}=Math
export function neckShift(out,body,head,state,span){
  const travel=(1-smooth(18,28.5,state.speed))*(1-smooth(.09,.47,-sin(state.glide)))*
    (1-.28*smooth(1.3,2,state.load))
  const gather=max(state.heldTuck||0,state.plunge||0,state.tuck||0)
  const amplitude=.021*travel*(1-smooth(.237,.93,gather))/span
  // Native palettes are in world space. Subtract large translations
  // first for small motions on the east side of the Pool.
  const up=1/hypot(body[4],body[5],body[6])
  const t=amplitude/hypot(body[4]*.63*up,body[5]*.63*up+.37,body[6]*.63*up)
  let r2=0
  for(let k=0;k<3;k++){
    const a=head[k+12]-body[k+12]+head[k+4]*.0671-head[k+8]*.3342-body[k+4]*.021+body[k+8]*.133
    out[k]=a;r2+=a*a
  }
  const x=out[0]+t*body[4]*.63*up,y=out[1]+t*(body[5]*.63*up+.37),z=out[2]+t*body[6]*.63*up
  const ratio=Math.sqrt(r2/max(1e-12,x*x+y*y+z*z))
  out[0]=x*ratio-out[0];out[1]=y*ratio-out[1];out[2]=z*ratio-out[2]
  return out
}
