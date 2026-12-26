// The tideway and the stage use the London cast palette. Every part is a
// rigid frame in the same 3x4 convention as harbour.js, including the two
// endpoints of a luffing stay. The clock is in city seconds, also on seek.
import {bound,locationOf as point} from './harbour.js'
import {shape} from '../../native/clearance.js'
import {visible} from './visibility1895.js'
const {sin,cos,sqrt,hypot,atan2,PI,ceil,max,min,abs}=Math
const tau=2*PI
const clamp=x=>max(0,min(1,x))
const ramp=x=>{const u=clamp(x);return u*u*(3-2*u)}
const mod=(a,b)=>a-b*Math.floor(a/b)
const mix=(a,b,f)=>a+(b-a)*f
const I=[1,0,0,0,0,1,0,0,0,0,1,0]
function place(x,y,z,a=0){
  const c=cos(a),s=sin(a)
  return [c,0,-s,x,0,1,0,y,s,0,c,z]
}
function roll(a){
  const c=cos(a),s=sin(a)
  return [c,-s,0,0,s,c,0,0,0,0,1,0]
}
function mul(a,b){
  const out=new Array(12)
  for(let i=0;i<12;i+=4){
    const x=a[i],y=a[i+1],z=a[i+2]
    for(let j=0;j<4;j++)out[i+j]=x*b[j]+y*b[j+4]+z*b[j+8]
    out[i+3]+=a[i+3]
  }
  return out
}
const shift=(m,x,y,z,a=0)=>mul(m,place(x,y,z,a))
function span(a,b){
  const x=b[0]-a[0],y=b[1]-a[1],z=b[2]-a[2]
  const d=hypot(x,z),l=hypot(d,y),c=d>.00001?x/d:1,s=d>.00001?z/d:0
  return [x,-c*y/l,-s,a[0],y,d/l,0,a[1],z,-s*y/l,c,a[2]]
}
function local(m,p){
  const x=p[0]-m[3],y=p[1]-m[7],z=p[2]-m[11]
  return [x*m[0]+y*m[4]+z*m[8],x*m[1]+y*m[5]+z*m[9],x*m[2]+y*m[6]+z*m[10]]
}

// Slew about the pedestal, luff about the pins, then pay the fall down to
// the coaming. The ship moves during the lift. Keep the first and last
// handspan on the deck normal and clear the gunwale before turning.
function crane(r,t,fleet,solid){
  const {origin,span:L,pick,land,tall,coal}=r
  const deck=fleet.poseAt(pick[0],t,new Float32Array(12))
  const [x,y,z]=local(origin,point(deck,pick.slice(1)))
  const start=atan2(z,x),end=atan2(land[2],land[0])
  const u=mod((t-r.at)*(coal?1:1.17),27)
  const slew=ramp((u-4.1)/6.8)-ramp((u-16.7)/6.8)
  const hoist=ramp(u/5.37)-ramp((u-10.1)/2.34)+ramp((u-15.4)/2.64)-ramp((u-21.66)/5.34)
  const yaw=mix(start,end,slew)
  const tip=coal?ramp((u-12.48)/1.3)-ramp((u-14.1)/1.27):0
  const run=mix(hypot(x,z),hypot(land[0],land[2]),slew)+tip*.821
  const rise=sqrt(max(.001,L*L-run*run))
  const seat=shift(origin,0,0,0,yaw)
  const jib=mul(shift(seat,0,2.41,0),roll(atan2(rise,run)))
  const head=shift(seat,run,rise+2.41,0)
  const foot=mix(y+(coal?.63:.7),land[1],slew)
  const level=mix(foot,coal?4.6:4.23,hoist)
  const pendulum=.116*hoist*sin(tau*u/6.75)*sin(PI*slew)
  const hook=shift(seat,run,level+(coal?1.56:1.426),pendulum)
  const pay=rise+2.41-level
  const sheave=mul(head,roll(-pay/.309))
  const crown=shift(seat,-.62,tall,0)
  const pivot=shift(seat,run,level,pendulum)
  const skip=mul(pivot,roll(1.91*tip))
  if(solid){
    const m=[seat]
    m[4]=jib;m[11]=skip
    if(coal)m[16]=hand(r.brake,t,seat,true)[0]
    return m
  }
  const out=[seat,mul(shift(seat,-1.483,2.261,.772),roll(2*pay/.35)),
    mul(crown,roll(pay/.311)),sheave,jib,
    span(point(crown,[0,.31,0]),point(head,[0,.309,0])),
    span(point(crown,[0,-.092,.357]),point(jib,[L-.39,0,.212])),
    span(point(crown,[0,-.092,-.357]),point(jib,[L-.39,0,-.212])),
    span(point(head,[.308,0,.023]),point(hook,[.2,0,.023])),
    span(point(head,[-.308,0,-.023]),point(hook,[-.2,0,-.023])),hook,
    skip]
  if(coal){
    // Let the four batches slide over the lip in succession. Lose them in
    // the pile below the hopper rim, refill low on the next dip in the hold.
    for(let i=0;i<4;i++){
      const age=u-(13.362+.104*i),fall=clamp(age/.563)
      const f=ramp((u-25.418-.111*i)/1.097)
      if(age<=0)out.push(skip)
      else{
        const scatter=shift(skip,.04*i*fall,.362*fall,.035*fall*(i-1.5))
        scatter[7]-=4.905*(.563*fall)**2
        const particle=age<.563?scatter:shift(skip,0,-.37*(1-f),0)
        const scale=age<.563?1-ramp((fall-.654)/.346):f
        if(scale<1)for(let k=0;k<12;k++)if(k%4!==3)particle[k]*=max(.0001,scale)
        out.push(particle)
      }
    }
    out.push(...hand(r.brake,t,seat))
  }
  return out
}

// A strip of vertical seams with fixed spacing along the top edge.
// Let each strip twist about its own centre. Use the incident wind relative
// to the vessel's measured velocity so the flag trails a steaming tug.
function flag(r,t,fleet,base){
  const {parts,length,anchor,phase,actor}=r
  const root=point(base,anchor)
  const m=fleet.poseAt(actor,t+.2,new Float32Array(12))
  const x=2.48-5*(m[3]-base[3]),z=1.59-5*(m[11]-base[11])
  const a=atan2(z,x)+.138*sin(.854*t+phase)
  const pull=min(1,hypot(x,z)/2.46)
  const step=length/(parts-1)
  const out=[]
  for(let i=0;i<parts;i++){
    const u=i/(parts-1),wave=phase+8.94*u-t*5.39+.61*sin(1.67*t+phase-3.9*u)
    const bearing=a+(.263+.373*u)*sin(wave)+.147*sin(1.85*wave)
    const drop=-.103-.321*(1-pull)+.226*u*sin(.793*wave+1.492)
    const twist=i?u*(.481*cos(wave)+.17*sin(2.08*wave)):.0
    const c=cos(twist),s=sin(twist)
    const q=place(root[0],root[1],root[2],bearing)
    out.push(mul(q,[1,0,0,0,0,c,-s,0,0,s,c,0]))
    root[0]+=step*cos(drop)*q[0];root[1]+=step*sin(drop);root[2]+=step*cos(drop)*q[8]
  }
  return out
}

// Two segment chains. Find the elbow on the intersection of shoulder and
// wrist spheres, then rotate the plane towards a pole outside the coat.
const sub=(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]]
const add=(a,b,t=1)=>[a[0]+b[0]*t,a[1]+b[1]*t,a[2]+b[2]*t]
const unit=a=>{const k=1/max(.00001,hypot(...a));return [a[0]*k,a[1]*k,a[2]*k]}
const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
function limb(a,b,length){
  const d=sub(a,b),y=unit(d),x=unit(cross(y,abs(y[2])>.97?[1,0,0]:[0,0,1])),z=cross(x,y)
  return [x[0],d[0]/length,z[0],b[0],x[1],d[1]/length,z[1],b[1],x[2],d[2]/length,z[2],b[2]]
}
function reach(pose,k,a,b,pole,top,low){
  const v=sub(b,a),d=max(.01,hypot(...v)),u=unit(v)
  const s=unit(add(pole,u,-dot(u,pole)))
  const h=(d*d+top*top-low*low)/(2*d)
  const joint=add(add(a,u,h),s,sqrt(max(.00002,top*top-h*h)))
  pose[k]=limb(a,joint,top);pose[k+1]=limb(joint,b,low)
}
function hand(r,t,base,solid){
  const {job,phase,angle,stand,run}=r
  const out=[]
  const a=t*(1.65+.073*phase)+2.171*phase
  const haul=job==='haul'||job==='fall'
  const tool=job==='pike'||job==='shovel'||job==='scull'
  const lift=job==='signal'?ramp((sin(.728*a)+.18)*1.21):0
  const travel=run?mod((t-37.13)*1.09,2*run+4):0
  const progress=run?min(run,travel)-max(0,min(run,travel-run-2)):0
  const turn=run?PI*(ramp((travel-run-.29)/1.39)+ramp((travel-2*run-2.29)/1.39)):0
  const moving=run&&(travel<run||travel>run+2&&travel<2*run+2)?1:0
  const stride=run?tau*(travel<run+2?progress:2*run-progress)/run*5:0
  const root=mul(base,shift(place(...stand,angle),progress,0,0,turn))
  const lean=job==='weigh'?-.346-.069*cos(2*a):haul?-.25+.241*sin(a):tool?-.253-.14*cos(a):-.11+.043*sin(a)
  const weight=haul?.104*sin(a):tool?-.063*cos(a):.018*sin(a)
  const hips=place(weight,.9+.029*cos(a)-.019*moving*cos(2*stride),.017*sin(a*.77))
  const feet=[]
  for(let i=0;i<2;i++){
    const side=i*2-1
    // Planted half of each pace cancels translation in either direction.
    const f=mod(stride/tau+i*.5,1),s=run?run/10:0
    const x=run?(f<.5?.5-2*f:-.5+ramp(f*2-1))*s:side*(tool||haul?.189:.091)
    const y=.101+.146*moving*max(0,-sin(tau*f)),z=side*(run?.115:.157)
    feet.push([x,y,z])
    hips[7]=min(hips[7],y+sqrt(.837**2-(x-weight)**2-(z-hips[11]-.092*side)**2))
  }
  // The close hands turn the whole shoulder girdle against the pull.
  // Their grips travel with the jacket, clear of its front on recovery.
  const twist=r.stroke?(haul?.135*sin(a+.53):.204*lift-.091*cos(a)):0
  let torso=mul(hips,roll(lean))
  if(twist)torso=mul(torso,place(0,0,0,twist))
  if(solid)return [mul(root,torso)]
  out[0]=torso
  out[1]=mul(shift(torso,.013,.574,0,.33*sin(a*.647)+lift*.28),roll(-.53*lean+(haul?-.29:tool?-.187:.054)+.064*cos(1.328*a)))
  const grips=[]
  if(job==='weigh'){
    const f=.5+.5*sin(a)
    grips.push([.584+.049*f,1.46-.109*f+.14*cos(a)**2,-.422+.457*f],[.402,1.179+.021*cos(a),.363])
    out[14]=place(...grips[0])
  }else if(job==='brake'){
    const pin=[.35,.29,.158],arm=.26*sin(a)
    grips.push([.32,1.083,-.289],add(pin,[sin(arm),cos(arm),0],.835))
    out[14]=span(pin,grips[1])
  }else if(haul&&r.stroke){
    const toward=r.job==='haul',d=.389-.076*sin(a),h=.281+.11*cos(a)
    grips.push(point(torso,[d+.043,h+(toward?.026:.103),-.116]),
      point(torso,[d-.019,h-(toward?.045:.069),.102]))
  }else if(haul){
    const d=.352-.186*sin(a),y=1.146+.123*cos(a)
    grips.push([d+.134,y+.117,-.113],[d-.086,y-.053,.075])
  }else if(tool){
    const dig=job==='shovel',angle=dig?-.379+.287*cos(a):-.81+.17*cos(a)
    const sweep=job==='scull'?.524*sin(a):.153*sin(a)
    const dir=[cos(sweep)*cos(angle),sin(angle),sin(sweep)*cos(angle)]
    const end=[.16+.093*cos(a),dig?1.544+.085*sin(a):1.438+.104*sin(a),-.158]
    // Slide the off hand on the shaft before the elbow locks.
    const v=sub(end,point(torso,[0,.457,.194])),d=dot(v,dir)
    const slide=min(.511,sqrt(max(0,.635**2-dot(v,v)+d*d))-d)
    grips.push(end,add(end,dir,slide))
    out[14]=span(end,add(end,dir))
  }else if(job==='carry'){
    const y=1.071+.031*cos(stride*2)
    out[14]=place(.39,y-.191,0)
    grips.push([.399,y,-.294],[.399,y,.294])
  }else if(job==='lamp'){
    const x=.343+.083*cos(a)
    grips.push([.291,1.144,-.134],[x,1.165+.119*sin(a),.342])
    out[14]=place(...grips[1])
  }else{
    grips.push([.219+.114*cos(a),1.008+.073*sin(a),-.262],
      [.343-.147*lift,1.065+(r.stroke?.739:.785)*lift,.418+lift*.115*sin(a*2.54)])
  }
  for(let i=0;i<2;i++){
    const side=2*i-1,k=2+i*3,h=8+i*3
    const ankle=feet[i]
    reach(out,k,point(hips,[0,0,.092*side]),ankle,[1,0,side*.173],.421,.421)
    out[k+2]=place(...ankle,.084*side)
    out[h+2]=place(...grips[i])
    if(r.stroke==='trimmer'&&i){
      out[h+2]=mul(out[h+2],roll(-2.41+lift*(2.17+.241*sin(2.54*a))))
    }
    reach(out,h,point(torso,[0,.457,.194*side]),grips[i],[-1,-.668,side*.723],.32,.321)
  }
  for(let i=0;i<out.length;i++)out[i]=mul(root,out[i])
  if(haul){
    const left=point(root,grips[0]),right=point(root,grips[1])
    out.push(span(point(base,r.leads[0]),left),span(left,right),span(right,point(base,r.leads[1])))
  }
  return out
}

// Carry the same slung case through the actual gate and into the store.
// The chain shortens before the trolley moves, then pays out at the stool.
function hatch(r,t){
  const u=mod(t-36.61,17.7)
  const x=ramp((u-2.74)/4.28)-ramp((u-9.15)/4.48)
  const h=ramp(u/2.71)-ramp((u-13.71)/2.65)
  const z=mix(3.673,-.976,x)
  const top=shift(r.origin,0,2.801,z)
  const cargo=shift(r.origin,-.076,.928+.839*h,z+.049*sin(t*3.1)*h)
  const line=s=>span(point(top,[s*.124,-.05,0]),point(cargo,[s*.121,.882,0]))
  return [top,cargo,line(-1),line(1)]
}

// Warp between the surveyed post and the working lighter. Tide, pitch and
// roll come from the lighter. The bight at the stem feeds the hauler's hand.
function warp(r,t,fleet,solid){
  const m=fleet.poseAt(r.fromDeck[0],t,new Float32Array(12))
  const a=point(m,r.fromDeck.slice(1)),b=r.fast
  const u=.537+.176*cos((t-40.7)*.38)
  const angle=atan2(b[2]-a[2],b[0]-a[0])
  const centre=[mix(a[0],b[0],u),m[7]+.044*sin(2.77*t),mix(a[2],b[2],u)]
  const hull=mul(shift(m,...local(m,centre),angle-atan2(m[8],m[0])),roll(.023*sin(2.53*t)))
  if(solid){
    const m=hand(r,t,hull,true)
    m[17]=hull
    return m
  }
  return [...hand(r,t,hull),hull,span(point(hull,r.leads[0]),b),span(a,point(hull,[-2.492,.479,0]))]
}

function bank(a){
  const c=cos(a),s=sin(a)
  return [1,0,0,0,0,c,-s,0,0,s,c,0]
}
// A feeding circuit clear of the steamer lane. Turn the body with the
// tangent and tilt in proportion to curvature. Primaries lag the arm.
function gulls(t){
  const out=[]
  for(let j=0;j<3;j++){
    const u=(t-37.96)*.59-2.145-j*.294
    const a=15-1.38*j,b=9.7-.89*j
    const x=186.65+a*cos(u),z=28+b*sin(u)
    const lift=.5-.5*sin(u)
    const flap=ramp(.56+1.073*cos(1.47*t+2.96*j))
    const beat=t*(18.9+.418*j)+2.71*j
    const y=1.38+j*.47+10.92*lift+.041*flap*sin(beat-.7)
    const tangent=atan2(b*cos(u),-a*sin(u))
    const slope=atan2(-5.46*cos(u),hypot(b*cos(u),a*sin(u)))
    const body=mul(mul(place(x,y,z,tangent),roll(slope)),bank(.182+.296*cos(u)**2))
    out.push(body)
    for(let s=-1;s<=1;s+=2){
      const arm=mul(shift(body,0,.026,.027*s),bank(-s*(.135+.584*flap*sin(beat))))
      const tip=mul(shift(arm,0,0,.27*s),bank(s*(.183-.422*flap*sin(beat-1.67))))
      out.push(arm,tip)
    }
  }
  return out
}

// The original wheelman's hands stay on the spokes. Soft weights run
// between the planted feet, waist and neck. The second watch leans over
// the starboard rail to check aft before rising with the boat.
function watch(r,t,base){
  const aft=r.job==='lookout'
  const u=t*(aft?.827:.612)+r.phase
  const nod=.5-.5*cos(u+.287*sin(2.3*u))
  const [x,y,z]=r.hips
  const [a,b,c]=r.neck
  const body=shift(mul(shift(base,x,y,z,r.heading),roll((aft?-.174:-.067)*nod+.017*sin(1.9*u))),0,0,0,-r.heading)
  const torso=shift(body,-x,-y,-z)
  const gaze=(aft?.72:.58)*sin(u+.128)+.155*cos(2.827*u)
  const head=mul(shift(torso,a,b,c,r.heading+gaze),roll(-.083*sin(1.73*u)+.087*(nod-.42)))
  return [base,torso,shift(shift(head,0,0,0,-r.heading),-a,-b,-c)]
}
// Brass on the moored packet. Each player moves with his mouthpiece.
// Solve the near player's arm from the grip on the slide, so reversing
// or seeking the city clock cannot leave a hand in the last position.
function concert(r,t,base,solid){
  const beat=t*5.24
  const out=[base]
  for(let i=0;i<r.players.length;i++){
    const u=beat+i*.212
    const bow=.061*sin(u*.5)+.019*cos(u)-.034
    out.push(mul(shift(base,...r.players[i]),roll(bow)))
  }
  if(solid)return out
  const v=out[1],travel=.415+.107*sin(beat)+.052*sin(beat*.5)
  const grip=[travel,.605,.057],shoulder=[0,.43,.191]
  const arm=sub(grip,shoulder),d=hypot(...arm)
  const along=arm.map(x=>x/d)
  const pole=[0,-.71,.704]
  const normal=add(pole,along,-dot(pole,along))
  const elbow=add(add(shoulder,arm,.5),normal,sqrt(.321**2-.25*d*d)/hypot(...normal))
  out.push(shift(v,travel,.674,.057),mul(v,span(shoulder,elbow)),mul(v,span(elbow,grip)))
  return out
}
export function wherryPose(r,time,fleet,base,solid=false){
  if(r.kind==='concert')return concert(r,time,base,solid)
  if(r.kind==='watch')return watch(r,time,base)
  if(r.kind==='gulls')return gulls(time)
  if(r.kind==='warp')return warp(r,time,fleet,solid)
  if(r.kind==='hand')return hand(r,time,base,solid)
  if(r.kind==='hatch')return hatch(r,time)
  if(r.kind==='flag')return flag(r,time,fleet,base)
  if(r.kind==='crane')return crane(r,time,fleet,solid)
  throw Error('Unknown Wherry action '+r.kind)
}
function limits(r){
  return {min:r.bounds.slice(0,3),max:r.bounds.slice(3)}
}
const box=()=>({min:[0,0,0],max:[0,0,0]})
const near=(b,p,d)=>b.min[0]-d<p.x&&b.max[0]+d>p.x&&b.min[1]-d<p.y&&b.max[1]+d>p.y&&b.min[2]-d<p.z&&b.max[2]+d>p.z
function parent(r,fleet){
  return r.actor==null?r.origin||I:fleet.boats[r.actor].pose
}
function lamp([joint,offset,power,color,radius]){
  return {name:'Wherry / oil',pos:offset.slice(),power,color,radius,joint,offset}
}

// Append only after the street rigs have received their addresses. The
// shader uses instance_index * stride + joint, with adjacent prior rows.
export function wherryCast(objects,fleet,first,lamps){
  const entries=[],solids=[]
  for(const o of objects){
    if(!o.name?.startsWith('wherry.'))continue
    const r=o.wherry
    const light=(o.wherryLights||[]).map(lamp)
    const actor=r?.actor??o.actors?.[0]
    if(actor!=null||r)fleet.lamps.push(...light)
    else lamps.push(...light)
    if(r){
      o.base=ceil(first/r.parts)
      first=(o.base+1)*r.parts
      o.moving=true
      o.bounds=[box()]
      if(o.hullDetail!=null)o.bounds[0].boat=fleet.boats[actor]
      const size=r.kind==='hand'?1.8:r.kind==='gulls'?1.24:0
      if(size)o.personDetail=0
      entries.push({r,light,local:limits(r),b:o.bounds[0],size,drawn:false,address:o.base*r.parts*24})
    }else if(actor!=null&&light.length)entries.push({actor,light})
    if(o.wherrySolids){
      solids.push({r,actor,local:r?limits(r):o,b:box(),segments:o.wherrySolids})
    }
  }
  if(!entries.length)return null
  function update(rows,t,cut,eye,focal,clips,street){
    for(const entry of entries){
      const {r,light,local,b,address,actor,size}=entry
      if(!r){
        const pose=fleet.boats[actor].pose
        for(const l of light)point(pose,l.offset,l.pos)
        continue
      }
      const base=parent(r,fleet)
      bound(base,local,b)
      if(clips&&b.boat&&b.boat.detail!==0){entry.drawn=false;continue}
      // Use the same planes as the street cast. Oil can still spill onto a
      // visible surface from outside the view. Keep its source up to date.
      let draw=true
      if(size){
        const dx=eye.x-(b.min[0]+b.max[0])*.5,dy=eye.y-(b.min[1]+b.max[1])*.5,dz=eye.z-(b.min[2]+b.max[2])*.5
        const d2=dx*dx+dy*dy+dz*dz
        if(focal)draw=d2<104**2||d2<510**2&&d2<(size*focal/5.5)**2
        b.detail=draw?0:-1
        b.silhouette=draw&&d2<184**2?0:-1
        b.footprint=draw&&d2<97**2?0:-1
      }
      if(clips&&draw)draw=visible(clips[0],b)||visible(clips[1],b)||visible(clips[2],b)||!!street&&visible(street,b)
      const reset=cut||!entry.drawn
      entry.drawn=draw
      if(!draw&&(!light.length||!near(b,eye,330)))continue
      const pose=wherryPose(r,t,fleet,base)
      for(const l of light)point(pose[l.joint],l.offset,l.pos)
      if(!draw)continue
      for(let j=0,offset=address;j<r.parts;j++,offset+=24){
        if(!reset)rows.copyWithin(offset+12,offset,offset+12)
        rows.set(pose[j],offset)
        if(reset)rows.set(pose[j],offset+12)
      }
    }
  }
  // Fine free-flight contacts follow the same pins as the visible truss.
  // Guide rays, airborne lint and thin ropes retain the standard exclusions.
  function contacts(t,list,p,dt,reach){
    for(const {r,actor,local,b,segments} of solids){
      const base=actor==null?r.origin:fleet.boats[actor].pose
      bound(base,local,b)
      if(!near(b,p,reach))continue
      const other=actor==null?base:fleet.poseAt(actor,t+dt,new Float32Array(12))
      const now=r?wherryPose(r,t,fleet,base,true):[base]
      const next=r?wherryPose(r,t+dt,fleet,other,true):[other]
      for(const [j,from,to,radius] of segments){
        const a=point(now[j],from),z=point(now[j],to)
        const u=point(next[j],from),v=point(next[j],to)
        const n=max(1,ceil(hypot(z[0]-a[0],z[2]-a[2],z[1]-a[1])/.69))
        for(let i=0;i<n;i++){
          const f=(i+.5)/n
          const x=mix(a[0],z[0],f),y=mix(a[1],z[1],f),s=mix(a[2],z[2],f)
          if(abs(x-p.x)+abs(s-p.z)>2*reach+2||abs(y-p.y)>reach+1)continue
          const half=radius+abs(z[1]-a[1])/(2*n)
          const o=shape(x,y-half,s,radius+hypot(z[0]-a[0],z[2]-a[2])/(2*n),half*2,radius,'post',atan2(a[2]-z[2],z[0]-a[0]))
          o.dx=mix(u[0],v[0],f)-x;o.dz=mix(u[2],v[2],f)-s
          list.push(o)
        }
      }
    }
  }
  fleet.wherryContacts=contacts
  return {end:first,update}
}
