// Measure the original arched backing plates, leaving the saddle bars,
// mullions and stone reveals in place. The mesh has independent normals
// at its front, back and returns. Shared indices identify the front or
// back chart without welding across the moulding.
export const aisleTag=4101
// The lit service uses the same gas ring for the glass, the light cast
// into the peristyle and the air between the columns. The lower aisles
// have separate lanterns. Their single arched plates are not crown glass.
export const serviceLight=3.26
export function crownLight(m){
  if(!/^Chapter\s*\/\s*Crown glass (?:0[0-9]|10)$/.test(m.name))return 1
  // Distribute the extra interior light more evenly than the direct
  // gas jets. Bays just above the jets already show the brightest
  // leaded panes. Keep their seams even at the nearest approach.
  return 1+(serviceLight-1)*1.55/(1+8.12*m.emission[0])
}
export function aisleMaterial(plan){
  return plan.materials.find(m=>/^Wren\s*\/\s*Light within$/.test(m.name))?.id??-1
}
export function measureAisles(id,chunk,blob){
  if(id<0||!chunk.name?.startsWith('model.')||!chunk.ne)return []
  const {nv,ne}=chunk
  const b=new Int16Array(blob,0,20*nv)
  const f=new Float32Array(blob,0,10*nv)
  const i8=new Int8Array(blob,0,40*nv)
  const faces=new Uint32Array(blob,nv*40,ne)
  const parent=new Map()
  function root(v){
    if(!parent.has(v))parent.set(v,v)
    let u=v
    while(parent.get(u)!==u)u=parent.get(u)
    parent.set(v,u)
    return u
  }
  for(let t=0;t<ne;t+=3){
    const a=faces[t]
    if(b[20*a+14]!==id)continue
    const v=root(a)
    parent.set(root(faces[t+1]),v)
    parent.set(root(faces[t+2]),v)
  }
  if(!parent.size)return []
  const charts=new Map(),result=[]
  for(const v of parent.keys()){
    const r=root(v)
    if(!charts.has(r))charts.set(r,[])
    charts.get(r).push(v)
  }
  for(const vs of charts.values()){
    if(vs.length<8)continue
    if(vs.some(v=>b[20*v+14]!==id||b[20*v+15]||b[20*v+16]||b[20*v+17]))continue
    const lo=Math.min(...vs.map(v=>f[10*v+1])),hi=Math.max(...vs.map(v=>f[10*v+1]))
    const base=vs.filter(v=>Math.abs(f[10*v+1]-lo)<.001)
    if(base.length!==2)continue
    const x=f[10*base[0]],z=f[10*base[0]+2]
    const dx=f[10*base[1]]-x,dz=f[10*base[1]+2]-z
    const width=Math.hypot(dx,dz),height=hi-lo
    if(width<3.175||width>4.516||height<6.65||height>7.92)continue
    const k=40*vs[0]+12
    const sign=Math.sign(i8[k+2]*dx-i8[k]*dz)
    if(!sign)continue
    const tx=sign*dx/width,tz=sign*dz/width
    const midX=x+.5*dx,midZ=z+.5*dz
    const r=.5*width,top=height-r
    const chart=vs.map(v=>{
      const a=f[10*v]-midX,c=f[10*v+2]-midZ
      const u=a*tx+c*tz,y=f[10*v+1]-lo
      const off=Math.abs(tz*a-tx*c)
      const error=Math.abs(r-Math.hypot(u,Math.max(0,y-top)))
      return {v,u,y,error,off}
    })
    if(chart.some(e=>e.error>.001||e.off>.001))continue
    for(const {v,u,y} of chart){
      f[10*v+4]=u
      f[10*v+5]=y
      b[20*v+15]=Math.round(width*1000)
      b[20*v+16]=Math.round(height*1000)
      b[20*v+17]=aisleTag
    }
    result.push({midX,midZ,lo,width,height,tx,tz,vertices:vs.length})
  }
  return result
}
// The paired sheets are 8 cm apart. Only the one whose normal leaves
// the cathedral illuminates the rain and the masonry. Use the actual
// local-to-survey placement of each sheet, including the polygonal apse.
export function aisleLights(charts,chunk){
  const list=[]
  if(!charts.length)return list
  const identity=[1,0,0,0,0,1,0,0,0,0,1,0]
  for(const m of chunk.instances||[identity]){
    for(const a of charts){
      const x=m[0]*a.midX+m[2]*a.midZ+m[3]
      const z=m[8]*a.midX+m[10]*a.midZ+m[11]
      const nx=-m[0]*a.tz+m[2]*a.tx,nz=-m[8]*a.tz+m[10]*a.tx
      if((x+25.05)*nx+(z+421.10)*nz<=0)continue
      const y=m[7]+a.lo+.5*a.height
      list.push({pos:[x,y,z],color:[1,.454,.169],power:4.8,radius:1.76,
        opening:[nx,nz,a.width,a.height]})
    }
  }
  return list
}
