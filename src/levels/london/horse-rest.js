// Four planted shoes. Use the measured leg lengths and hinge construction
// from the London draught rig. Sole position leads the interpolation so
// that the roll about a toe cannot swing it through the road.
import {legs} from './leg-pivots.js'
import {quat,vec3,mat3} from 'gl-matrix'
const {distance,lerp,normalize,sub,dot,scaleAndAdd}=vec3
const {min,max,sqrt}=Math
const vec=()=>new Float64Array(3)
const before=Array.from({length:5},vec),after=Array.from({length:5},vec)
const state=Array.from({length:5},vec)
const heel=vec(),toe=vec(),anchor=vec(),X=vec(),Y=vec(),dir=vec(),axis=vec(),hint=vec()
const spin=quat.create(),rotation=mat3.create()
function apply(out,m,id,v){
  for(let i=0,j=id;i<3;i++,j+=4)out[i]=v[0]*m[j]+v[1]*m[j+1]+v[2]*m[j+2]+m[j+3]
  return out
}
function pin(m,id,local,world){
  for(let i=0,j=id;i<3;i++,j+=4)m[j+3]=world[i]-m[j]*local[0]-m[j+1]*local[1]-m[j+2]*local[2]
}
function pole(out,a,b,c){
  normalize(axis,sub(axis,c,a))
  sub(out,b,a)
  return normalize(out,scaleAndAdd(out,out,axis,-dot(axis,out)))
}
function hinge(out,a,b,r,s,j,w){
  const d=distance(a,b),x=(r*r-s*s+d*d)/(2*d)
  const y=sqrt(max(0,r*r-x*x))
  const i=j===1?0:1
  pole(X,before[i],before[j],before[3])
  pole(Y,after[i],after[j],after[3])
  lerp(hint,X,Y,w)
  normalize(dir,sub(dir,b,a))
  normalize(hint,scaleAndAdd(hint,hint,dir,-dot(hint,dir)))
  scaleAndAdd(out,a,dir,x)
  scaleAndAdd(out,out,hint,y)
}
export function horseLegs(rig){
  if(!rig?.names?.some(n=>n==='Fore.L.Shoe'))return []
  const chains=[]
  for(const leg of legs)for(const side of ['L','R']){
    const ids=leg.parts.map(name=>12*rig.names.indexOf(leg.key+'.'+side+'.'+name))
    if(ids.some(id=>id<0))throw Error('Incomplete leg on '+rig.label)
    const pivots=leg.rest.map(([x,y,z])=>[x,y,side==='L'?z:-z])
    const lengths=pivots.slice(1).map((b,i)=>distance(pivots[i],b))
    chains.push({ids,pivots,lengths})
  }
  return chains
}
export function plant(chains,motion,rest,out,w){
  for(const {ids,pivots,lengths} of chains){
    for(let j=0;j<5;j++){
      apply(before[j],motion,ids[j],pivots[j])
      apply(after[j],rest,ids[j],pivots[j])
    }
    const [A,B,C,D,E]=state
    lerp(A,before[0],after[0],w)
    const sole=ids[4],pastern=ids[3]
    // The roll runs from the heel at −62 mm to the toe at +109 mm.
    const edge=motion[sole+4]<0?.109:-.062
    vec3.set(anchor,pivots[4][0]+edge,0,pivots[4][2])
    apply(heel,motion,sole,anchor);apply(toe,rest,sole,anchor)
    lerp(X,heel,toe,w)
    pin(out,sole,anchor,X)
    apply(E,out,sole,pivots[4])
    pin(out,pastern,pivots[4],E)
    apply(D,out,pastern,pivots[3])
    const [l0,l1,l2]=lengths
    const d=distance(A,D)
    const lo=max(Math.abs(l1-l2),Math.abs(d-l0))+.00001
    const hi=min(l1+l2,d+l0)-.00001
    const k=distance(before[1],before[3])*(1-w)+distance(after[1],after[3])*w
    hinge(B,A,D,l0,max(lo,min(k,hi)),1,w)
    hinge(C,B,D,l1,l2,2,w)
    for(let j=0;j<3;j++){
      const id=ids[j]
      normalize(X,sub(X,pivots[j+1],pivots[j]))
      normalize(Y,sub(Y,state[j+1],state[j]))
      // Retain sub-degree rotations at the end of the stop. Rounding
      // these to identity opens a hairline gap at the next joint.
      vec3.cross(spin,X,Y)
      spin[3]=1+dot(X,Y)
      quat.normalize(spin,spin)
      mat3.fromQuat(rotation,spin)
      for(let a=0;a<3;a++)for(let b=0;b<3;b++)out[id+4*a+b]=rotation[3*b+a]
      pin(out,id,pivots[j],state[j])
    }
  }
}
