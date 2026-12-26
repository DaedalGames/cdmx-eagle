import {register} from './register.js'
const type=register('north-lettering')
// The letters come from the painted name below the booking clock. Here
// the same outline is on a dark enamelled plate above the engine stop,
// kept clear of the windows by two stays off the inspection gallery.

import {quadList} from './north-wall.js'
import {arches,shedPoint} from './north-light.js'

const {sin,cos,PI}=Math

const angle=.183,ca=cos(angle),sa=sin(angle)
const mid=arches[7].a,depth=-32.484,level=18.846
const base=(x,y,z)=>[mid+ca*x-sa*y,depth+sa*x+ca*y,level+z]
const place=(x,y,z)=>shedPoint(...base(x,y,z))

// A bronze head and a shallow washer. The gilt wears through
// first at its projecting edge.
function boss(fit,x,z){
  const {quad,triangle}=fit
  const p=(j,r,y)=>[x+r*cos(j*PI/5),y,z+r*sin(j*PI/5)]
  for(let j=0;j<10;j++){
    quad(446,p(j+1,.058,.053),p(j,.058,.053),p(j,.049,.063),p(j+1,.049,.063))
    quad(j===3?445:466,p(j+1,.049,.063),p(j,.049,.063),p(j,.028,.064),p(j+1,.028,.064))
    triangle(445,p(j+1,.028,.064),p(j,.028,.064),[x,.089,z])
  }
}
function holly(fit,x,hand){
  const {shaft,triangle,quad}=fit
  // One thin bind of holly around each iron, with paired folded
  // leaves. Alternate their ribs so that only a few catch a glint.
  const seed=[x,.047,.433]
  for(const side of [-1,1]){
    const s=hand*side
    const twig=t=>[x+s*.337*t,.051+.057*t,.431+(.309+.103*side)*t-.118*t*t]
    shaft(452,seed,twig(.5),.012,4)
    shaft(452,twig(.5),twig(1),.008,4)
    for(let j=0;j<7;j++){
      const t=(j+.51)/7,dir=j%2?-1:1
      const [a,b,c]=twig(t)
      const th=.43+.67*dir+.21*sin(j*123+x),u=s*cos(th),w=sin(th)
      const len=.144+.037*sin(27*t+x)
      const pt=(r,q,d)=>[a+len*r*u-q*s*w,b+d+len*r*(.13+.21*sin(j)),c+len*r*w+q*cos(th)]
      const id=297+((3*j+7+s)%7)
      const root=pt(0,0,0),rib=pt(.47,0,.026),tip=pt(1,0,0)
      for(const sign of [-1,1]){
        const low=pt(.27,sign*.029,.005),tooth=pt(.44,sign*.025,.007),high=pt(.57,sign*.041,.001)
        const flip=s*sign<0
        triangle(id,root,low,rib,flip)
        triangle(id,low,tooth,rib,flip)
        triangle(id,tooth,high,rib,flip)
        triangle(id,high,tip,rib,flip)
      }
    }
  }
  for(let j=0;j<7;j++){
    const a=x+.056*cos(5*j),b=.091+.022*sin(2*j),c=.47+.042*sin(5*j)
    const ring=i=>[a+.022*cos(i*PI/2),b,c+.022*sin(i*PI/2)]
    for(let i=0;i<4;i++){
      triangle(304,ring(i+1),ring(i),[a,b+.023,c])
      triangle(304,ring(i),ring(i+1),[a,b-.022,c])
    }
  }
  // Faded cloth tied at the knot. Unequal tails fall down both
  // sides of the strap, above the face of the lettering.
  for(const side of [-1,1]){
    const knot=(r,h,d=.0)=>[x+hand*side*r,.129+d,.447+h]
    const ribbon=(a,b,c,d)=>quad(646,knot(...a),knot(...b),knot(...c),knot(...d),side*hand>0)
    ribbon([0,-.024],[.178,.02,.038],[.163,.113,.011],[0,.026])
    ribbon([.178,.02,.038],[.167,.026,-.036],[.152,.118,-.032],[.163,.113,.011])
    ribbon([.167,.026,-.036],[0,-.024,-.016],[0,.017,-.031],[.152,.118,-.032])
    const l=side===1?.218:.173
    ribbon([0,-.018],[.102,-l,.013],[.152,-l+.027,.031],[.056,-.003])
  }
}
export function runningBoard(){
  const fit=quadList(place),suspension=quadList()
  const {faces,triangle,shaft,box}=fit
  const u=2.664
  box(452,-u,u,-.074,.028,-.347,.347)
  box(249,-2.626,2.626,.027,.051,-.312,.312)
  // The top flashing stands proud of the face and throws a fine shadow.
  box(447,-u-.045,u+.045,-.088,.079,.305,.372)
  box(486,-u-.068,u+.064,-.101,.101,.368,.385)
  box(446,-u-.029,u+.027,-.084,.092,-.369,-.307)
  for(const side of [-1,1]){
    const end=side*2.641,x=side*2.154
    box(447,end-.046,end+.046,-.088,.081,-.364,.373)
    box(466,side*2.548-.008,side*2.548+.008,.053,.062,-.267,.267)
    for(const z of [-.265,.265]){
      const id=z>0?466:445
      const x0=side>0?0:-2.55
      box(id,x0,x0+2.55,.052,.062,z-.007,z+.007)
      shaft(466,[side*2.466,.055,z],[side*2.546,.055,.692*z],.009,5)
    }
    boss(fit,side*2.431,0)
    // A creosoted backing, strap with nuts and forks, iron drop rod,
    // diagonal sway stay and a cantilever on the gallery's two joists.
    box(446,x-.047,x+.047,-.111,-.069,-.354,.617)
    box(445,x-.055,x+.055,-.105,.071,.411,.462)
    const [a,b]=base(x,-.087,0),top=23.456
    const iron=suspension
    iron.box(447,a-.05,a+.05,-34.573,b+.147,top-.079,top+.047)
    iron.box(446,a-.072,a+.072,-34.622,b+.166,top-.113,top-.071)
    iron.shaft(469,[a,-34.469,top-.085],[a,b,top-.831],.037)
    iron.shaft(469,[a,b,level+.463],[a,b,top-.042],.026,7)
    for(const z of [level+.486,level+.907,top-.882,top-.191])
      iron.turning(445,a,b,z,[[.027,0],[.046,.017],[.045,.085],[.027,.103]],7)
    iron.shaft(447,[mid+side*.184,-34.488,level-.042],base(x,-.078,-.25),.03)
    holly(fit,x,side)
  }
  suspension.box(446,mid-.241,mid+.241,-34.624,-34.448,level-.121,level+.037)
  const scale=type.scale*.893
  const letter=type.uv.map(([x,z])=>[x*scale,.055,z*scale])
  const {order}=type
  for(let j=0;j<order.length;j+=3)
    triangle(470,letter[order[j]],letter[order[j+1]],letter[order[j+2]])
  return faces.concat(suspension.faces)
}
