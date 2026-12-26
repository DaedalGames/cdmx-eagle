// The ebb moves east (+X) in the Old London Bridge frame. The wheel
// rolls about +Z. Reconstruct the same pose in the view, mirror, shadows,
// camera replay and the source terms of the interactive water grid.
import {random} from '../../native/math.js'
const {sin,cos,sqrt,PI,abs,floor,asin,min,max}=Math
const timber=[75,0,0,0],iron=[77,0,0,0],plank=[109,0,0,0]
const full='E/ldn/wheel',far='E/ldn/wheel-small',bar='E/unit'
const pipe='E/forcier',bearing='E/journal'
const boards=24,step=PI*2/boards
export const millPhase=(m,time)=>m.phase+time*m.rate
export function millWorks(scene,plan){
 const mills=plan?.mills
 if(!mills?.length)return ()=>0
 function stand(name,n){
   const model=scene.pack.models[name]
   if(model)model.passMask|=95
   scene.reserve(name,n)
 }
 for(const name of [full,far])stand(name,mills.length)
 const pumps=mills.filter(m=>!m.mill).length
 stand(bar,pumps*6);stand(bearing,pumps*2);stand(pipe,pumps*2)
 // A crank and a straight rod of fixed length raise the piston.
 // The visible construction is inferred, not an identified 1610 design.
 function crank(m,side,phase){
   const [x,y,middle]=m.position,z=middle+side*(m.width*.493+.155)
   const dx=.361*cos(phase),dy=.361*sin(phase),ty=sqrt(1.87**2-dx*dx)
   function link(X,Y,a,b,w,d,c,mat){
     const id=scene.place(bar,X,Y,z,0,1,1,d,c,82,27,0,mat,26)
     const f=w/Math.sqrt(a*a+b*b)
     scene.align?.(id,b*f,-a*f,0,a,b,0,0,0,d)
   }
   link(x+dx*.5,y+dy*.5,dx,dy,.158,.132,0x675342,iron)
   scene.place(bearing,x+dx,y+dy,z,0,1,1,1,0xffffff,82,27,0,iron,26)
   link(x+dx*.5,y+dy+ty*.5,-dx,ty,.094,.085,0x886344,plank)
   scene.place(bar,x,y+dy+ty+.341,z,0,.075,.82,.082,0x473834,82,27,0,iron,26)
   scene.place(pipe,x,4.71,z,0,1,1,1,0xffffff,82,27,0,timber,26)
 }
 return (time,eye)=>{
   if(abs(eye.x)>610||abs(eye.z)>738)return 0
   let active=0
   for(const m of mills){
     const [x,y,z]=m.position,r=m.radius,w=m.width
     const d=(x-eye.x)**2+(y-eye.y)**2+(z-eye.z)**2
     if(d>594**2)continue
     const a=millPhase(m,time),c=r*cos(a),s=r*sin(a)
     const i=scene.place(d<82**2?full:far,x,y,z,0,r,r,w,0xffffff,596,95,0,timber,26)
     scene.align?.(i,c,s,0,-s,c,0,0,0,w)
     if(!m.mill&&d<82**2){crank(m,1,a);crank(m,-1,a+PI)}
     active++
   }
   return active
 }
}
// Paddle edges intersect the free surface twice. On the entry side each
// blade drives a small crest upstream. The other side vents a line of air.
function blade(m,time,side){
 const [x,y,z]=m.position,r=m.radius
 const zero=asin(y/r),a=side<0?zero-PI:-zero
 const angle=millPhase(m,time)
 const t=a+((angle-a)/step-Math.round((angle-a)/step))*step
 return {x:x+r*cos(t),y:y+r*sin(t),z,t}
}
export function millWake(plan,time,eye,out){
 if(!plan?.mills||abs(eye.x)>36)return
 for(const m of plan.mills){
   if(abs(m.position[2]-eye.z)>25)continue
   const v=m.rate*m.radius
   for(const side of [-1,1]){
     const b=blade(m,time,side)
     const power=max(0,1-abs(b.y)/.181),half=m.width*.448
     out.push({kind:'rail',roll:0,x:b.x,z:b.z-half*side,fromX:b.x,fromZ:b.z+half*side,
       amplitude:v*(.021+.081*power),width:.218+.082*power,foam:side<0?.217+.371*power:.328+.449*power})
   }
 }
}
// Sample the same shedding times at every refresh rate. Some of the water
// drains over a board's edge a little after it rises clear of the pool.
export function wheelSpray(plan,time,dt,p,air,start,slots,offset){
 if(!plan?.mills||abs(p.x)>68||p.y>29||dt<=0)return 0
 let n=0
 for(const m of plan.mills){
   const [x,,z]=m.position
   if((p.x-x)**2+(p.z-z)**2>48**2)continue
   const frequency=Math.round(m.width*89.5)
   for(let j=floor((time-min(dt,.084))*frequency+1e-5)+1,end=floor(time*frequency+1e-5);j<=end;j++){
     const birth=j/frequency,rng=random(Math.imul(j,792721)^(m.j*15719+6113))
     const side=rng()>.322?1:-1,b=blade(m,birth,side)
     const wet=max(0,1-abs(b.y)/.191)
     const stream=side>0&&b.y>0&&rng()<.45
     const f=stream?1:.39+wet*.61
     const strength=.45+.82*rng()
     const large=rng()<.102
     let i=start+(offset+n)%slots*12
     air[i++]=b.x+(rng()-.5)*.139
     air[i++]=stream?b.y:.022+rng()*.016
     air[i++]=z+(rng()-.5)*.928*m.width
     air[i++]=birth
     air[i++]=(side<0?-.57:1.33)*strength*f
     air[i++]=stream?.121+.364*rng():strength*f*(1.46+1.01*rng())
     air[i++]=.943*(rng()-.5)
     air[i++]=stream?.232:.41+.125*strength
     air[i++]=large?.031+.039*rng():.002+.009*rng()
     air[i++]=large?.185:.42+.494*rng()
     air[i++]=rng()
     air[i]=large?-2:0
     n++
   }
 }
 return n
}
