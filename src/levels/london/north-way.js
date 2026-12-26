// Three straight roads through the opening between platforms 5 and 6.
// Each road has its own sleeper phase in the tilted survey. The crown
// is 161 mm above the timber. Leave the inner flange path open.
import {quadList} from './north-wall.js'
import {shedPoint} from './north-light.js'

export const roads=[
  {line:3,first:154.21482,mid:-15.37859},
  {line:4,first:154.82174,mid:-11.94226},
  {line:5,first:154.52980,mid:-8.50793}
]
const pitch=.841,tie=12.3546,half=.753,step=6,spans=18
const sides=[-1,1]
const dark=469,strap=494,rail=446,rust=479,shoulder=502,oak=473,wood=465

// The two jaws share a cast base, with a deeper lip on the field side
// for the replaceable oak key. The outer web overhangs the foot casting.
function chair({quad,triangle},x,y,field,seed){
  for(const side of sides){
    const outer=side===field,flip=side<0
    const p=(u,v,h)=>[x+u,y+side*v,tie+h]
    const toe=outer?.054:.037,head=outer?.088:.071
    const base=outer?.211:.171
    const ramp=[
      [toe,head],[toe+.026,head],[toe+.085,.021],[base-.018,.021],[base,.006]
    ]
    const w=.088
    for(let i=1;i<ramp.length;i++){
      const [l,a]=ramp[i-1],[r,b]=ramp[i]
      quad(i===1?shoulder:i===2?rail:strap,p(-w,l,a),p(w,l,a),p(w,r,b),p(-w,r,b),flip)
      // The two exposed casting faces taper into the foot.
      for(const s of sides){
        const u=w*s
        quad(dark,p(u,l,-.001),p(u,r,-.001),p(u,r,b),p(u,l,a),side!==s)
      }
    }
    quad(dark,p(-w,base,.006),p(w,base,.006),p(w,base,-.001),p(-w,base,-.001),flip)
    if(!outer)continue
    const ahead=seed%2?1:-1
    const u=(a,b,h)=>p(a*ahead,b,h)
    const dye=seed%3?oak:wood
    quad(dye,u(-.119,.024,.076),u(.14,.024,.09),u(.14,toe,.09),u(-.119,toe,.076),field!==ahead)
    for(const sign of sides){
      const a=sign<0?-.119:.14,h=sign<0?.076:.09
      quad(dye,u(a,.024,.034),u(a,toe,.034),u(a,toe,h),u(a,.024,h),field*sign!==ahead)
    }
    // Square-headed chair screw catching the high rake of the bay lamps.
    const cap=p(0,.164,.047),r=.023
    const rim=[p(-r,.164-r,.021),p(r,.164-r,.021),p(r,.164+r,.021),p(-r,.164+r,.021)]
    for(let i=0;i<4;i++)triangle(seed%6?shoulder:rust,rim[i],rim[(i+1)%4],cap,flip)
  }
}

// Place six sleeper pitches per section. Every road retains its own
// measured offset. Shadow, rain and camera passes use the same instances.
export function trackBed(){
  const q=quadList()
  for(const {line,first,mid} of roads)for(let i=0;i<step;i++)for(const side of sides){
    const x=first+i*pitch,y=mid+side*half
    chair(q,x,y,side,line*37+i*7+side)
  }
  return {name:'bay.chairs',faces:q.faces,instances:placements()}
}

function placements(){
  const origin=shedPoint(0,0,0)
  return Array.from({length:spans},(_,i)=>{
    const [x,,z]=shedPoint(step*i*pitch,0,0)
    return [1,0,0,x-origin[0],0,1,0,0,0,0,1,z-origin[2]]
  })
}

const ash=12.2926
const channel=(roads[0].mid+roads[1].mid)*.5
const conduit=(roads[1].mid+roads[2].mid)*.5
const start=roads[0].first-pitch*.5
// A covered way carries the water from the valley between the roofs.
// The coping falls to a wet iron invert below the inspection gratings.
function gully({quad,box},x,y){
  const a=ash,w=pitch
  quad(464,[x,y-.117,a+.012],[x+step*w,y-.117,a+.012],[x+step*w,y+.117,a+.012],[x,y+.117,a+.012])
  for(const d of sides)for(let i=0;i<step;i++){
    const left=x+i*w+.005,right=left+w-.01
    const grade=.082+Math.sin(i*1.327+d)*.007
    const p=(u,t,z)=>[u,y+d*t,a+z]
    const cross=[[.111,-.003],[.111,grade-.018],[.132,grade],[.179,grade-.004],[.205,grade-.03],[.205,-.003]]
    for(let j=1;j<cross.length;j++){
      const lo=cross[j-1],hi=cross[j]
      const stone=(i+2*d)%3===0?481:443
      quad(j===1?481:stone,p(left,...lo),p(right,...lo),p(right,...hi),p(left,...hi),d<0)
    }
  }
  // A short cast cover breaks the run at each transverse valley.
  box(275,x+.082,x+.583,y-.214,y+.214,a+.061,a+.098)
  for(const z of [-.131,0,.131])box(494,x+.094,x+.574,y+z-.012,y+z+.012,a+.098,a+.109)
  for(const i of [1,4]){
    const left=x+w*i+.108,run=.622
    for(const v of [-.091,.091])box(275,left,left+run,y+v-.017,y+v+.017,a+.017,a+.076)
    for(let j=0;j<10;j++){
      const b=left+.065*j
      box(j%4===0?shoulder:275,b,b+.037,y-.11,y+.11,a+.052,a+.081)
    }
  }
}
// The six-foot rodding run. Both rods sit in a pair of low rollers
// after every other sleeper, with the crank link at the joint.
function linkage({box,shaft},x,y){
  const a=ash,bronze=446
  for(const d of sides){
    const v=y+d*.062
    const z=a+.132
    shaft(d>0?486:bronze,[x,v,z],[x+pitch*step,v,z],.021,8)
    const u=x+pitch*(3+d*1.38)
    box(strap,u-.148,u+.148,v-.032,v+.032,z-.027,z+.022)
    for(const b of sides)box(dark,u+b*.111-.019,u+b*.111+.019,v-.036,v+.036,z-.03,z+.035)
  }
  for(let i=0;i<step;i+=2){
    const u=x+(i+.51)*pitch
    box(473,u-.1,u+.1,y-.272,y+.272,a-.008,a+.049)
    box(rail,u-.077,u+.077,y-.21,y+.21,a+.046,a+.074)
    for(const d of sides){
      const v=y+.14*d
      box(shoulder,u-.045,u+.045,v-.018,v+.018,a+.066,a+.193)
    }
    for(const h of [.091,.175])shaft(486,[u,y-.156,a+h],[u,y+.156,a+h],.019,6)
  }
}
// The timber lies in 62 mm of exposed cinders. Angular clasts catch
// a scatter of light at sleeper ends and beside the flanges.
function clinker({triangle},{line,first,mid}){
  let state=1997*line+2
  const pick=()=>((state=(Math.imul(1664525,state)+1013904223)>>>0)/4294967296)
  const stone=()=>pick()<.18?481:pick()<.15?462:449
  for(let i=0;i<step;i++){
    const x=first+(i+.5)*pitch
    let earlier
    for(let j=0;j<=9;j++){
      const end=j===0||j===9
      const band=[-.295,-.093,.093,.295].map((u,k)=>{
        const y=(j-4.5)*.306
        return [x+u+(k===1||k===2?(pick()-.5)*.102:0),
          mid+y+(pick()-.5)*.095,ash+(end?-.005:.006+pick()*.045)]
      })
      if(earlier)for(let k=0;k<3;k++){
        const a=earlier[k],b=earlier[k+1],c=band[k+1],d=band[k]
        if(pick()<.5){triangle(stone(),a,b,c);triangle(stone(),c,d,a)}
        else{triangle(stone(),a,b,d);triangle(stone(),d,b,c)}
      }
      earlier=band
    }
    for(let j=0;j<5;j++){
      const u=x+(pick()-.5)*.338,v=mid+(pick()-.5)*2.48
      const angle=pick()*6.28,r=.042+pick()*.049
      const near=Math.abs(Math.abs(v-mid)-half)<.144
      const top=[u+.024*(pick()-.5),v+.016*(pick()-.5),ash+.041+pick()*(near?.009:.046)]
      const dye=pick()<.18?443:pick()<.38?33:481
      const rim=Array.from({length:5},(_,k)=>{
        const a=angle+k*1.256637
        return [u+r*Math.cos(a),v+r*1.25*Math.sin(a),ash-.003]
      })
      for(let k=0;k<5;k++)triangle(dye,rim[k],rim[(k+1)%5],top)
    }
  }
}
export function serviceBed(){
  const q=quadList()
  gully(q,start,channel)
  linkage(q,start,conduit)
  for(const road of roads)clinker(q,road)
  return {name:'bay.clinker',faces:q.faces,instances:placements()}
}

// Under the ends of the run, the water and rods turn down below the
// viaduct. A flanged cast cover closes each well.
export function accessCovers(){
  const {faces,box}=quadList()
  for(const x of [start,start+pitch*step*spans])for(const y of [channel,conduit]){
    const top=ash+(y===channel?.125:.199)
    box(dark,x-.165,x+.165,y-.209,y+.209,ash-.013,top-.031)
    box(rail,x-.192,x+.192,y-.222,y+.222,top-.031,top)
    for(const s of sides)box(shoulder,x-.158,x+.158,y+s*.146-.014,y+s*.146+.014,top,top+.009)
  }
  return {name:'bay.hatches',faces}
}
