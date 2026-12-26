// The Christmas post comes in by hand. Keep the carts in the clear
// central strip between the two walking lanes. Along the east wall
// parcels wait under the notices on the bay platform.
import {furniture,quadList} from './north-wall.js'
import {shedPoint} from './north-light.js'
import {waterColumn} from './north-column.js'
import {trackBed,serviceBed,accessCovers} from './north-way.js'
import {seats,waitingSeat} from './north-bench.js'

const {cos,sin,PI}=Math
const floor=13.3426
const brass=495,leather=617,saddle=506,iron=469,bronze=445
const crimson=440,madder=442,amber=441,willow=366,cream=470
const signs=[-1,1]

// Pressed shoulder, flat lid and clipped corners. The three cap panels
// have the same winding as the sides when seen from outside.
function casework({quad},mid,a,b,r,levels){
  const rim=([z,d])=>{
    const u=a+d,v=b+d
    return [[r-u,-v,z],[u-r,-v,z],[u,r-v,z],[u,v-r,z],
            [u-r,v,z],[r-u,v,z],[-u,v-r,z],[-u,r-v,z]]
  }
  const skins=levels.map(rim)
  for(let i=1;i<skins.length;i++)for(let j=0;j<8;j++){
    const k=(j+1)%8,l=skins[i-1],h=skins[i]
    quad(levels[i][2]??mid,l[j],l[k],h[k],h[j])
  }
  for(const flip of [false,true]){
    const p=flip?skins[0]:skins.at(-1)
    for(let j=0;j<3;j++)quad(mid,p[j],p[j+1],p[6-j],p[7-j],flip)
  }
}

// Iron tyre and separate felloes, axle bearing, pinned hub and a dished
// set of oak spokes. All radii are in metres.
function wheel({quad,shaft},side,paint){
  const x=.219,z=.32,y=side*.404
  const corner=(a,r,b)=>[x+r*sin(a),y+b,z+r*cos(a)]
  const lathe=(n,profile)=>{
    for(let j=1;j<profile.length;j++)for(let k=0;k<n;k++){
      const a=2*PI*k/n,b=2*PI*(k+1)/n
      const [r,h]=profile[j-1],[s,v,m]=profile[j]
      quad(m,corner(a,r,h),corner(b,r,h),corner(b,s,v),corner(a,s,v))
    }
  }
  lathe(20,[[.291,-.021],[.32,-.021,paint],[.32,.021,479],[.291,.021,paint],[.291,-.021,452]])
  lathe(10,[[.001,-.068],[.037,-.068,bronze],[.05,-.031,iron],[.05,.031,paint],[.037,.068,iron],[.001,.068,bronze]])
  for(let j=0;j<10;j++){
    const a=2*PI*j/10
    shaft(paint,corner(a,.041,side*.015),corner(a,.295,0),.014,4)
  }
}

function handcart(q,paint){
  const {box,shaft}=q
  shaft(iron,[.219,-.461,.32],[.219,.461,.32],.024,8)
  for(const side of signs){
    wheel(q,side,paint)
    const v=side*.269
    // Leaf spring, two wrought brackets and the rest behind the axle.
    box(paint,-.773,.735,v-.039,v+.039,.418,.488)
    box(iron,.123,.315,v-.052,v+.052,.305,.425)
    for(const x of [-.134,.567]){
      shaft(479,[.219,v,.354],[x,v,.407],.018,4)
      box(479,x-.026,x+.026,v-.047,v+.047,.382,.49)
    }
    shaft(iron,[-.622,v,.019],[-.539,v,.451],.027,6)
    shaft(479,[-.614,v,.068],[-.214,v,.441],.014,4)
    box(479,-.67,-.576,v-.024,v+.024,0,.035)
    // Mahogany grips on bent handles. Cast straps hold the backboard.
    shaft(iron,[-.685,v,.447],[-.934,v,.988],.029,6)
    shaft(452,[-.934,v,.985],[-1.208,v,1.013],.028,8)
    shaft(brass,[-.924,v,.984],[-.956,v,.988],.032,8)
    shaft(bronze,[-1.187,v,1.011],[-1.226,v,1.014],.03,8)
    box(iron,-.764,-.714,v-.032,v+.032,.517,1.066)
    box(paint,-.741,.741,side*.344-.012,side*.344+.012,.501,.596)
    box(bronze,-.742,.742,side*.344-.013,side*.344+.013,.582,.599)
    for(const x of [-.655,-.203,.21,.634]){
      shaft(445,[x,.354*side,.547],[x,.367*side,.547],.015,5)
    }
  }
  for(let k=0;k<5;k++)box(480,-.732,.725,-.33+k*.132,-.202+k*.132,.487,.541)
  for(let k=0;k<3;k++)box(paint,-.716,-.671,-.327,.327,.61+k*.157,.74+k*.157)
  box(452,.683,.74,-.333,.333,.446,.601)
  box(bronze,.697,.744,-.334,.334,.58,.605)
}

function valise(q,a,b,h,color,trim){
  const {box,quad,shaft}=q
  const z=h*.733,w=.016
  casework(q,color,a,b,.022,[[0,-.013],[.017,0],[z,0],[z+.009,-.006]])
  casework(q,color,a,b,.024,[[z+.006,.004],[z+.029,.004,trim],[h-.036,.003],[h-.009,-.015],[h,-.034]])
  for(const s of signs){
    const x=a*.666*s
    box(trim,x-w,x+w,-b+.026,b-.026,h-.008,h+.006)
    for(const d of signs){
      const p=(t,r,y)=>[x+t,d*(b+r),y]
      const lap=(y,v,r,l)=>quad(trim,p(-w,r,y),p(w,r,y),p(w,l,v),p(-w,l,v),d===1)
      lap(.007,h-.032,.004,.008)
      lap(h-.032,h+.006,.008,-.028)
      // Strap buckle and lid corners.
      box(brass,x-.024,x+.024,d*b-.012,d*b+.012,z-.034,z+.015)
      const u=s*(a-.036),v=d*(b-.029)
      box(bronze,u-.029,u+.029,v-.031,v+.031,h-.053,h-.008)
      box(trim,u-.031,u+.031,v-.031,v+.031,.004,.037)
    }
    const u=s*a
    for(const t of signs){
      const y=t*b*.328
      box(bronze,u-.013,u+.013,y-.026,y+.026,z-.068,z-.024)
      shaft(trim,[u,y,z-.044],[u+s*.045,y,z-.086],.012,4)
    }
    shaft(trim,[u+s*.045,-b*.341,z-.086],[u+s*.045,b*.341,z-.086],.015,6)
    box(brass,-.029,.029,s*b-.014,s*b+.014,z-.048,z+.022)
  }
}

// Brown paper folded under a crossed ribbon. A cream address label and
// a drop of red sealing wax stand a little proud of the top sheet.
function packet(q,a,b,h,color,tie){
  const {box,turning,quad}=q
  casework(q,color,a,b,.009,[[0,-.006],[.009,0],[h-.008,0],[h,-.007]])
  const w=Math.min(a,b)*.052
  box(tie,-w,w,-b-.002,b+.002,h-.004,h+.003)
  box(tie,-a-.002,a+.002,-w,w,h-.002,h+.004)
  for(const s of signs){
    box(tie,-w,w,b*s-.002,b*s+.002,0,h+.002)
    box(tie,a*s-.002,a*s+.002,-w,w,0,h+.002)
    const fold=(x,z)=>[x,(b+.0008)*s,z]
    for(const d of signs){
      const u=d*(a-.008),v=u*.53
      quad(color,fold(u,h-.009),fold(u,h*.11),fold(v,h*.447),fold(v,h*.55),d!==s)
    }
  }
  const z=h+.002
  quad(cream,[.17*a,.25*b,z],[.76*a,.16*b,z],[.8*a,.62*b,z],[.21*a,.71*b,z])
  turning(madder,.691*a,.248*b,z,[[.014,0],[.012,.004],[.001,.006]],6)
}

// Broad laths rise between the horizontal willow strips of a hamper.
// The bindings at the rim and two leather straps hold the lid.
function hamper(q,a,b,h){
  const {box,shaft}=q
  casework(q,364,a,b,.047,[[0,-.051],[.025,-.033],[h-.075,0],[h-.027,.002,493],[h,-.018]])
  for(let k=0;k<5;k++){
    const z=.025+(h-.11)*k/4
    const u=.031*(1.-k/4.)
    casework(q,548,a,b,.045,[[z,-u],[z+.012,.006-u],[z+.022,-u]])
  }
  for(const s of signs){
    for(let k=-3;k<=3;k++){
      const x=k*(a-.05)/3
      shaft(493,[x,s*(b-.031),.016],[x,s*(b+.003),h-.061],.008,4)
    }
    for(let k=-1;k<=1;k++){
      const y=k*(b-.054)
      shaft(493,[s*(a-.031),y,.025],[s*(a+.003),y,h-.044],.011,4)
    }
    const x=a*.49*s
    box(saddle,x-.017,x+.017,-b,b,h-.019,h+.006)
    for(const d of signs)shaft(saddle,[x,d*(b-.021),.02],[x,d*b,h-.004],.016,4)
  }
}

function hatbox(q,color,r,h){
  const {turning,shaft}=q
  turning(color,0,0,0,[[.001,0],[r,0],[r,h-.05],[r+.008,h-.05],[r+.008,h-.009],[r-.012,h],[.001,h]],16)
  for(const z of [.01,h-.041]){
    turning(saddle,0,0,z,[[r+.009,0],[r+.009,.018]],16)
  }
  for(const side of signs)shaft(leather,[0,r*side,h-.02],[0,r*.466*side,h+.055],.011)
  shaft(leather,[0,r*.466,h+.055],[0,-r*.466,h+.055],.013)
}

function plaid(q){
  const {quad,shaft}=q
  const rim=(x,r,a)=>[x,r*cos(a),.112+r*sin(a)]
  const collar=(m,x0,x1,r)=>{
    for(let j=0;j<12;j++){
      const a=PI*j/6,b=PI*(j+1)/6
      quad(m,rim(x0,r,a),rim(x0,r,b),rim(x1,r,b),rim(x1,r,a))
    }
  }
  collar(willow,-.252,.252,.112)
  for(const d of signs){
    const x=d*.252
    for(let j=0;j<12;j++){
      const a=PI*j/6,b=PI*(j+1)/6
      quad(190,rim(x,.003,a),rim(x,.112,a),rim(x,.112,b),rim(x,.003,b),d<0)
    }
    collar(crimson,x*.7-.023,x*.7+.023,.113)
    collar(cream,x*.41-.004,x*.41+.004,.114)
    collar(leather,x*.5-.014,x*.5+.014,.116)
  }
  for(const side of signs){
    const y=.084*side
    shaft(crimson,[-.25,y,.185],[.25,y,.185],.008,4)
  }
}

function load(paint,style,on){
  const at=on(0,0,0)
  handcart(at,paint)
  const z=.541
  switch(style){
    case 'Hastings':
      valise(on(-.333,0,z),.283,.268,.505,leather,saddle)
      hamper(on(.319,.006,z),.313,.311,.456)
      packet(on(-.331,.034,z+.511,.072),.234,.178,.167,548,madder)
      packet(on(.306,.052,z+.457,-.073),.26,.213,.298,365,amber)
      hatbox(on(.27,.007,z+.759),madder,.159,.223)
      break
    case 'Dover':
      valise(on(-.34,0,z),.284,.289,.524,506,496)
      valise(on(.342,0,z),.274,.26,.358,250,leather)
      plaid(on(-.325,.064,z+.525))
      packet(on(.303,.015,z+.365,-.14),.243,.187,.245,548,440)
      break
    case 'Paris':
      hamper(on(-.347,.012,z),.312,.294,.432)
      valise(on(.313,-.016,z),.302,.259,.588,505,leather)
      hatbox(on(.362,-.021,z+.594),364,.197,.229)
      packet(on(-.329,.016,z+.433,.046),.252,.235,.218,366,441)
      break
    case 'Ramsgate':
      hamper(on(.335,.014,z),.32,.295,.521)
      packet(on(-.329,-.12,z),.294,.169,.376,548,617)
      packet(on(-.343,.184,z),.293,.127,.376,364,617)
      packet(on(-.362,.023,z+.379,-.065),.245,.24,.204,442,441)
      plaid(on(.322,-.053,z+.521))
      break
    case 'Folkestone':
      valise(on(-.278,-.008,z),.337,.264,.44,250,617)
      plaid(on(-.266,.036,z+.441))
      break
    default:throw Error('Missing load '+style)
  }
}

// A separate set of cases stands beside the bench, low enough to leave
// its owner's line of sight clear over the passing locomotive.
function stack(on,style){
  if(style==='Family'){
    valise(on(.278,-.08,0),.338,.244,.422,saddle,leather)
    valise(on(-.38,.083,0,-.17),.198,.222,.573,447,saddle)
    packet(on(.311,-.064,.428,.11),.201,.152,.175,548,madder)
    hatbox(on(-.38,.059,.581),madder,.17,.242)
  }else if(style==='Porter'){
    hamper(on(-.226,.066,0,.096),.337,.322,.542)
    packet(on(.418,-.008,0,-.124),.239,.313,.418,548,617)
    packet(on(-.23,.032,.543,-.07),.241,.242,.232,364,madder)
  }else throw Error('Missing luggage '+style)
}

export const dispatches=[
  ['Down',[142.18,-19.61,-.056,'Folkestone',447],[156.8,-19.787,.189,'Family']],
  ['Express',[184.18,-19.785,PI+.087,'Dover',450],[194.75,-19.804,-.19,'Porter']],
  ['Mail',[207.49,-19.803,-.066,'Hastings',505],[215.7,-19.809,.27,'Family']],
  ['Arrival',[149.31,-30.697,.258,'Porter'],[156.14,-30.742,PI+.14,'Ramsgate',447]],
  ['Boat train',[172.82,-30.722,.245,'Family'],[182.18,-30.716,-.058,'Paris',450]]
]

export function dispatchesAt([name,...items]){
  const faces=[]
  for(const [u,v,heading,style,paint] of items){
    const c=cos(heading),s=sin(heading)
    const pieces=[]
    const part=(x,y,height,twist=0)=>{
      const a=cos(heading+twist),b=sin(heading+twist)
      const quads=quadList((i,j,k)=>shedPoint(
        u+c*x-s*y+a*i-b*j,v+s*x+c*y+b*i+a*j,floor+height+k))
      pieces.push(quads.faces)
      return quads
    }
    if(paint)load(paint,style,part)
    else stack(part,style)
    for(const piece of pieces)faces.push(...piece)
  }
  return {name:'post.'+name,faces}
}
// The physical stage and the player share the same platform inventory.
export function platformEquipment(){
  return [...dispatches.map(dispatchesAt),{name:'bay.water',faces:waterColumn()},
    {name:'island.seats',faces:seats.flatMap(waitingSeat)},trackBed(),serviceBed(),accessCovers()]
}
export function luggage(){
  return platformEquipment().map(({name,faces,instances})=>{
    const piece=furniture(name,faces)
    if(instances)piece.instances=instances
    return piece
  })
}
