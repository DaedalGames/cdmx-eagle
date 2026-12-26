// The load-bearing wall used for flight can sit behind a window box,
// outer sash or door leaf. Intersect only those rigid details in the
// active city mesh. A real breakable or open doorway still uses its
// existing animation and collision. No readback or change to flight.
import {bindCaps} from './crown.js'
import {fitPanels,wallRelief} from './wall-relief.js'
import {printAt} from './instep.js'
const {abs,hypot,floor}=Math
const span=16,reach=.403
const tile=(x,z)=>x*4096+z
const glazing=id=>id===76||id===107||id===110
const wooden=id=>id===75||id===109||id===100||id===4
const kind=id=>glazing(id)?3:wooden(id)?2:id===73||id===71||id===72||id===86||id===103||id===104||id===111?1:0
const facade=/^E\/(?:unit$|(?:door|shutter)\d|ldn\/(?:entry|return|barge|frames?)-)/
const stride=19
const library=new WeakMap()
const passthrough=state=>state

function selectMesh(m,part){
 if(!m||m.from||!facade.test(m.name))return
 const {vertices,indices,v0,e0}=part
 const f=new Float32Array(vertices.buffer,vertices.byteOffset,vertices.byteLength/4)
 const limits=m.e-e0+m.ne,unit=m.name==='E/unit'
 const roof=[]
 const leaf=fitPanels(m,part),groups=leaf?[[],[]]:null
 for(let k=m.e-e0;k<limits;k+=3){
   const a=m.v-v0+indices[k],b=m.v-v0+indices[k+1],c=m.v-v0+indices[k+2]
   const id=vertices[a*40+27]
   if(!(kind(id)||id===0||id===88))continue
   // horizontal faces cannot carry a scored mark
   const ay=f[a*10+1],by=f[b*10+1],cy=f[c*10+1]
   if(abs(by-ay)<.00003&&abs(cy-ay)<.00003)continue
   const code=id===88&&f[a*10+9]>=128?110:id
   for(const i of [a,b,c]){
     const side=leaf?.tags.get(i)
     if(side)groups[+(side>0)].push(roof.length)
     roof.push(f[i*10],f[i*10+1],f[i*10+2])
   }
   roof.push(code)
 }
 return roof.length?{unit,triangles:new Float32Array(roof),groups,ends:leaf?.ends}:null
}

// Project one assembly into the tangent frame of an actual contact.
// Sort by distance only after checking the three barycentric weights.
// A rear wall, a near miss or the other side of a window cannot win.
function cast(view,mesh,scan,o,e,nx,nz,turned){
 const a=nx,b=nz
 const xx=b*scan[o+4]-a*scan[o+12],xy=b*scan[o+5]-a*scan[o+13],xz=b*scan[o+6]-a*scan[o+14]
 const X=scan[o+7]-e.x,Z=scan[o+15]-e.z
 const ox=b*X-a*Z,oy=scan[o+11]-e.y,oz=a*X+b*Z
 const yx=scan[o+8],yy=scan[o+9],yz=scan[o+10]
 const zx=a*scan[o+4]+b*scan[o+12],zy=a*scan[o+5]+b*scan[o+13],zz=a*scan[o+6]+b*scan[o+14]
 const t=turned||mesh.triangles
 const applied=scan[o+17]
 for(let i=0;i<t.length;i+=10){
   const x0=t[i],y0=t[i+1],z0=t[i+2]
   const x1=t[i+3],y1=t[i+4],z1=t[i+5]
   const x2=t[i+6],y2=t[i+7],z2=t[i+8]
   const A=oy+yx*x0+yy*y0+yz*z0,B=oy+yx*x1+yy*y1+yz*z1,C=oy+yx*x2+yy*y2+yz*z2
   if(A>0&&B>0&&C>0||A<0&&B<0&&C<0)continue
   const D=ox+xx*x0+xy*y0+xz*z0,E=ox+xx*x1+xy*y1+xz*z1,F=ox+xx*x2+xy*y2+xz*z2
   if(D>0&&E>0&&F>0||D<0&&E<0&&F<0)continue
   const det=D*(B-C)+E*(C-A)+F*(A-B)
   if(abs(det)<1e-9)continue
   const w=(D*B-A*E)/det,u=(E*C-B*F)/det,v=1-u-w
   if(u<0||v<0||w<0)continue
   const id=t[i+9]||applied
   if(!kind(id))continue
   const r0=zx*x0+zy*y0+zz*z0,r1=zx*x1+zy*y1+zz*z1,r2=zx*x2+zy*y2+zz*z2
   const distance=oz+r0*u+r1*v+r2*w
   if(distance<view.depth||distance>reach)continue
   const slopeX=(B-A)*(r2-r0)-(C-A)*(r1-r0)
   const slopeY=(F-D)*(r1-r0)-(E-D)*(r2-r0)
   if(det*det<.746*(slopeX*slopeX+slopeY*slopeY))continue
   view.depth=distance
   view.id=id
 }
}

// Store one exact transform for repeated window assemblies. A shutter may
// be less than a millimetre beyond the glass. Keep the original floats so
// an impact at that join cannot switch material when the grid is rebuilt.
function charts(model){
 if(!model)return
 const t=model.triangles
 let x=0,y=0,z=0
 for(let i=0;i<t.length;i+=10)for(let j=0;j<9;j+=3){
   x=Math.max(x,abs(t[i+j]))
   y=Math.max(y,abs(t[i+j+1]))
   z=Math.max(z,abs(t[i+j+2]))
 }
 return {...model,x,y,z}
}
function trimIndex(pack,part){
 const {names,values,bounds,count}=pack.extensionDraws[0]
 const meshes=names.map(key=>charts(selectMesh(pack.models[key],part)))
 const cells=new Map(),offsets=new Int32Array(count)
 let n=0,wide=0
 for(let i=0;i<count;i++){
   const p=i*20,k=i*8,index=bounds[k+6],m=meshes[index]
   if(!m||bounds[k+3]>=span-reach||bounds[k+4]!==0||!(bounds[k+7]&1)||m.unit&&!glazing(values[p+16]))continue
   const x=values[p+3],z=values[p+11]
   // Only instance yaw and scale vary on most frames. Preserve the
   // bounding sphere and full matrix of irregular items separately.
   const r2=(m.x*values[p])**2+(m.x*values[p+8])**2+(m.z*values[p+2])**2+(m.z*values[p+10])**2
   const exact=m.unit||index>=4095||r2>114||values[p+5]<=0||
     values[p+1]!==0||values[p+4]!==0||values[p+6]!==0||values[p+9]!==0||
     abs(values[p]*values[p+2]+values[p+8]*values[p+10])>.000002
   const gx=floor((exact?bounds[k]:x)/span),gz=floor((exact?bounds[k+2]:z)/span)
   const key=tile(gx,gz)
   let page=cells.get(key)
   if(!page){
     page={count:0,start:0,end:0}
     cells.set(key,page)
   }
   offsets[i]=exact?-(key+10000000):key+10000000
   page.count++;n++
   if(exact)wide++
 }
 let cursor=0
 for(const p of cells.values()){
   p.start=p.end=cursor
   cursor+=p.count*4
 }
 const pos=new Float32Array(cursor),raw=new Float32Array(wide*stride)
 const ids=new Uint32Array(pos.buffer)
 const slots=meshes.some(m=>m?.ends)?new Uint32Array(n):null
 const matrix=new Float32Array(n*5)
 const src=new Int32Array(values.buffer,values.byteOffset,values.length)
 const hashSlots=new Uint32Array(1<<Math.ceil(Math.log2(Math.max(4,2*n))))
 const mask=hashSlots.length-1
 let long=0,unique=0
 for(let i=0;i<count;i++){
   const sign=offsets[i]
   if(!sign)continue
   const cell=cells.get(abs(sign)-10000000)
   const j=cell.end,p=20*i,k=8*i
   cell.end+=4
   if(slots)slots[j>>2]=i
   if(sign<0){
     const o=long*stride
     ids[j]=0xffffffff;ids[j+1]=o
     for(let i=0;i<4;i++)raw[o+i]=bounds[k+i]
     for(let i=0;i<12;i++)raw[o+4+i]=values[p+i]
     raw[o+16]=bounds[k+6];raw[o+17]=values[p+16]
     long++
   }else{
     const a=values[p],b=values[p+2],c=values[p+5],d=values[p+8],e=values[p+10]
     let key=Math.imul(src[p],17234879)^Math.imul(src[p+2],7907723)^Math.imul(src[p+5],5495579)
     key^=Math.imul(src[p+8],12670147)^Math.imul(src[p+10],4252607)
     let slot=(key^(key>>>16))&mask
     let index
     while(hashSlots[slot]){
       const m=hashSlots[slot]-1,t=m*5
       if(matrix[t]===a&&matrix[t+1]===b&&matrix[t+2]===c&&matrix[t+3]===d&&matrix[t+4]===e){
         index=m
         break
       }
       slot=(slot+1)&mask
     }
     if(index===undefined){
       index=unique++
       if(index>=1048576)throw Error('Too many distinct facade transforms')
       const t=index*5
       matrix[t]=a;matrix[t+1]=b;matrix[t+2]=c;matrix[t+3]=d;matrix[t+4]=e
       hashSlots[slot]=index+1
     }
     ids[j]=(index<<12)|bounds[k+6]
     pos[j+1]=values[p+3];pos[j+2]=values[p+7];pos[j+3]=values[p+11]
   }
 }
 return {n,pos,ids,raw,meshes,cells,slots,wide,unique,frames:matrix.slice(0,unique*5)}
}
function probe(page,view,e,nx,nz,pos,ids,raw,meshes,frames,tmp){
 for(let j=page.start;j<page.end;j+=4){
   const key=ids[j]
   if(key===0xffffffff){
     if(view.scan)continue
     const o=ids[j+1]
     const u=e.x-raw[o],v=e.y-raw[o+1],w=e.z-raw[o+2],r=raw[o+3]+reach
     if(u*u+v*v+w*w<=r*r)cast(view,meshes[raw[o+16]],raw,o,e,nx,nz)
     continue
   }
   const m=meshes[key&4095],mat=5*(key>>>12)
   const y=pos[j+2],sy=frames[mat+2]
   const scan=view.scan
   if(scan&&!m.ends)continue
   if(abs(e.y-y)>m.y*sy+(scan?.184:.001))continue
   const x=pos[j+1],z=pos[j+3],dx=e.x-x,dz=e.z-z
   const a=frames[mat],b=frames[mat+1],d=frames[mat+3],f=frames[mat+4]
   const pad=scan?2.57:.405
   if(abs(dx)>abs(a)*m.x+abs(b)*m.z+pad||abs(dz)>abs(d)*m.x+abs(f)*m.z+pad)continue
   tmp[4]=a;tmp[6]=b;tmp[7]=x
   tmp[9]=sy;tmp[11]=y
   tmp[12]=d;tmp[14]=f;tmp[15]=z
   if(scan)scan(j,m,view.slots[j>>2],tmp)
   else cast(view,m,tmp,0,e,nx,nz,m.ends&&view.panels?.get(j)?.t)
 }
}

export function exterior(pack,part,caps){
 const {n,pos,ids,raw,meshes,cells,slots,wide,unique,frames}=trimIndex(pack,part)
 const tmp=new Float64Array(stride)
 const stats={count:n,cells:cells.size,spill:wide,transforms:unique,bytes:pos.byteLength+raw.byteLength+frames.byteLength+(slots?.byteLength||0)+meshes.reduce((s,m)=>s+(m?.triangles?.byteLength??0),0),
              requested:0,raised:0,panes:0,wood:0,stone:0}
 const mapped=new WeakMap()
 const view={depth:0,id:0,slots}
 function sample(e,nx,nz,scan){
   const x=floor(e.x/span),z=floor(e.z/span)
   view.depth=.011;view.id=0
   view.scan=scan
   for(let a=x-1;a<=x+1;a++)for(let b=z-1;b<=z+1;b++){
     const page=cells.get(tile(a,b))
     if(page)probe(page,view,e,nx,nz,pos,ids,raw,meshes,frames,tmp)
   }
   view.scan=null
   return view.id?view.depth:0
 }
 const relief=wallRelief(sample,slots?sample:()=>{},stats)
 view.panels=relief.panels
 function align(e){
   if(!e||!e.fixed||e.submerged||e.wet||e.surface!=='wall'||abs(e.ny)>.185||
      !(e.kind==='scuff'||e.kind==='strike'||e.kind==='wing'))return e
   if(mapped.has(e))return mapped.get(e)
   const length=hypot(e.nx,e.nz)
   if(!(length>.82&&length<1.23)||!Number.isFinite(e.x+e.y+e.z))return e
   const nx=e.nx/length,nz=e.nz/length
   stats.requested++
   sample(e,nx,nz)
   let result=e
   if(view.id){
     stats.raised++
     const pane=glazing(view.id),wood=wooden(view.id)
     if(pane)stats.panes++
     else if(wood)stats.wood++
     else stats.stone++
     result={...e,x:e.x+nx*view.depth,z:e.z+nz*view.depth,surface:wood?'wood':e.surface,
       plane:kind(view.id),facing:view.id,standOff:view.depth,glaze:pane}
   }
   mapped.set(e,result)
   return result
 }
 // Reuse the array while the original timeline is alive. The weather
 // solver uses its identity to distinguish a new flight from the next
 // impact. Never change an event shared with handling or the replay.
 let original=null,moments=null
 const feet=new WeakMap()
 function contacts(state,talons){
   if(!state?.moments)return state
   const list=state.moments
   if(list!==original){
     original=list
     moments=[]
   }
   for(let i=0;i<list.length;i++){
     const e=list[i]
     if(!e?.talons){moments[i]=align(e);continue}
     let m=feet.get(e)
     if(!m){
       m=align(printAt(e,state,talons))
       if(caps)m=caps.place(m)
       feet.set(e,m)
     }
     moments[i]=m
   }
   moments.length=list.length
   return {moments,elapsed:state.elapsed}
 }
 return {align,contacts,stats,seat:relief.seat}
}

export function bindTrims(gpu,pack,part){
 const caps=bindCaps(gpu,pack,part)
 const view=exterior(pack,part,caps)
 if(caps)view.stats.crown=caps.stats
 library.set(gpu,view)
 return view.stats
}
export function seatOnTrim(gpu,skin,talons,state,write){
 library.get(gpu)?.seat(skin,talons,state,write)
}
export function projectedTraces(gpu,state,talons){
 return (library.get(gpu)?.contacts??passthrough)(state,talons)
}
