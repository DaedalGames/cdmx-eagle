// Velocity includes both jittered projections. The two offsets are
// stored in texture coordinates, where the vertical axis points down.
// Their difference cancels the sampling motion on reprojection. Keep
// this state per view so a second camera cannot disturb the chase lens.
export function writeJitter(camera,frame,slot,history=true){
  const x=-.5*camera.projection[8],y=.5*camera.projection[9]
  frame[slot]=history?x-frame[slot+2]:0
  frame[slot+1]=history?y-frame[slot+3]:0
  frame[slot+2]=x
  frame[slot+3]=y
}
