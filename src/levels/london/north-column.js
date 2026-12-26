// A water crane stood clear of the coaches. The swivel is parked along
// the narrow platform. Its iron pipe can cover the tank on either road.
import {shedPoint} from './north-light.js'
import {quadList} from './north-wall.js'

const {PI,sin,cos}=Math
const black=469,iron=478,paint=447,oil=464,copper=487,edge=486,red=488
const ivory=467,gun=245,bronze=445,canvas=617,worn=475
const column=(x,y,z)=>shedPoint(193.978+x,-30.719+y,13.3426+z)
const parked=(x,y,z)=>column(-x,-y,z)

// Bend an actual bore in the vertical plane, with discrete cast courses.
// Orient each section by the tangent at its own centre.
function bentPipe({quad},profile,count=14){
  const radial=Array.from({length:count},(_,i)=>[cos(2*PI*i/count),sin(2*PI*i/count)])
  const rings=profile.map(([x,y,z,angle,r])=>radial.map(([u,v])=>
    [x+r*u*cos(angle),y+r*v,z-r*u*sin(angle)]))
  for(let i=1;i<rings.length;i++)for(let j=0;j<count;j++){
    const k=(j+1)%count,lo=rings[i-1],hi=rings[i]
    quad(profile[i][5],lo[j],lo[k],hi[k],hi[j])
  }
}

function stopCock({shaft,turning}){
  // A red handwheel set above the frost jacket. Angle the spokes
  // under its rim and leave each curved opening clear.
  const cx=.186,h=1.13,y=.204,r=.169
  const point=(t,d,b)=>[cx+cos(t)*d,b,h+sin(t)*d]
  shaft(black,[.106,0,h],[cx,0,h],.078,10)
  shaft(gun,[cx,0,h],[cx,y-.033,h],.057,10)
  shaft(bronze,[cx,y-.062,h],[cx,y+.012,h],.032,8)
  for(let j=0;j<20;j++){
    const a=2*PI*j/20,b=2*PI*(j+1)/20
    shaft(j===8||j===14?worn:red,point(a,r,y),point(b,r,y),.016,5)
    if(j%4===0)shaft(red,point(a,.026,y-.035),point(b,r,y),.012,5)
  }
  // Drip pipe under the stuffing box, clamped back to the pedestal.
  turning(copper,cx,0,0,[[.021,.213],[.021,.987],[.041,1.007],[.041,1.088]],7)
  for(const z of [.467,.826])shaft(iron,[.132,0,z],[.217,0,z],.013)
}

function stand(q){
  const {turning,shaft,box}=q
  // Eight foundation bolts, four fluted straps and two bolted
  // flanges separate the pressure pipe from its iron frost jacket.
  turning(iron,0,0,0,[[.252,0],[.252,.046],[.242,.059],[.197,.06],[.181,.082],
    [.178,.168],[.158,.222],[.158,.976],[.177,1.002],[.177,1.059],[.157,1.082]],16)
  turning(paint,0,0,0,[[.151,1.01],[.147,1.84],[.135,1.998],[.124,2.003],[.124,3.29]],16)
  for(let i=0;i<8;i++){
    const u=cos(i*PI/4),v=sin(i*PI/4)
    turning(iron,.218*u,.218*v,.046,[[.019,.0],[.023,.016],[.021,.049],[.006,.051]],6)
    shaft(i%2?paint:iron,[.154*u,.154*v,.212],[.154*u,.154*v,.99],.017,5)
  }
  for(const [z,r] of [[.135,.179],[.887,.158],[1.68,.147],[2.091,.124],[2.849,.124],[3.19,.124]]){
    turning(z>2.?oil:gun,0,0,z,[[r,-.032],[r+.031,-.016],[r+.031,.041],[r,.054]],14)
    if(z>1.2)turning(bronze,0,0,z,[[r+.032,-.004],[r+.032,.016]],14)
  }
  // Whitewashed clearance stripe. Leave the top edge dark under a lip.
  turning(ivory,0,0,0,[[.128,2.517],[.128,2.786]],16)
  turning(worn,0,0,0,[[.129,2.745],[.129,2.772]],16)
  // The cold weather drain and the chain keeper.
  box(black,-.216,-.109,-.046,.041,1.247,1.437)
  shaft(bronze,[-.233,-.055,1.3],[-.233,.057,1.3],.027)
  stopCock(q)
}

function neck(q){
  const {shaft,turning,box}=q
  const outer=3.288,top=3.789,base=top-.46,elbow=outer-.345
  const post=[[0,0,base-.117,0,.122,gun],[0,0,base,0,.122,gun]]
  for(let i=1;i<=7;i++){
    const t=PI*i/14
    post.push([.46*(1-cos(t)),0,base+.46*sin(t),t,.122-(i/7)*.022,paint])
  }
  for(const [x,r,id] of [[.641,.1,paint],[.656,.145,gun],[.714,.145,oil],[.731,.101,gun],
    [1.824,.099,paint],[1.839,.136,gun],[1.87,.136,bronze],[1.897,.101,oil],
    [2.657,.1,paint],[2.666,.122,gun],[2.713,.122,iron],[2.727,.1,copper],[elbow,.1,paint]]){
    post.push([x,0,top,PI/2,r,id])
  }
  for(let i=1;i<=6;i++){
    const t=i*PI/12
    post.push([elbow+.345*sin(t),0,top-.345*(1-cos(t)),PI/2+t,.1,paint])
  }
  for(const [z,r,id] of [[3.386,.1,paint],[3.367,.143,gun],[3.307,.143,oil],[3.288,.116,bronze]])
    post.push([outer,0,z,PI,r,id])
  bentPipe(q,post)
  // Paired wrought-iron struts take the downward load at the spout.
  for(const s of [-1,1]){
    const y=s*.085
    shaft(iron,[.112,y,2.166],[2.696,y,3.74],.03,7)
    shaft(gun,[.428,y,3.718],[1.323,y,2.905],.019)
    shaft(gun,[1.852,y,3.747],[1.855,y,3.182],.021)
    box(oil,2.608,2.719,y-.037,y+.037,3.635,3.747)
    for(const [x,z] of [[2.67,3.688],[1.329,2.915],[.449,3.723]])
      shaft(bronze,[x,y,z],[x,y+.041*s,z],.026)
  }
  // A leather delivery bag, secured to its nozzle with two metal bands.
  // Its tilted mouth and dark return are both open geometry.
  const hose=[]
  for(const [x,z,a,r,m] of [[0,3.31,.0,.115,canvas],[0,3.17,.0,.117,canvas],
    [.018,2.987,.135,.121,canvas],[.043,2.774,.143,.111,canvas],
    [.068,2.632,.095,.122,canvas],[.07,2.461,-.066,.125,canvas],
    [.044,2.207,-.153,.114,canvas],[.011,2.018,-.17,.11,canvas],
    [-.017,1.879,-.172,.124,oil],[-.018,1.865,-.172,.106,copper],
    [-.002,1.964,-.172,.102,black],[.042,2.162,-.145,.099,black]]){
    hose.push([outer+x,0,z,PI-a,r,m])
  }
  bentPipe(q,hose,12)
  for(const z of [3.149,3.218])turning(bronze,outer,0,z,[[.118,0],[.125,.008],[.125,.03],[.119,.035]],12)
  // The valve pull follows its pulley, with a short tether to the bag.
  shaft(black,[.076,.127,1.524],[1.853,.131,3.599],.011)
  shaft(black,[1.853,.131,3.599],[outer,.113,2.226],.009)
  shaft(edge,[1.853,.057,3.61],[1.853,.151,3.61],.037,8)
}
export function waterColumn(){
  const q=quadList(column),spout=quadList(parked)
  stand(q)
  neck(spout)
  return q.faces.concat(spout.faces)
}
