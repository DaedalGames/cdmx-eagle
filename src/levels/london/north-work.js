// The east gallery has its own paired regulator, synchronised with
// the one in the booking hall. Use the original maker's dial, cast
// letters, hands and bezel, with warmer oil behind a ground opal.
import {arches,shedPoint,onShedGrid} from './north-light.js'
import {quadList,furniture} from './north-wall.js'
import {runningBoard} from './north-running.js'

const {cos,sin,PI}=Math
const pier=arches[5].a
const face=-32.48,h=20.445
export const regulator={
  base:shedPoint(311.869,1.467,20.796),centre:shedPoint(pier,face,h),
  turn:PI*.554,ratio:.847,caseHeight:1.89
}
export function galleryClock(o,original){
  if(o.name!=='booking.clock'||o.nv!==9348||o.ne!==15540)throw Error('S.E.R. regulator changed')
  const {base,centre,turn,ratio}=regulator
  const blob=original.slice(0)
  const {nv,ne}=o
  const v=new Float32Array(blob,0,10*nv)
  const n=new Int8Array(blob,0,40*nv)
  const joint=new Int16Array(blob,0,20*nv)
  const c=cos(turn),s=sin(turn)
  const min=[Infinity,Infinity,Infinity],max=[-Infinity,-Infinity,-Infinity]
  for(let i=0;i<nv;i++){
    const k=10*i,l=40*i+12,m=20*i+14
    const x=v[k]-base[0],y=v[k+1]-base[1],z=v[k+2]-base[2]
    const a=n[l],b=n[l+2]
    v[k]=centre[0]+ratio*(c*x-s*z)
    v[k+1]=centre[1]+ratio*y
    v[k+2]=centre[2]+ratio*(s*x+c*z)
    n[l]=Math.round(c*a-s*b);n[l+2]=Math.round(s*a+c*b)
    if(joint[m]===461){
      joint[m]=467;joint[m+3]=6350
      v[k+4]=(.95815*x+.28626*z)/1.235
      v[k+5]=y/1.235
    }
    for(let j=0;j<3;j++){
      min[j]=Math.min(min[j],v[k+j]);max[j]=Math.max(max[j],v[k+j])
    }
  }
  return {name:'east.regulator',nightOnly:true,nv,ne,min,max,blob}
}

// Protective brass corner straps carry the enameled top and lower
// cradle of the fishtail on the two eastern platforms. The four sloping
// faces follow the original measured taper of the opal casket.
export function lampCages(lights){
  const {faces,quad,shaft}=quadList()
  let count=0
  for(const l of lights){
    if(l.mount||!l.name?.includes('fishtail'))continue
    const [u,v,h]=onShedGrid(l.pos)
    if(h<16.60||h>16.68||u<118.||u>230.||v> -16.||v< -31.)continue
    count++
    // Make each face from two upright flats and a projecting visor.
    // The castings interrupt the light as seen through the steam too.
    for(let j=0;j<4;j++){
      const angle=Math.PI*.5*j,c=cos(angle),s=sin(angle)
      const flat=(x,r,z)=>[u+c*x+s*r,v+s*x-c*r,h+z]
      const band=(id,a,b,z0,z1)=>{
        quad(id,flat(-a,a,z0),flat(a,a,z0),flat(b,b,z1),flat(-b,b,z1))
      }
      const taper=z=>.1854+.1135*z
      const foot=taper(-.299),head=taper(.297)
      const corner=z=>flat(-taper(z),taper(z),z)
      shaft(447,corner(-.299),corner(.298),.019,6)
      band(445,foot+.006,foot+.008,-.299,-.272)
      band(447,taper(-.103)+.005,taper(-.079)+.005,-.103,-.079)
      band(445,taper(.127)+.004,taper(.143)+.004,.127,.143)
      band(469,taper(.204)+.005,head+.009,.204,.299)
      band(447,.247,head+.016,.189,.224)
      band(445,.249,.249,.182,.19)
      // Seen from below, the enamel has a dark bronze return.
      quad(445,flat(-.249,.249,.182),flat(.249,.249,.182),
           flat(.209,.209,.183),flat(-.209,.209,.183),true)
    }
  }
  if(count!==12)throw Error('Unregistered eastern platform gas lamps')
  return faces
}
export function eastCages(lights){return furniture('platform.visors',lampCages(lights))}

export function gallery(){
  const {faces,box,shaft,turning}=quadList()
  const z=h+regulator.caseHeight
  const bracket=-32.91
  // Two legs of wrought iron bolted to the pier and pinned above the
  // clock. Copper flashings cap them where condensation runs down.
  box(469,pier-.246,pier+.246,-34.63,-34.431,z-1.68,z+.49)
  for(const sign of [-1,1]){
    const x=pier+sign*.212
    const y=bracket-sign*.071
    box(447,x-.057,x+.057,-34.51,y+.13,z-.038,z+.105)
    box(486,x-.071,x+.071,-34.51,y+.16,z+.094,z+.117)
    shaft(469,[x,-34.48,z-1.41],[x,y-.12,z],.056,8)
    shaft(445,[x,-34.43,z+.374],[x,y+.071,z+.117],.023,8)
    for(const rise of [-1.52,-1.11,-.79,-.14,.29]){
      const b=pier+sign*.143
      shaft(445,[b,-34.45,z+rise],[b,-34.363,z+rise],.042,8)
    }
    for(let j=0;j<9;j++){
      const t=(j+.5)/9
      const v=-34.48+t*(y+.12+34.48)
      shaft(445,[x-.083,v,z+.031],[x+.083,v,z+.031],.018)
    }
    // A real rolled flat follows the diagonal support, curling back
    // under the beam. Leave sky between the pieces of its scroll.
    const curl=t=>{
      const theta=1.74*PI*t+.53,r=.357-.277*t
      return [x,-34.111+r*cos(theta),z-.43+r*sin(theta)]
    }
    for(let j=0;j<15;j++)shaft(447,curl(j/15),curl((j+1)/15),.025,6)
    shaft(447,curl(0),[x,-33.72,z-.04],.024,6)
    shaft(469,[x-.045,-34.31,z-.039],[x+.045,-34.31,z-.039],.057,6)
  }
  box(450,pier-.476,pier+.476,bracket-.18,bracket+.188,z-.083,z+.087)
  turning(445,pier,bracket,z,[[.123,.091],[.13,.118],[.087,.157],[.045,.261],[.056,.275],[.015,.343]],12)

  // Starting at the third springing and ending at the mail platform.
  // The access walk reaches the moving beam above the pendants. It
  // turns the otherwise unbroken upper brickwork into real depth.
  const y0=-34.93,y1=-33.467,top=23.726
  for(let i=2;i<12;i++){
    const {a,b}=arches[i]
    for(let j=0;j<6;j++){
      const v=y0+j*(y1-y0)/6
      box(j%3?452:480,a+.009,b-.009,v,v+.228,top-.048,top)
    }
    for(const y of [y0+.5,y1-.13]){
      box(447,a,b,y-.029,y+.029,top-.291,top-.047)
      box(469,a,b,y-.087,y+.087,top-.302,top-.265)
      box(446,a,b,y-.093,y+.093,top-.086,top-.047)
    }
    for(let j=0;j<6;j++){
      const x=a+(b-a)*j/6
      shaft(447,[x,y1,top-.253],[x,y1,top+.946],.022)
      turning(445,x,y1,top,[[.023,.876],[.046,.887],[.048,.917],[.021,.955]],7)
      if(j%2===0)shaft(447,[x,y0+.36,top-.64],[x,y1,top-.216],.038)
      if(!j||j===3){
        box(469,x-.074,x+.074,-34.61,y1+.073,top-.373,top-.294)
        shaft(479,[x,-34.46,top-1.29],[x,y1,top-.323],.045)
      }
    }
    for(const d of [.454,.924])shaft(d<.6?447:445,[a,y1,top+d],[b,y1,top+d],.022)
    if(i===2||i===11){
      const x=i===2?a:b
      for(const d of [.454,.924])shaft(447,[x,y1,top+d],[x,y0+.32,top+d],.021)
    }
  }
  // Cast drain collars and swan-neck outlets are mounted directly
  // against the brick. Keep the lower pipes out of the eastern siding.
  for(const i of [2,4,6,8,10,12]){
    const x=arches[i].a+.153,y=-34.385
    const foot=i<9?12.495:16.768
    box(487,x-.21,x+.21,-34.55,-34.09,25.831,26.337)
    box(445,x-.242,x+.242,-34.58,-34.064,26.194,26.261)
    const profile=[[.097,foot],[.097,25.642],[.133,25.745],[.18,25.813],[.183,25.856]]
    turning(447,x,y,0,profile,10)
    for(let z=foot+.527;z<25.6;z+=2.112){
      turning(469,x,y,z,[[.098,-.113],[.131,-.074],[.129,.049],[.14,.067],[.141,.108],[.094,.124]],10)
      box(446,x-.18,x+.18,-34.555,-34.361,z-.018,z+.038)
    }
  }
  return faces.concat(runningBoard())
}

export const clockIron=()=>furniture('east.gallery',gallery())
