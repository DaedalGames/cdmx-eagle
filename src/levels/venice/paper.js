// Small broadsheets pivot at pegs on five drying cords. Evaluate their
// motion from the same clocks and pose as the eagle. An entering wing
// first lifts the near edge, then the displaced air clears the whole cord.
// This is visual only. No force is applied to the pilot.
const {abs,sin,cos,exp,min,max,hypot}=Math
const white=0xffffff,live=19,key=n=>'E/folio'+n
export function wetPaper(scene,city){
 const leaves=city.plan.paper
 if(!leaves?.length)return ()=>{}
 const count=[]
 const sheets=leaves.map(([x,y,z,a,k,t,phase])=>{
    const name=key(t)
    count[t]=(count[t]||0)+1
    return {x,y,z,a,k,phase,name}
 })
 for(const [i,n]of count.entries()){
   if(!n)continue
   const name=key(i),m=scene.pack.models[name]
   if(m)m.passMask|=live
   scene.reserve(name,n)
 }
 const mid=leaves[0]
 return (state,eye,time)=>{
   if((eye.x-mid[0])**2+(eye.y-mid[1])**2+(eye.z-mid[2])**2>127**2)return
   const p=state.p,vx=state.vx,vz=state.vz,v=Math.max(4,hypot(vx,vz))
   for(const f of sheets){
     const {x,y,z,phase,name,k,a}=f
     const dx=x-p.x,dz=z-p.z
     const lead=(dx*vx+dz*vz)/v,side=(dx*vz-dz*vx)/v
     const age=-lead/v
     const gust=min(1.17,v*.058)*exp(-side*side*.182-(y-p.y-.31)**2*.413)*min(1,max(0,(.193-age*-.99)*7))
     const ripple=gust*(age<0?max(0,1+age*6.3):exp(-age*2.73)*cos(10.7*age))
     const t=time*1.712+phase
     const angle=a+.067*sin(t)+ripple*sin(phase+.241*lead)*.362
     const v0=(vx*sin(a)+vz*cos(a))/v
     const pitch=(-.091-.023*sin(2*t)+ripple*(v0>0?-.97:.97))*(1+.183*cos(phase))
     const c=cos(angle),s=sin(angle),f0=cos(pitch),f1=sin(pitch)
     const i=scene.place(name,x,y,z,angle,k,k,k,white,88,live,0,[0,0,0,0],26)
     scene.align?.(i,k*c,k*s*f1,k*s*f0,0,k*f0,-k*f1,-k*s,k*c*f1,k*c*f0)
   }
 }
}
