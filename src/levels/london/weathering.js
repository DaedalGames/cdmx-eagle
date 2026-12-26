// Wash from rain and coal smoke across adjoining architectural pieces.
// The periodic lattice is sampled in metres, before tone mapping and in
// the mirror as well as in the main view. Bound the smallest features by
// the projected pixel footprint, including distant rooflines.
const span=64
const {floor,min,max,round}=Math

function layer(field,period,amplitude,random){
  const mask=period-1
  const grid=Float32Array.from({length:period**3},()=>random()-.5)
  const offset=new Uint16Array(span),weight=new Float32Array(span)
  for(let i=0;i<span;i++){
    const s=i*period/span,base=floor(s),a=s-base
    offset[i]=base
    weight[i]=a*a*(3-2*a)
  }
  let cursor=0
  for(let z=0;z<span;z++){
    const z0=offset[z]*period**2,z1=((offset[z]+1)&mask)*period**2,c=weight[z]
    for(let y=0;y<span;y++){
      const y0=offset[y]*period,y1=((offset[y]+1)&mask)*period,b=weight[y]
      for(let x=0;x<span;x++){
        const x0=offset[x],x1=(x0+1)&mask,a=weight[x]
        const edge=(1-a)*grid[z0+y0+x0]+a*grid[z0+y0+x1]
        const fore=(1-a)*grid[z0+y1+x0]+a*grid[z0+y1+x1]
        const back=(1-a)*grid[z1+y0+x0]+a*grid[z1+y0+x1]
        const far=(1-a)*grid[z1+y1+x0]+a*grid[z1+y1+x1]
        field[cursor++]+=amplitude*((1-c)*((1-b)*edge+b*fore)+c*((1-b)*back+b*far))
      }
    }
  }
}

function initial(){
  let state=18951228
  const random=()=>{
    state^=state<<13
    state^=state>>>17
    state^=state<<5
    return (state>>>0)/4294967296
  }
  function spectrum(){
    const field=new Float32Array(span**3)
    let amplitude=.427
    for(let n=8;n<=span;n*=2){
      layer(field,n,amplitude,random)
      amplitude*=.605
    }
    return field
  }
  const wash=spectrum(),pore=spectrum()
  const pixels=new Uint8Array(4*span**3)
  const mask=span-1
  const encode=v=>max(0,min(255,round((.5+v)*255)))
  for(let i=0;i<wash.length;i++){
    const x=i&mask,y=(i/span)&mask
    const dx=pore[i-x+((x+1)&mask)]-pore[i-x+((x-1)&mask)]
    const dy=pore[i-y*span+((y+1)&mask)*span]-pore[i-y*span+((y-1)&mask)*span]
    pixels[i*4]=encode(wash[i])
    pixels[i*4+1]=encode(pore[i])
    pixels[i*4+2]=encode(1.44*dx)
    pixels[i*4+3]=encode(1.44*dy)
  }
  return pixels
}

export function* oxideField(){
  let pixels=initial()
  for(let side=span;side>=1;side/=2){
    yield {side,pixels}
    if(side===1)break
    const half=side/2,next=new Uint8Array(4*half**3)
    let cursor=0
    const yz=side*side
    for(let z=0;z<side;z+=2)for(let y=0;y<side;y+=2)for(let x=0;x<side;x+=2){
      const at=4*(z*yz+y*side+x)
      for(let ch=0;ch<4;ch++){
        const i=at+ch,j=i+4*side,k=i+4*yz,l=k+4*side
        const sum=pixels[i]+pixels[i+4]+pixels[j]+pixels[j+4]+pixels[k]+pixels[k+4]+pixels[l]+pixels[l+4]
        next[cursor++]=round(sum*.125)
      }
    }
    pixels=next
  }
}

export function weatherVolume(device){
  const tex=device.createTexture({label:'Rain wash and oxidation',dimension:'3d',
    size:[span,span,span],mipLevelCount:1+Math.log2(span),format:'rgba8unorm',
    usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST})
  let mipLevel=0
  for(const {side,pixels} of oxideField()){
    device.queue.writeTexture({texture:tex,mipLevel:mipLevel++},pixels,
      {bytesPerRow:4*side,rowsPerImage:side},[side,side,side])
  }
  return tex
}
