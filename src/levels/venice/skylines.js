// Independent, closed paths in the surveyed city frames. Row order is
// x, y, z, tangent, signed radius, ascent, pass time, m/s, number, species.
// Circles are actually eccentric in side view: the low tangent is used
// to feed over open water and the far tangent climbs over the shore.
import {formation,pathAt} from './waders.js'
import {approach,calling,disperse} from '../../native/flush.js'
import {award} from '../../native/lines.js'
const {cos,sin,max,min,PI,hypot}=Math
const heron=0,raven=1,kite=2,gull=3,dove=4,live=19
const names=['Heron','Raven','Red kite','Gull','Pigeon']
const spans=[1.722,1.332,1.831,1.286,.691]
const london=[
 // Old bridge: across the flight from the Pool and low on both approaches.
 [61,23.18,77,-.271,-44,12.6,5.78,12.2,5,raven],
 [38,34.42,31,1.131,-103,12.43,8.4,10.8,2,kite],
 [-33,1.316,52.9,.033,34,5.18,4.021,10.615,6,gull],
 [32,1.276,53.1,3.016,42,4.49,6.84,10.461,7,raven],
 [65,7.94,-23.7,2.446,48,8.841,4.27,12.62,4,gull],
 [-144,2.775,-21,-.97,-43,9.66,7.835,9.841,5,gull],
 [-239,8.31,-38,.47,74,10.26,11.3,13.1,7,raven],
 [196,10.33,-9,.698,-71,13.68,9.4,10.87,4,raven],
 [379,28.4,-16,-1.017,-63,11.32,3.18,12.98,6,gull],
 [512,17.19,25,.12,-59,13.61,4.46,10.17,4,raven],
 [687,8,59,2.631,63,21.36,9.45,11.76,9,gull],
 [917,6.37,113,1.37,-59,23.12,7.14,11.79,4,gull],
 [1222,12.79,133,.283,56,23,3.78,11.7,6,gull],
 [-531,4.36,17,.31,47,11,2.8,12.4,7,raven],
 [-792,12,12,-1.703,64,10,6.81,10.9,4,gull],
 [-1151,9,-38,2.66,-59,11,3.67,12,6,raven],
 [-1480,6,41,.63,65,18,7.09,13,5,gull],
 [-1821,4.43,207,1.384,51,21.18,12.3,12.17,6,gull],
 [-2240,3.317,680,1.23,49,11.24,4.38,12.3,3,heron],
 [-2140,11.6,1472,.147,41,13.25,5.8,11.3,8,gull],
 // Higher thermals, deliberately looser than the riverside flocks.
 [-185,43,-337,2.64,83,13,8.1,13,3,kite],
 [-752,42,-127,1.23,117,19,2.831,14.37,2,kite],
 [-1029,52,-484,-.21,-108,9,11.35,12.658,2,kite],
 [391,32.77,-380,2.19,72,12.33,8.66,11.6,6,raven],
 [295,46,-1100,1.63,109,16.5,6,13,2,kite],
 [-446,46,-852,-1.61,-161,21,4,12.54,3,kite],
 [-561,29,174,1.71,-69,9,13,10.47,11,dove],
 [-1029,41,-1515,1.21,84,14,11.28,12.17,8,raven],
 [-1638,36,-618,2.87,87,14,10.71,10.86,9,dove],
 [-2194,43,1147,2.881,-96,14,14,10.284,5,raven],
 // Wing clearance checked against the Wentworth corner on the full loop.
 [389.024,19.657,-1063.252,1.474,10.929,10.526,6.881,8.686,3,dove]
]
const venice=[
 // Rialto. Tight turns run above the buildings or along open water.
 [-38.82,4.039,37.52,2.504,11.81,11.76,4.453,9.29,4,gull],
 [16.03,3.43,-36.89,-.658,11.97,13.91,7.696,9.918,4,gull],
 [28.8,28.49,33.6,-.76,-61,9.64,4.974,11.926,9,dove],
 [-111.6,26.98,-43.2,2.83,53,11,2.6,9.61,7,dove],
 [321,5.17,582,.103,32,7.49,4.67,11.6,7,gull],
 [224,5.116,410,-.027,17.817,3.71,4.684,9.28,9,dove],
 [316,49,219,2.17,-71,19,4.76,12.846,3,gull],
 [56,6.12,655,-.682,-41,11,3.9,10.87,7,gull],
 [563,2.14,682,1.52,51,10,7.18,12.4,5,heron],
 [829,4.36,709,.165,-47,12.3,6.33,11.8,4,heron],
 [1191,5.7,769,.821,51,13,11.3,12.42,9,gull],
 [1417,37,266,.435,86,17,11.24,12.12,6,gull],
 [1248,36,88,1.11,-73,14,5.36,12,4,heron],
 [491,33,-473,-.331,74,17.32,8.44,12.762,7,dove],
 [-85,5.1,1130,.339,-55,14,8.2,12.92,6,gull],
 [-522,3.1,1071,1.731,52,18,4.3,13,4,heron],
 [-986,1.86,947,.47,-44,14.22,4.3,11.82,6,gull],
 [-1271,2.6,1004,2.87,73,21,2.12,12.1,5,heron],
 [-520,45,188,.347,62,11,4.3,10.2,10,dove],
 [-867,35,-601,.082,-74,17,3.92,9.27,12,dove],
 [-1127,9,-1090,1.387,74,13,6.6,12.4,4,heron],
 [385,8,-1285,-.021,-64,15,2.47,11.73,6,gull],
 // A tight thermal above the bend by Ponte dei Bareteri. These birds
 // lift on alarm, avoiding a lateral burst into the adjacent houses.
 [115.583,3.334,236.186,-3.776,-10.012,15.694,7.412,8.686,3,dove],
 // Birds above the slate domes and two long arcs over open air.
 // Altitudes put the flock above the church finials at closest approach.
 [20.7,42.91,155.61,-2.713,27.9,8.33,21.365,10.413,8,dove],
 [16.34,45.53,150.19,-2.623,31.6,10.58,21.28,11.644,3,dove],
 [70.32,57.34,114.79,1.36,-43.619,11.34,23.804,12.743,4,gull],
 [6.18,47.63,-21.54,-1.596,64.28,21.33,27.389,11.13,4,gull]
]
export const paths=id=>id==='venice'?venice:london
export function airways(id){
  const flock=formation(paths(id))
  for(const q of flock){
    if(q.id===dove&&q.radius<12)q.shore=true
    q.size*=spans[q.id]/1.538/.927
    if(q.id===0)q.size*=.927/1.092
  }
  return flock
}
export function birdAt(q,t){
  pathAt(q,t)
  // Different wing loading. Kites soar between fairly infrequent
  // wingbeats. Pigeons work harder on the same turn.
  if(q.id===kite){
    const effort=max(0,min(1,4.17*cos(.434*t+q.seed)-3))
    q.motion[0]=-.047+effort*q.motion[0]
    q.motion[1]=-.038+effort*q.motion[1]
    q.tint[0]*=effort
  }else if(q.id===dove||q.id===raven){
    const hz=q.id===dove?35.78:21.61
    const w=t*(hz+1.21*cos(q.seed))+q.seed
    const flap=min(1,max(0,.781+.799*sin(1.736*t+q.seed)))
    q.motion[0]=.128+flap*.796*sin(w)
    q.motion[1]=-.14+flap*(.793*sin(w-.69)-.623*sin(w)-.28*cos(w))
    q.tint[0]=flap*hz*.796*cos(w)
  }
  return q
}
export function skylines(scene,city){
  const flock=airways(city.plan.id)
  for(let i=0;i<names.length;i++){
    const key='bank_flight'+i
    if(scene.pack.models[key])scene.pack.models[key].passMask|=live
    scene.reserve(key,flock.filter(q=>q.id===i).length+1)
  }
  return (time,dt,state,eye,stats)=>{
    let shown=0,group=-1,alarm,flee=0
    const active=state.manual&&dt>0&&!state.replay&&state.moments
    for(const q of flock){
      const radius=q.radius+488
      if((q.cx-eye.x)**2+(q.cz-eye.z)**2>radius*radius)continue
      birdAt(q,time)
      const d=(eye.x-q.x)**2+(eye.z-q.z)**2+(eye.y-q.y)**2
      if(d>431**2)continue
      if(state.moments&&d<225**2){
        if(group!==q.group){group=q.group;alarm=calling(state,group)}
        if(active&&!alarm)alarm=approach(state,q,time)
        if(alarm){
          disperse(q,alarm,state.elapsed)
          if(state.elapsed-alarm.at<4.87)flee++
          if(active&&state.elapsed-alarm.at<3.85&&state.speed>10&&!state.waterRun&&d<19**2){
            const dx=q.x-state.p.x,dy=q.y-state.p.y,dz=q.z-state.p.z
            const gap=hypot(dx,dy,dz)
            // A point for actually catching the line of a scattering
            // flock, never for alarming birds at a distance. The caller
            // and the wing can both earn it but only once per formation.
            if(gap<1.74&&gap>.21){
              const wing=names[q.id]
              award(state,'pursuit',wing+' pursuit',gap<.875?290:195,'flight.'+group,{gap,wing,group})
            }
          }
        }
      }
      const k=q.size
      scene.place(q.tag,q.x,q.y,q.z,q.yaw,k,k,k,q.tint,435,live,0,q.motion)
      shown++
    }
    stats.birds=shown;stats.scattering=flee
  }
}
