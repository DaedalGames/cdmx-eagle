// Every affected cell gets every in-range mantle, even on a block of
// chandlers. CSR offsets avoid both the hard per-tile limit and the jump in
// lighting at the old 10 m tile boundary. All spatial coordinates in metres.
import {mat3,quat} from 'gl-matrix'
import {sectorPlanes} from './sidelights.js'
import {tideSide,tideRows,christmasTide,overQuay} from './tide-glints.js'
import {lamplight,streetRow} from './lamplight.js'
import {serviceLight} from './choir-glass.js'
const {max,min,floor,ceil,sqrt}=Math
export const lampStride=20
export const lampGain=1.51
// The fixed proxies in src/vespers.py sit outside the glazing. Recover
// the actual emitting rectangles rather than treating them as 54 flames.
// All coordinates are in the registered game survey (East, Up, South).
// Only moving lamps need a quaternion, with |w| <= 1. Fixed openings
// use those lanes for the outward normal, width and height, in metres.
export function choirWindow(light){
  if(light.mount||!light.name?.startsWith('Chapter'))return null
  const [e,,s]=light.pos,x=e+25.05,z=s+421.10
  if(/\/\s+Whispering Gallery(?:\.\d+)?$/.test(light.name)){
    const r=Math.hypot(x,z)
    return [x/r,z/r,1.831,6.35]
  }
  if(!/\/\s+Clerestory(?:\.\d+)?$/.test(light.name))return null
  const u=Math.cos(.084),v=Math.sin(.084)
  // The smaller distance is across the nave or transept.
  const a=x*u-z*v,b=x*v+z*u
  const [nx,nz]=Math.abs(a)<Math.abs(b)?[u*Math.sign(a),-v*Math.sign(a)]:[v*Math.sign(b),u*Math.sign(b)]
  return [nx,nz,3.54,5.01]
}
// The same packed octahedral page follows every appearance of a prototype.
// A direction from flame to surface only needs the inverse root rotation
// and uniform scale. Translation has already been applied to the light.
const rotation=mat3.create(),inverse=quat.create()
export function mountFrame(matrix,data,at){
  const size=Math.hypot(matrix[0],matrix[4],matrix[8])
  if(size<.0001)throw Error('Invalid lamp transform')
  for(let j=0;j<3;j++)for(let k=0;k<3;k++)rotation[3*j+k]=matrix[4*j+k]/size
  quat.fromMat3(inverse,rotation);quat.normalize(inverse,inverse)
  data[at+11]=size;data.set(inverse,at+12)
}
export function registerLights(plan,field,localOnly=false){
  if(!field)return
  const tile=i=>[i%field.cols*field.size,Math.floor(i/field.cols)*field.size,field.size,0]
  if(!localOnly){
    if(field.lamps!==plan.lights.length)throw Error('Gas shadow map does not match this edition')
    plan.lights.forEach((l,i)=>{l.page=tile(i)})
  }
  for(const entry of field.carriers||[]){
    const {family,ids,start,count}=entry
    if(start<field.lamps||start+count>field.pages)throw Error('Missing lamp pages')
    for(const id of ids){
      const actor=plan[family]?.[id]
      if(actor?.lamps?.length!==count)throw Error('Missing moving light source '+family+' '+id)
      actor.lamps.forEach((l,i)=>{l.page=tile(start+i)})
    }
  }
}
const side=96,spacing=4
const far=24,unbaked=[0,0,0,0]
// Two tables share the packed index list. The surface table uses the
// physical influence sphere at 4 m spacing. The second, coarser table
// includes every air sample whose finite length can reach the flame.
const surfaceCells=side*side
const mistStep=1.5*spacing
// A small receiver grid keeps the eye and its reflections on the same
// list. Build runs of the actual horizontal disk. Six metres either
// side of a shop can otherwise contain dozens of irrelevant tapers.
const shopSide=64,step=1.5,runs=2+ceil(2*far/step)
const riverTable=2*surfaceCells+shopSide*shopSide
// night-lamplight: a wet street mirrors a lamp by the same rule as the river,
// so each 8 m of it lists the few lamps that can draw a streak there.
const roadTable=riverTable+tideSide*tideSide,wetRoad=lamplight().includes('paving')
const tableCount=roadTable+(wetRoad?tideSide*tideSide:0)
const cellsPerSource=(2+ceil(2*far/spacing))**2+19**2+runs**2
export function airSlices(quality){return [32,48,64][quality]}
export function airExtent(quality){return Math.tanh(5*Math.LN2/airSlices(quality))}

export function rangeOf(source){
  return min(far,max(3.65,sqrt(source.power)*2.71))
}
function influence(l,p){
  const d2=(l.pos[0]-p.x)**2+(l.pos[1]-p.y)**2+(l.pos[2]-p.z)**2
  return d2<=(.79*side*spacing)**2&&l.power>0&&!l.dayOnly
}
// Masonry on the high skyline is still resolved long after an opening
// leaves the eye-centred light grid. Its fixed register shares the lamp
// and index buffers. Only the changing prefix is uploaded on a flight step.
// The live grid still supplies rain, haze and the moving feathers nearby.
function burner(data,at,l,aperture){
  data.set(l.pos,at);data[at+3]=l.radius||.11
  const scale=aperture&&!l.opening?serviceLight:1
  for(let k=0;k<3;k++)data[at+4+k]=l.color[k]*l.power*scale*lampGain/(4*Math.PI)
  const r=rangeOf(l)
  data[at+7]=r*r
  data.set(l.page||unbaked,at+8)
  if(l.mount&&l.page)mountFrame(l.mount,data,at)
  else if(aperture)data.set(aperture,at+12)
  else if(l.opalArea){
    // The stationary gas fittings need no spin. Carry the actual
    // fishtail power and the mean projected area of its opal shell.
    const jet=l.power/(4*Math.PI)
    data.set([jet,.52*jet,.205*jet,-1-l.opalArea],at+12)
  }else data[at+15]=0
  if(l.partition&&l.mount&&l.page){
    data[at+16]=data[at+17]=0
    data[at+18]=l.partition;data[at+19]=1.223
  }else if(l.fire){
    // Zero planes give an unrestricted source. Reserve a length
    // beyond the range of unit normals for an open fire.
    data.fill(0,at+16,at+19);data[at+19]=-2
  }else if(l.opening){
    data[at+16]=data[at+18]=l.opening[0]
    data[at+17]=data[at+19]=l.opening[1]
  }else sectorPlanes(l,data,at+16)
  return r
}
export function chapterField(openings,first,offset){
  if(!openings.size)return null
  const cols=56,rows=40
  const table=Array.from({length:cols*rows},()=>[])
  const plates=new Float32Array(openings.size*lampStride)
  let k=0
  for(const [l,shape] of openings){
    const r=burner(plates,k*lampStride,l,shape)+.008
    const [east,y,south]=l.pos
    const x=east+136,z=south+504
    if(l.mount||x-r<=0||x+r>=4*cols||z-r<=0||z+r>=4*rows||y-r<=14||y+r>=72)
      throw Error('Outside the surveyed cathedral light field '+l.pos)
    for(let j=floor((z-r)/4);j<=floor((z+r)/4);j++)
      for(let i=floor((x-r)/4);i<=floor((x+r)/4);i++)
        table[i+cols*j].push(first+k)
    k++
  }
  const index=new Uint32Array(table.length+2+table.reduce((n,row)=>n+row.length,0))
  let head=table.length+1
  table.forEach((row,i)=>{
    index[i]=offset+head
    index.set(row,head)
    head+=row.length
  })
  index[table.length]=offset+head
  index[head]=offset
  return {index,plates}
}
// The measure in kestrel.wgsl. From out on the river the quay burners read at the strength of the Cycles study at 2153.
const ramp=(a,b,x)=>{const t=min(1,max(0,(x-a)/(b-a)));return t*t*(3-2*t)}
export const overWharves=({x,y,z})=>ramp(11,19,y)*(1-ramp(36,50,y))*
  ramp(-64,-28,-.903*(x+25.05)+.430*(z+421.1))*ramp(400,480,.430*(x+25.05)+.903*(z+421.1))
export function lamps(gpu,lights,frame,ships=[]){
  // Allocate once for a whole edition. The nearby count can change by
  // hundreds over a bridge. Ranking and truncating it made lamps pop
  // out as trains, carriages and boats moved into the same block.
  const capacity=max(1,lights.length)
  const carried=new Set(ships)
  const river=lamplight().includes('river')?christmasTide:{range:127,steep:.72}
  const deep=l=>l.page?.[3]<0||!!river.quay&&overQuay(l.pos)
  const road=wetRoad?streetRow():[]
  const lampsAfloat=ships.length+lights.filter(deep).length+road.length
  const openings=new Map()
  for(const l of lights){
    const opening=l.opening||choirWindow(l)
    if(opening)openings.set(l,opening)
  }
  const near=[]
  const data=new Float32Array(capacity*lampStride)
  const grid=new Uint32Array(tableCount+1+capacity*cellsPerSource+lampsAfloat*tideSide*tideSide)
  const starts=new Uint32Array(tableCount),bounds=new Int32Array(capacity*8)
  const spans=new Int32Array((capacity*runs+lampsAfloat*tideSide)*3)
  let spanCount=0,lampId=0
  function tideRow(row,first,last){
    const base=riverTable+tideSide*row
    spans[spanCount++]=lampId
    spans[spanCount++]=base+first
    spans[spanCount++]=base+last
    for(let i=first;i<=last;i++)grid[base+i]++
  }
  function roadRow(row,first,last){
    const base=roadTable+tideSide*row
    spans[spanCount++]=lampId
    spans[spanCount++]=base+first
    spans[spanCount++]=base+last
    for(let i=first;i<=last;i++)grid[base+i]++
  }
  const high=chapterField(openings,capacity,grid.length)
  const gas=gpu.buffer('1895 light sources',data.byteLength+(high?.plates.byteLength||0),GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST)
  const cells=gpu.buffer('Squares of gaslight',grid.byteLength+(high?.index.byteLength||4),GPUBufferUsage.STORAGE|GPUBufferUsage.COPY_DST)
  if(high){
    gpu.write(gas,high.plates,data.byteLength)
    gpu.write(cells,high.index,grid.byteLength)
  }
  const limit=n=>min(side-1,max(0,n))
  function include(n,layer,i0,i1,j0,j1){
    bounds.set([i0,i1,j0,j1],n*8+layer*4)
    const table=layer*surfaceCells
    for(let j=j0;j<=j1;j++)for(let i=i0;i<=i1;i++)grid[table+side*j+i]++
  }
  function upload(p,night,quality=0){
    frame[214]=frame[215]=0
    if(!night)return 0
    const x0=(floor(p.x/spacing)-side/2)*spacing,z0=(floor(p.z/spacing)-side/2)*spacing
    frame.set([x0,z0,1/spacing,side],164)
    const waterfront=overWharves(p)
    near.length=0
    for(const l of lights)if(influence(l,p))near.push(l)
    const shift=.5*side*(mistStep-spacing),ax=x0-shift,az=z0-shift
    const spread=airExtent(quality)
    const outer=1/(1-spread),inner=1/(1+spread)
    grid.fill(0,0,tableCount+1)
    const sx=x0+(side*spacing-shopSide*step)/2,sz=z0+(side*spacing-shopSide*step)/2
    spanCount=0
    // The reach and the tilt are those of rowStreak in lamp-row.wgsl. No
    // stone of the street lies below 3.4 m, so measure heights from there.
    // The bridge has stairs down to the water.
    for(const {id,at:[x,y,z]} of road){
      const low=id<128?4.4:0
      lampId=id;tideRows({x:p.x,y:p.y-low,z:p.z},x0,z0,[x,y-low,z],roadRow,74.84,.425)
    }
    for(let n=0;n<near.length;n++){
      const l=near[n],at=n*lampStride
      const moving=carried.has(l)
      if(moving){
        if(!frame[215])frame[214]=n
        else if(frame[215]!==n)throw Error('Afloat lights must form a contiguous run')
        frame[215]=n+1
      }
      if(p.y<42&&(moving||deep(l))){
        lampId=n
        tideRows(p,x0,z0,l.pos,tideRow,moving?59:river.range,river.steep)
      }
      const r=burner(data,at,l,openings.get(l))
      if(waterfront>0&&!moving&&deep(l))for(let k=4;k<7;k++)data[at+k]*=1+.7*waterfront
      // A ship can illuminate a vault above it, or its image in the
      // water can reach the pier. Use the full surface radius there
      // without changing the ship's local shadow map or fog volume.
      const radius=moving?far:r
      const x=(l.pos[0]-x0)/spacing,z=(l.pos[2]-z0)/spacing,w=radius/spacing
      const i0=limit(floor(x-w)),i1=limit(floor(x+w)),j0=limit(floor(z-w)),j1=limit(floor(z+w))
      include(n,0,i0,i1,j0,j1)
      // Pad for rounding the position to f32 and selecting the cell on
      // the GPU. The light itself still ends exactly at the old radius.
      const a=data[at]-sx,b=data[at+2]-sz,t=radius+.005
      if(a>=-t&&b>=-t&&a<=shopSide*step+t&&b<=shopSide*step+t){
        const first=max(0,floor((b-t)/step)),last=min(shopSide-1,floor((b+t)/step))
        for(let j=first;j<=last;j++){
          const dz=max(0,j*step-b,b-(j+1)*step)
          const reach=sqrt(max(0,t*t-dz*dz))
          const l=max(0,floor((a-reach)/step)),h=min(shopSide-1,floor((a+reach)/step))
          if(l>h)continue
          const offset=2*surfaceCells+j*shopSide
          spans[spanCount++]=n
          spans[spanCount++]=offset+l
          spans[spanCount++]=offset+h
          for(let i=l;i<=h;i++)grid[offset+i]++
        }
      }
      // A sample centred at distance m has half-length s(m+8) on
      // the game's logarithmic grid, s = tanh(5 log(2)/slices). If it
      // meets a sphere of radius R, its centre is inside the segment
      // from L/(1+s) to L/(1-s), padded by (R+8s)/(1-s) around the
      // camera. This bound remains valid for beams at grazing angles.
      const dx=l.pos[0]-p.x,dz=l.pos[2]-p.z
      const guard=(min(sqrt(149),r)+8*spread)*outer
      include(n,1,
        limit(floor((p.x-ax+min(dx*inner,dx*outer)-guard)/mistStep)),
        limit(floor((p.x-ax+max(dx*inner,dx*outer)+guard)/mistStep)),
        limit(floor((p.z-az+min(dz*inner,dz*outer)-guard)/mistStep)),
        limit(floor((p.z-az+max(dz*inner,dz*outer)+guard)/mistStep)))
    }
    let base=tableCount+1
    for(let i=0;i<tableCount;i++){
      const count=grid[i];starts[i]=grid[i]=base;base+=count
    }
    grid[tableCount]=base
    for(let n=0;n<near.length;n++){
      for(let layer=0;layer<=1;layer++){
        const v=n*8+layer*4,table=layer*surfaceCells
        for(let j=bounds[v+2];j<=bounds[v+3];j++)for(let i=bounds[v];i<=bounds[v+1];i++)grid[starts[table+side*j+i]++]=n
      }
    }
    for(let k=0;k<spanCount;k+=3){
      const n=spans[k],last=spans[k+2]
      for(let cell=spans[k+1];cell<=last;cell++)grid[starts[cell]++]=n
    }
    if(base>grid.length||spanCount>spans.length)throw Error('Gaslight grid overflow')
    if(near.length)gpu.write(gas,data.subarray(0,lampStride*near.length))
    gpu.write(cells,grid.subarray(0,base))
    return near.length
  }
  return {upload,cells,gas}
}
