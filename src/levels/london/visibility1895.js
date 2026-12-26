import {ranges} from './partitions.js'
// Conservative support-point test, shared by the main, reflected, overhead
// and raking-light views. WebGPU has a [0,w] clip volume in reversed Z.
export function frustum(out,m){
  for(let i=0,k=0;i<3;i++)for(let sign=-1;sign<=1;sign+=2,k+=4){
    const w=i===2&&sign===1?0:1.006
    out[k]=m[3]*w+sign*m[i];out[k+1]=m[7]*w+sign*m[i+4]
    out[k+2]=m[11]*w+sign*m[i+8];out[k+3]=m[15]*w+sign*m[i+12]
  }
  return out
}
export function visible(planes,o){
  const lo=o.min,hi=o.max
  for(let i=0;i<24;i+=4){
    const a=planes[i],b=planes[i+1],c=planes[i+2]
    const d=a*(a<0?lo[0]:hi[0])+b*(b<0?lo[1]:hi[1])+c*(c<0?lo[2]:hi[2])+planes[i+3]
    if(d<-.001)return false
  }
  return true
}
function range(clip,b){
  const lo=b.min,hi=b.max
  return clip[3]*(clip[3]<0?hi[0]:lo[0])+clip[7]*(clip[7]<0?hi[1]:lo[1])+clip[11]*(clip[11]<0?hi[2]:lo[2])+clip[15]
}
const nearFirst=(a,b)=>a.d-b.d
const farFirst=(a,b)=>b.d-a.d
// harbour.js sets fixed survey bounds once at load. Adjacent placements
// often share a street or bridge. Testing the farthest corner against
// each plane can reject a whole group. Swapping min/max tests the nearest
// corner, proving the entire group is inside. Depth and LOD stay individual.
const fixedRuns=new WeakMap()
const runSize=32
function placementRuns(o){
  const bounds=o.bounds
  if(bounds.length<12||o.instances?.length!==bounds.length||o.moving||o.live||o.actors||o.performers)return null
  let runs=fixedRuns.get(bounds)
  if(runs)return runs
  runs=[]
  for(let i=0;i<bounds.length;i+=runSize){
    const min=[Infinity,Infinity,Infinity],max=[-Infinity,-Infinity,-Infinity]
    const end=Math.min(i+runSize,bounds.length)
    for(let j=i;j<end;j++)for(let k=0;k<3;k++){
      min[k]=Math.min(min[k],bounds[j].min[k])
      max[k]=Math.max(max[k],bounds[j].max[k])
    }
    runs.push({min,max,opposite:{min:max,max:min}})
  }
  fixedRuns.set(bounds,runs)
  return runs
}
// Keep the full interval between the outermost visible sections. A gap
// inside it is harmless. Using a single draw also bounds indirect storage.
function trim(rec,bands,planes){
  let a=0,b=bands.length-1
  while(a<=b&&!visible(planes,bands[a]))a++
  if(a>b)return false
  while(b>a&&!visible(planes,bands[b]))b--
  if(!a&&b===bands.length-1)return true
  const spans=rec.trimmed??(rec.trimmed=[{min:[0,0,0],max:[0,0,0]}])
  const slice=spans[0]
  slice.first=bands[a].first
  slice.count=bands[b].first+bands[b].ne-slice.first
  for(let k=0;k<3;k++){
    let lo=Infinity,hi=-Infinity
    for(let j=a;j<=b;j++){
      lo=Math.min(lo,bands[j].min[k]);hi=Math.max(hi,bands[j].max[k])
    }
    slice.min[k]=lo;slice.max[k]=hi
  }
  rec.pages=spans
  return true
}
// The river can only show what stands on its far side of the bank. No water lies north of this line, the dock at Bull Wharf included,
// see chart.webp. From over the wards everything behind it is drawn in the mirror for nothing, a third of the frame there.
// A ray that leaves the water at this shallow angle meets the first rows of Southwark. A hundred and thirty metres behind that
// quay nothing shows either, so the slab ends there.
const near=[-Math.sin(.27),0,Math.cos(.27),135],far=[Math.sin(.27),0,-Math.cos(.27),365]
const north={near,far},afloat={near:null,far}
export function acrossWater(eye){
  return near[0]*eye.x+near[2]*eye.z+near[3]<0?north:afloat
}
export function visibility(){
  const records=[],list=[],planes=new Float64Array(24)
  function append(o,pages,firstInstance,instances,d){
    if(pages&&!pages.length)return
    const i=list.length
    const rec=records[i]??(records[i]={})
    rec.o=o;rec.pages=pages;rec.firstInstance=firstInstance;rec.instances=instances;rec.d=d
    if(!o.bands||trim(rec,o.bands,planes))list.push(rec)
  }
  function projected(d,resolution){
    // The nearest bound stays at full precision under 110 metres. Ramp
    // the cost of subpixel detail down through the aerial perspective.
    const distance=Math.min(1,Math.max(0,(d-110)/365))
    return d*resolution*(1+1.83*distance)
  }
  return function collect(objects,clip,night,panes=false,fixed=false,sort=true,sun=false,threshold=0,beyond=null,least=0){
    const resolution=panes||fixed||sun?0:threshold
    const detail=sun==='footprint'?'footprint':sun?'silhouette':'detail'
    const field=panes?(night?'nightGlass':'dayGlass'):(night?'night':'day')
    list.length=0;frustum(planes,clip)
    if(beyond){planes.set(beyond.far,20);if(beyond.near)planes.set(beyond.near,16)}
    for(const o of objects){
      if(fixed&&(o.moving||o.live))continue
      const spans=o.pages?.[field]
      if((spans&&!spans.length)||(panes&&!spans))continue
      const scale=resolution&&o.detailLevels
      if(!o.bounds){
        if(visible(planes,o)){
          const d=range(clip,o)
          const pages=scale?ranges(scale,night,projected(d,resolution)):null
          append(o,pages||spans,0,1,d)
        }
        continue
      }
      // A prototype may be placed at both ends of London. Admitting one
      // nearby copy to the frustum cannot switch detail across the city.
      // Coalesce adjacent visible placements only when their ranges match.
      const groups=placementRuns(o)
      let count=0,depth=Infinity,run=spans,contained=false
      for(let i=0;i<=o.bounds.length;i++){
        const b=o.bounds[i]
        if(groups&&b&&i%runSize===0){
          const group=groups[i/runSize]
          if(!visible(planes,group)){
            if(count){append(o,run,o.base+i-count,count,depth);count=0;depth=Infinity}
            i+=runSize-1
            continue
          }
          contained=visible(planes,group.opposite)
        }
        const enabled=b&&(o.personDetail===undefined||b[detail]===o.personDetail)&&(!b.boat||b.boat.detail!==-1&&(o.hullDetail===undefined||o.hullDetail===b.boat.detail))
        if(enabled&&(contained||visible(planes,b))){
          const d=range(clip,b)
          if(least&&b.max[1]-b.min[1]+b.max[0]-b.min[0]+b.max[2]-b.min[2]<least*d){
            if(count){append(o,run,o.base+i-count,count,depth);count=0;depth=Infinity}
            continue
          }
          const pages=scale?ranges(scale,night,projected(d,resolution))||spans:spans
          if(count&&run!==pages){
            append(o,run,o.base+i-count,count,depth)
            count=0;depth=Infinity
          }
          run=pages
          depth=Math.min(depth,d);count++
          if(!panes)continue
          append(o,spans,o.base+i,1,depth);count=0;depth=Infinity;continue
        }
        if(count){append(o,run,o.base+i-count,count,depth);count=0;depth=Infinity}
      }
    }
    if(sort)list.sort(panes?farFirst:nearFirst)
    return list
  }
}
