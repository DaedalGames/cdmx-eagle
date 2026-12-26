// A slowing horse settles onto the planted pose supplied by the rig.
// Dual quaternion interpolation keeps a rigid lower leg at full length
// as it swings into place. The two-weight skin is still evaluated once
// downstream by the same vertex path used by the moving horse.
import {horseLegs,plant} from './horse-rest.js'
import {quat,quat2,vec3,mat3} from 'gl-matrix'
const r=quat.create(),q=quat2.create(),p=vec3.create(),m=mat3.create()
function orientation(out,a,i,j=i,t=0){
  for(let k=0;k<3;k++){
    for(let l=0;l<3;l++){
      const u=k*4+l
      m[l*3+k]=a[i+u]+(a[j+u]-a[i+u])*t
    }
    const u=k*4+3
    p[k]=a[i+u]+(a[j+u]-a[i+u])*t
  }
  quat.fromMat3(r,m);quat.normalize(r,r)
  return quat2.fromRotationTranslation(out,r,p)
}
export function standing(samples,rig){
  const target=[]
  for(let i=0;i<samples.length;i+=12)target.push(orientation(quat2.create(),samples,i))
  return {target,chains:horseLegs(rig),motion:new Float32Array(samples.length),rest:{samples,frames:1},blend:{samples:new Float32Array(samples.length),frames:1}}
}
export function settleStride(clip,phase,idle,weight){
  if(!idle||weight<=0)return clip
  if(weight>=1)return idle.rest
  const {samples,frames}=clip,output=idle.blend.samples
  const key=(phase-Math.floor(phase))*frames,a=Math.floor(key),b=(a+1)%frames
  const n=output.length
  for(let k=0,i=0;i<n;i+=12,k++){
    orientation(q,samples,a*n+i,b*n+i,key-a)
    quat2.lerp(q,q,idle.target[k],weight)
    quat2.normalize(q,q)
    quat2.getTranslation(p,q)
    mat3.fromQuat(m,q)
    for(let j=0;j<3;j++){
      const offset=i+j*4
      output[offset]=m[j];output[offset+1]=m[j+3];output[offset+2]=m[j+6];output[offset+3]=p[j]
    }
  }
  if(idle.chains.length){
    for(let i=0;i<n;i++){
      const x=samples[a*n+i]
      idle.motion[i]=x+(samples[b*n+i]-x)*(key-a)
    }
    plant(idle.chains,idle.motion,idle.rest.samples,output,weight)
  }
  return idle.blend
}
