import {wind,profiles} from './stack-profiles.js'
import {locationOf,hullFamily} from './harbour.js'
import {cannon,railStation} from './cannon.js'
import {smooth} from '../../native/math.js'
import {deposited} from './draught.js'
const {max,min,sin,cos,hypot,atan2,abs,floor}=Math
const bearing=atan2(wind[1],wind[0])
const riseAt=(d,lift)=>lift*(Math.sqrt(1.+d*.93)-1.)+.117*d

// Mirror the Blender motion sampler. Apparent flow follows the film's actual
// funnel velocity, including rudder, waves and the movement of the ship.
export function steamSource(fleet,a,p,time){
  const style=hullFamily(a.kind)==='paddle'?'paddle':a.drive?'tug':'collier'
  const profile=profiles[style]
  const h=1/(fleet.sampleHz||10)
  const t0=max(0,time-h),t1=fleet.service?time+h:min(fleet.duration??144,time+h)
  const at=t=>locationOf(fleet.poseAt(a.id,t,new Float32Array(12)),p)
  const pos=locationOf(a.pose,p),first=at(t0),last=at(t1)
  const vx=t1>t0?(last[0]-first[0])/(t1-t0):0
  const vz=t1>t0?(last[2]-first[2])/(t1-t0):0
  const x=wind[0]-vx,z=wind[1]-vz
  const speed=hypot(x,z)
  const angle=speed>.01?atan2(z,x):bearing
  const sx=min(1.71,max(.71,speed/profile[5])),sy=a.drive?1:.729
  const chamber=abs((pos[0]-711.45)*.9772+(pos[2]-232)*.2122)
  const sz=(a.drive?1:.844*1.036)*(.287+.713*smooth(6.1,17.3,chamber))
  const seed=(47.6+a.id*31.437)%63.7
  return {pos,angle,sx,sy,sz,profile,style,seed,boiler:true,opacity:1}
}

// Brass chime on the short copper riser aft of the saloons. A single
// discharge in service time feeds both the volume and its shadow.
const whistleProfile=[.077,.243,4.65,1.786,10.2,3.712]
export function whistleSource(fleet,sailing,time){
  if(!sailing?.whistle)return null
  const {outlet,at}=sailing.whistle
  const start=sailing.delay+at
  if(time<=start||time>=start+4.4)return null
  const a=fleet.boats[sailing.vessel]
  const w=steamSource(fleet,a,outlet,time)
  w.sx*=w.profile[5]/whistleProfile[5]
  return {...w,profile:whistleProfile,style:'whistle',mode:3.25,boiler:false,
    seed:-start,opacity:1-smooth(4.,4.4,time-start)}
}

// Physical stack positions and key scales follow railcast.py. Boiler
// firing and condensed steam share the same apparent wind. Each keeps
// its own temperature, advection rate, drop in pressure and albedo.
export function railExhaust(company,m,p,time){
  const pose=new Float32Array(12)
  const at=t=>{company.rootAt(m,t,pose);return locationOf(pose,p)}
  const now=at(time),dt=.1
  const t0=max(0,time-dt),t1=time+dt
  const past=at(t0),next=at(t1)
  const vx=(next[0]-past[0])/(t1-t0),vz=(next[2]-past[2])/(t1-t0)
  const relativeX=wind[0]-vx,relativeZ=wind[1]-vz
  const speed=hypot(relativeX,relativeZ)
  const angle=speed>.01?atan2(relativeZ,relativeX):bearing
  const station=railStation(now)
  const load=smooth(0,6,hypot(vx,vz))
  const open=smooth(2.89,11.89,abs(station-cannon.station))
  const shed=smooth(78,113,station)
  const rise=(.189+.811*open)*(1.-.389*shed)
  const seed=(51.6+m.a.id*37.417)%63.7
  function stock(steam){
    const profile=steam?profiles.steam:profiles.iron
    const fire=steam?.275+.725*load:1.
    const sx=(steam?.953:.547)*min(4.8,max(.66,speed/profile[5]))
    const sy=(.673+.327*load)*(steam?.813:.706)*fire
    const sz=((steam?.786:.678)+.242*load)*rise*fire
    const opacity=(steam?.194+.806*load:.397+.603*load)*(1.-.367*shed)
    return {pos:now,angle,sx,sy,sz,profile,style:steam?'condensation':'rail',seed:seed+(steam?7.333:0),
      mode:steam?3:2,boiler:!steam,opacity}
  }
  return [stock(false),stock(true)]
}

export function envelope(s){
  const [r,w,lift,,reach]=s.profile
  const travel=s.sx*reach,height=riseAt(reach,lift)*s.sz
  const pad=(r+w*reach)*max(s.sy,s.sz)*2.13
  const c=cos(s.angle),d=sin(s.angle)
  const tip=[s.pos[0]+travel*c,s.pos[1]+height,s.pos[2]+travel*d]
  return {tip,distance:travel,height,pad,radius:hypot(travel,height)*.5+pad,
    centre:s.pos.map((v,k)=>(v+tip[k])*.5)}
}

function kindle(s,wet){
  if(s.boiler)return
  // Coals are banked at different temperatures. Only a few flues
  // carry high enough to mix with the cold air travelling over a row.
  const draft=.5+.5*sin(s.seed*5.417)
  const high=draft*draft*draft*(.46+.54*wet)
  s.sy*=.984+.224*draft+.138*high
  s.sz*=1.051+.212*draft+.321*high
  s.mode=-.24-.773*wet
  const [r,w,lift,density,reach,rate]=s.profile
  const length=1+.47*high
  s.profile=[r,w,lift,density*(.98+.266*draft)/length,reach*length,rate]
}

function streetCandidates(plan,winter=false){
  const candidates=[]
  for(const [i,o] of (plan.chimneys||[]).entries()){
    // At night the moving field owns the whole plume inside the wards.
    // Hand it the source before separating the outlying chimney pots.
    const pos=o.pos||o
    const share=winter?1-deposited(pos):1
    if(share<=0)continue
    const seed=((o.seed??i*37)%6261)*.01
    const radius=o.radius||.257,rate=o.rate||.971
    const style=radius>.51?'iron':rate>1.01?'house':'flue'
    const profile=profiles[style]
    const scale=(.71+.42*rate)*(style==='iron'?.886:1)
    const score=(.56+rate*.63)*(1.025+.505*sin(seed*43.551))
    const angle=bearing+.083*sin(seed*11.07)
    // Some stacks discharge a thin dark thread, while water condenses
    // inside the cooler flues. The wider envelope is also used for
    // clipping and deposition into the solar projection.
    const vapour=style==='iron'?0:.5+.5*sin(seed*13.371)
    const sx=scale*(1.12+.32*cos(seed*22.17))*(1.286+.459*vapour)
    const sy=scale*(1.176+.462*vapour),sz=scale*(1.+.19*cos(seed*13.41))*(1.221+.208*vapour)
    const far=min(850.,(331+490*radius)*max(.67,rate))
    const s={seed,angle,pos,profile,style,sx,sy,sz,far,score,share,boiler:style==='iron'}
    if(winter)kindle(s,vapour)
    s.bound=envelope(s)
    candidates.push(s)
  }
  // A fixed separation in actual XZ avoids random chimney changes in flight.
  candidates.sort((a,b)=>b.score-a.score)
  const cells=new Map(),result=[]
  for(const h of candidates){
    const [x,,z]=h.pos,i=floor(x/11),j=floor(z/11)
    let near=false
    for(let a=i-1;a<=i+1;a++)for(let b=j-1;b<=j+1;b++){
      const around=cells.get(8192*a+b)
      if(around?.some(p=>(p[0]-x)**2+(p[2]-z)**2<10.72**2))near=true
    }
    if(near)continue
    const id=i*8192+j
    if(!cells.has(id))cells.set(id,[])
    cells.get(id).push(h.pos)
    result.push(h)
  }
  return result
}

// A stack just behind the player may still throw a shadow into view.
// Bound the solar projection from the outer envelope down to the tide.
// The frustum margin sampled along that segment supplies a continuous
// weight as the shadow crosses the outer edge of the field.
export function plumeWindow(clip,sun,c){
  return function opacity(x,y,z,r){
    function edge(x,y,z){
      const w=clip[3]*x+clip[7]*y+clip[11]*z+clip[15]
      const a=clip[0]*x+clip[4]*y+clip[8]*z+clip[12],b=clip[1]*x+clip[5]*y+clip[9]*z+clip[13]
      return max(-r-w,abs(a)-1.42*w-4*r,abs(b)-1.42*w-4*r)
    }
    const primary=edge(x,y,z)
    if(primary<=0)return 1
    const margin=8+.46*r
    const light=1-smooth(0,margin,primary)
    const distance=hypot(x-c.x,z-c.z)
    if(distance>=236+r)return light
    const reach=min(244,max(0,(y+r+1.5)/max(.12,sun[1])))
    // A shadow can enter and leave the frustum with both endpoints
    // outside. Sample its interior too, with a generous soft border.
    let shade=primary
    for(let i=1;i<=4;i++){
      const t=reach*i*.25
      shade=min(shade,edge(x-sun[0]*t,y-sun[1]*t,z-sun[2]*t))
    }
    const projected=(1-smooth(0,margin+reach*.123,shade))*(1-smooth(152+r,236+r,distance))
    return max(light,projected)
  }
}

export function sources(scene){
  const fleet=scene.traffic,homes=streetCandidates(scene.plan)
  const kestrel=scene.plan.sailing&&fleet.boats.find(a=>a.id===4&&a.kind==='tug_low')
  const cold=scene.plan.sailing?streetCandidates(scene.plan,true):homes
  const flues=[]
  for(const a of fleet.boats){
    if(!a.drive&&a.id%3)continue
    for(const p of a.funnels||[])flues.push({a,p})
  }
  const engines=[]
  for(const m of scene.troupe?.members||[]){
    if(m.a.kind==='rail')for(const p of m.a.funnels||[])engines.push({m,p})
  }
  function records(c,time,slots,visible,detail,bank){
    const list=[]
    for(const h of bank?cold:homes){
      const [x,y,z]=h.pos,dx=x-c.x,dz=z-c.z
      const dist=dx*dx+dz*dz
      if(dist>=h.far*h.far)continue
      const weightInView=visible(...h.bound.centre,h.bound.radius)
      if(!weightInView)continue
      const d=Math.sqrt(dist)
      const opacity=weightInView*h.share*(.811+.157*sin(.341*time+h.seed))*(1.-smooth(h.far*.61,h.far,d))
      if(opacity<.012)continue
      const weight=opacity*h.score/(80+d)
      list.push({...h,d,opacity,weight})
    }
    if(list.length>detail){
      list.sort((a,b)=>b.weight-a.weight)
      const edge=list[detail].weight
      list.length=detail
      for(const p of list)p.opacity*=smooth(edge*.986,edge*1.359,p.weight)
    }
    for(const {a,p} of flues){
      const s=steamSource(fleet,a,p,time)
      const folded=bank&&a===kestrel
      // The draught in a lowered chimney is slight at bridge speed.
      // Set the stack before computing the support for the frustum test.
      if(folded){
        const rate=profiles.tug[5]
        s.profile=[.368,.154,1.51,1.47,18.8,rate]
        s.mode=1.25
      }
      const b=envelope(s)
      const d=hypot(s.pos[0]-c.x,s.pos[2]-c.z)
      const weightInView=d<=715&&visible(...b.centre,b.radius)
      if(!weightInView)continue
      s.d=d;s.opacity=weightInView*(1-smooth(514,715,d))*(a.drive?.229+.771*(a.pace??1):1)
      if(folded){
        const draught=.74+.143*sin(1.77*time+s.seed)+.095*sin(4.81*time)
        s.opacity*=.389*draught
      }
      list.push(s)
    }
    if(bank&&kestrel){
      // The low steam return is carried with the bunker. Condensation
      // begins just beyond the lip and disperses behind the wheelhouse.
      const pos=locationOf(kestrel.pose,[-.711,3.18,-1.112])
      const d=hypot(pos[0]-c.x,pos[2]-c.z)
      const glow=.914+.074*sin(time*2.83)+.07*cos(time*1.311)
      const s={pos,angle:-2.677,sx:.472,sy:.554,sz:.385,profile:profiles.steam,d,
        seed:2.131,mode:3.125,opacity:2.14*glow*(1-smooth(130,180,d))}
      const b=envelope(s)
      if(s.opacity>0){s.opacity*=visible(...b.centre,b.radius);if(s.opacity>0)list.push(s)}
    }
    const jet=whistleSource(fleet,scene.plan.sailing,time)
    if(jet){
      const b=envelope(jet)
      const d=hypot(jet.pos[0]-c.x,jet.pos[2]-c.z)
      jet.d=d
      jet.opacity*=visible(...b.centre,b.radius)*(1-smooth(230,342,d))
      if(jet.opacity>0)list.push(jet)
    }
    for(const {m,p} of engines){
      const emissions=railExhaust(scene.troupe,m,p,time)
      const a=emissions[1].pos
      const d=hypot(a[0]-c.x,a[2]-c.z)
      const cloud=bank?.charge(scene.troupe,m,p,time,emissions[1],d)
      if(cloud)list.push(cloud.volume)
      if(cloud?.weight===1)continue
      for(const s of emissions){
        const b=envelope(s)
        const weightInView=d<=982&&visible(...b.centre,b.radius)
        if(!weightInView)continue
        s.d=d;s.opacity*=weightInView*(1.-smooth(614,982,d))*(1.-(cloud?.weight||0))
        list.push(s)
      }
    }
    list.sort((a,b)=>b.d-a.d)
    let k=0
    records.solved=-1
    for(const s of list){
      if(s.solved)records.solved=k
      const {pos,profile,seed,angle,sx,sy,sz,opacity}=s
      const [r,spread,lift,density,reach,rate]=profile
      slots.set([...pos,density*opacity,cos(angle),sin(angle),sx,sy,r,spread,lift,sz,reach,rate,seed,s.mode??+s.boiler],k++*16)
    }
    return k
  }
  records.stacks=flues.length+2*engines.length+Number(!!scene.plan.sailing?.whistle)+Number(!!kestrel)
  records.engines=engines.length
  return records
}
