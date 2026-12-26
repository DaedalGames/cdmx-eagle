// Registration of the masonry on the native Eagle collision grid. Dimensions
// follow src/rennie.py in the Blender worktree, including 1831 deck width.
import {isPound,poundSurvey} from './pound.js'
import {structuralField} from './structures.js'
import {fleetGauge} from './craft-contact.js'
import {streetGauge} from './road-contact.js'
import {intersect,support} from '../../native/clearance.js'
const {cos,sin,max,abs}=Math
export function bridgeCrossing(ground,plan){
  const a=Math.atan2(.9772,.2122),c=cos(a),s=sin(a),ft=.3048,b=54*ft
  const lane=u=>13.68-1.68*(u/141.4)**2
  function block(x,z,w,d,lo,hi,kind){
    const o=ground.cover.block(711.45+c*x+s*z,lo,232+c*z-s*x,w,hi-lo,d,a,kind)
    o.crossing=kind==='bridge'
    ground.add(o.x0,o.z0,o.x1,o.z1,o.hi,null,false)
    return o
  }
  function solid(x,w){
    block(x,0,w,b,-2,lane(x),'pier')
    if(abs(x)<115)for(const f of [-1,1]){
      block(x,f*(b*.5+1.2),w*.838,3.4,-1,2.69,'pier')
      block(x,f*(b*.5+.29),w*.706,1.21,1.85,lane(x)-.21,'pier')
    }
  }
  // Earlier immutable transfers use the printed 690 ft total. New
  // transfers centre the five actual openings, which sum to 692 ft.
  const waterway=plan?.rennie?.clearFt??690
  let edge=-(waterway+2*24+2*22)*ft/2
  solid(edge-73*ft/2,73*ft)
  for(let i=0;i<5;i++){
    const w=[130,140,152,140,130][i]*ft,R=[24.5,27.5,29.5,27.5,24.5][i]*ft+.55
    const n=48
    for(let j=0;j<n;j++){
      const u0=Math.PI*(j/n-.5),u1=u0+Math.PI/n
      const d=.5*w*(sin(u1)-sin(u0))
      const x=edge+.5*w*(1+sin(u0))+.5*d
      const low=1.406+R*cos(.5*(u0+u1))
      block(x,0,d+.008,b,low,lane(x),'bridge')
    }
    edge+=w
    const width=[22,24,24,22,73][i]*ft
    solid(edge+width*.5,width)
    edge+=width
  }
  for(const side of [-1,1])for(let i=0;i<48;i++){
    const x=282.8*((i+.5)/48-.5)
    block(x,side*(b*.5-.165),282.8/48+.02,.419,lane(x)-.11,lane(x)+1.11,'wall')
  }
}
export function contactCity(ground,plan){
  const city={flightRadius:3310,boats:[],bridges:[],markets:[],standards:[],flyThroughs:[],plan:{sashes:[],rooms:[]}}
  bridgeCrossing(ground,plan)
  const local=[],field=structuralField(plan),gauge=fleetGauge(plan),road=streetGauge(plan)
  const pound=poundSurvey(plan)
  const built=ground.cover.query
  ground.cover.query=(out,x,y,z,r,down=r,up=r,horizon=false)=>{
    built(out,x,y,z,r,down,up)
    return field.query(out,x,y,z,r,down,up,horizon)
  }
  city.land=ground.land=field.land
  if(pound){
    // The sky meter distinguishes water from land. The flight contact
    // path additionally needs the absolute level of the retained surface.
    ground.water=pound.water
    ground.land=(x,z)=>max(field.land(x,z),pound.water(x,z))
  }
  ground.ceiling=(x,y,z)=>{
    ground.cover.query(local,x,y,z,.25,277,1)
    return max(ground.land(x,z),support(local,x,y,z))
  }
  ground.at=(x,z)=>ground.ceiling(x,287,z)
  // Surface contacts and the full camera arm have different footprints.
  // Retain the wider set for lens rays but keep fine trim outside the
  // projected wing corridor out of the 120 Hz collision and airflow steps.
  const lens=[],lintels=[],test={}
  ground.lens=(p,dx,dy,dz,r,f)=>{
    const x0=Math.min(p.x,p.x+dx*f)-r,x1=max(p.x,p.x+dx*f)+r
    const y0=Math.min(p.y,p.y+dy*f)-r,y1=max(p.y,p.y+dy*f)+r
    const z0=Math.min(p.z,p.z+dz*f)-r,z1=max(p.z,p.z+dz*f)+r
    for(const o of lens){
      if(o.x0>x1||o.x1<x0||o.hi<y0||o.lo>y1||o.z0>z1||o.z1<z0)continue
      test.at=f
      if(intersect(test,o,p.x,p.y,p.z,dx,dy,dz,r,r)&&!test.interior)f=Math.min(f,test.at)
    }
    f=road.lens(p,dx,dy,dz,r,f,x0,x1,y0,y1,z0,z1)
    if(pound)f=pound.lens(p,dx,dy,dz,r,f)
    return field.lens(p,dx,dy,dz,r,f)
  }
  function separate(list,s,t){
    const {p}=s
    const vx=s.vx||0,vz=s.vz||0
    const speed=Math.hypot(vx,vz),ratio=speed>.02?1/speed:0
    const fx=speed>.02?vx*ratio:-sin(s.yaw),fz=speed>.02?vz*ratio:-cos(s.yaw)
    const forward=max(4.1,speed*(t+.215)+1.6)
    const side=2.38+max(0,t-.018)*speed
    const dirY=(s.vy||0)*(t+.241)
    const bottom=p.y+Math.min(0,dirY)-2.22,top=p.y+max(0,dirY)+2.22
    const sweep=max(.37,t*(speed+6)+.22)
    function within(x,z,lo,hi,halfX,halfZ,cosine,sine,pad=0){
      if(lo>top+pad)return false
      const dx=x-p.x,dz=z-p.z
      // Preserve the uppermost surface underneath the pilot even when
      // the carriage itself is too far below the wingtips for a strike.
      if(hi<bottom-pad)return pad>0&&abs(dx)<=abs(cosine)*halfX+abs(sine)*halfZ+sweep+pad&&
        abs(dz)<=abs(sine)*halfX+abs(cosine)*halfZ+sweep+pad
      const u=dx*fx+dz*fz,v=dx*fz-dz*fx
      const c=abs(fx*cosine-fz*sine),b=abs(fx*sine+fz*cosine)
      const w=c*halfX+b*halfZ+pad,h=b*halfX+c*halfZ+pad
      return u+w>=-2.16&&u-w<=forward&&abs(v)<=side+h
    }
    let n=0
    lens.length=lintels.length=0
    for(const o of list){
      if(o.faceId!==undefined&&!within(o.x,o.z,o.lo,o.hi,o.w,o.d,o.c,o.s)){
        lens.push(o)
        if(o.lintel||o.kind==='shade')lintels.push(o)
      }else list[n++]=o
    }
    list.length=n
    return {within,lens}
  }
  city.contacts={
    field,gauge,road,pound,separate,lintels,
    register(chunk,blob){
      if(pound&&isPound(chunk))pound.register(chunk,blob)
      else if(chunk.actors)gauge.register(chunk,blob)
      else if(chunk.performers)road.register(chunk,blob)
      else field.register(chunk,blob)
    },
    ready(fleet,cast){
      pound?.ready();field.ready();gauge.ready();road.ready(cast)
      city.roadTraffic=(...args)=>road.moving(cast,city.epoch||0,...args)
      city.riverTraffic=(...args)=>gauge.moving(fleet,city.epoch||0,...args)
    },
    frame(time,night){city.epoch=time;field.light(night);gauge.light(night)}
  }
  return city
}
