// Orthographic footprint in front of the flying camera. The exact texel
// grid stays fixed to the road while the camera crosses paving joints.
const {round}=Math
export const streetSpan=32
export function roadClip(out,frame,c,d,size){
  const snap=size/streetSpan
  const x=round((c.x+7.5*d.x)*snap)/snap
  const z=round((c.z+7.5*d.z)*snap)/snap
  const span=2/streetSpan
  // Positive clip Y projects to north, increasing UV V towards the south.
  out.set([span,0,0,0, 0,0,1/40,0, 0,-span,0,0, -x*span,z*span,.5-c.y/40,1])
  frame.set([x,z,1/streetSpan,0],240)
  return out
}
