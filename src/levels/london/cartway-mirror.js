// A virtual camera below the wet roadway. Fit the tangent to the same
// surveyed surface that supports feet, wheels and the interactive bird.
// No history or named streets. A cut can approach from either direction.
import {mat4} from 'gl-matrix'

const {abs,min,max,hypot}=Math
const gate=x=>{x=min(1,max(0,x));return x*x*(3-2*x)}

export function streetView(){
  const clip=mat4.create(),reflection=mat4.create()
  const bank=new Float32Array(4)
  const eye=new Float32Array(3)
  const result={clip,bank,eye}
  return (c,camera,land)=>{
    if(c.y<2.5||c.y>60)return null
    // Front is the w row of the reversed perspective projection.
    const x=c.x+camera[3]*8,z=c.z+camera[11]*8
    const h=land(x,z)
    if(!(h>0)||c.y<h+.24||c.y>h+24)return null
    const d=5
    const a=land(x-d,z),b=land(x+d,z),l=land(x,z-d),r=land(x,z+d)
    if(min(a,b,l,r)<=0)return null
    const sx=(b-a)/(2*d),sz=(r-l)/(2*d)
    const bend=max(abs(.5*(a+b)-h),abs(.5*(l+r)-h))
    const ground=h+sx*(c.x-x)+sz*(c.z-z)
    const height=c.y-ground
    const weight=gate((height-.28)/1.1)*gate((23-height)/9)*gate((.41-bend)/.26)*
      gate((.17-hypot(sx,sz))/.07)*gate((.61-camera[7])/.47)
    if(weight<.002)return null
    // The Householder reflection changes the eye as well as up and
    // forward. Keep the game near/far and widen the field for ripples.
    const s=2/(1+sx*sx+sz*sz)
    const constant=ground-sx*c.x-sz*c.z
    const n=[-sx,1,-sz]
    for(let i=0;i<3;i++){
      for(let j=0;j<3;j++)reflection[4*i+j]=Number(i===j)-s*n[i]*n[j]
      reflection[12+i]=s*constant*n[i]
    }
    mat4.multiply(clip,camera,reflection)
    for(let i=0;i<16;i+=4){clip[i]/=1.294;clip[i+1]/=1.294}
    eye[0]=c.x+sx*s*height;eye[1]=c.y-s*height;eye[2]=c.z+sz*s*height
    bank.set([ground,sx,sz,weight])
    return result
  }
}
