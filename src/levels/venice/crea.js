// The Crea garden. The cadastral ring and use are from 1808. A vineyard
// in this neighbourhood is recorded in 1582. The alignment of the walk,
// trellises, spacing, species and plants are a reconstruction.
import {random} from '../../native/math.js'
const {cos,sin,abs,hypot,floor,PI}=Math
const court=1.153
// Local metres perpendicular and parallel to the bank. Positive u points
// onto the garden parcel. The gate is a coordinate on this bank, separate
// from the position (and height) of the bird.
const x0=-1184.5498,z0=-647.6739
const yaw=2.5607,C=cos(yaw),S=sin(yaw),lane=6.23
const world=(u,v)=>[x0+C*u-S*v,z0-S*u-C*v]
function local(x,z){return [C*(x-x0)-S*(z-z0),-S*(x-x0)-C*(z-z0)]}
function inside(rings,x,z){
  let odd=false
  for(const loop of rings)for(let i=0,j=loop.length-1;i<loop.length;j=i++){
    const [a,b]=loop[j],[c,d]=loop[i]
    if((z>b)!==(z>d)&&x<a+(c-a)*(z-b)/(d-b))odd=!odd
  }
  return odd
}
function plot(plan){
  if(plan.id!=='venice'||!plan.gardens)return
  // Resolve the plot by location and land use, without depending on its
  // order in a particular export. Preserve the plot's inner exclusions.
  return plan.gardens.find(([green,r])=>green&&inside(r,x0+C*8-S*32,z0-S*8-C*32))?.[1]
}
export function creaWalk(plan){
  const rings=plot(plan)
  if(!rings)return
  // The register has a small notch along the canal. Test both edges.
  for(let v=-1;v<107;v+=.5)for(const u of [lane-2.28,lane+2.28])
    if(!inside(rings,...world(u,v)))return
  const [x,z]=world(lane,.72)
  return ['The vine walk',x,2.834,z,yaw,0,21.1]
}
export function orchardTrees(plan){
  if(!creaWalk(plan))return plan.groves||[]
  const rings=plot(plan)
  // The first algorithm filled this kitchen garden with full-grown
  // woodland. Leave room for fruit trees, a path and cultivated rows.
  // Pass the very same crowns to the pilot, the camera and the renderer.
  return plan.groves.map(row=>{
    const [x,y,z,w,h,d,a,t,wind,tint]=row
    const [u,v]=local(x,z)
    if(u<2||u>27||v< -6||v>116||!inside(rings,x,z))return row
    const near=u<8.86
    const [X,Z]=near?world(9.84+.67*sin(v*1.023),v):[x,z]
    if(!inside(rings,X,Z))return row
    // Keep the older fruit trees at the gaps. Training the other rows
    // lower lets the afternoon sun reach the grapes as well as the path.
    // The geometry also determines the moving wind and contact profiles.
    const tall=(v>44&&v<52||v>72&&v<80||v>92&&v<101)&&u<12
    const young=u<18.8&&v<108&&!tall
    const species=young?(v<5||v>64&&v<89?1:5):tall?2:t
    const size=tall?.772:young?(near?.388:.417)+.063*sin(v):.568+.115*cos(v*.166)
    const spread=size*(young?.697:.902)
    return [X,y,Z,w*spread,h*size,d*spread,a,species,wind,tint]
  })
}
export function creaBeds(plan,plant,trees=orchardTrees(plan)){
  const rings=plot(plan)
  if(!rings)return 0
  const rand=random(23412),trunks=[]
  for(const [x,,z,w,h,d] of trees){
    const [u,v]=local(x,z)
    if(u<1||u>24||v< -16||v>126)continue
    trunks.push([u,v,.042*(w+d)+.034*h])
  }
  const near=(u,v)=>trunks.some(([a,b,r])=>abs(v-b)<r&&hypot(u-a,v-b)<r)
  let planted=0
  const used=new Set()
  function add(u,v,k,s,herb=false){
    if(abs(u-lane)<1.84&&v> -2&&v<105)return
    const x=x0+C*u-S*v,z=z0-S*u-C*v
    if(!inside(rings,x,z)||near(u,v))return
    const cell=floor(4*u)+4096*floor(4*v)
    if(used.has(cell))return
    used.add(cell)
    const kind=(herb?'orto':'edge')+k+floor(rand()*4)
    const h=s*(.783+.373*rand()),d=s*(.76+.446*rand())
    const colour=[0xffffee,0xf7edc9,0xedeab7,0xf4dfa8,0xede2c8,0xfbf4d2][floor(rand()*6)]
    plant('E/'+kind,x,court-(herb?.035:.008)*h,z,rand()*2*PI,s,h,d,colour,herb?63:44,27)
    planted++
  }
  // Tufts on the earth side of the cap. Let each long edge follow the
  // surveyed bend, including the splay by the cross canal.
  for(let i=0;i<rings[0].length;i++){
    const [u,v]=local(...rings[0][i])
    const [a,b]=local(...rings[0][(i+1)%rings[0].length])
    const length=hypot(a-u,b-v)
    if(length<.25||Math.min(a,u)>6||Math.min(b,v)>111||Math.max(b,v)< -9)continue
    for(let j=.1;j<length;j+=.158+rand()*.413){
      const x=u+(a-u)*j/length,z=v+(b-v)*j/length
      if(x>6||z< -9||z>111||sin(z*.39)+.64*sin(z*1.19)+rand()<-.392)continue
      const k=floor(rand()*3)
      for(let n=0;n<3;n++){
        add(x+.14+rand()**2*1.08,z+rand()*.613,k,.63+rand()*1.19)
      }
    }
  }
  // Less regular ground cover under the existing trees. Retain the
  // open areas so the streaks of sunlight between the crowns can read.
  for(const [u,v,r] of trunks){
    const k=floor(rand()*3)
    for(let n=0;n<29;n++){
      const a=rand()*PI*2,reach=r+.069+rand()**1.7*1.66
      add(u+cos(a)*reach,v+sin(a)*reach,k,.61+rand()*1.271)
    }
  }
  // Small beds inland with breaks between the rows. Use the existing
  // lagoon nursery, including the chard and onion leaf meshes.
  for(let v=-4;v<108;v+=9.2+rand()*5.36){
    const setback=8.73+rand()*2.7
    for(let j=0;j<3;j++){
      const k=floor(rand()*3),size=.439+rand()*.38
      for(let n=0;n<13;n++){
        if(rand()<.16)continue
        add(setback+j*.616+rand()*.098,v+n*.493+.134*rand(),k,size*(.76+.36*rand()),true)
      }
    }
  }
  return planted
}

// Every length below is in the same bank frame as the cadastral plot.
// One list of structural timbers serves both the GPU and swept contact.
// Bunches of fruit, shoots, rope turns and ground litter remain soft.
export function pergole(plan,ground,scene){
  if(!creaWalk(plan))return
  const randomValue=random(158223412),pick=a=>a[floor(randomValue()*a.length)]
  const gap=1.818,base=1.146
  function timber(u,b,v,w,h,d,tint,material,solid=false,far=115,a=yaw){
    const [x,z]=world(u,v),bottom=base+b
    if(solid){
      const o=ground.cover.block(x,bottom,z,w,h,d,a,'wall')
      if(b>1)o.lintel=true
      ground.add(o.x0,o.z0,o.x1,o.z1,bottom+h,null,false)
    }
    if(scene?.place)scene.place('E/unit',x,bottom+.5*h,z,a,w,h,d,tint,far,27,0,[material,0,0,0],26)
  }
  function cluster(u,h,v,dir,s,fruit=false){
    const [x,z]=world(u,v)
    const n=fruit?pick([1,4,7]):pick([0,2,3,5,6])
    const tint=pick([0xffefbb,0xfff6d1,0xfffaec,0xf0f4ca,0xffebb2,0xf1df94])
    scene?.place?.('E/grape'+n,x,base+h,z,yaw+dir,s,s,s,tint,fruit?33:65,27)
  }
  const wood=[0x6c4835,0x684a33,0x775337,0x7a5939,0x77563f,0x4c3929]
  const ties=[0xbd925a,0xab854b,0x9d744c]
  const post=(u,v,h,sign)=>{
    const w=.138+randomValue()*.022
    timber(u,0,v,.261,.294,.256,0xc5ae8e,104,true)
    timber(u,.294,v,w,h-.294,w,pick(wood),109,true)
    timber(u,h-.134,v,w+.073,.097,w+.073,pick(wood),75)
    for(let i=0;i<3;i++)timber(u,h-.305+i*.039,v,w+.03,.028,w+.03,pick(ties),91,false,36)
    // Tangled side shoots around the same support, with a fruiting arm
    // turned in over the path. Thick weathered stock remains on the post.
    timber(u-sign*.094,.064,v-.02,.056,h-.058,.083,0x51341b,75,false,59)
    for(let j=0;j<7;j++){
      const head=.424+j*(h-.568)/6
      if(j<3&&randomValue()<.51)continue
      cluster(u-sign*.086,head,v,randomValue()*2*PI,.48+randomValue()*.531,j>=3&&randomValue()<.13)
    }
  }
  // Short, separated runs let light reach the soil and leave frequent
  // exits over the water. All bars and uprights have individual faces.
  for(const [start,end,bays,height] of [[7.5,20,4,3.702],[34.6,43.5,3,3.563],[58.4,74.4,5,3.846],[86.2,93.2,2,3.632]]){
    const depth=end-start,step=depth/bays
    for(const sign of [-1,1]){
      const u=lane+sign*gap
      for(let n=0;n<=bays;n++)post(u,start+n*step,height,sign)
      timber(u,height,start+depth*.5,.14,.141,depth+.545,pick(wood),75,true)
      for(let j=0;j<depth/.47;j++)
        cluster(u,height+.146,start+j*.47,PI+randomValue()*.81-.405,.997+randomValue()*.438)
    }
    for(let j=0;j<=bays*3;j++){
      const v=start+j*step/3
      timber(lane,height+.141,v,gap*2+.669,.08,.105,pick(wood),75,true)
      const dense=j%3===0
      for(let n=0;n<(dense?10:6);n++){
        const u=lane+gap*(randomValue()*2-1)
        cluster(u,height+.185+randomValue()*.14,v,PI*(.34+.32*randomValue()+(u>lane?1:0)),
          .755+randomValue()*.684,n===0&&dense)
      }
    }
  }
  // Wicker and stave-built containers stand in clumps along the path.
  // Match the rounded maximum girth of the native cask models. Apply
  // the same transform to the greens on top as to the basket below.
  const gear=random(47023)
  for(const [sign,v0,count] of [[1,4.81,3],[-1,14.65,2],[1,22,4],[-1,30,2],[1,35.25,3],
    [1,47,2],[-1,54.7,4],[1,62.25,3],[-1,71.94,2],[1,83.5,3],[-1,88.19,2],[1,95,3]]){
    for(let i=0;i<count;i++){
      const v=v0+i*.835,u=lane+sign*(1.59+.144*gear()),[x,z]=world(u,v)
      const staves=i===0&&sign===1,k=.781+gear()*.245,h=staves?k:.412+gear()*.257
      const turn=gear()*PI*2,y=base+.011
      const o=ground.cover.post(x,y,z,.369*k,.982*h,'wall')
      ground.add(o.x0,o.z0,o.x1,o.z1,y+.982*h,null,false)
      scene?.place?.(staves?'E/cask':'E/tub',x,y,z,turn,k,h,k,0xfff2d6,92,27)
      if(!staves&&gear()<.834){
        const s=k*(.471+.206*gear())
        scene?.place?.('E/orto'+(i%2)+floor(gear()*4),x,y+.942*h,z,turn,s,s,s,0xf8edbf,46,27)
      }
    }
  }
  if(!scene?.place)return
  // Trampled earth between the stakes. The walk is only a few cm
  // proud of the surrounding turf. Keep the planting edge irregular.
  // Continuous dirt, not a mesh with street-width UVs. Only the
  // crumbling shoulders change width, so the centre has no seams.
  timber(lane,-.049,52,2.862,.066,106,0xa98b68,87,false,185)
  for(let i=0;i<53;i++){
    const v=2*i
    for(const sign of [-1,1]){
      const u=lane+sign*(1.57+.054*sin(v*.715))
      timber(u,-.048,v,.408+randomValue()*.093,.061,2.012,0x867454,87)
      for(let j=0;j<3;j++){
        const [x,z]=world(u+sign*(randomValue()*.5-.079),v-.85+j*.641)
        const s=.484+.76*randomValue()
        scene.place('E/edge'+floor(randomValue()*3)+floor(randomValue()*4),x,base+.009,z,randomValue()*PI*2,s,s,s,0xf5d8ac,36,27)
      }
      if(randomValue()<.41){
        const w=.123+.22*randomValue()
        timber(u,-.02,v,w,.056,w*1.31,0x967858,104,false,38,yaw+.32*randomValue())
      }
      if(sign>0&&i%5!==0){
        const x=lane+2.8+.083*sin(v*.43)
        timber(x,-.041,v,.94,.103,1.98,0x725137,87,false,86)
        for(let j=0;j<5;j++){
          const [X,Z]=world(x+.167*(j%2?1:-1),v-.73+.356*j)
          const h=.596+randomValue()*.307
          scene.place('E/orto'+(i%3)+floor(4*randomValue()),X,base+.044,Z,randomValue()*2*PI,h,h,h,0xf2f1cd,51,27)
        }
      }
    }
  }
}
