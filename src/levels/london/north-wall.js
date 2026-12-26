// Recover the full depth of the brickwork behind the surveyed windows.
// Each sleeping arch was intact but backed by a solid rectangular wall.
// The windows, radial arches, fanlights and keystones are left in place.
// The new arcades replace only the backing and are also exported to Cycles.
import {arches,shedPoint,eastFace,westFace,wallGauge,yardFires} from './north-light.js'
const {sin,cos,PI}=Math
const sub=(a,b)=>a.map((x,i)=>x-b[i])
const cross=([x,y,z],[u,v,w])=>[y*w-z*v,z*u-x*w,x*v-y*u]
const unit=a=>a.map(x=>x/Math.hypot(...a))
export function quadList(place=shedPoint){
  const faces=[]
  function face(id,raw,flip,tag){
    const v=(flip?raw.reverse():raw).map(p=>place(...p))
    const n=unit(cross(sub(v[1],v[0]),sub(v[2],v[0])))
    if(!n.every(Number.isFinite))throw Error('Degenerate arcading')
    faces.push({id,n,v,tag})
  }
  function quad(id,a,b,c,d,flip=false,tag=0){face(id,[a,b,c,d],flip,tag)}
  function triangle(id,a,b,c,flip=false,tag=0){face(id,[a,b,c],flip,tag)}
  function box(id,x0,x1,y0,y1,z0,z1){
    const a=[x0,y0,z0],b=[x1,y0,z0],c=[x1,y1,z0],d=[x0,y1,z0]
    const e=[x0,y0,z1],f=[x1,y0,z1],g=[x1,y1,z1],h=[x0,y1,z1]
    quad(id,d,c,b,a);quad(id,e,f,g,h)
    quad(id,a,b,f,e);quad(id,b,c,g,f);quad(id,c,d,h,g);quad(id,d,a,e,h)
  }
  // A surface of revolution with a small pit or rebate at the rim.
  function turning(id,u,v,z,profile,count=12,tag=0){
    const corner=(j,[r,h])=>[u+r*cos(j*2*PI/count),v+r*sin(j*2*PI/count),z+h]
    for(let k=1;k<profile.length;k++)for(let j=0;j<count;j++){
      const low=profile[k-1],high=profile[k]
      quad(id,corner(j,low),corner(j+1,low),corner(j+1,high),corner(j,high),false,tag)
    }
  }
  function shaft(id,a,b,r,count=6){
    const w=unit(sub(b,a)),v=unit(cross(w,Math.abs(w[2])<.88?[0,0,1]:[0,1,0])),u=cross(v,w)
    const corner=(base,i)=>base.map((x,j)=>x+r*(cos(i*2*PI/count)*u[j]+sin(i*2*PI/count)*v[j]))
    for(let i=0;i<count;i++)quad(id,corner(a,i),corner(a,i+1),corner(b,i+1),corner(b,i))
  }
  return {faces,quad,triangle,box,turning,shaft}
}
export function arcade(east){
  const {faces,quad,box,shaft}=quadList()
  const face=east?eastFace:westFace,back=face+(east?-wallGauge:wallGauge)
  const low=11.9641,head=22.855,high=26.6011,sill=16.5716,spring=21.2731,r=.9705
  // One continuous wall, with no internal faces at the joins of the bays.
  function patch(a,b,h0,h1,z0,z1){
    for(const y of [face,back])
      quad(482,[a,y,h0],[b,y,h1],[b,y,z1],[a,y,z0],(y===face)===east)
  }
  function reveal(a,h,b,z){
    // Wind around the opening, starting with its right jamb. The
    // normals point into the clear width throughout the fan and sill.
    quad(482,[a,face,h],[b,face,z],[b,back,z],[a,back,h],east)
  }
  for(const {a,b,centres} of arches){
    patch(a,b,low,low,sill,sill)
    quad(482,[a,face,high],[b,face,high],[b,back,high],[a,back,high],east)
    quad(482,[a,face,low],[b,face,low],[b,back,low],[a,back,low],!east)
    let edge=a
    for(const mid of centres){
      const left=mid-r,right=mid+r
      patch(edge,left,sill,sill,head,head);edge=right
      reveal(left,sill,right,sill);reveal(right,sill,right,spring)
      for(let j=0;j<8;j++){
        const u=j*PI/8,v=(j+1)*PI/8
        const x0=mid+r*cos(u),x1=mid+r*cos(v),z0=spring+r*sin(u),z1=spring+r*sin(v)
        patch(x1,x0,z1,z0,head,head);reveal(x0,z0,x1,z1)
      }
      reveal(left,spring,left,sill)
      const ledge=face+(east?.124:-.124)
      const lip=face+(east?.084:-.084)
      // Horizontal glazing irons crossing the original full-height
      // mullions. These cast real shadows into the train shed.
      for(const z of [17.951,19.461,20.832]){
        box(447,left,right,Math.min(ledge,lip),Math.max(ledge,lip),z-.019,z+.019)
      }
      box(451,left-.077,right+.077,Math.min(back,face),Math.max(back,face),sill-.14,sill+.025)
    }
    patch(edge,b,sill,sill,head,head)
    // Seven deep lights above each set of three arches. The outward
    // rise in the sill clears the old band of dressed stone. The
    // plate sits in a rolled T-section behind the front glazing bead.
    const left=(a+b)/2-4.057,right=(a+b)/2+4.057
    const top=25.942,slope=23.432
    patch(a,left,head,head,high,high);patch(right,b,head,head,high,high)
    patch(left,right,top,top,high,high)
    quad(482,[left,back,head],[right,back,head],[right,back,slope],[left,back,slope],!east)
    quad(451,[left,face,head],[right,face,head],[right,back,slope],[left,back,slope],east)
    quad(482,[right,face,head],[right,face,top],[right,back,top],[right,back,slope],east)
    reveal(right,top,left,top)
    quad(482,[left,face,top],[left,face,head],[left,back,slope],[left,back,top],east)
    const inward=east?1:-1,metal=face+inward*.058,pane=face+inward*.013
    const rate=(right-left)/7
    for(let k=0;k<=7;k++){
      const x=left+k*rate,w=k%2?.041:.053
      box(447,x-w,x+w,metal-.064,metal+.064,head-.008,top+.008)
      box(479,x-.013,x+.013,metal-.151,metal+.151,head,top)
      if(k<7){
        quad(453,[x,pane,head],[x+rate,pane,head],[x+rate,pane,top],[x,pane,top],east)
        // Quarter-light above the ventilating bar, with paired stays
        // set on its weather side. The two ends turn into the ribs.
        const depth=face-inward*.091
        const z=top-.624
        for(const sign of [-1,1]){
          const shoulder=x+rate*(.5+sign*.47)
          shaft(447,[shoulder,depth,z],[x+rate*.5,depth,top-.041],.021,4)
        }
      }
    }
    for(const h of [head,top-.624,top]){
      box(447,left-.064,right+.064,metal-.076,metal+.076,h-.047,h+.047)
    }
    box(451,left-.121,right+.121,face-.158,face+.158,head-.104,head-.019)
  }
  for(const x of [arches[0].a,arches.at(-1).b])
    quad(482,[x,face,low],[x,back,low],[x,back,high],[x,face,high],(x===arches[0].a)!==east)
  return faces
}
export function brackets(){
  const {faces,box,turning,shaft}=quadList()
  for(const [k,{pier,u,v,height:h}] of yardFires.entries()){
    const wall=eastFace-wallGauge
    const top=h+1.27
    if(yardFires[k].roof){
      // A braced jib reaches out from above the ventilation shutters.
      // The lamp is outboard, leaving the cast roof grid clear below.
      const edge=-9.851
      for(const d of [-1.,1.]){
        const anchor=pier+d*.421
        box(479,anchor-.044,anchor+.044,edge-.061,edge+.053,45.48,top+.13)
        box(447,anchor-.146,anchor+.146,edge-.077,edge+.067,45.57,45.86)
        shaft(447,[anchor,edge,top],[u,v,top],.045)
        shaft(479,[anchor,edge,46.47],[u,v+.17,top],.036)
        shaft(445,[anchor,edge,top+.107],[u,v-.28,top],.015)
      }
      box(447,pier-.57,pier+.57,edge-.056,edge+.057,top-.328,top-.224)
      box(469,u-.059,u+.059,v-.314,v+.341,top-.043,top+.049)
      shaft(469,[pier,edge,47.55],[u,v+.063,top],.047)
      shaft(447,[pier-.428,edge,46.38],[pier+.428,edge,47.17],.022)
    }else{
      // A stayed wrought-iron bracket reaches across the service lane.
      // The source hangs between two window axes. Each throws a separate
      // set of bars through the real vapour on the engine road.
      const high=h>26.6
      const outer=wall-(high?.954:.595)
      if(high){
        // The high mast passes the projecting freestone capital. Its
        // lower shoes are rag-bolted into the pier on both courses.
        box(479,pier-.084,pier+.084,outer-.081,outer+.082,24.17,top+2.8)
        for(const z of [24.41,26.12]){
          box(447,pier-.32,pier+.32,outer-.12,wall+.013,z-.166,z+.166)
          for(const d of [-1.,1.])
            shaft(445,[pier+d*.231,outer-.184,z],[pier+d*.231,outer-.11,z],.054)
        }
        for(const d of [-1.,1.])
          shaft(479,[pier+d*.315,outer,26.18],[pier+d*.057,outer,top-.81],.036)
      }else{
        box(479,pier-.183,pier+.183,outer-.044,wall+.014,top-1.76,top+2.695)
      }
      shaft(469,[pier,outer,top],[u,v-.22,top],.081,10)
      shaft(479,[pier,outer,top-1.57],[u,v+.02,top],.057)
      if(high)box(447,pier-.526,pier+.526,outer-.083,outer+.081,top+2.51,top+2.66)
      for(const d of [-1.,1.]){
        if(!high)box(447,pier+d*.408-.103,pier+d*.408+.103,outer-.066,wall,top+2.39,top+2.73)
        shaft(447,[pier+d*.408,outer,top+2.58],[u,v-.043,top],.024)
      }
      for(let i=0;i<6;i++){
        const k=(i+(i%2))/6,j=(i+1-(i%2))/6
        const at=(t,z)=>[pier+(u-pier)*t,outer+(v-outer)*t,top-z]
        shaft(479,at(k,1.57*(1.-k)),at(j,0),.026)
      }
    }
    shaft(469,[u,v,top],[u,v,h+.26],.028)
    turning(445,u,v,h,[[.074,.215],[.119,.315],[.093,.359],[.071,.779],[.118,.89],[.053,1.056]])
    turning(487,u,v,h,[[.384,.169],[.40,.193],[.376,.205],[.171,.278],[.157,.303],[.091,.331]],20)
    turning(491,u,v,h,[[.014,-.192],[.086,-.164],[.156,-.114],[.189,-.042],[.19,.055],[.137,.17],[.06,.212]],16,6310+k)
    turning(469,u,v,h,[[.02,-.26],[.074,-.206],[.11,-.163],[.048,-.146]],12)
    for(let i=0;i<4;i++){
      const x=cos(i*PI/2)*.204,y=sin(i*PI/2)*.204
      shaft(445,[u+x*.38,v+y*.38,h-.189],[u+x,v+y,h-.061],.009,5)
      shaft(445,[u+x,v+y,h-.061],[u+x,v+y,h+.207],.009,5)
    }
  }
  return faces
}
function writeFaces(blob,offset,idx,first,faces){
  const data=new DataView(blob)
  const min=[Infinity,Infinity,Infinity],max=[-Infinity,-Infinity,-Infinity]
  let i=offset,j=first
  for(const {id,n,v,tag} of faces){
    const b=i
    for(const p of v){
      const at=i*40
      for(let k=0;k<3;k++){
        data.setFloat32(at+4*k,p[k],true)
        data.setInt8(at+12+k,Math.round(127*n[k]))
        min[k]=Math.min(min[k],Math.fround(p[k]))
        max[k]=Math.max(max[k],Math.fround(p[k]))
      }
      data.setInt8(at+15,127)
      data.setUint32(at+24,0xffffffff,true)
      data.setInt16(at+28,id,true);data.setInt16(at+34,tag,true)
      data.setUint32(at+36,0xffffffff,true);i++
    }
    idx.set([b,b+1,b+2],j);j+=3
    if(v.length===4){idx.set([b,b+2,b+3],j);j+=3}
    else if(v.length!==3)throw Error('Unsupported fitting face')
  }
  if(j!==idx.length)throw Error('Incomplete metalwork indices')
  return {min,max}
}
export function outriggers(){
  return furniture('goods.arcade',brackets())
}
export function furniture(name,faces){
  const nv=faces.reduce((sum,f)=>sum+f.v.length,0),ne=3*(nv-2*faces.length)
  const blob=new ArrayBuffer(40*nv+4*ne),indices=new Uint32Array(blob,40*nv)
  const bounds=writeFaces(blob,0,indices,0,faces)
  return {name,nightOnly:true,nv,ne,...bounds,blob}
}
// The street facade repeats a second leaf of solid brick behind
// the surveyed interior. Open that backing as well and leave its
// raised brick bands, coping and piers in place. Remove the seven
// relief panels in each clerestory course with the backing. Each
// window has a single wet sheet in the inner rebate.
function outerTrim(chunk,blob,i,cache){
  const {name,nv,ne,instances}=chunk
  if(nv!==3178||ne!==5436||instances?.length!==40)throw Error('Changed shed frontage')
  const material=new Int16Array(blob,0,nv*20)
  const vertex=new Float32Array(blob,0,nv*10)
  const old=new Uint32Array(blob,40*nv)
  const out=new ArrayBuffer(blob.byteLength-348*12),idx=new Uint32Array(out,40*nv)
  new Uint8Array(out,0,nv*40).set(new Uint8Array(blob,0,nv*40))
  let at=0,back=0,pane=0,tablet=0
  for(let j=0;j<ne;j+=3){
    const k=old[j],id=material[k*20+14]
    if(id===482){back++;continue}
    if(id===489&&vertex[k*10+1]>11&&vertex[k*10+1]<12.65){tablet++;continue}
    if(id===455||id===456){pane++;continue}
    idx[at++]=k;idx[at++]=old[j+1];idx[at++]=old[j+2]
  }
  if(back!==96||tablet!==84||pane!==168||at!==idx.length)throw Error('Changed street wall')
  const p={...chunk,ne:at,replaces:name,file:'generated/'+name+'.trim'}
  cache?.retire(i,p)
  return {chunk:p,blob:out}
}
export function openArcade(chunk,blob,i,cache){
  if(chunk.name==='model.0109.0')return outerTrim(chunk,blob,i,cache)
  const east=chunk.name==='rail.side.1.0'
  if(!east&&chunk.name!=='rail.side.-1.0')return {chunk,blob}
  if(chunk.ne!==60084||chunk.nv!==(east?35468:35464))throw Error('Changed shed walls')
  const id=new Int16Array(blob,0,20*chunk.nv)
  const old=new Uint32Array(blob,chunk.nv*40)
  const walls=arcade(east),nv=chunk.nv+walls.length*4,ne=chunk.ne-720+walls.length*6
  const out=new ArrayBuffer(nv*40+ne*4),idx=new Uint32Array(out,40*nv)
  new Uint8Array(out,0,40*chunk.nv).set(new Uint8Array(blob,0,40*chunk.nv))
  let at=0
  for(let k=0;k<old.length;k+=3){
    if(id[20*old[k]+14]===482)continue
    idx[at++]=old[k];idx[at++]=old[k+1];idx[at++]=old[k+2]
  }
  if(at!==chunk.ne-720)throw Error('Unexpected blind aperture count')
  const ext=writeFaces(out,chunk.nv,idx,at,walls)
  const p={...chunk,nv,ne,replaces:chunk.name,file:'generated/'+chunk.name+'.arches',
    min:chunk.min.map((x,k)=>Math.min(x,ext.min[k])),max:chunk.max.map((x,k)=>Math.max(x,ext.max[k]))}
  cache?.retire(i,p)
  return {chunk:p,blob:out}
}
