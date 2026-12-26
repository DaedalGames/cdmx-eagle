// Annotate individual Istrian stones, in place on the measured stage.
// Each rectangle owns a four-vertex island. Reuse the detail coordinates
// for a signed corner on that face and a quarry index. Keep the original
// positions, lighting UVs and motion field in both render passes.
export function stoneCourse(meta,vertices,indices,coords){
  if(!meta.site||!coords)return
  const local=new Int16Array(coords.buffer,coords.byteOffset,coords.byteLength/2)
  const span=new Int16Array(vertices.buffer,vertices.byteOffset,vertices.byteLength/2)
  const zones={'Ponte · volta':112,'Ponte · archivolts':113,'Ponte · ashlar and impost':114,
     'Ponte · corbels':115,'Ponte · corrimano':116}
  function length(a,b){
     return Math.hypot((span[8*a]-span[8*b])/512,(span[8*a+1]-span[8*b+1])/360,(span[8*a+2]-span[8*b+2])/512)
  }
  for(const [name,,start,count] of meta.records){
    const group=zones[name]
    if(!group)continue
    for(let k=start;k+5<start+count;k+=3){
      const a=indices[k],b=indices[k+1],c=indices[k+2],d=indices[k+5]
      if(a!==indices[k+3]||c!==indices[k+4]||b!==a+1||c!==a+2||d!==a+3)continue
      const w=length(a,b),h=length(a,d)
      if(Math.min(w,h)<.052||Math.max(w,h)>4.75)continue
      if(Math.abs(length(b,c)-h)>.63*h||Math.abs(length(c,d)-w)>.63*w)continue
      const seed=Math.imul(a,2654435769)>>>0
      for(let i=a;i<=d;i++){
        local[i*2]=((seed>>5&31)-16)*2048+((i===a||i===d)?512:1536)
        local[i*2+1]=((seed>>15&31)-16)*2048+(i<=b?512:1536)
        vertices[i*16+15]=group
      }
      k+=3
    }
  }
}

// Add a dressed face to the exposed voussoirs of the approach and the
// underside. The original face remains in the lime bed, visible through
// chips and gaps. Both new rings use the measured block and its diffuse
// transport page. No change to the collision source or the game asset.
export function arrises(meta,source,original,local){
 const same={vertex:source,index:original,metres:local,nv:source.length/16,ne:original.length}
 if(!meta.site||!local)return same
 const course=meta.records.filter(([name])=>name.startsWith('Ponte · '))
 const vertices=new Int16Array(source.buffer,source.byteOffset,source.byteLength/2)
 const normals=new Int8Array(source.buffer,source.byteOffset,source.byteLength)
 const coords=new Int16Array(local.buffer,local.byteOffset,local.byteLength/2)
 const {abs,min,max,hypot,round,floor}=Math
 const units=meta.site.units
 const sides=[0,1,2]
 const point=(a,j)=>vertices[8*a+j]/units[j]
 const unit=d=>{const size=hypot(...d)||1;return d.map(x=>x/size)}
 const delta=(a,b)=>sides.map(j=>point(b,j)-point(a,j))
 const faces=[]
 for(const [name,,start,count] of course){
    for(let j=start;j+5<start+count;j+=3){
       const a=original[j],b=original[j+1],c=original[j+2],d=original[j+5]
       if(b!==a+1||c!==a+2||d!==a+3||a!==original[j+3]||c!==original[j+4])continue
       const type=source[16*a+15]
       if(type<112||type>116)continue
       const N=unit(sides.map(i=>normals[16*a+12+i]))
       if(type===112?(N[2]>-.55||abs(N[1])>.17):(N[1]<.82||point(a,1)+meta.site.shift[1]<7.))continue
       const E=delta(a,b),F=delta(a,d)
       const w=hypot(...E),h=hypot(...F)
       if(min(w,h)<.113||max(w,h)>4.)continue
       if(abs(hypot(...delta(d,c))-w)>.32*w||abs(hypot(...delta(b,c))-h)>.32*h)continue
       if(abs(E.reduce((v,x,i)=>v+F[i]*x,0))>w*h*.325)continue
       faces.push([a,w,h,unit(E),unit(F),N,type])
       j+=3
    }
 }
 if(!faces.length)return same
 const div=4,per=4*div,stages=3,n=per*stages+1
 const nv=same.nv+faces.length*n,ne=same.ne+faces.length*per*(2*stages-1)*3
 const vertex=new Uint8Array(nv*16),index=new Uint32Array(ne),metres=new Uint8Array(nv*4)
 vertex.set(source);index.set(original);metres.set(local)
 const V=new Int16Array(vertex.buffer),M=new Int16Array(metres.buffer)
 let iv=same.nv,ie=same.ne
 const tri=(a,b,c)=>{index[ie++]=a;index[ie++]=b;index[ie++]=c}
 for(const [a,w,h,U,T,N,type] of faces){
    let seed=Math.imul(a+91479,19813)>>>0
    const rand=()=>{seed=(Math.imul(1664525,seed)+1013904223)>>>0;return seed/4294967296}
    const height=(.0063+.0093*rand())*min(1,min(w,h)*4.11)
    const shift=rand()-.5
    function emit(u,v,z,du,dv){
       const k=iv++,f=[(1-u)*(1-v),u*(1-v),u*v,(1-u)*v]
       const Q=unit(N.map((s,j)=>s+du*U[j]+dv*T[j]))
       for(let j=0;j<3;j++){
         let x=0
         for(let i=0;i<4;i++)x+=f[i]*vertices[8*(a+i)+j]
         V[8*k+j]=round(x+units[j]*z*N[j])
         vertex[16*k+12+j]=round(Q[j]*127)&255
       }
       V[8*k+3]=vertices[8*a+3]
       vertex[16*k+15]=type
       for(let j=0;j<2;j++){
          let x=0,m=0
          for(let i=0;i<4;i++){
             x+=f[i]*(vertices[8*(a+i)+4+j]&65535)
             m+=f[i]*coords[2*(a+i)+j]
          }
          V[8*k+4+j]=round(x)&65535
          M[2*k+j]=round(m)
       }
       return k
    }
    const st=iv
    const scars=Array.from({length:per},(_,i)=>{
       const corner=i%div===0
       return min(.037,(corner?.0037:.0004)+rand()**6*(corner?.031:.019))
    })
    for(let r=0;r<stages;r++){
       for(let j=0;j<per;j++){
          const edge=floor(j/div),s=(j%div)/div,t=s===0
          const nick=scars[j]
          const d=min(.15*min(w,h),(.0033+.0038*rand()+nick)*.543+(.0056+.0031*rand()+.38*nick)*r)
          const rx=d/w,ry=d/h
          const ox=edge===0?s:edge===1?1:edge===2?1-s:0
          const oy=edge===0?0:edge===1?s:edge===2?1:1-s
          const u=ox+(1-2*ox)*rx,v=oy+(1-2*oy)*ry
          const z=r===0?.0011:r===1?height*.706:height
          const bevel=r===0?.766:r===1?.476:.074
          const ax=ox===0?-1:ox===1?1:0,ay=oy===0?-1:oy===1?1:0
          const strength=bevel*(1.-7.*nick)*(.871+rand()*.246)
          const e=emit(u,v,z*(.986+.132*shift*(v-.5)),ax*strength,ay*strength)
          if(r>0){
            const after=st+r*per+(j+1)%per
            tri(e-per,after-per,e);tri(e,after-per,after)
          }
       }
    }
    const center=emit(.5,.5,height+.0018,0,0),last=center-per
    for(let j=0;j<per;j++)tri(last+j,last+(j+1)%per,center)
 }
 if(iv!==nv||ie!==ne)throw Error('Incorrect area of arch stones')
 meta.records.push(['Ponte · profili','03',same.ne,ne-same.ne,-27,-14,-1,27,14,14])
 return {vertex,index,metres,nv,ne}
}
