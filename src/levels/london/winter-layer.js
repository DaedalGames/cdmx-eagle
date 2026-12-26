// Diffusion after individual plumes pass their explicitly resolved wake.
// All distances are metres. Each envelope integrates a segment of the
// column discharged into a horizontal winter inversion. The probability
// mass of a segment is preserved when projected along the solar vector.
import {wind} from './stack-profiles.js'
import {dayAxis} from './projectors.js'
const {hypot,min,max,ceil,floor,sqrt,exp}=Math
export const deckAltitude=36
const ages=[
  // seconds, fraction, longitudinal spread, sideways, vertical
  [6,.207,6.1,3.65,3.72],
  [13,.309,10.6,6.45,5.22],
  [26,.287,18.1,10.8,8.37],
  [45,.197,31.1,17.5,11.41],
]
const windSpeed=hypot(...wind),ux=wind[0]/windSpeed,uz=wind[1]/windSpeed
const dx=dayAxis[0]/dayAxis[1],dz=dayAxis[2]/dayAxis[1]
// Sample the same elliptical Gaussian on the air and ground grids.
// Integrating over height adds sigmaY^2 * projectedSun * projectedSun^T
// to the covariance. Treating this as a straight vertical projection
// leaves narrow dark vertical streaks instead of a long grazing shadow.
function kernel(major,minor,vertical,pitch){
  const a=major**2*ux**2+minor**2*uz**2+vertical**2*dx**2
  const d=major**2*uz**2+minor**2*ux**2+vertical**2*dz**2
  const b=(major**2-minor**2)*ux*uz+vertical**2*dx*dz
  const determinant=a*d-b*b
  const edge=3.22,w=ceil(edge*sqrt(a)/pitch),h=ceil(edge*sqrt(d)/pitch)
  let sum=0
  const rows=[]
  for(let j=-h;j<=h;j++){
    const taps=[]
    let first=0
    for(let i=-w;i<=w;i++){
      const q=(d*i*i-2*b*i*j+a*j*j)*pitch*pitch/determinant
      if(q>edge**2)continue
      if(!taps.length)first=i
      const v=exp(-.5*q)
      taps.push(v);sum+=v
    }
    if(taps.length)rows.push({j,first,taps:new Float32Array(taps)})
  }
  for(const row of rows)for(let k=0;k<row.taps.length;k++)row.taps[k]/=sum*pitch*pitch
  return rows
}
function accumulate(data,width,height,cx,cz,ink,rows){
  const ix=floor(cx),iz=floor(cz)
  let x=cx-ix,z=cz-iz
  const tl=ink*(1-x)*(1-z),tr=ink*x*(1-z),bl=ink*(1-x)*z,br=ink*x*z
  for(const {j,first,taps} of rows){
    const y=iz+j
    if(y<0||y>=height-1)continue
    const left=ix+first
    const last=min(taps.length,width-left-1)
    let at=y*width+left
    for(let i=max(0,-left);i<last;i++){
      const k=at+i,w=taps[i]
      data[k]+=w*tl;data[k+1]+=w*tr
      data[k+width]+=w*bl;data[k+width+1]+=w*br
    }
  }
}
// q.r stores the measured water opening. q.g and q.b are the vertical
// and solar footprints of coal emissions. q.a is diffuse return from
// fixed street and shop lights. All are sampled on the same 4 m grid.
export function winterTables(field,plan){
  const {width,height,levels,uniform:[x0,z0,scale]}=field
  const n=width*height
  if(n===1||!scale)return [Uint8Array.of(levels[0][0],0,0,0)]
  const pitch=1/(scale*width)
  const tx=x=>(x-x0)/pitch-.5,tz=z=>(z-z0)/pitch-.5
  const data=new Float32Array(n),base=new Uint8Array(n*4)
  for(let i=0;i<n;i++)base[i*4]=levels[0][i]
  function finish(channel,gain){
    for(let i=0;i<n;i++){
      const v=data[i]*gain
      base[i*4+channel]=(.5+255*v/(1+v))|0
      data[i]=0
    }
  }
  for(const solar of [false,true]){
    for(const [t,fraction,long,short,vertical] of ages){
      const taps=kernel(long,short,solar?vertical:0,pitch)
      for(const chimney of plan.chimneys||[]){
        const [x,y,z]=chimney.pos||chimney
        const rate=chimney.rate??1
        const r=chimney.radius??.257
        const mass=fraction*rate*(r/.257)**1.31
        const lift=(1-exp(-t/17.5))*(12.4+2.87*rate)+2.21
        const h=solar?y+lift-deckAltitude:0
        accumulate(data,width,height,tx(x+t*wind[0]-h*dx),tz(z+t*wind[1]-h*dz),mass,taps)
      }
    }
    finish(solar?2:1,847)
  }
  for(const [spread,fraction] of [[5.31,.515],[16.72,.485]]){
    const taps=kernel(spread,spread,0,pitch)
    for(const lamp of plan.lights||[]){
      if(!lamp.power||lamp.dayOnly||!Number.isFinite(lamp.pos[0]))continue
      const [x,,z]=lamp.pos
      accumulate(data,width,height,tx(x),tz(z),fraction*lamp.power,taps)
    }
  }
  finish(3,12.67)
  const tables=[base]
  for(let m=1;m<levels.length;m++){
    const w=width>>m,h=height>>m,prev=tables[m-1]
    const out=new Uint8Array(w*h*4)
    for(let j=0;j<h;j++){
      const a=j*w*4
      for(let i=0;i<w;i++){
        const p=4*(4*j*w+2*i)
        for(let c=0;c<4;c++){
          const k=p+c,b=k+8*w
          out[a+4*i+c]=(prev[k]+prev[k+4]+prev[b]+prev[b+4]+2)>>2
        }
      }
    }
    tables.push(out)
  }
  return tables
}
