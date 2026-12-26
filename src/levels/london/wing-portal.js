// The mirror sees only a fraction of the directed flight. Support a
// whole skinned wing against each actual mirror plane in joint space.
// No assumption about speed, bank, height or current viewing angle.
import {birdBones} from '../../native/digits.js'
import {STRIDE,surf} from '../../native/materials.js'
import {frustum} from './visibility1895.js'

export function wingPortal(vertices){
  const planes=new Float64Array(24)
  const box=new Float32Array(6*birdBones).fill(Infinity)
  for(let k=0;k<box.length;k+=6)box.fill(-Infinity,k+3,k+6)
  const p=new Float32Array(vertices.buffer,vertices.byteOffset,vertices.byteLength/4)
  const code=new Int16Array(vertices.buffer,vertices.byteOffset,vertices.byteLength/2)
  const {max,min}=Math
  function include(k,x,y,z){
    if(k<0||k>=birdBones)throw Error('Unbound eagle joint')
    const j=k*6
    box[j]=min(box[j],x)
    box[j+1]=min(box[j+1],y)
    box[j+2]=min(box[j+2],z)
    box[j+3]=max(box[j+3],x)
    box[j+4]=max(box[j+4],y)
    box[j+5]=max(box[j+5],z)
  }
  for(let b=0;b<vertices.byteLength;b+=STRIDE){
    const at=b>>2,i=(b>>1)+14,w=code[i+2]
    if(w<0||w>16384)throw Error('Non-convex eagle skinning')
    for(let t=0;t<=1;t++){
      if(w===16384*(1-t))continue
      const joint=code[i+t]
      include(joint,p[at],p[at+1],p[at+2])
      // Rachis rings can shrink to their centres before skinning.
      if(vertices[b+27]===surf.rachis)include(joint,p[at+4],p[at+5],(-1-code[i+3])*.001/29-.32)
    }
  }
  const order=[12,8,0,4,16,20]
  return function visible(clip,bones){
    frustum(planes,clip)
    // Each vertex of a linear blend lies inside the convex hull of the
    // transformed endpoints. Cull only if the same plane excludes every
    // joint. Keep ten millimetres for roundoff at large world positions.
    plane:for(let j=0;j<6;j++){
      const i=order[j],a=planes[i],b=planes[i+1],c=planes[i+2]
      const cut=planes[i+3]+.01*Math.sqrt(a*a+b*b+c*c)+.001
      for(let k=0,h=0;k<box.length;k+=6,h+=16){
        if(box[k]===Infinity)continue
        const x=a*bones[h]+b*bones[h+1]+c*bones[h+2]
        const y=a*bones[h+4]+b*bones[h+5]+c*bones[h+6]
        const z=a*bones[h+8]+b*bones[h+9]+c*bones[h+10]
        const d=cut+a*bones[h+12]+b*bones[h+13]+c*bones[h+14]
        const edge=d+x*box[k+(x<0?0:3)]+y*box[k+(y<0?1:4)]+z*box[k+(z<0?2:5)]
        if(edge>=0)continue plane
      }
      return false
    }
    return true
  }
}
