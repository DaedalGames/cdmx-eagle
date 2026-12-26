// Conservative blockers for Canelo's current-view depth reduction. Each
// entry is an inset *part* of an existing opaque upright sandstone, brick
// or granite rectangle. No closing boxes across arches, shop doors or glass.
import {frustum,visible} from './visibility1895.js'
const {min,max,abs,floor,sqrt}=Math
const cell=64
export function shelter(plan){
  const fixed=Uint8Array.from(plan.materials,m=>!m.glass&&!m.nightOnly&&!m.dayOnly)
  const blocks=new Map()
  let total=0
  function register(o,blob){
    if(o.actors||o.performers||o.instances||o.nightOnly||o.dayOnly||o.glass)return
    if(!/^(ward|masonry|quays|shop|clink|borough|phoenix|upper|hays|rail|liberty|shad|dock|tower|iron|friars|adelaide|market|swan|strand)\./.test(o.name))return
    const v=new Float32Array(blob,0,10*o.nv)
    const mat=new Int16Array(blob,0,20*o.nv)
    const f=new Uint32Array(blob,40*o.nv,o.ne)
    function upright(a,b){
      return abs(v[a]-v[b])<.012&&abs(v[a+2]-v[b+2])<.012
    }
    for(let t=0;t+5<f.length;t+=3){
      if(f[t]!==f[t+3]||f[t+2]!==f[t+4])continue
      const aa=f[t]*10,bb=f[t+1]*10,cc=f[t+2]*10,dd=f[t+5]*10
      t+=3
      if(!fixed[mat[aa*2+14]]||!fixed[mat[cc*2+14]]||!fixed[mat[dd*2+14]]||!fixed[mat[bb*2+14]])continue
      let a,b,c,d
      if(upright(aa,bb)&&upright(dd,cc)){a=aa;b=bb;c=cc;d=dd}
      else if(upright(bb,cc)&&upright(aa,dd)){a=bb;b=cc;c=dd;d=aa}
      else continue
      const A=v[a+1],B=v[b+1],C=v[c+1],D=v[d+1]
      if((B-A)*(D-C)>=0)continue
      const low=max(min(A,B),min(C,D))+.058,high=min(max(A,B),max(C,D))-.058
      if(high-low<2.28)continue
      const ax=(v[a]+v[b])*.5,az=(v[a+2]+v[b+2])*.5
      const dx=(v[c]+v[d])*.5-ax,dz=(v[c+2]+v[d+2])*.5-az
      const w=sqrt(dx*dx+dz*dz)
      if(w<1.56)continue
      // Back from the true surface along the inward normal. The first
      // edge is vertical. Its cross with the following one is outward.
      const sign=B>A?1:-1
      const x=ax+.5*dx-.039*sign*dz/w,z=az+.5*dz+.039*sign*dx/w
      const key=floor(x/cell)+65536*floor(z/cell)
      let range=blocks.get(key)
      if(!range){
       range={values:[],min:[Infinity,Infinity,Infinity],max:[-Infinity,-Infinity,-Infinity]}
       blocks.set(key,range)
      }
      range.values.push(x,(low+high)*.5,z,(high-low)*.5,w*.5-.039,.0035,dx/w,-dz/w)
      const l=range.min,r=range.max,rx=.5*abs(dx)+.012,rz=.5*abs(dz)+.012
      l[0]=min(l[0],x-rx);l[1]=min(l[1],low);l[2]=min(l[2],z-rz)
      r[0]=max(r[0],x+rx);r[1]=max(r[1],high);r[2]=max(r[2],z+rz)
      total++
    }
  }
  function finish(){
    const data=new Float32Array(max(8,total*8))
    const ranges=new Map()
    let start=0
    for(const [id,b] of blocks){
      data.set(b.values,start*8)
      const count=b.values.length/8
      ranges.set(id,{first:start,count,min:b.min,max:b.max})
      start+=count
    }
    blocks.clear()
    const planes=new Float64Array(24)
    function draw(clip,eye,issue){
      const span=378
      const left=floor((eye.x-span)/cell),right=floor((eye.x+span)/cell)
      const top=floor((eye.z-span)/cell),bottom=floor((eye.z+span)/cell)
      frustum(planes,clip)
      let count=0
      for(let j=top;j<=bottom;j++)for(let i=left;i<=right;i++){
        const b=ranges.get(i+65536*j)
        if(!b||!visible(planes,b))continue
        issue(b.first,b.count);count+=b.count
      }
      return count
    }
    return {data,total,draw,ranges}
  }
  return {register,finish}
}
