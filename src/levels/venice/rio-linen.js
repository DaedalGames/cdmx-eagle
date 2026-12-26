// San Pantalon in Cycles chart metres. Reuse each real mesh and its
// radiance pages. The response never moves the pilot or the camera.
import {pantalon} from './rio-chart.js'
const {abs,min,max,hypot,exp,cos,sin}=Math
const sets=['Mercato','Campo']
const awnings=[[8.906,.274,.0614,2.773,3.081,4.728,3.717],
  [-6.47,34.827,-.128,2.0685,2.33,4.314,3.399]]
const sacks=[[8.913,-2.036,.701],[9.602,-1.87,.848]]
const clamp=(v,a=0,b=1)=>min(b,max(a,v))
function smooth(a,b,x){
  const u=clamp((x-a)/(b-a))
  return u*u*(3-2*u)
}

// Wrapping ties, stuffing and linen have different chart seams. Join
// the corners again by their packed coordinates before assigning a bag.
// The bounding boxes overlap. Splitting by X alone tears both knots.
function bundles(v,index,start,end,mark){
  const nodes=new Map(),parent=[],corners=new Map()
  function point(i){
    const j=i*8
    if(v[j]<8.4*512||v[j]>10.16*512||v[j+1]<-2.45*512||v[j+1]>-1.48*512||
      v[j+2]<1.10*512||v[j+2]>2.041*512)return -1
    if(corners.has(i))return corners.get(i)
    const code=(v[j]*65536+v[j+1])*65536+v[j+2]
    let n=nodes.get(code)
    if(n==null){n=parent.length;nodes.set(code,n);parent.push(n)}
    corners.set(i,n)
    return n
  }
  function root(n){
    while(parent[n]!==n){parent[n]=parent[parent[n]];n=parent[n]}
    return n
  }
  for(let j=start;j<end;j+=3){
    const a=point(index[j])
    if(a<0)continue
    const b=point(index[j+1]),c=point(index[j+2])
    if(b<0||c<0)return
    parent[root(b)]=root(a)
    parent[root(c)]=root(a)
  }
  const centre=new Map()
  for(const [i,n] of corners){
    const id=root(n),x=v[i*8]
    const bounds=centre.get(id)
    if(bounds){bounds[0]=min(bounds[0],x);bounds[1]=max(bounds[1],x)}
    else centre.set(id,[x,x])
  }
  for(const [i,n] of corners){
    const [a,b]=centre.get(root(n))
    mark(i,(a+b)>2*9.26*512?193:192)
  }
}

// Pantalon uses 0..191. The other chart has a different basis and
// reuses these indices for moorings. Never tag any part of Rialto.
export function markLinen(meta,vertex,index){
  if(meta.site)return 0
  const v=new Int16Array(vertex.buffer,vertex.byteOffset,vertex.byteLength/2)
  let count=0
  function mark(i,id){
    const j=8*i+3,old=(v[j]&65535)>>>7
    if(old!==0&&old!==15)return
    v[j]=(v[j]&127)|(id<<7)
    count++
  }
  for(const [name,g,start,n] of meta.records){
    if(g!=='06')continue
    if(name==='La bottega · set down by the arch')bundles(v,index,start,start+n,mark)
    for(let a=0;a<sets.length;a++){
      const cloth=name===sets[a]+' · tela'
      if(!cloth&&name!==sets[a]+' · poles')continue
      const tag=(cloth?194:196)+a
      for(let j=start;j<start+n;j++)mark(index[j],tag)
    }
  }
  return count
}

// Estimate the short pressure pulse passing through the shoulder.
// Attack uses the swept body, release uses the local flight clock so
// that sail, wings and streaks keep moving together in slow time.
export function linenMotion(){
  const {ox,oz,xx,xy}=pantalon
  // X and Y are wall axes in the local chart. Z is vertical.
  const amount=new Float64Array(6)
  const hold=new Float64Array(6)
  function pulse(k,u,dt,at){
    if(u>.48)hold[k]=at+.114
    let a=amount[k]
    if(u>a)a=u+(a-u)*exp(-dt*58)
    else if(hold[k]<at)a*=exp(-dt*(k<2?3.4:4.23))
    return amount[k]=a<.0001?0:a
  }
  return function write(out,i,s,last){
    const {p,elapsed:now}=s,dt=now-last
    if(last<0||dt<0||dt>.26){
      amount.fill(0);hold.fill(-1)
      out.fill(0,i,i+32)
      out[i+1]=out[i+5]=out[i+17]=out[i+21]=1
      return
    }
    out.copyWithin(i+16,i,i+16)
    if(dt===0)return
    const dx=p.x-ox,dz=p.z-oz
    const x=dx*xx+dz*xy,y=dx*xy-dz*xx,h=p.y
    const vx=s.vx*xx+s.vz*xy,vy=s.vx*xy-s.vz*xx,vh=s.vy
    const speed=hypot(vx,vy,vh)
    const wind=s.manual&&!s.directed&&Number.isFinite(speed)?smooth(3,12,speed):0
    if(!wind||abs(x)>16||y< -8||y>42||h>9){
      for(let k=0;k<6;k++)pulse(k,0,dt,now)
    }else{
      for(let k=0;k<2;k++){
        const [a,b,tall]=sacks[k]
        const t=clamp(((a-x)*vx+(b-y)*vy)/(vx*vx+vy*vy+.01),0,.077)
        const z=h+vh*t
        const edge=hypot(x+vx*t-a,y+vy*t-b)
        const force=smooth(1.1,.47,edge)*smooth(1.141+tall+.54,1.141+tall+.093,z)*smooth(.62,1.14,z)
        pulse(k,wind*force,dt,now)
      }
      for(let k=0;k<2;k++){
        const [a,b,yaw,half,depth,top,end]=awnings[k]
        const c=cos(yaw),q=sin(yaw)
        let energyL=0,energyR=0
        for(let j=0;j<4;j++){
          const t=.023*j,u=x-a+vx*t,v=y-b+vy*t
          const w=u*c+v*q,d=u*q-v*c
          const edge=clamp(d/depth)
          const sail=top+(end+.16*clamp(w/half,-1,1)-top)*edge
          const dist=hypot(max(-d,d-depth,0),max(0,abs(w)-half),h+vh*t-sail)
          const force=wind*smooth(1.26,.443,dist)
          energyL=max(energyL,force*smooth(-.08,.78,-w/half))
          energyR=max(energyR,force*smooth(-.08,.78,w/half))
        }
        pulse(2+k*2,energyL,dt,now)
        pulse(3+k*2,energyR,dt,now)
      }
    }
    for(let k=0;k<2;k++){
      const j=i+k*4,a=amount[k]
      // The knot leads and the base slides a hand's breadth. Keep
      // the soles planted on the paving as the loose filling rolls.
      const angle=a*(k?1.056:.779)
      out[j]=sin(angle)
      out[j+1]=cos(angle)
      out[j+2]=a*(k?.17:.071)
      const l=j+8
      out[l]=amount[2+2*k];out[l+1]=amount[3+2*k]
      out[l+2]=now%6.28318530718
    }
  }
}
