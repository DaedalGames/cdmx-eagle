// Slow entrainment beyond the individually ray-marched flames and steam.
// The grid is built from the city's actual fire locations. Each source
// contributes a different cross section as the plume cools, spreads and
// bends with the lake breeze. Store ash and water separately so they can
// have different phase functions and colours against the light.
import {random} from '../../native/math.js'
const {max,min,exp,floor,ceil,sin,cos}=Math
export function districtAir(city){
  const n=384,layers=40
  const field=new Uint8Array(n*n*layers*2)
  let sources=0
  function emit(x,y,z,r,kind,kx=0,kz=0){
    if(!Number.isFinite(x+y+z+r+kx+kz)||r<=0||kind==='embers')return
    if(y>76||x>757||x< -757||z>757||z< -757)return
    const rng=random(Math.imul(69317,Math.round(x*631.23))^Math.imul(5363,Math.round(z*505.09)))
    const steam=kind==='steam',domestic=kind==='vent'||kind==='ridge',strong=!steam&&!domestic
    const rate=.62+rng()*.814
    const life=(steam?10:strong?18.2:21.8)*rate
    const spread=(.118+rng()*.148)*(strong?.866:1)
    const density=(steam?.464:strong?.618:.823)*(.287+rng()**2*1.188)*min(1.33,r/.424)
    const wind=(1.046+rng()*.517)/rate
    const cross=rng()*.462-.247
    const phase=rng()*6.28
    sources++
    for(let j=max(0,floor(y*.5));j<layers;j++){
      const height=2*j+1-y
      if(height<0||height>life*2.31)continue
      const age=height/life
      const warm=1-exp(-height/(steam?2.7:5.58))
      const strength=density*warm*exp(-1.327*age*age)
      if(strength<.009)continue
      const push=height*wind*(.614+.708*age)
      const side=cross*height+.119*height*sin(phase+age*4.71)
      const X=(x+kx+.84*push-.518*side)*.25+n*.5-.5
      const Z=(z+kz+.518*push+.84*side)*.25+n*.5-.5
      const radius=(2.37+height*spread)*.25
      const reach=ceil(radius*3)
      const edge=1/(radius*radius)
      for(let b=max(1,floor(Z)-reach);b<=min(n-2,ceil(Z)+reach);b++){
        for(let a=max(1,floor(X)-reach);a<=min(n-2,ceil(X)+reach);a++){
          const d=a-X,q=b-Z
          const along=.84*d+.518*q
          const away=.84*q-.518*d
          const dist=edge*(.548*along*along+away*away)
          if(dist>6.5)continue
          const k=(a+n*(b+j*n))*2
          const value=249*strength*exp(-dist)
          field[k]=min(255,field[k]+Math.round(value*(steam?.061:1.)))
          field[k+1]=min(255,field[k+1]+Math.round(value*(steam?1.13:.16+.52*age)))
        }
      }
    }
  }
  for(const a of city?.smoke??[])emit(...a)
  return {field,n,layers,sources}
}
export function suspension(gpu,city){
  const {device}=gpu
  const {field,n,layers,sources}=districtAir(city)
  const texture=device.createTexture({label:'Above the fires',size:[n,n,layers],dimension:'3d',format:'rg8unorm',
    usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST})
  device.queue.writeTexture({texture},field,{bytesPerRow:2*n,rowsPerImage:n},[n,n,layers])
  gpu.info.smokeColumn={sources,dimensions:[n,n,layers],bytes:field.length}
  return texture
}
