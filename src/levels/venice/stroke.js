import {railAt} from '../../native/ports/city-rails.js'
// Drive and return of a standing paddler. Work in the boat's frame, with
// the grip relative to the paddler's feet, the blade measured from the grip.
// The same segment generates the GPU pose, spray and water impulse.
const {cos,sin,sqrt,max}=Math
// Standing Venetian stroke. The shaft turns in a notch on the starboard
// rail. The catch is deeper than the recovery and the wrists feather it.
// All distances measured on the unscaled hull from the standing board.
export const handle=3.515
export function fulcrum(W,h){return [W*.5+.013,1.024+(h-.45)*.471,-1.153]}
export function oar(b){
  const a=b.stroke,p=b.sweep
  const effort=.711+.289*b.moving
  const lean=cos(a)*effort,step=sin(a)
  const load=.5*(sqrt(.012+step*step)-step)
  const lift=.5*(sqrt(.012+step*step)+step)
  const [x,y,z]=fulcrum(b.width/b.size,b.deck/b.size)
  const inboard=.938+.365*(x-.688)+.017*lean
  const arc=-.301*lean+.023
  const tip=-.039-.216*load+.277*lift
  const down=(y-tip)/(handle-inboard)
  const flat=sqrt(max(.01,1-down*down))
  const dx=flat*cos(arc),dz=flat*sin(arc)
  p[0]=x-inboard*dx;p[1]=y-.197+inboard*down;p[2]=z+1.611-inboard*dz
  p[3]=-.939*lift-.14*lean
  p[4]=dx;p[5]=-down;p[6]=dz;p[7]=lean
  p[8]=-.014-.016*load-.008*lean
  p[9]=-.0038+.0078*lean+.0019*lift
  p[10]=-.0053*load
  p[11]=lift
}

// Sections of the six moving dugouts and three moored cargo boats.
// Match the hull stations in scenery/acalli. Offsets are along the
// deck, including the slight cant of the gunwale near the stern.
export const beam=[.483,.494,.442,.485,.347,.451,.494,.483,.485]
const heights=[.293,.358,.279,.337,.265,.334,.358,.293,.337]
export function gunwale(kind,z,side){
  const t=z/3,q=t*t,src=kind>=6?([1,0,3][kind-6]??0):kind
  const width=(beam[kind]??.483)*(1-.116*q-.069*q*q)+.0031*cos(18*t+2*side+src)+side*.0076*t+.0021*sin(32*t)
  const offset=.012*sin(z*.81)+.004*cos(z*3)
  const top=(heights[kind]??.293)+.045*q+q*q*q*(t>0?src===4?.116:.158:src===2?.079:.115)
  return [width+side*offset,top+.0054*sin(11*t+side*3+src)+.0033*sin(21*t-.417)+.0023*cos(37*t)]
}
export function overRail(q){
  const {actor:p,craft:b,side}=q
  const z=p.riding?p.along:-1.611
  const [w,y]=b.kind>=16&&b.width?railAt(b,z):gunwale(b.kind||0,z,side)
  const size=p.localSize||1
  q.width=(w-side*(p.across||0))/size
  q.rise=(y-(p.riding?.117:.197))/size
  if(!p.riding&&b.sweep?.[4]>0)q.released=b.sweep.slice(0,8)
}

const mix=(a,b,t)=>a+t*(b-a)
const curve=t=>t*t*(3-2*t)
const ease=(a,b,x)=>curve(Math.min(1,max(0,(x-a)/(b-a))))
export function looseBlade(b,q){
  // The T grip stops on the inside of the rail, blade buoyant outside.
  // Rotate in azimuth rather than interpolating opposing stroke vectors.
  // Early release remembers the actual stroke even as the boat coasts.
  const t=q.age,p=b.sweep,source=t<1&&q.released?q.released:p
  const release=ease(0,.129,t)
  const grab=ease(4.19,4.837,t)
  const drop=ease(.064,.551,t)*(1-grab)
  const turn=ease(.108,.629,t)*(1-ease(4.353,4.853,t))
  const [width,top]=b.kind>=16&&b.width?railAt(b,-.93):gunwale(b.kind||0,-.93,1)
  const set=width-.098
  const rest=top+.068-.197
  const y=mix(p[1],source[1],release)
  const gravity=Math.min(1,4.905*max(0,t-.055)**2/(y-rest))
  p[0]=mix(mix(p[0],source[0],release),set,drop)
  p[1]=mix(y,rest,gravity*(1-grab))+.041*ease(.555,.625,t)*(1-ease(.625,.74,t))
  p[2]=mix(mix(p[2],source[2],release),.474,drop)
  p[3]=mix(mix(p[3],source[3],release),-.459,turn)
  const azimuth=mix(Math.atan2(source[6],source[4]),1.011,turn)
  const dx=cos(azimuth),dz=sin(azimuth)
  // Leave room for the thickness of the shaft at the outside corner.
  // Lift the tip instead of letting it tunnel through the strake.
  const available=max(.001,p[1]+.197-top-.024)
  const across=max(.001,width+.008-p[0])
  const slope=available*dx/across
  const near=slope/sqrt(1+slope*slope)
  const floating=(p[1]+.197+.02)/handle
  const vertical=Math.min(near,mix(-source[5],floating,drop))
  const flat=sqrt(max(0,1-vertical*vertical))
  p[4]=dx*flat;p[5]=-vertical;p[6]=dz*flat
  p[7]*=1-drop;p[11]*=1-drop
  if(b.tilt?.turn){
    // The paddle slips clear when the log turns over. Both ends ride
    // at the waterline until the swimmer has the gunwale upright.
    const free=ease(.127,.622,b.tilt.turn)
    p[0]+=free*.426
    p[1]=mix(p[1],-.156-p[10],free)
    p[5]=mix(p[5],-.018,free)
    const horizontal=sqrt(max(0,1-p[5]**2))
    p[4]=dx*horizontal;p[6]=dz*horizontal
  }
}
