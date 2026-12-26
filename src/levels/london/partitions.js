// Static architectural details share projected levels. A level holds
// original source triangles only. Join duplicate normal and UV seams by
// exact position before measuring the whole connected component.
import {wireTag} from './rigging.js'
const {max,abs,sqrt,imul,log2,ceil}=Math

// Compare the nearest possible depth to a sub-pixel tolerance.
// Collected for the opaque camera and both of its mirror views only.
export function detailTolerance(quality){
 return quality===0?.44:quality===1?.34:.26
}
export const widths=[.032,.051,.081,.129,.205,.326,.519,.826,1.315,2.094]
export function structuralMaterials(materials){
 return Uint8Array.from(materials,m=>{
   if(m.glass||m.emission?.some(v=>v>0)||m.dayEmission?.some(v=>v>0))return 2
   return +(m.town>=0||m.tile?.includes('roof_')||/(?:hawser|^gas *\/|wire|cable|chain|rigging|flame|lantern|lamp|crown glass)/i.test(m.name))
 })
}
export function canPartition(o){
  return !o.actors&&!o.performers&&o.ne>=180&&/^(model|shad|dock|hays|liberty|upper|stairs|street|yard|adelaide|iron|tower|rail|shop|clink|borough|cocoa|herald|phoenix|stalls|market|fishway|swan|bankside|chambers|works|bond|yule|churchyard|chapter|friars)\./.test(o.name)
}
// Upper bound for a placement's scale from the column Gram matrix.
// Exact for a rigid placement with independent local X, Y and Z scales.
export function outsideScale(o){
 let norm=1
 for(const a of o.instances||[])for(let i=0;i<3;i++){
   let span=0
   for(let j=0;j<3;j++)span+=abs(a[i]*a[j]+a[i+4]*a[j+4]+a[i+8]*a[j+8])
   norm=max(norm,span)
 }
 return sqrt(norm)
}

export function elements(o,blob,faces,structural){
 const {nv}=o
 const xyz=new Float32Array(blob,0,10*nv),tag=new Uint32Array(blob,0,10*nv),matter=new Int16Array(blob,0,20*nv)
 const slots=new Int32Array(1<<ceil(log2(2*nv))).fill(-1),mask=slots.length-1
 const root=new Int32Array(nv),count=new Int32Array(nv)
 for(let i=0;i<nv;i++){
   const k=i*10,x=xyz[k]===0?0:tag[k],y=xyz[k+1]===0?0:tag[k+1],z=xyz[k+2]===0?0:tag[k+2]
   let a=imul(x,0x9e3779b1)^imul(y,0x1b873593)^imul(z,0x85ebca77)
   a=(a^(a>>>16))&mask
   for(;;a=(a+1)&mask){
     const j=slots[a]
     if(j<0){root[i]=slots[a]=i;count[i]=1;break}
     const h=j*10
     if(xyz[k]===xyz[h]&&xyz[k+1]===xyz[h+1]&&xyz[k+2]===xyz[h+2]){root[i]=j;break}
   }
 }
 function parent(i){
   while(i!==root[i]){root[i]=root[root[i]];i=root[i]}
   return i
 }
 function union(a,b){
   const u=parent(a),v=parent(b)
   if(u===v)return
   if(count[u]>=count[v]){root[v]=u;count[u]+=count[v]}
   else{root[u]=v;count[v]+=count[u]}
 }
 for(let i=0;i<faces.length;i+=3){
   union(faces[i],faces[i+1]);union(faces[i],faces[i+2])
 }
 // For each component measure a chord across its longest axis. Measure
 // the transverse radius separately so a whole cornice does not inherit
 // the tiny apparent size of one tessellated stone or rivet.
 const end=new Int32Array(6*nv).fill(-1)
 const group=new Uint8Array(nv)
 for(let i=0;i<nv;i++){
   const j=root[i]=parent(i),h=j*6
   const layer=structural[matter[i*20+14]]
   if(layer===2)group[j]=widths.length+1
   else if(!group[j]&&(layer||matter[i*20+17]>=wireTag))group[j]=widths.length
   for(let k=0;k<3;k++){
     const l=end[h+k],r=end[h+3+k]
     if(l<0||xyz[10*i+k]<xyz[10*l+k])end[h+k]=i
     if(r<0||xyz[10*i+k]>xyz[10*r+k])end[h+3+k]=i
   }
 }
 // Emissive polygons often sit a few centimetres behind a dark,
 // disconnected sash or gas fixture. Treat both together, especially
 // in the river mirror where exposing one lamp can light a long streak.
 const lights=[]
 for(let i=0;i<nv;i++){
   if(group[i]!==widths.length+1)continue
   group[i]=widths.length
   const s=i*6
   lights.push([xyz[end[s]*10]-.24,xyz[end[s+1]*10+1]-.24,xyz[end[s+2]*10+2]-.24,
      xyz[end[s+3]*10]+.24,xyz[end[s+4]*10+1]+.24,xyz[end[s+5]*10+2]+.24])
 }
 if(lights.length){
   lights.sort((a,b)=>a[0]-b[0])
   for(let i=0;i<nv;i++){
     if(root[i]!==i||group[i])continue
     const s=i*6
     const x0=xyz[end[s]*10],y0=xyz[end[s+1]*10+1],z0=xyz[end[s+2]*10+2]
     const x1=xyz[end[s+3]*10],y1=xyz[end[s+4]*10+1],z1=xyz[end[s+5]*10+2]
     for(let k=0;k<lights.length;k++){
       const q=lights[k]
       if(q[0]>x1)break
       if(x0>q[3]||y0>q[4]||z0>q[5]||y1<q[1]||z1<q[2])continue
       group[i]=widths.length
       break
     }
   }
 }
 const extent=new Float32Array(nv),outer=new Float32Array(nv)
 for(let i=0;i<nv;i++){
   if(root[i]!==i||group[i])continue
   const s=i*6
   let span=0,major=0
   for(let k=0;k<3;k++){
     const r=xyz[end[s+3+k]*10+k]-xyz[end[s+k]*10+k]
     if(r>span){span=r;major=k}
   }
   const a=end[s+major]*10,b=end[s+3+major]*10
   end[s]=a;end[s+1]=b
   extent[i]=(xyz[b]-xyz[a])**2+(xyz[b+1]-xyz[a+1])**2+(xyz[b+2]-xyz[a+2])**2
 }
 for(let i=0;i<nv;i++){
   const j=root[i]
   if(group[j])continue
   const a=end[j*6],b=end[j*6+1],k=i*10
   const x=xyz[k]-xyz[a],y=xyz[k+1]-xyz[a+1],z=xyz[k+2]-xyz[a+2]
   const dot=x*(xyz[b]-xyz[a])+y*(xyz[b+1]-xyz[a+1])+z*(xyz[b+2]-xyz[a+2])
   outer[j]=max(outer[j],x*x+y*y+z*z-dot*dot/max(1.e-9,extent[j]))
 }
 const scale=outsideScale(o)
 for(let i=0;i<nv;i++){
   if(root[i]!==i||group[i])continue
   const size=scale*sqrt(max(outer[i],.035*extent[i]))
   let level=0
   while(level<widths.length&&size>=widths[level])level++
   group[i]=level
 }
 const labels=new Uint8Array(faces.length/3)
 for(let i=0;i<labels.length;i++)labels[i]=group[root[faces[i*3]]]
 return labels
}

// Build one extra, progressively shortened index range per opaque draw
// page. Keep the original stream untouched for nearby views and every
// collision, shadow and wire pass. Seasonal and glass draws stay separate.
export function partitions(o,blob,faces,pages,structure){
  if(!canPartition(o))return null
  const labels=elements(o,blob,faces,structure)
  const full=pages||{day:[{first:0,count:faces.length}]}
  if(!pages)full.night=full.day
  const bands=widths.length,plans=new Map()
  let extent=faces.length
  for(const page of [...full.day,...full.night]){
    if(plans.has(page))continue
    const begin=page.first/3,end=(page.first+page.count)/3
    const n=new Uint32Array(bands+1)
    for(let i=begin;i<end;i++)n[labels[i]]+=3
    let kept=page.count,first=bands+1
    for(let k=0;k<bands;k++){
      kept-=n[k]
      if(kept<page.count*.785){first=k+1;break}
    }
    if(first>bands)continue
    const cursor=new Uint32Array(bands+1),levels=new Array(bands+1)
    const start=extent
    for(let k=bands;k>=first;k--){
      cursor[k]=extent;extent+=n[k]
      levels[k]={first:start,count:extent-start}
    }
    plans.set(page,{levels,cursor,begin,end,first})
  }
  if(!plans.size)return null
  const index=extent===faces.length?faces:new Uint32Array(extent)
  if(index!==faces)index.set(faces)
  for(const {cursor,begin,end,first} of plans.values())for(let i=begin;i<end;i++){
    const k=labels[i]
    if(k<first)continue
    const at=cursor[k],s=i*3
    index[at]=faces[s];index[at+1]=faces[s+1];index[at+2]=faces[s+2]
    cursor[k]+=3
  }
  function cuts(original){
    let previous=null
    return widths.map((_,i)=>{
      let changed=false
      const ranges=[]
      for(const page of original){
        const cut=plans.get(page)?.levels[i+1]
        if(cut){
          if(cut.count)ranges.push(cut)
          changed=true
        }else ranges.push(page)
      }
      if(!changed)return null
      if(previous&&previous.length===ranges.length&&ranges.every((r,j)=>r.first===previous[j].first&&r.count===previous[j].count))return previous
      previous=ranges
      return ranges
    })
  }
  const day=cuts(full.day),night=full.day===full.night?day:cuts(full.night)
  return {index,detail:{day,night}}
}
function lengthOf(list){
 let total=0
 for(let i=0;i<list.length;i++)total+=list[i].count
 return total
}
export function ranges(detail,night,threshold){
 if(!detail||threshold<widths[0])return null
 let k=0
 while(k+1<widths.length&&widths[k+1]<=threshold)k++
 const near=(night?detail.night:detail.day)[k]??null
 const contour=threshold>.398?detail.distant:threshold>.128?detail.intermediate:null
 if(!contour)return near
 const cut=night?contour.night:contour.day
 // A component that has actually become subpixel can be cheaper to
 // omit than to replace with the next contour at a longer distance.
 return near&&lengthOf(near)<=lengthOf(cut)?near:cut
}
