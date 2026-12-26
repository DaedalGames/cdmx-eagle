import {V3} from '../../native/math.js'
import {resetAirframe,integrate,attitude,requestStroke} from '../../native/soaring.js'
import {clamp,damp} from '../../flight.js'
const {max,min,abs,hypot,sin,cos,atan2,PI}=Math
export function wind(s,x,y,z,t){
  const e=.22*sin(.67*t+x*.053)+.12*cos(.81*t+z*.122)
  s.south=.61+e
  s.east=-.42+.135*cos(1.32*t+x*.041)
  s.gust=.052*sin(x*.255+t*3.1)+.091*cos(z*.54+x*.187+t*2.64)
  s.shear=.146*sin(t*.81+z*.122)
  s.draft=.11+e*.48
}
// Short steps for the original Eagle airframe, in metres.
// Free flight takes the position, velocity, bank, phase and lens of the guide.
export function control({guide},world) {
  const {rig,camera}=guide
  let s,heading,old,ease,span
  function take(t) {
    const [x,y,z,pitch,yaw,bank,speed,yawRate,altitude,phase,strokePower,tuck]=guide.at(t)
    s={p:new V3(x,y,z),yaw,pitch,brake:0,bank,flap:0,tuck,skim:0,speed,altitude,turn:0,yawRate,glide:pitch,near:0,market:0,distance:0,elapsed:0,
      bestSkim:0,under:0,skimLength:0,dive:0,phase:phase%(2*PI),strokePower,pressure:0,beats:0,draft:0,gust:0,shear:0,load:0,wind:0,slip:0,slope:pitch,
      arm:1,flightRadius:660,instinct:false}
    resetAirframe(s);s.airStart=t
    heading=camera.rotation.y;span=hypot(x-camera.position.x,y-camera.position.y,z-camera.position.z)
    old={x:camera.position.x-x,y:camera.position.y-y,z:camera.position.z-z}
    ease=0
  }
  function step(dt,t,input){
    const p=s.p
    const n=max(1,Math.ceil(dt*120-1e-8))
    let plan
    for(let j=0;j<n;j++){
      const h=dt/n
      let ground=world.floor(p)
      const base=world.prepare(s,t-dt+j*h,ground)
      const margin=p.y-base+min(0,s.vy)*.284
      const reflex=clamp((1.71-margin)*1.75,0,1)
      s.windowFold=input.tuck?1-reflex:0
      if(!(j%3))plan=world.forecast(s,input)
      s.lateral=plan.steer;s.vertical=plan.vertical
      const power=s.speed<8.01||s.speed<11.56&&reflex>.14&&!input.brake
      const pad={
        ...input,steer:plan.steer,
        vertical:max(plan.vertical,.313*reflex+(reflex?0:-1)),
        brake:input.brake&&s.speed>7,
        stoop:input.stoop&&!reflex&&plan.dive&&s.speed>=7.5,
        soar:plan.clear&&(input.soar||power)
      }
      integrate(s,h,pad,base+.62,wind)
      p.x+=s.dx;p.y+=s.dy;p.z+=s.dz
      world.contact(s,h,t-dt+(j+1)*h)
      ground=world.floor(p)
      attitude(s,h,ground)
      rig.root.position.copy(p)
      rig.root.rotation.set(s.glide+.012*sin(t*2.1),s.yaw+s.slip,s.bank+.013*sin(t*1.65)+.031*s.shear)
      rig.update(h,{...s,pitch:s.glide,time:t-dt+(j+1)*h})
    }
    const turn=atan2(sin(s.yaw-heading),cos(s.yaw-heading))
    ease=damp(ease,1,8,dt)
    heading+=turn*(1-Math.exp(-7.47*dt))
    span=damp(span,3.74+.045*clamp(s.speed-10,0,20),4.3,dt)
    const angle=clamp(.78*s.slope,-.83,.84)
    const follow=[sin(heading)*span*cos(angle),.7-span*sin(angle),cos(heading)*span*cos(angle)]
    const eye=[p.x+old.x*(1-ease)+follow[0]*ease,p.y+old.y*(1-ease)+follow[1]*ease,p.z+old.z*(1-ease)+follow[2]*ease]
    world.boom(p,eye)
    camera.position.set(...eye)
    const oldRoll=camera.rotation.z
    camera.lookAt(p)
    camera.rotation.x+=.104
    camera.rotation.z=damp(oldRoll,s.bank*.216,6.45,dt)
    camera.fov=damp(camera.fov,46.5+clamp((s.speed-12)*.291,-1.5,6.5),3.52,dt)
    camera.update()
  }
  return {take,step,beat:()=>requestStroke(s),get state(){return s}}
}
