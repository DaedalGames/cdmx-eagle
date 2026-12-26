import {pantalon} from './rio-chart.js'
// Fracture the original painted hulls. Keep their chart UVs, lead
// beading, carved rails and the woven load. A separate non-indexed
// stream lets both halves of a cut own the same edge. Only a lost
// boat draws from this stream.
import {launchPieces,piecePose} from '../../native/flotsam.js'
const {abs,min,max,sin,cos,round,hypot}=Math
export const fragmentStart=80,fragmentCount=112
const lengthUnit=4096
const size=16

// Interpolate in the local space of the vessel. UVs can straddle a
// UV island boundary at a shared position, so split per triangle.
function halves(poly,measure,send){
  let a=poly.at(-1),d=measure(a),both=0
  for(const v of poly)both|=measure(v)>0?1:2
  if(both!==3){send(poly,both===1);return}
  const first=[],last=[]
  for(const b of poly){
    const e=measure(b)
    if(d<0&&e>0||d>0&&e<0){
      const t=d/(d-e)
      const q=a.map((x,i)=>i===8||i===9?x:x+t*(b[i]-x))
      first.push(q);last.push(q)
    }
    if(e<=0)first.push(b)
    if(e>=0)last.push(b)
    a=b;d=e
  }
  if(first.length>2)send(first,false)
  if(last.length>2)send(last,true)
}

function localFrame(boat,view,fibre,chart){
  const {xx,xy,ox,oz,upstream,bias,offset=0}=chart
  const c=cos(boat.bearing),s=sin(boat.bearing)
  // X and Y of the chart become X and Z in the city.
  const a=xx*c-xy*s,b=xy*c+xx*s
  const d=xx*s+xy*c,f=xy*s-xx*c
  const dx=ox-boat.x,dz=oz-boat.z
  const x=c*dx-s*dz,z=s*dx+c*dz
  const seen=new Map()
  return i=>{
    let v=seen.get(i)
    if(v)return v
    const k=i*size,u=view.getInt16(k,true)/512+offset,w=view.getInt16(k+2,true)/upstream+bias
    const nx=view.getInt8(k+12),ny=view.getInt8(k+13)
    v=[a*u+b*w+x,view.getInt16(k+4,true)/512,d*u+f*w+z,
      view.getUint16(k+8,true),view.getUint16(k+10,true),
      a*nx+b*ny,view.getInt8(k+14),d*nx+f*ny,view.getUint16(k+6,true)&127,view.getInt8(k+15),
      fibre?.[i*2]??0,fibre?.[i*2+1]??0]
    seen.set(i,v)
    return v
  }
}

// Group pieces of the load by shared positions, including chart seams.
// A fruit, pot, rim or stalk belongs to just one body. Group the many
// small meshes by basket and give the largest items their own mass.
function bundles(view,index,first,n,vertex,send){
  const m=n/3,root=new Int32Array(m),point=new Map()
  function find(i){
    while(root[i]!==i){root[i]=root[root[i]];i=root[i]}
    return i
  }
  for(let i=0;i<m;i++){
    root[i]=i
    for(let j=0;j<3;j++){
      const k=index[first+i*3+j]*size
      const pos=view.getUint32(k,true)+4294967296*view.getUint16(k+4,true)
      const earlier=point.get(pos)
      if(earlier===undefined)point.set(pos,i)
      else root[find(i)]=find(earlier)
    }
  }
  const sums=new Map()
  for(let i=0;i<m;i++){
    const g=find(i)
    let q=sums.get(g)
    if(!q){q={x:0,z:0,n:0};sums.set(g,q)}
    const p=vertex(index[first+i*3])
    q.x+=p[0];q.z+=p[2];q.n++
  }
  const items=[...sums.values()].sort((a,b)=>b.n-a.n)
  for(let i=0;i<items.length;i++){
    const q=items[i],x=q.x/q.n,z=q.z/q.n
    q.id=i<29?'item'+i:'cluster'+(x>0?1:0)+'/'+round(z*1.87)
  }
  for(let i=0;i<m;i++){
    const k=first+i*3
    send([vertex(index[k]),vertex(index[k+1]),vertex(index[k+2])],sums.get(find(i)).id,'load')
  }
}

export function breakBoats(plan,meta,vertex,index,metres,chart=pantalon){
  const {fragments:fragmentCount,fragment:fragmentStart}=chart
  if(!plan?.length)return null
  const view=new DataView(vertex.buffer,vertex.byteOffset,vertex.byteLength)
  const entries=meta.records.filter(([,group])=>group==='05')
  let dest=new Uint8Array(entries.reduce((n,e)=>n+e[3],0)*size+16384)
  const fibre=metres?new Int16Array(metres.buffer,metres.byteOffset,metres.byteLength/2):null
  if(fibre&&fibre.length*8!==vertex.byteLength)throw Error('Wrong hull material stream')
  let grain=new Int16Array(dest.byteLength/8)
  let data=new DataView(dest.buffer),next=0,parts=0
  const ships=new Map()
  function put(v,tag,body){
    if(next*size===dest.byteLength){
      const more=new Uint8Array(2*dest.byteLength)
      more.set(dest);dest=more;data=new DataView(more.buffer)
      const stretch=new Int16Array(grain.length*2)
      stretch.set(grain);grain=stretch
    }
    const k=next++*size
    for(let j=0;j<3;j++){
      const u=v[j]
      body.low[j]=min(body.low[j],u);body.high[j]=max(body.high[j],u)
      if(abs(u)>=8)throw Error('Outsize Rio hull')
      data.setInt16(k+2*j,round(lengthUnit*u),true)
      data.setInt8(k+12+j,min(127,max(-127,round(v[5+j]))))
    }
    data.setUint16(k+6,tag|v[8],true)
    data.setUint16(k+8,round(v[3]),true)
    data.setUint16(k+10,round(v[4]),true)
    data.setInt8(k+15,v[9])
    grain[k/8]=round(v[10]);grain[k/8+1]=round(v[11])
  }
  for(const boat of plan){
    const read=localFrame(boat,view,fibre,chart),start=next,begin=parts
    const groups=[],ids=new Map()
    let bob=0
    function emit(poly,label,kind='wood'){
      let body=ids.get(label)
      if(!body){
        if(parts===fragmentCount)throw Error('Rio timber limit')
        body={tag:(fragmentStart+parts++)<<7,kind,low:[Infinity,Infinity,Infinity],high:[-Infinity,-Infinity,-Infinity]}
        groups.push(body);ids.set(label,body)
      }
      for(let j=2;j<poly.length;j++){
        put(poly[0],body.tag,body)
        put(poly[j-1],body.tag,body)
        put(poly[j],body.tag,body)
      }
    }
    // Bevel the cuts across the real rails. The hood comes away on
    // its bent ribs. Preserve the binding ropes on their own spindle.
    const ribs=[-.316,-.119,.081,.283].map((z,i)=>p=>p[2]+.19*cos(i*4.65)*p[0]+.119*sin(i*4.79)*p[1]-z*boat.length)
    const bows=[p=>p[2]+.048*p[0]+.762,p=>p[2]-.055*p[1]-.29]
    const chine=p=>p[0]+.061*p[1]+.013*p[2]+.029
    const skin=(poly,arches,i=0)=>{
      function side(w){
        halves(w,chine,(face,right)=>emit(face,(arches?'rib':'deck')+i+':'+right,arches?'load':'wood'))
      }
      const stations=arches?bows:ribs
      if(i===stations.length)return side(poly)
      halves(poly,stations[i],(w,after)=>after?skin(w,arches,i+1):side(w))
    }
    for(const [name,,offset,n] of entries){
      const [vessel,label]=name.split(' · ')
      if(vessel!==boat.name||label==='moor')continue
      bob=view.getUint16(index[offset]*size+6,true)>>7
      if(label==='vegetables and wicker'){bundles(view,index,offset,n,read,emit);continue}
      for(let i=offset;i<offset+n;i+=3){
        const p=[read(index[i]),read(index[i+1]),read(index[i+2])]
        if(label==='lashings')emit(p,label,'load')
        else skin(p,label==='felze')
      }
    }
    if(!groups.length)continue
    for(const b of groups){
      b.centre=b.low.map((v,i)=>(b.high[i]+v)*.5)
      b.span=b.low.map((v,i)=>b.high[i]-v)
    }
    ships.set(boat.name,{start,begin,bob,groups,count:next-start})
  }
  return parts?{vertices:dest.subarray(0,next*size),grain:grain.subarray(0,next*2),ships,parts}:null
}

// Draw the cut vessel in the very pose it had just before contact.
// Each fragment has its own mass centre and normal basis, and the
// previous pose uses the same age as the rest of the flight.
export function casts(model,chart=pantalon){
  const {xx,xy}=chart
  const cache=new WeakMap(),q=new Float64Array(16)
  const scratch=[]
  function set(data,k,p,t){
    piecePose(q,0,p,t)
    if(q[12]<0){
      data.fill(0,k,k+12)
      data[k]=data[k+5]=data[k+10]=1
      data[k+7]=-500
      return
    }
    for(let i=0;i<12;i++)data[k+i]=q[i]
  }
  function write(data,offset,state,last,time){
    scratch.length=0
    if(!state?.wrecks?.size)return scratch
    let dt=state.elapsed-last
    if(dt<0||dt>.16)dt=0
    for(const e of state.wrecks.values()){
      if(!e.rio)continue
      const age=state.elapsed-e.at
      if(age<0||age>7.84)continue
      const hull=model.ships.get(e.rio)
      if(!hull)continue
      let parts=cache.get(e)
      if(!parts){
        const id=hull.bob
        const phase=(time-age)*1.813+id*2.456
        const u=.021*sin(.718*phase),v=.031*sin(.781*phase+.44)
        const x=xx*u+xy*v,z=xy*u-xx*v
        const y=.018*sin(phase)+.011*sin(phase*1.788)
        parts=launchPieces({...e,size:1},hull.groups)
        for(const p of parts){
          const sway=xx*(p.px-e.cx)+xy*(p.pz-e.cz)
          p.px+=x;p.pz+=z;p.py+=y+.019*sway*sin(phase*.812)
        }
        cache.set(e,parts)
      }
      for(let i=0;i<parts.length;i++){
        const k=offset+(hull.begin+i)*24
        set(data,k,parts[i],age);set(data,k+12,parts[i],age-dt)
      }
      scratch.push(hull)
    }
    return scratch
  }
  return write
}
