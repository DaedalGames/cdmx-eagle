// Lower hemisphere visible from a wall or wing. The terrain has a measured
// opening wherever the river flows. Use this same opening for both the
// exposure meter and reflected skylight, including around the bends.
import {winterTables} from './winter-layer.js'
import {addSkyLight,surveyGrid} from './city-air.js'
import {installSkyResponse} from './integrated-light.js'
const {min,max,floor,log2}=Math
export function daylightField(plan,land){
  const step=4
  const grid=surveyGrid(plan)
  // The early isolated bridge transfers have no banks or terrain.
  if(!grid)return {
    width:1,height:1,levels:[new Uint8Array([255])],uniform:[0,0,0,0],sample:()=>1,
  }
  const {left:x0,top:z0,width,height}=grid
  const base=new Uint8Array(width*height)
  for(let j=0;j<height;j++){
    const z=z0+(j+.5)*step
    for(let i=0;i<width;i++){
      if(land(x0+(i+.5)*step,z)<=.05)base[j*width+i]=255
    }
  }
  const levels=[base]
  for(let m=1;m<=6;m++){
    const prev=levels[m-1],w=width>>m,h=height>>m
    const data=new Uint8Array(w*h)
    for(let j=0;j<h;j++){
      for(let i=0;i<w;i++){
        const k=4*j*w+2*i
        data[j*w+i]=(prev[k]+prev[k+1]+prev[k+2*w]+prev[k+2*w+1]+2)>>2
      }
    }
    levels.push(data)
  }
  const uniform=[x0,z0,1/(width*step),1/(height*step)]
  function at(m,x,z){
    const data=levels[m],w=width>>m,h=height>>m
    const a=(x-x0)*uniform[2]*w-.5,b=(z-z0)*uniform[3]*h-.5
    const i=floor(a),j=floor(b)
    const left=max(0,min(w-1,i)),right=max(0,min(w-1,i+1))
    const top=max(0,min(h-1,j))*w,bottom=max(0,min(h-1,j+1))*w
    const u=a-i,v=b-j
    return ((data[top+left]*(1-u)+data[top+right]*u)*(1-v)+
            (data[bottom+left]*(1-u)+data[bottom+right]*u)*v)/255
  }
  function sample(x,z,radius){
    const level=max(0,min(6,log2(max(.0001,radius)/step)))
    const m=floor(level),u=level-m
    return at(m,x,z)*(1-u)+at(min(m+1,6),x,z)*u
  }
  return {width,height,levels,uniform,sample}
}

export function riverLight(gpu,plan,land,glow){
  const start=performance.now()
  const field=daylightField(plan,land)
  let {width,height}=field
  const levels=winterTables(field,plan)
  addSkyLight(field,levels,glow)
  // The isolated bridge study has no terrain survey. Keep its open
  // hemisphere and reserve the same inner square for the sky integral.
  if(width===1&&height===1){
    width=height=34
    levels[0]=new Uint8Array(4*width*height)
    for(let i=0;i<levels[0].length;i+=4)levels[0][i]=255
  }
  const integral=Math.min(3,levels.length-1)
  installSkyResponse(levels[integral],width>>integral)
  const texture=gpu.device.createTexture({label:'Surveyed sky return from the river',
    format:'rgba8unorm',size:[width,height],mipLevelCount:levels.length,
    usage:GPUTextureUsage.COPY_DST|GPUTextureUsage.TEXTURE_BINDING})
  for(let mipLevel=0;mipLevel<levels.length;mipLevel++){
    const w=width>>mipLevel,h=height>>mipLevel
    gpu.device.queue.writeTexture({texture,mipLevel},levels[mipLevel],{bytesPerRow:4*w},[w,h])
  }
  gpu.info.riverLight={width,height,levels:levels.length,elapsed:performance.now()-start}
  return {texture,uniform:field.uniform,sample:field.sample}
}
