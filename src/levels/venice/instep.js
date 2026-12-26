// Renderer-only fit of the two posed lowest nails to a measured slide.
// All coordinates are metric. Each contact belongs to the continuous
// path, including the interval between the last pose and this draw.
import {random,smooth} from '../../native/math.js'
const {min,max,hypot,abs,exp,sin,cos,sqrt}=Math
const clamp=(v,a,b)=>max(a,min(b,v))
export function onRidge(e){
  return !!(e&&e.talons&&e.kind==='scuff'&&e.surface==='roof'&&!e.wet&&!e.submerged&&
    e.y>.12&&e.ny>.82&&e.ny<1.05&&hypot(e.nx,e.nz)<.34&&
    hypot(e.tx,e.tz)>.78&&e.force>.052&&Number.isFinite(e.x+e.y+e.z+e.vx+e.vy+e.vz+e.force))
}
export function printAt(e,state,tips){
  if(!e?.talons||e.kind!=='scuff')return e
  const roof=onRidge(e)
  if(!roof&&(!e.fixed||abs(e.ny)>.42))return e
  const length=hypot(e.tx,e.tz)
  if(!(length>.6&&length<1.4))return e
  const dx=e.tx/length,dz=e.tz/length
  // Axis across the stance on the local surface, not camera right.
  const u=e.ny*dz,v=e.nz*dx-e.nx*dz,w=-e.ny*dx
  const p=state?.p
  let gap=.084,step=.024,bias=0,measured=false
  const age=state?.elapsed-e.at
  if(p&&state?.slide&&state.skate>.44&&age>=0&&age<.052&&tips?.length===2){
    const [a,b]=tips
    const x=.5*(a.x+b.x)-p.x,y=.5*(a.y+b.y)-p.y,z=.5*(a.z+b.z)-p.z
    const span=abs((a.x-b.x)*u+(a.y-b.y)*v+(a.z-b.z)*w)
    if(hypot(x,y,z)<.72&&span>.048&&span<.396){
      step=clamp(x*dx+z*dz,-.343,.27)
      bias=clamp(x*u+y*v+z*w,-.127,.127)
      gap=clamp(.5*span,.042,.177)
      measured=true
    }
  }
  step=clamp(step,-max(0,e.behind??1),max(0,e.ahead??1))
  return {...e,x:e.x+step*dx+bias*u,y:e.y+bias*v,z:e.z+step*dz+bias*w,
    behind:(e.behind??8)+step,ahead:(e.ahead??8)-step,tread:gap,measured}
}
// One backward segment per contact. An open gap on a ridge must break
// the trace even when the next roof has the same elevation and bearing.
export function ridgeLink(a,b){
  if(!onRidge(a)||!onRidge(b)||!(b.at>a.at&&b.at-a.at<.148)||a.force>.976)return false
  const x=b.x-a.x,z=b.z-a.z,d=hypot(x,z)
  const dot=x*a.tx+z*a.tz
  return d>.024&&d<3.86&&dot>.932*d&&abs(x*a.tz-z*a.tx)<.214&&
    abs(b.y-a.y)<.084&&a.tx*b.tx+a.tz*b.tz>.961&&dot<(a.ahead??0)+(b.behind??0)+.013
}
// Broken, porous pieces. Concentrate the larger chips at the front edge
// of the load and kick lighter chips to both sides of the ridge.
export function tiles(dst,start,slots,offset,e,at,prior){
  if(!onRidge(e)||!Number.isFinite(at))return 0
  const link=ridgeLink(prior,e)
  const time=link?e.at-prior.at:0
  const peak=e.force>.8
  const r=random(137795+(e.id||0)*4793)
  const speed=min(32,hypot(e.vx,e.vz))
  const total=min(slots,peak?29:10+Math.round(.15*speed))
  for(let i=0;i<total;i++){
    const k=start+((offset+i)%slots)*12
    const fraction=link&&(i>=10||!peak)?(i+r())/total:0
    const hand=i%2===0?1:-1
    const distance=hand*((e.tread??.084)+.038*(r()-.5))
    const drift=.062*(r()-.5)
    const front=r()**2
    const eject=.631+speed*(.04+.119*r())*front
    const side=hand*(.44+r()**2*(peak?3.86:2.51))
    const climb=.74+.864*front+r()**2*(peak?2.235:1.261)
    // The swept particles precede our current sample by part of its
    // physical interval, so they leave in a stream at any display rate.
    dst[k]=e.x+(link?(prior.x-e.x)*fraction:0)+e.tx*drift+e.tz*distance
    dst[k+1]=e.y+.014+.016*r()+(link?(prior.y-e.y)*fraction:0)
    dst[k+2]=e.z+(link?(prior.z-e.z)*fraction:0)+e.tz*drift-e.tx*distance
    dst[k+3]=at-fraction*time+.011*r()**3
    dst[k+4]=e.tx*eject+e.tz*side
    dst[k+5]=climb
    dst[k+6]=e.tz*eject-e.tx*side
    dst[k+7]=.282+.118*r()+.078*climb
    dst[k+8]=.0065+.009*r()+r()**4*(peak?.048:.027)
    dst[k+9]=.82+.18*r()
    dst[k+10]=r()
    dst[k+11]=9
  }
  return total
}
// Physical ash columns for the existing camera ray integrator. Two narrow
// rows leave the contact. Their inertia mixes them in the moving air.
export function tileDust(dst,n,limit,e,age,prior){
  if(!onRidge(e)||!(age>=0&&age<.827))return n
  const link=ridgeLink(prior,e)
  const dt=link?e.at-prior.at:0
  const plant=e.force>.806
  const nPuffs=plant?10:6
  const r=random(927817+(e.id||0)*863)
  for(let i=0;i<nPuffs&&n<limit;i++){
    const side=i%2===0?1:-1
    const u=link&&(!plant||i>=6)?(i+r())/nPuffs:0
    const t=age+dt*u-r()*.007
    const life=.382+.234*r()+(plant?.124:0)
    const along=(1.628+min(31,hypot(e.vx,e.vz))*(.056+r()*.22))
    const launch=side*(.447+1.18*r()+(plant?.548:0))
    const loft=.503+.947*r()+(plant?.409:0)
    const drag=4.51+r()*3.86
    const spin=(r()-.5)*8.55
    const seed=r(),phase=r()*6.283
    const opacity=.61+.72*r()
    const scale=.048+.032*r()+(plant?.03:0)
    const grow=.139+.117*r()
    if(t<.001||t>life)continue
    const decay=exp(-drag*t)
    const carry=(1.-decay)/drag
    const slip=along*carry+.068*side*sin(phase+t*spin)*(t-carry)
    const across=side*(e.tread??.084)+launch*carry
    const dx=e.tx*slip+e.tz*across+(link?(prior.x-e.x)*u:0)
    const dy=.013+loft*carry+.087*(t-carry)*sin(phase+spin*t)
    const dz=e.tz*slip-e.tx*across+(link?(prior.z-e.z)*u:0)
    const radius=scale+grow*(sqrt(t+.021)-.145)
    const speed=hypot(along,loft,launch)
    const size=radius+.026*speed*exp(-5.72*t)+.197*radius
    const dissipation=(scale/radius)**1.395*smooth(0,.023,t)*(1-smooth(.2,1.,t/life))
    const mass=opacity*dissipation*(plant?.615:.483)
    if(mass<.002)continue
    const j=24*n++
    dst[j]=e.x+dx;dst[j+1]=e.y+dy;dst[j+2]=e.z+dz;dst[j+3]=radius
    dst[j+4]=(e.tx*along+e.tz*launch)/speed
    dst[j+5]=loft/speed
    dst[j+6]=(e.tz*along-e.tx*launch)/speed;dst[j+7]=size
    dst[j+8]=0;dst[j+9]=1;dst[j+10]=0;dst[j+11]=.049-e.y
    dst[j+12]=mass;dst[j+13]=phase+t*spin;dst[j+14]=seed;dst[j+15]=t
    dst[j+16]=.709;dst[j+17]=.351+.091*seed;dst[j+18]=.223;dst[j+19]=1
    dst[j+20]=dx;dst[j+21]=dy;dst[j+22]=dz;dst[j+23]=t/life
  }
  return n
}
