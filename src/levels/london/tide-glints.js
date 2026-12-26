import {leanParts} from './night-parts.js'
// The half-vector at a reflecting surface element P points towards
// Q = (|LP| E + |EP| L) / (|EP| + |LP|), on the eye-to-lamp segment.
// Hence every glint of slope below .72 lies in the swept horizontal
// square about Q with half width .72 * (Q.y - P.y). Include a metre
// below the tide for the wave envelope and round outwards. This
// yields a handful of candidates per cell instead of the whole bank.
export const tideSide=48,tideStep=8
// The Christmas river is rough enough to carry a lamp right across, and
// steeper than this no face of it holds a glint. close-work.js writes the
// same two limits into tideLight, so the table and the shader agree.
export const christmasTide={range:leanParts().includes('river')?150:220,steep:.42,
  // Seven more lamps hang over Queenhithe dock. No river shadow map was
  // drawn for them, so they show only in the dock and out through its
  // mouth. The box holds just those seven. x, then z, then a height.
  quay:[152,194,-66,-18,9],water:[152,198,24]}
export const overQuay=([x,y,z],[x0,x1,z0,z1,top]=christmasTide.quay)=>x>x0&&x<x1&&z>z0&&z<z1&&y<top
const {max,min,floor,abs}=Math
export function tideRows(p,x0,z0,lamp,visit,range=Infinity,steep=.72){
  const u=p.x-x0,v=p.z-z0,dx=lamp[0]-p.x,dz=lamp[2]-p.z
  const a=steep*(1+max(0,p.y))+.03,b=steep*(1+max(0,lamp[1]))+.03
  const w=b-a,zMin=dz-w,zMax=dz+w
  // Clip the swept support to the hard cutoff in tideLight before
  // filling the index buffer. Round out for both eye and shader f32.
  const r=range+.03,x=u+dx,z=v+dz
  const first=max(0,floor(max(z-r,min(v-a,z-b))/tideStep))
  const last=min(tideSide-1,floor(min(z+r,max(v+a,z+b))/tideStep))
  const left=max(0,floor((x-r)/tideStep)),right=min(tideSide-1,floor((x+r)/tideStep))
  if(left>right)return
  for(let j=first;j<=last;j++){
    let start=0,end=1
    const high=(j+1)*tideStep-v+a,low=j*tideStep-v-a
    if(abs(zMin)>1e-6){
      if(zMin>0)end=min(end,high/zMin)
      else start=max(start,high/zMin)
    }
    if(abs(zMax)>1e-6){
      if(zMax>0)start=max(start,low/zMax)
      else end=min(end,low/zMax)
    }
    if(end<start)continue
    const west=max(left,floor((u-a+min((dx-w)*start,(dx-w)*end))/tideStep))
    const east=min(right,floor((u+a+max((dx+w)*start,(dx+w)*end))/tideStep))
    if(east>=west)visit(j,west,east)
  }
}
