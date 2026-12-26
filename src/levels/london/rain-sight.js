// Cull the original unbounded shower in eye space. Row intervals retain
// the original back-to-front submission order and instance IDs, including
// across cell changes. No frame number or camera history affects the IDs.
const {max,min,abs,ceil,floor,sqrt,round}=Math
export const maxDrops=65536+160*160+96*96

export function rainSight(){
  const ids=new Uint32Array(maxDrops)
  const planes=new Float64Array(12)
  const first=new Int32Array(8),last=new Int32Array(8)
  let lo,hi
  function range(y,z,dy,dz,radius,pad){
    // Intersect a horizontal row with the radial cutoff, then the four
    // planes of the same expanded cone tested by openShutter. Do not
    // depend on the spot a particular drop occupies inside its cell.
    dy+=pad;dz+=pad
    const a=max(0,abs(y)-dy),b=max(0,abs(z)-dz)
    const r=radius*radius-a*a-b*b
    if(r<0)return false
    hi=sqrt(r);lo=-hi
    for(let i=0;i<12;i+=3){
      const x=planes[i],u=planes[i+1],v=planes[i+2]
      const neg=-u*y-v*z-abs(u)*dy-abs(v)*dz-abs(x)*pad-.003
      if(x>0)lo=max(lo,neg/x)
      else if(x<0)hi=min(hi,neg/x)
      else if(neg>0)return false
      // A finite drop cell can touch two clipping planes at different
      // corners. Intersect their expanded index ranges in the caller.
    }
    return true
  }
  function river(count,c,width){
    // The previous crossing rebounds for at most 266 ms. Its furthest
    // horizontal excursion is 303 mm. The next crossing runs upwind
    // for at most 843 ms. Use conservative bounds for the whole arc.
    const splash=width===96
    const y=splash?.051:3.23
    const left=splash?.32:2.10,right=splash?.32:0
    const back=splash?.32:1.35
    const lakeX=floor(round(c.x*8)*.75)/6-c.x-width/12
    const lakeZ=floor(round(c.z*8)*.75)/6-c.z-width/12
    const length=4/6+back+right
    const from=splash?91136:65536
    for(let k=0;k<width;k+=4){
      const centre=lakeZ+k/6-back+.5*length
      if(!range(y-c.y,centre,y,.5*length,splash?5.92:7.85,.027))continue
      const l=max(0,ceil(6*(lo-lakeX-right-.027)-1))
      const r=min(width-1,floor(6*(hi-lakeX+left+.027)))
      for(let z=k;z<k+4;z++){
        const start=from+z*width
        for(let i=l;i<=r;i++)ids[count++]=start+i
      }
    }
    return count
  }
  return function visible(camera,time){
    const m=camera.matrix,c=camera.position
    for(let i=0;i<4;i++){
      const j=i>>1,side=(i&1)?-1:1
      for(let k=0;k<3;k++)planes[3*i+k]=m[3+4*k]*1.061+side*m[j+4*k]
    }
    // In units of either grid, a block of four adjacent cells ranges
    // from the first origin minus one to the last plus one. This covers
    // all values of the advected fractional eye and the per-drop seed.
    // The small extra margin includes float32 cancellation on long flights.
    const pad=.019+.000005*abs(time)
    let count=0
    for(let z=0;z<32;z+=4){
      for(let j=0;j<8;j++){
        const ok=range(4*j-14.5,z-14.5,2.5,2.5,14.65+pad,pad)
        first[j]=ok?max(0,ceil(lo+15-pad)):1
        last[j]=ok?min(31,floor(hi+17+pad)):0
      }
      for(let k=z;k<z+4;k++)for(let y=0;y<32;y++){
        const a=k*1024+y*32
        for(let i=first[y>>2],e=last[y>>2];i<=e;i++)ids[count++]=a+i
      }
    }
    // Both air layers share the same conservative interval in cell units.
    for(let i=0;i<count;i++)ids[count+i]=ids[i]+32768
    count*=2
    if(c.y<16)count=river(count,c,160)
    if(c.y<7)count=river(count,c,96)
    return ids.subarray(0,count)
  }
}
