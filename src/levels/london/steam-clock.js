// Continuation of the measured 10 Hz river pool after the directed take.
// Local game coordinates are east, up, south. Cargos follow the same fairway
// in arc-length order, including the measured bearings at both tow lines.
const {atan2,cos,sin,sqrt,hypot,max,min,ceil}=Math

// The pier and approaches are traced from ref/maps/crossings.png and
// ref/maps/tower.png. The long reach beyond the bridge follows geo/river.json.
// See PORT.md for survey attribution and the difference between the drawn
// wharf line and the reconstructed movement of individual craft.
const passages=[
 {kind:'tug',members:[2,1,0],speed:3.957,stop:102,knots:[
   [1033,292.4],[1094,309.6],[1187,348],[1286,382.3],[1410,418],
   [1522,467.5],[1565,487.5],[1647,525.1],[1761,578],[1896,669],
   [2025,730],[2220,782],[2401,833],[2579,867],[2712,867],[2828,847],
   [2970,754],[3177,535],[3325,401],[3487,278],[3660,184],[3820,136],
   [3977,110],[4107,114],[4251,168]]},
 {kind:'paddle',members:[3],speed:3.416,stop:48,landing:[-55,-13.5],
   knots:[[489,136.5]]},
 {kind:'tug_low',members:[6,5,4],speed:3.654,stop:102,knots:[
   [707,284.43],[734,283.8],[786,271.09],[830,273.2],[907,282.6],
   [968,301.1],[1030,313],[1110,339.7],[1187,370],[1286,404.3],
   [1410,440],[1522,489.5],[1573,513.2],[1647,547.1],[1761,600],
   [1896,691],[2025,752],[2220,804],[2401,855],[2579,889],[2712,889],
   [2828,870],[2970,782],[3177,563],[3325,431],[3487,306],[3660,210],
   [3820,161],[3977,136],[4107,140],[4251,193]]},
 {kind:'skiff',members:[7],speed:1.252,stop:7,landing:[18,3.7],
   knots:[[981,192.43],[1001,192.7],[1015,196.07]]}
]
function direction(x,z){
  const k=1/hypot(x,z)
  return [x*k,z*k]
}
function polynomial(a,b,l,r,h){
  const k=b-a,s=l*h,t=r*h
  return [a,s,3*k-2*s-t,s+t-2*k]
}
const value=(p,t)=>p[0]+t*(p[1]+t*(p[2]+p[3]*t))
const diff=(p,t)=>p[1]+t*(2*p[2]+3*t*p[3])
function chord(a,b,base){
  const h=hypot(b.x-a.x,b.z-a.z)
  const X=polynomial(a.x,b.x,a.d[0],b.d[0],h)
  const Z=polynomial(a.z,b.z,a.d[1],b.d[1],h)
  const count=max(12,ceil(h*4)),arc=new Float64Array(count+1)
  let x=a.x,z=a.z
  for(let i=1;i<=count;i++){
    const nx=value(X,i/count),nz=value(Z,i/count)
    arc[i]=arc[i-1]+hypot(nx-x,nz-z)
    x=nx;z=nz
  }
  return {base,end:base+arc[count],arc,X,Z}
}
function interval(list,key){
  let lo=0,hi=list.length-1
  while(lo+1<hi){
    const i=(lo+hi)>>>1
    if(list[i]<=key)lo=i
    else hi=i
  }
  return lo
}
function fairway(spec,last){
  const {members,speed,stop}=spec
  const controls=members.map(id=>{
    const m=last(id)
    return {x:m[3],z:m[11],d:direction(m[0],m[8])}
  })
  for(const [x,z] of spec.knots)controls.push({x,z})
  for(let i=members.length;i<controls.length;i++){
    const p=controls[i-1],q=controls[i],r=controls[i+1]
    const a=direction(q.x-p.x,q.z-p.z)
    if(!r){q.d=spec.landing?direction(...spec.landing):a;continue}
    const b=direction(r.x-q.x,r.z-q.z)
    q.d=direction(a[0]+b[0],a[1]+b[1])
  }
  const spans=[],keys=[0]
  for(let i=1;i<controls.length;i++){
    const section=chord(controls[i-1],controls[i],keys.at(-1))
    spans.push(section);keys.push(section.end)
  }
  const remaining=keys.at(-1)-keys[members.length-1]
  const braking=min(stop,remaining),run=(remaining-braking)/speed
  const duration=2*braking/speed
  const coast=t=>min(1,max(0,(t-run)/duration))
  function pace(t){
    const u=coast(t)
    return 1-u*u*(3-2*u)
  }
  function clock(t){
    if(t<=run)return t
    const u=coast(t)
    return run+duration*(u-u*u*u*(1-u*.5))
  }
  function at(out,offset,t){
    const station=offset+speed*clock(t)
    const {base,arc,X,Z}=spans[interval(keys,station)]
    const s=station-base,i=interval(arc,s)
    const u=(i+(s-arc[i])/(arc[i+1]-arc[i]))/(arc.length-1)
    out[3]=value(X,u);out[11]=value(Z,u)
    return atan2(-diff(Z,u),diff(X,u))
  }
  return {pace,clock,at,keys,speed,length:remaining,duration:run+duration}
}

// Recover both phase angles from four actual exported heave readings.
// The columns inverted below are .0288*cos(1.917*t), .0288*sin(1.917*t),
// .011*cos(3.762*t) and -.011*sin(3.762*t) for t = 0, .6, 2.2, 2.8 s.
// Moorings may move between survey revisions without regenerating seeds.
const inverse=[
 [18.86436576,16.61376676,2.24099271,16.63950912],
 [-6.48861649,9.94075474,-19.23054348,-11.00423445],
 [41.51875147,-43.49786207,-5.86732637,-43.56526023],
 [-27.99418675,-28.21242031,-51.51290271,24.68905255]
]
export function heavePhase(heights){
  const [s,c,u,v]=inverse.map(r=>r.reduce((a,h,i)=>a+h*heights[i],0))
  return [atan2(s,c),atan2(v,u)]
}
// Retained docks damp short-period heave and horizontal excursion by
// different amounts. Recover the coefficients from the motion itself,
// including new berths which share a water level but have tighter fasts.
// Least squares removes the unknown centre of the swinging mooring.
function attenuation(track,stride,frames,datum,amplitude,a,f){
  let sx=0,sz=0,u=0,v=0,xx=0,xp=0,hh=0,hp=0
  for(let j=0;j<frames;j++){
    const t=j*.1,index=j*stride
    const x=.116*sin(f+.24*t),z=-.079*cos(a+.33*t)
    const px=track[index+3]-track[3],pz=track[index+11]-track[11]
    const h=.71*amplitude*(.0288*sin(t*1.917+f)+.011*cos(t*3.762+a))
    sx+=x;sz+=z;u+=px;v+=pz
    xx+=x*x+z*z;xp+=x*px+z*pz
    hh+=h*h;hp+=h*(track[index+7]-datum)
  }
  // Both export coefficients have three decimal places. Quantization
  // guards against magnifying the float32 error at a kilometre east.
  const transfer=x=>Math.round(x*1000)/1000
  return {heave:transfer(hp/hh),excursion:transfer((xp-(sx*u+sz*v)/frames)/(xx-(sx*sx+sz*sz)/frames))}
}
function mooring(last,t,a,f,excursion){
  const az=atan2(-last[8],last[0])
  const x=last[3]-.116*excursion*sin(f+.24*t)
  const z=last[11]+.079*excursion*cos(a+.33*t)
  const angle=az-.00251*sin(.37*t+f)-.00162*sin(.68*t+a)
  return (out,t)=>{
    out[3]=x+.116*excursion*sin(f+.24*t)
    out[11]=z-.079*excursion*cos(a+.33*t)
    return angle+.00251*sin(.37*t+f)+.00162*sin(.68*t+a)
  }
}
export function swell(out,t,amplitude,a,f,az){
  const h=amplitude*(.0288*sin(t*1.917+f)+.011*cos(t*3.762+a))
  const pitch=amplitude*(.00265*cos(t*1.917+f)+.00083*sin(t*3.18+a))
  const roll=amplitude*(.00785*sin(t*1.68+a)+.0041*sin(t*2.57+f))
  const ca=cos(az),sa=sin(az),cp=cos(pitch),sp=sin(pitch),cr=cos(roll),sr=sin(roll)
  out[0]=ca*cp;out[1]=ca*sp*cr+sa*sr;out[2]=sa*cr-ca*sp*sr
  out[4]=-sp;out[5]=cp*cr;out[6]=-cp*sr;out[7]=h
  out[8]=-sa*cp;out[9]=ca*sr-sa*sp*cr;out[10]=ca*cr+sa*sp*sr
  return out
}
export function outbound(boats,motion,samples,sailing){
  if(!motion||motion.fps!==10||motion.frames!==1441||boats.length<8)return null
  if(!passages.every(({kind,members})=>boats[members.at(-1)]?.kind===kind))return null
  const T=(motion.frames-1)/motion.fps
  const stride=motion.actors*12
  const last=id=>samples.subarray((motion.frames-1)*stride+id*12,(motion.frames-1)*stride+id*12+12)
  const services=boats.map(({id,length,drive,waterLevel})=>{
    const datum=waterLevel??0,amplitude=sqrt(16/length)
    const phase=[0,6,22,28].map(k=>samples[k*stride+id*12+7]-datum)
    const [f,a]=heavePhase(phase)
    const {heave,excursion}=waterLevel==null?{heave:1,excursion:1}:
      attenuation(samples.subarray(id*12),stride,motion.frames,datum,amplitude,a,f)
    return {id,f,a,amplitude,drive,held:mooring(last(id),T,a,f,excursion),datum,heave,excursion}
  })
  for(const s of passages){
    const course=fairway(s,last)
    s.members.forEach((id,j)=>{services[id].course=course;services[id].station=course.keys[j]})
  }
  for(const {id,after} of boats){
    if(!after)continue
    const {speed,stop,knots}=after
    if(services[id].course||!Number.isFinite(speed)||!Number.isFinite(stop)||speed<=0||stop<=0||
      !Array.isArray(knots)||!knots.length||!knots.every(p=>p.length===2&&p.every(Number.isFinite))){
      throw Error('Invalid continuation for vessel '+id)
    }
    const course=fairway({...after,members:[id]},last)
    if(!Number.isFinite(course.duration)||course.duration<=0)throw Error('Empty continuation for vessel '+id)
    services[id].course=course;services[id].station=0
  }
  // The engine, Kelvin wake, wheel spray and navigation lights read one
  // vessel clock, including before and after the filmed part of a sailing.
  const departures=new Float64Array(boats.length)
  if(sailing){
    departures[sailing.vessel]=sailing.delay
    if(sailing.tow){
      const {delay,members}=sailing.tow
      const line=passages.find(p=>p.kind==='tug_low')
      if(!Number.isInteger(delay*motion.fps)||delay<=0||!Array.isArray(members)||
        members.length!==line.members.length||members.some((id,k)=>id!==line.members.at(-1-k)||
          boats[id].id!==id||k&&boats[id].towFrom!==members[k-1]||id===sailing.vessel))
        throw Error('The whole working tow must depart together')
      for(const i of members)departures[i]=delay
    }
  }
  function underway(id,t){return t-departures[id]}
  function at(id,time,out){
    const t=underway(id,time)
    const p=services[id],elapsed=t-T
    const yaw=p.course?p.course.at(out,p.station,elapsed):p.held(out,t)
    const rate=p.course?p.course.pace(elapsed):0
    swell(out,t,p.amplitude*(.71+.39*rate),p.a,p.f,yaw)
    out[7]=p.datum+out[7]*p.heave
    return out
  }
  function pace(id,time){return services[id].course?.pace(underway(id,time)-T)??0}
  function clock(id,time){
    const t=underway(id,time)
    return (services[id].course?.clock(t-T)??t-T)+T
  }
  return {at,pace,clock,services,end:T,elapsed:underway}
}
