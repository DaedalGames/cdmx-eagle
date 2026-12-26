import {casementLeaves,latchStrike,hingeMotion} from './casement-leaves.js'
import {scorzoni} from './scorzoni.js'
// Timber, iron and split ends share the same oriented unit and materials
// as the city meshes. Reconstruct the motion from impact time in both live
// flight and replay. The source geometry of each screen is its actual hole.
const {sin,cos,hypot,min,max,exp,sqrt,PI}=Math
const timber=[109,0,0,0],iron=[77,0,0,0],split=[75,0,0,0],hinge=0x362920
const live=19,unit='E/unit'
export function shutters(scene,city){
  const racks=city.plan.rooms.flatMap(casementLeaves)
  if(scene.pack.models[unit])scene.pack.models[unit].passMask|=live
  scene.reserve(unit,Math.max(1,racks.length)*108+64)
  return (state,eye)=>{
    for(const rack of racks){
      const {r,x,y,z,side,h,half,c,s,seed,paint}=rack
      const range=(eye.x-x)**2+(eye.z-z)**2+(eye.y-y-h*.5)**2
      if(range>140*140)continue
      const hit=latchStrike(state.screens?.get(r.id),rack)
      const t=hit?state.elapsed-hit.at:-1,broke=t>=0,dir=broke?hit.direction:0
      // X is local along the sill. Y is measured from the sill, Z is
      // outward along the room axis. Positive spin opens the right leaf.
      function box(u,b,v,w,height,d,col,mat=timber,yaw=0,roll=0){
        const a=r.face+yaw
        const j=scene.place(unit,x+c*u+s*v,y+b,z-s*u+c*v,a,w,height,d,col,145,live,0,mat,26)
        if(roll&&scene.align){
          const ca=cos(a),sa=sin(a),a1=cos(roll),a2=sin(roll)
          scene.align(j,ca*a1*w,a2*w,-sa*a1*w,-ca*a2*height,a1*height,sa*a2*height,sa*d,0,ca*d)
        }
      }
      if(r.screenStyle==='partition'){
        scorzoni(rack,box,hit,t,range)
        continue
      }
      for(const k of [-1,1]){
        const impulse=broke?min(1.44,.52+.021*hit.force):0
        const {centre,angle,f,g}=hingeMotion(rack,k,t,dir,impulse)
        const leaf=(a,b,v,w,d,e,col,mat)=>box(centre-k*a*f+v*g,b,k*a*g+v*f,w,d,e,col,mat,angle)
        leaf(0,h*.5,0,.072,h,.068,paint)
        // Iron straps stay attached to both jambs. The two rails tear
        // free of one another and reveal the brighter broken grain.
        for(const b of [.113,.879]){
          leaf(.449*half,h*b,.006,.903*half,.073,.059,paint)
          leaf(.132*half,h*b,side*.041,.382*half,.044,.027,hinge,iron)
          leaf(.009,h*b,side*.063,.045,.115,.041,hinge,iron)
          if(range<50**2)for(const u of [.025,.245])leaf(u*half,h*b,side*.062,.022,.021,.016,0xbf9658,iron)
        }
        leaf(.929*half,h*.5,.002,.056,h-.047,.05,paint)
        leaf(.925*half,h*.485,.047*side,.117,.167,.036,hinge,iron)
        leaf(.935*half,h*.493,.071*side,.081,.035,.041,0xb7925b,iron)
        if(r.screenStyle==='glazing'){
          for(const b of [.338,.668])leaf(.461*half,h*b,.002,.917*half,.039,.045,paint)
          leaf(half*.466,h*.5,.002,.035,h-.064,.04,paint)
          continue
        }
        for(let j=0;j<10;j++){
          const f0=(j+.5)/10,b=h*f0
          const colour=[0x995f3f,paint,0x784329,paint,0xa97952][(seed+j+(k+1))%5]
          const width=half*.899,thick=h*(j%4===0?.049:.036)
          const n=seed+j*35.78+69.4*k
          if(!broke||j===0||j===9||hit.force<7.25){
            leaf(half*.461,b,0,width,thick,.033,colour)
            continue
          }
          // A lath becomes two unequal fragments. The middle recoils
          // out of the bird's path, with lift dependent on point of impact.
          const cut=.51+.131*sin(n)
          for(const end of [-1,1]){
            const part=end===1?cut:1-cut
            const u0=k*(half*.504+end*(1-part)*width*.5)
            const w=part*width
            const d2=hypot(u0-hit.u,b+y-hit.y)
            const mult=impulse*(1.24+.198*cos(n+end))/(.76+.68*d2)
            const drag=1-exp(-3.92*t)
            const vy=mult*(2.33*(f0-.41)+1.14*sin(n)+.12*hit.up)
            const roll=(2.6+.511*sin(n))*mult*drag*k*end
            const bottom=r.y-y+.054+.5*w*Math.abs(sin(roll))
            const groundTime=(vy+sqrt(max(0,vy*vy+19.62*(b-bottom))))/9.81
            const groundAge=max(0,t-groundTime)
            const bounce=groundAge<.289?(.289-groundAge)*groundAge*4.905:0
            const B=groundAge>0?r.y-y+.054+.5*w*Math.abs(sin(roll*exp(-groundAge*12)))+bounce:max(bottom,b+vy*t-4.905*t*t)
            const U=k*min(half-.034,Math.abs(u0)+mult*drag*(.844+.18*sin(13*n)))
            const V=dir*drag*(1.13+.865*mult+.365*cos(n*end))
            const yaw=k*dir*drag*(1.58+1.004*cos(n+end))
            if(t<4.4||dir*side<0){
              // Outside fragments fall beyond the sill. Stop drawing them
              // after passing a ledge, not hovering in mid-air on that side.
              const outside=dir*side>0
              const Y=outside?b+vy*t-4.905*t*t:B
              if(Y+y<.019)continue
              const R=roll*(outside?1:exp(-groundAge*12))
              box(U,Y,V,w-.004,thick,.033,colour,timber,yaw,R)
              if(t<.59&&range<31**2){
                const du=.484*w*cos(R)*end*k
                box(U+du*cos(yaw),Y+.484*w*sin(R)*end*k,V-du*sin(yaw),.052,thick*.686,.036,0xcf9761,split,yaw,R+.16*sin(n))
              }
            }
          }
        }
      }
    }
  }
}
