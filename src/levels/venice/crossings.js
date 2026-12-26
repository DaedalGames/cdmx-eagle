// Pedestrian access to individual Venetian deck profiles. Keep the
// distance clock in traffic.js, including turns at both street ends.
// Re-map that flat route onto the measured curve and its two stairways.
const {abs,hypot,sin,cos,atan2,max,min}=Math
const inRio=([u,v])=>[-914.927-.93041757*u-.36650123*v,254.785-.36650123*u+.93041757*v]
// Walk round the north end of the stall. The former turning circle
// is now inside the baskets and the makeshift counter.
const market=[[8.93,-9.92],[7.85,-8.42],[7.029,-6.92],[6.67,-5.38],
  [6.21,-4.19],[5.89,-3.572],[5.572,-2.72],[5.41,-2.26],[5.162,-1.939],[4.89,-1.723]].map(inRio)
export function layCrossing(lane,profile,way,modelled=false){
  const rio=modelled&&(profile.key==='PANTAL'||profile.key==='MARGAR')
  if(rio&&profile.key==='PANTAL'){
    way=market.concat(way.slice(1))
    const [x,z]=way[0],[u,v]=way.at(-1)
    const length=hypot(u-x,v-z)
    Object.assign(lane,{x,z,dx:(u-x)/length,dz:(v-z)/length,yaw:atan2(u-x,v-z)})
  }
  let d=0
  const arc=way.map(([x,z],i)=>{
    const [a,b]=way[max(0,i-1)],[u,v]=way[min(way.length-1,i+1)]
    const len=hypot(u-a,v-b)
    if(i)d+=hypot(x-a,z-b)
    return {x,z,d,h:(u-a)/len,k:(v-b)/len}
  })
  lane.length=d
  const stairs=profile.stairs.map(f=>({...f,C:cos(f.a)*f.s,S:sin(f.a)*f.s}))
  const power=profile.style==='bareteri'?2:['wood','trestle','works'].includes(profile.style)?2.34:1.767
  lane.crossing={key:profile.key,arc,stairs,top:profile.top,end:profile.end,power}
  if(rio){
    // The dressed stairs and treads project above the masonry shell.
    const high=profile.key==='MARGAR'
    Object.assign(lane.crossing,{count:high?14:10,foot:high?6:5,top:profile.top+.183,end:profile.end+.183})
  }
}

function level(v,x,z){
  const {top,end,power,stairs}=v
  const f=stairs[0],g=stairs[1]
  const a=(x-f.x)*f.C-(z-f.z)*f.S
  const b=(x-g.x)*g.C-(z-g.z)*g.S
  if(a>0||b>0){
    const run=a>0?f:g
    if(v.count){
      const t=min(v.foot+1,max(a,b)/.331+.5)
      const j=Math.floor(t),w=min(1,max(0,(t-j-.266)/.468))
      return end-(end-1.151)*min(1,(j+w*w*(3-2*w))/(v.foot+1))
    }
    const y=max(a,b)/(run.tread*run.steps)
    return end-(end-1.146)*min(1,y)
  }
  let t=abs(a-b)/max(.02,-a-b)
  if(v.count){
    const station=t*v.count,j=Math.floor(station)
    const w=min(1,max(0,(station-j-.237)/.526))
    t=(j+w*w*(3.-2.*w))/v.count
  }
  return top-(top-end)*t**power
}

export function meetDeck(p,l){
  const v=l.crossing,{arc}=v
  const u=(p.x-l.x)*l.dx+(p.z-l.z)*l.dz,r=(p.x-l.x)*l.dz-(p.z-l.z)*l.dx
  let i=0,j=arc.length-1
  while(j-i>1){
    const k=(j+i)>>1
    if(arc[k].d<u)i=k
    else j=k
  }
  const a=arc[i],b=arc[j],t=(u-a.d)/max(.001,b.d-a.d)
  const h=a.h+(b.h-a.h)*t,k=a.k+(b.k-a.k)*t
  let f=r/hypot(h,k)
  if(v.count){
    // The centre of the decks is occupied. Widen the two passing
    // lanes between the stairs, with a continuous turn on the landing.
    const left=v.stairs[0],right=v.stairs[1]
    const x=a.x+(b.x-a.x)*t,z=a.z+(b.z-a.z)*t
    const exit=max((x-left.x)*left.C-(z-left.z)*left.S,(x-right.x)*right.C-(z-right.z)*right.S)
    const span=min(1,max(0,(1.452-exit)/1.857))
    f*=1.+(1.123/max(.37,abs(r))-1.)*span*span*(3.-2.*span)
  }
  p.x=a.x+(b.x-a.x)*t+k*f
  p.z=a.z+(b.z-a.z)*t-h*f
  p.a+=atan2(h,k)-l.yaw
  p.y=level(v,p.x,p.z)+.009
  const dx=sin(p.a)*.127,dz=cos(p.a)*.127
  p.grade=(level(v,p.x+dx,p.z+dz)-level(v,p.x-dx,p.z-dz))/.254
  if(v.count)p.grade=max(-1.05,min(1.05,p.grade))
}
