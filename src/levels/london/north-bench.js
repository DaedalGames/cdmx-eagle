// Three oak seat bases survive on the fourth island. Fit each block in
// place, including the missing 18 mm bed under the two cast standards.
import {quadList} from './north-wall.js'
import {shedPoint} from './north-light.js'

const {PI,sin,cos,hypot}=Math
const oak=480,wear=493,claret=450,primer=476,iron=469,alloy=245,bronze=445
const both=[-1,1]

// Cross section of a worn board. The cambers are cut in the wood. The
// two end-grain caps are solid, including the narrow bevel at each edge.
function moulding({quad},wood,u,z,w,h,lean=0){
  const a=.806,b=.5*w,c=.5*h,r=.007
  const outline=[[r-b,-c],[b-r,-c],[b,r-c],[b,c-r],[b-r,c],[r-b,c],[-b,c-r],[-b,r-c]]
  const [lo,hi]=both.map(sign=>outline.map(([y,k])=>[sign*a,u+y-k*lean,z+k+y*lean]))
  for(let i=0;i<8;i++){
    const j=(i+1)%8
    quad(i===3?wear:wood,lo[i],lo[j],hi[j],hi[i])
  }
  for(let i=0;i<3;i++){
    quad(wood,hi[i],hi[i+1],hi[6-i],hi[7-i])
    quad(wood,lo[i],lo[i+1],lo[6-i],lo[7-i],true)
  }
}

// Sweep a flat cast ribbon over the rolled arm. Shared sections stop
// bright pinholes appearing between the bends during a close pass.
function arm({quad,shaft},x,s){
  const line=[[.141,.504],[.197,.557],[.217,.606],[.211,.651],
    [.182,.689],[.14,.708],[.083,.703],[.016,.684],
    [-.056,.67],[-.134,.669],[-.208,.687],[-.264,.719]]
  const bands=line.map(([y,z],i)=>{
    const [a,b]=line[Math.max(0,i-1)],[c,d]=line[Math.min(line.length-1,i+1)]
    const len=hypot(c-a,d-b)
    const r=.0125/len
    return [[1,1],[-1,1],[-1,-1],[1,-1]].map(([j,k])=>[x+.021*j,y+r*k*(d-b),z-r*k*(c-a)])
  })
  for(let i=1;i<bands.length;i++)for(let j=0;j<4;j++){
    const k=(j+1)%4,a=bands[i-1],b=bands[i]
    quad(j===0&&i>3&&i<9?primer:alloy,a[j],a[k],b[k],b[j])
  }
  // The volute ties the lip back to the upright. Leave its centre open.
  const centre=.124,height=.619
  const point=(i,r)=>[x,centre+cos(i*PI/6)*r,height+sin(i*PI/6)*r]
  for(let j=0;j<12;j++)shaft(iron,point(j,.085),point(j+1,.085),.01,5)
  shaft(iron,[x,.005,.51],point(4,.084),.012)
  shaft(iron,point(4,.084),point(10,.084),.012)
  shaft(bronze,[x-.021*s,centre,height],[x+.026*s,centre,height],.026,8)
  shaft(alloy,[x-.029*s,centre,height],[x+.033*s,centre,height],.011,6)
}

function casting(q,s,back){
  const {box,shaft,turning}=q
  const x=.637*s
  // A shoe clamped to the pavement and a pair of cast anchor lugs.
  box(iron,x-.085,x+.085,-.233,.233,0,.041)
  for(const side of both){
    const y=side*.172
    const u=x+s*.092
    box(claret,u-.043,u+.043,y-.038,y+.038,0,.023)
    turning(alloy,u,y,.023,[[.018,0],[.018,.014],[.003,.018]],6)
  }
  box(iron,x-.08,x+.08,-.231,.224,.342,.385)
  box(alloy,x-.033,x+.033,.199,.228,.034,.351)
  // Round-headed bolts pin a clamping strip down each end of the seat.
  for(const k of both){
    const v=k*.218
    box(iron,x-.027,x+.027,v-.016,v+.016,.501,.535)
    turning(bronze,x,v,.535,[[.011,0],[.011,.003],[.004,.008]],6)
  }
  if(!back){
    // At the luggage stop both sides stay open. Only a carrying handle
    // stands proud of the seat, so a heavy trunk can slide on and off.
    const shape=[[-.217,.526],[-.172,.579],[-.14,.589],[.14,.589],[.172,.579],[.217,.526]]
    for(let j=1;j<shape.length;j++){
      shaft(j===3?alloy:iron,[x,...shape[j-1]],[x,...shape[j]],.015)
    }
    return
  }
  // Rear standard and two countersunk bolts through the sloping boards.
  const rear=(z)=>-.264-(z-.685)*.18
  shaft(alloy,[x,rear(.327),.327],[x,rear(.775),.775],.032,7)
  for(const z of [.614,.744]){
    const y=rear(z)
    shaft(bronze,[x,y+.028,z],[x,y+.076,z],.017,8)
  }
  arm(q,x,s)
}

export const seats=[154.35938,173.38357,192.40777]
export function waitingSeat(u){
  const q=quadList((x,y,z)=>shedPoint(u+x,y-19.82094,z+13.3426))
  // Back boards have a clear air gap under each rail. Keep the top below
  // the sightline to the boiler while the train rolls into the terminus.
  const back=u!==seats.at(-1)
  if(back){
    moulding(q,oak,-.214,.614,.039,.076,.18)
    moulding(q,wear,-.237,.744,.039,.091,.18)
  }
  for(let j=0;j<5;j++)moulding(q,oak,.097*j-.194,.515,.091,.019)
  q.box(claret,-.806,.806,.244,.254,.396,.477)
  q.box(primer,-.806,.806,.251,.258,.463,.479)
  q.shaft(iron,[-.585,0,.157],[.585,0,.157],.021,7)
  for(const s of both)casting(q,s,back)
  return q.faces
}
