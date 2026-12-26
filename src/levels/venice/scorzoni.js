// Exposed lath from a partly stripped Venetian partition. Small remnants
// of its lime coat cling to individual boards. The outer pieces stay fixed
// at the sides. The loose ones and the narrow centre upright fail at the
// beak strike, without moving the masonry or either of the two side posts.
const {sin,cos,abs,exp,max,min,hypot,sqrt}=Math
const plank=[109,0,0,0],wood=[75,0,0,0],iron=[77,0,0,0],lime=[71,0,0,0]
const hewn=[0xab7043,0x905938,0x7f472c,0xb47b4e,0x955a36,0xb37444]
export function scorzoni(rack,box,hit,t,range){
 const {half,h,y,side,seed}=rack
 const torn=t>=0,dt=max(0,t),impulse=torn?min(1.44,.46+hit.force*.026):0
 const dir=torn?hit.direction:0
 const shudder=exp(-15*dt)*sin(43*dt)*.026*impulse
 const travel=1-exp(-4.98*dt)
 const floor=rack.r.y-y
 function loose(x,b,w,height,angle,k,co,n,kind=0){
   const u=abs(x-hit.u),v=b+y-hit.y
   const power=impulse*(1.89+.34*cos(n))/(.76+.71*hypot(u,v))
   const torque=k*dir*travel
   const yaw=(1.426+.59*sin(n))*torque
   const roll=(kind?1.512*k:angle+(.837+.663*cos(n))*k)*travel+(1-travel)*angle
   const high=.5*(w*abs(sin(roll))+height*abs(cos(roll)))
   const vy=(v*1.69+.129*hit.up+.93*sin(n))*power
   const touch=max(0,(vy+sqrt(max(0,vy*vy+19.62*(b-floor-high))))/9.81)
   const age=max(0,dt-touch)
   const x1=x+travel*k*(.591+.24*power+.125*cos(n))
   const z1=travel*dir*(1.491+.673*power+.591*sin(13*n))
   const lift=b+vy*dt-dt*dt*4.905
   const outdoors=dir*side>0
   if(outdoors&&y+lift<1.09)return
   const fade=outdoors?1:exp(-10*age)
   const spin=kind?roll*fade+k*1.571*(1-fade):roll*fade
   const rise=.5*(w*abs(sin(spin))+height*abs(cos(spin)))
   const base=floor+rise+.014+4.905*min(.28,age)*max(0,.28-age)
   const y1=outdoors?lift:max(lift,base)
   box(x1,y1,z1,w,height,.034,co,plank,yaw,spin)
   if(dt<.54&&range<32**2&&!kind){
     const step=.487*w*cos(spin)
     box(x1+step*cos(yaw)*k,y1+.475*w*sin(spin)*k,z1-step*sin(yaw)*k,.031,height*.674,.038,0xe7c08b,wood,yaw,spin-.087*cos(n))
   }
 }
 for(const k of [-1,1]){
   const x=k*(half-.039),co=k<0?0x643923:0x8e5134
   box(x,h*.5,shudder,.07,h,.082,co,plank)
   for(const z of [.09,.83])box(x,h*z,shudder+side*.041,.079,.135,.021,0x382a23,iron)
   for(let j=0;j<14;j++){
      const n=j*57.536+k*164.771+seed,u=(j+.5)/14
      const b=.086+u*(h-.175)+.011*sin(n)
      const w=(half-.029)*1.009,angle=-k*(.132+.016*cos(n))
      const woodColour=hewn[(j+seed+2*k+6)%6]
      const wide=.083+.023*cos(n)
      const lost=torn&&j>0&&j<13
      const brittle=(.075+.133*(.5+.5*sin(n*2.87)))
      const stub=lost?brittle:1
      const d=w*stub
      const X=x-k*(.5*d*cos(angle)-.012)
      const Y=b-k*(.5*d-.5*w)*sin(angle)
      box(X,Y,shudder,.999*d,wide,.043,woodColour,wood,0,angle)
      if(!lost||j%3===0)box(x,Y+k*.452*d*sin(angle),shudder+side*.027,.018,.022,.019,0x463b31,iron)
      if((j<=3||j>=10)&&range<27**2){
        const length=min(d*.88,.194+.621*(.5+.5*sin(13*n)))
        box(x-k*.453*length,Y+k*(.49*d-.46*length)*sin(angle),shudder+.033*side,length,wide+.076,.032,0xd0ac83,lime,0,angle)
      }
      if(lost)loose(x-k*((w+d)*.5*cos(angle)-.012),b-k*.5*d*sin(angle),w-d-.005,wide,angle,k,woodColour,n)
   }
 }
 if(!torn)box(0,h*.5,-side*.032,.071,h,.066,0x99542d,plank)
 else for(const k of [-1,1])loose(0,h*(.5+.25*k),.067,h*.495,0,k,0x965938,seed+k,1)
}
