import {pantalon} from './rio-chart.js'
// The local roots and neck poses in Cycles/Rio/figure.py. The order
// matches the moving IDs 4–13 in the offline mesh. Metres, +Z up.
// [X,Y,Z, heading, size, head angle, stoop]
const market=[
  [-0.8343,-0.2638,3.3764,-1.884,0.99,-0.276,-0.121], // Berto
  [2.3731,-1.2022,2.7917,1.039,1.041,-0.532,-0.158], // Stefano
  [0.4492,0.3483,3.4456,-2.024,0.921,0.508,-0.051], // Alba
  [-12.6566,24.2752,4.0039,2.282,0.94,0.131,-0.05], // Piero
  [-12.3721,23.1047,3.8853,2.516,0.971,0.082,0.0], // Laura
  [4.981,-6.657,1.159,0.618,0.954,-0.439,0.047], // Fiammetta
  [6.498,-1.879,1.159,-1.31,0.966,0.421,-0.283], // Alvise
  [7.665,-1.934,1.159,-2.271,0.955,-0.439,0.017], // Caterina
  [8.332,-0.514,1.159,-0.451,0.987,-0.244,-0.204], // Nico
  [-0.061,28.218,1.134,1.761,0.967,0.29,-0.05], // Marino
]
const {sin,cos,atan2,sqrt,exp,min,max}=Math
const limit=(t,a,b)=>min(b,max(a,t))
const smooth=t=>{t=limit(t,0,1);return t*t*(3-2*t)}
// Limit the turn and lower the chin as the bird crosses the face.
// The gaze eases off behind the actor so atan2 never snaps at the back.
function gesture(data,base,actor,time,p,root,chart){
  const [x,y,z,a,k,initial,lean,vessel,carrying]=root
  const {ox,oz,xx,xy}=chart
  const dx=p.x-ox,dz=p.z-oz
  const u=xx*dx+xy*dz-x,v=xy*dx-xx*dz-y
  const w=p.y-z-1.556*k
  const d=sqrt(.01+u*u+v*v)
  const range=sqrt(d*d+w*w)
  const r=actor*.855+1.427
  const phase=time*(1.031+.079*(actor%10))+r
  const heading=a+initial
  const along=sin(heading)*u-cos(heading)*v
  const across=cos(heading)*u+sin(heading)*v
  const near=smooth(1-range/(11.78+1.146*sin(r)))
  const sudden=smooth(1-range/4.91)
  const attention=near*smooth(.57+along/d)
  const slow=.061*sin(.561*phase)+.072*cos(phase*.239+1.142*r)
  const turn=slow+.94*attention*limit(atan2(across,along),-.917,.917)
  const upward=.026*cos(phase*.547)+attention*limit(atan2(w,d),-.478,.614)-.164*sudden
  // Shift the trunk away from the approaching bird. Weight at the
  // ankles is exactly zero. A shallow oscillation continues at rest.
  const step=.016*sin(phase*.713)+.008*cos(phase*.211)
  const leanBack=.032*sudden
  const lower=.0036*sin(phase*1.248)-.204*sudden
  data[base]=step*cos(a)-u/d*.187*sudden-leanBack*sin(a)
  data[base+1]=step*sin(a)-v/d*.187*sudden+leanBack*cos(a)
  data[base+2]=lower
  data[base+3]=turn*.15
  data[base+4]=cos(turn*.85);data[base+5]=sin(turn*.85)
  data[base+6]=cos(upward);data[base+7]=sin(upward)
  data[base+8]=sin(heading+turn);data[base+9]=-cos(heading+turn)
  data[base+10]=.0098*sin(phase*1.533)+.011*sudden
  if(vessel||carrying){
    // Keep both pairs of porters under the same rigid load. On board,
    // pin the hands to the moving oar. Let the head follow the eagle.
    for(let j=0;j<4;j++)data[base+j]*=carrying?.022:.147
  }
  data[base+11]=vessel||0
}
export function rioActors(site,chart=pantalon){
  const roots=site?site.people.map(([name,x,y,z,a,,,scale])=>{
    const boat=name.startsWith('Voga · ')?1+site.boats.findIndex(b=>b[0]===name.slice(7)):0
    return [x,y,z,a,scale,0,boat?-.097:-.042,boat,name.startsWith('Rialto Carico ')]
  }):market
  if(roots.length!==chart.people)throw Error('Incorrect market cast')
  const data=new Float32Array(32*roots.length)
  const prior={x:0,y:0,z:0}
  let last=-1
  for(let i=0;i<roots.length;i++){
    const [x,y,z,a,k,,lean]=roots[i]
    const h=(lean*.548-.025)*k
    data.set([x,y,z,1/k,x-sin(a)*h,y+cos(a)*h,z+1.409*k,k],i*32)
  }
  function write(time,p){
    const continuous=last>=0&&time>=last&&time-last<.15&&
      (p.x-prior.x)**2+(p.y-prior.y)**2+(p.z-prior.z)**2<225
    for(let i=0;i<roots.length;i++){
      const k=i*32+8
      if(continuous)data.copyWithin(k+12,k,k+12)
      gesture(data,k,i,time,p,roots[i],chart)
      if(!continuous)data.copyWithin(k+12,k,k+12)
    }
    prior.x=p.x;prior.y=p.y;prior.z=p.z;last=time
    return data
  }
  return {data,write}
}
