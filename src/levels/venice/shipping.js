import {lostHull} from '../../native/wreck.js'
// Small craft in the shared SweepA traffic, buoyancy and contact passes.
// Watercourses are authored closed centrelines with measured clearances.
// The lane clocks continue even when the boat is on the far side of town.
import {random} from '../../native/math.js'
import {manner,reaction} from '../../native/commons.js'
import {position,crewFinish} from './traffic.js'
import {oar} from './stroke.js'
import {rollDeck} from '../../native/encounters.js'
import {damp,clamp} from '../../flight.js'
const {sin,cos,atan2,sqrt,min,max,floor,hypot,abs,PI}=Math
const tau=2*PI,LIVE=27
const model=(k,i)=>'E/launch/'+k+'-'+i
function waterway(path){
  const n=path.length-1,run=new Float64Array(n+1),head=new Float64Array(n+1)
  for(let i=0;i<n;i++){
    const p=path[i],q=path[i+1],r=path[(i+n-1)%n]
    run[i+1]=run[i]+hypot(q[0]-p[0],q[1]-p[1])
    let a=atan2(p[0]-r[0],p[1]-r[1]),b=atan2(q[0]-p[0],q[1]-p[1])
    head[i]=a+.5*atan2(sin(b-a),cos(b-a))
  }
  head[n]=head[0]
  return {trace:path,run,head,length:run[n]}
}
function wherry(b){
  // A waterman faces the stern. The returning pair feather, rise and
  // swing forward together. Unit vectors point from the hand to the tip.
  const a=b.stroke,w=.719+.281*b.moving,lean=cos(a)*w,load=max(0,sin(a)),rise=max(0,-sin(a))
  const y=.763+.061*load-.042*rise,tip=.041-.255*load+.205*rise
  const h=(tip-y)/2.776,z=.386*lean
  const p=b.sweep
  p[0]=.157+.077*lean*lean;p[1]=y;p[2]=-1.938-.238*lean;p[3]=1.363*rise
  p[4]=sqrt(max(.04,1-z*z-h*h));p[5]=h;p[6]=z;p[7]=lean
  p[8]=.005*sin(a);p[9]=-.006+.015*lean;p[10]=-.006*load;p[11]=rise
}
export function shipping(scene,city,first){
  const boats=city.boats,riders=[],ve=city.plan.id==='venice',routes=[]
  let R=random(ve?1557:1585)
  const U=(l,r)=>l+(r-l)*R(),pick=a=>a[floor(R()*a.length)]
  const data=city.plan.harbour
  if(!data)throw Error('Missing harbour in '+city.plan.id)
  const paints=[0xc8bab0,0xd49a73,0xefcc91,0x996a54,0xd8e2e5,0xbbc6d2,0xb0b0af,0xe5d599,0xa097a0]
  const hulls=[0xffffff,0xf4c591,0xb29a7b,0xdbc7b4,0xe0ebf1,0xaaacb3,0xf7dfd8,0xffeabc]
  function launch(x,z,a,k,size,lane,phase=0){
    const moored=!lane,seed=R()*tau,speed=lane?.speed||0
    const [type,L,W,h,load,span,mid]=data.types[k]
    const id=first+boats.length,rower=moored?-1:ve?4:10
    const b={x,y:0,z,a,angle:a,moored,type,lane,phase,speed,rower,size,seed,radius:0,kind:k+16,body:[id,rower,0,0],
      class:k+(moored?6:0),costume:moored?-1:pick([0,3,4,7,9,11]),paint:pick(paints),colour:pick(hulls),scull:!ve&&!moored,
      length:L*size,width:W*size,deck:h*size,draft:.327*size,bulk:[mid*size,load*size,span*size],
      spin:0,stroke:0,rate:U(1.028,1.365)+speed*.738,moving:moored?0:1,delay:0,drift:0,motion:[id,0,id,0],sweep:new Float32Array(12),
      sprig:moored?false:{u:W*.211*size,y:(k===5?2.102:1.866)*size,v:L*.316*size,pole:(1.864-h)*size}}
    manner(b,id)
    b.halo=.25;b.freedom=0;b.approach=b.disturbance=b.look=0
    if(lane){position(b,0);b.angle=b.a}
    boats.push(b)
    return b
  }
  for(const [title,speed,n,big,path]of data.lanes){
    const lane=waterway(path)
    lane.speed=speed
    const offset=R()
    const line=[]
    for(let i=0;i<n;i++){
      const phase=((i+U(.073,.468)+offset)%n)*lane.length/n
      const k=pick(big?[0,0,1,2,0,3,4,2,0,1,3,1,5]:[0,0,2,2,0,2])
      const b=launch(0,0,0,k,U(.871,big?1.071:.951),lane,phase)
      line.push(b)
    }
    routes.push(line)
  }
  if(ve)city.level.motion.channels(waterway,launch)
  const underway=boats.length
  for(let [x,z,a,k,size]of data.boats)launch(x,z,a,k,size,null)
  // The covered gondolas and provision boat are drawn by the canal
  // renderer. Use the same swept hull, load, replay and wreck handling
  // as the other moored vessels, with dimensions from the packed scene.
  if(ve)for(const q of [...(city.plan.rioBoats||[]),...(city.plan.rialtoBoats||[])]){
    const k=q.name==='Sandolo'||q.width>1.651?2:1
    const b=launch(q.x,q.z,q.bearing,k,q.length/data.types[k][1],null)
    b.length=q.length;b.width=q.width;b.deck=q.deck;b.draft=.16
    b.bulk=q.load;b.rioName=q.name
  }
  if(ve){
    const saved=R
    R=random(1600)
    city.level.motion.berths(launch)
    R=saved
  }
  for(const b of boats){
    const k=b.class%6,seat=data.types[k]
    const empty=!b.moored&&seat[7]&&k===0&&R()>.77
    if(b.moored||!seat[7]||empty&&b!==boats[36])continue
    const id=first+boats.length+riders.length,kind=pick([1,5,11,12])
    const yaw=U(-.121,.128)+(ve?0:PI)
    const sz=U(.864,.978),along=seat[7],across=seat[8]
    let p=b.rider={seed:R()*tau,kind,job:6,riding:true,sample:-1,costume:pick([0,1,3,5,7,8,10,11]),body:[id,kind,0,0],sweep:b.sweep,
      x:b.x,y:.117,z:b.z,a:b.a+yaw,along,across,localYaw:yaw,localSize:sz,paint:pick(paints),size:b.size*sz,seat:[along,yaw,sz,across]}
    manner(p,id)
    p.authority=1;p.halo=.25;p.disturbance=p.approach=p.look=0
    riders.push(p)
  }
  if(ve){
    const dress={38:0,36:1,37:4,35:4,104:5,105:3,244:3,245:2,246:0}
    for(let i=0;i<underway;i++)boats[i].crew=dress[i]??((i*5+1)%6)
    for(const [i,k]of [[36,0],[244,1],[104,1],[38,1]]){
      const key='Camera/guest/'+k
      const r=boats[i]?.rider
      if(r&&scene.pack.models[key]){r.gown=key;scene.pack.models[key].passMask|=LIVE}
    }
    for(let i=0;i<2;i++){
      const key='Camera/guest/'+i
      if(scene.pack.models[key])scene.reserve(key,5)
    }
    for(let k=0;k<6;k++){
      const key='Camera/crew/'+k
      if(scene.pack.models[key]){
        scene.pack.models[key].passMask|=LIVE
        scene.reserve(key,boats.filter(b=>b.crew===k).length+1)
      }
    }
  }
  for(let k=0;k<12;k++){
    const n=boats.reduce((a,b)=>a+(b.class===k),0)
    if(n&&ve){
      const key='Camera/launch/'+k
      if(scene.pack.models[key]){
        scene.pack.models[key].passMask|=LIVE
        scene.reserve(key,n+1)
      }
    }
    if(n)for(let i=0;i<4;i++){
      const m=model(k,i)
      if(scene.pack.models[m])scene.pack.models[m].passMask|=LIVE
      scene.reserve(m,n+1)
    }
  }
  // A crossing wherry will lie to for through traffic. All vessels
  // follow the same closed line after a pause. A second obstruction
  // cannot send a boat backwards, even during a recorded flight.
  function move(time,dt,state,reset){
    const playback=state.replay
    if(playback){for(const b of playback.boats)position(b,time-b.delay);return}
    for(let i=0;i<underway;i++){
      const b=boats[i]
      if(reset){b.delay=b.drift=0;b.moving=1}
      const hold=max(b.response?.hold||0,b.rider?.response?.hold||0,b.tilt?.hold||0)
      if(hold||b.drift){
        b.drift=damp(b.drift,hold,hold>b.drift?4.66:2.19,dt)
        if(b.drift<.001)b.drift=0
        b.delay+=dt*b.drift*b.moving
      }
      position(b,time-b.delay)
    }
    for(let j=0;j<routes.length;j++){
      const row=routes[j]
      for(let i=0;i<row.length;i++){
        const b=row[i],next=row[(i+1)%row.length]
        const gap=next.phase-b.phase+(i===row.length-1?b.lane.length:0)+(b.delay-next.delay)*b.speed
        let brake=clamp((17-gap)*.183)
        if(!ve&&j){
          const dx=sin(b.a),dz=cos(b.a)
          for(const p of routes[0]){
            if(abs(b.x-p.x)>26||abs(b.z-p.z)>26)continue
            const x=p.x-b.x,z=p.z-b.z,c=sin(p.a),s=cos(p.a)
            const det=dx*s-c*dz
            if(abs(det)<.28)continue
            const to=(x*s-z*c)/det,other=(x*dz-z*dx)/det
            if(to<5||to>22||other< -6)continue
            if(other/max(.48,p.speed*p.moving)>to/b.speed+4.89)continue
            brake=max(brake,clamp((20-to)/7.4))
          }
        }
        if(brake||b.moving!==1){
          b.moving=damp(b.moving,1-brake,brake>1-b.moving?3.36:1.92,dt)
          if(b.moving>.9999)b.moving=1
          b.delay+=dt*(1-b.moving)
        }
      }
    }
  }
  function draw(parts,groups,witness,time,dt,state,reset,eye,eyeDraw){
    const playback=state.replay,looking=eye!==eyeDraw
    let active=0
    for(const b of playback?.boats??boats){
      if(b.rioName)continue
      const lost=lostHull(state,b)
      if(lost&&(b.moored||state.elapsed-lost.at>3.27))continue
      const range=(b.x-eye.x)**2+(b.z-eye.z)**2+eye.y**2
      const d=looking?(b.x-eyeDraw.x)**2+(b.z-eyeDraw.z)**2+eyeDraw.y**2:range
      if(d>406**2){
        // Keep the real fleet moving through the high lagoon views.
        // At this angle a hull is a handful of pixels, and the oars
        // and faces are below the resolution of the sensor.
        if(ve&&d<2800**2&&!lost){
          const k=b.size
          scene.place(model(b.class,3),b.x,0,b.z,b.a,k,k,k,b.colour,2806,LIVE,0,b.motion,3)
        }
        continue
      }
      if(!b.moored){
        b.stroke=b.seed+(time-b.delay*.875)*b.rate
        if(b.scull)wherry(b);else oar(b)
        b.motion[0]=b.stroke;b.motion[1]=b.moving;b.body[2]=b.stroke
      }
      rollDeck(b)
      const lod=d<18**2?0:d<41**2?1:d<112**2?2:3,s=b.size
      const dir=b.angle=b.a+(b.moored?0:.009*sin(time*1.32+b.seed))
      const style=d<29**2?0:d<61**2?1:d<118**2?2:3
      const name=ve&&(!b.moored||b.berth)&&d<(b.shot||b.berth?171:86)**2&&scene.pack.models['Camera/launch/'+b.class]?'Camera/launch/'+b.class:model(b.class,lod)
      const hull=lost?-1:scene.place(name,b.x,0,b.z,dir,s,s,s,b.colour,410,LIVE,0,b.motion,3)
      if(b.moored){
        parts.cue(hull,b.seed,b.courage,9,0,0,time,0,b)
        continue
      }
      reaction(b,state,dt,time,reset,range,true)
      if(witness.active)witness.listen(b,state,dt,true)
      if(playback)playback.restore(b)
      if(b.disturbance>.34)active++
      const coat='Camera/crew/'+b.crew
      const attire=ve&&d<(b.shot?133:72)**2&&scene.pack.models[coat]?coat:groups[b.costume][style]
      b.body[1]=scene.pack.models[attire]?.head??b.rower
      const person=scene.place(attire,b.x,0,b.z,dir,s,s,s,b.paint,410,LIVE,0,b.body,crewFinish(b,state.elapsed))
      parts.cue(person,b.seed,b.courage,4,b.look,b.disturbance,time,b.pitch,b)
      if(b.rider){
        const q=b.rider
        q.x=b.x+s*(sin(dir)*q.along+cos(dir)*q.across)
        q.z=b.z+s*(cos(dir)*q.along-sin(dir)*q.across)
        q.y=.117*s;q.a=dir+q.localYaw
        q.body[2]=q.seed+time*(1.21+.482*q.courage)
        reaction(q,state,dt,time,reset,range,true)
        if(witness.active)witness.listen(q,state,dt,true)
        if(playback)playback.restore(q)
        if(q.disturbance>.34)active++
        const suit=q.gown&&d<80**2?q.gown:groups[q.costume][style]
        q.body[1]=scene.pack.models[suit]?.head??q.kind
        const passenger=scene.place(suit,b.x,0,b.z,dir,s,s,s,q.paint,410,LIVE,0,q.body,crewFinish(q,state.elapsed))
        parts.cue(passenger,q.seed,q.courage,8,q.look,q.disturbance,time,q.pitch,q)
      }
    }
    return active
  }
  return {boats,riders,active:underway,move,draw,restart(){
    for(let b of boats){
      b.logged=0;b.moving=b.moored?0:1;b.delay=b.drift=0
    }
  }}
}
