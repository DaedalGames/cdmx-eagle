// The raised seams on St Paul's lead fields are only 24 mm wide in
// places. A single pixel seeing one side of a seam should receive the
// broader sheet's normal as the projected area tends to zero. Keep all
// geometry, silhouettes, cast shadows and physical contact unchanged.
// The generating ellipse is the one in src/pauls.py::dome_point().
const {min,max,hypot,round}=Math
export const rollTag=4094

export function shellProfile(plan){
  const sheet=plan.chunks.find(c=>c.label?.includes('The lead dome'))
  if(!sheet)return null
  const centre=sheet.min.map((v,k)=>(v+sheet.max[k])*.5)
  const panels=plan.materials.filter(m=>/^Wren\s*\/\s*Dome\s/.test(m.name))
    .sort((a,b)=>a.color[0]-b.color[0])
  if(!panels.length)return null
  const slot=panels[Math.floor(panels.length/2)].id
  const diameter=sheet.max[0]-sheet.min[0]
  const aspect=diameter/40
  return {x:centre[0],y:sheet.min[1],z:centre[2],radius:diameter*.5,vertical:aspect*aspect,slot}
}

export function measureRolls(shell,chunk,blob){
  if(!shell||!chunk.label?.includes('Radial ribs and cover rolls')||chunk.instances?.length)return 0
  const {nv,ne}=chunk
  const v=new Float32Array(blob,0,nv*10)
  const b=new Int16Array(blob,0,nv*20)
  const triangles=new Uint32Array(blob,nv*40,ne)
  const widths=new Float32Array(nv)
  // Use the smallest support altitude of each original triangle and
  // keep the wider of two triangles where they share a corner.
  for(let i=0;i<ne;i+=3){
    const a=triangles[i]*10,d=triangles[i+1]*10,e=triangles[i+2]*10
    const x=v[d]-v[a],y=v[d+1]-v[a+1],z=v[d+2]-v[a+2]
    const p=v[e]-v[a],q=v[e+1]-v[a+1],r=v[e+2]-v[a+2]
    const scale=max(hypot(x,y,z),hypot(p,q,r),hypot(x-p,y-q,z-r))
    if(scale<.000001)continue
    const width=hypot(y*r-z*q,z*p-x*r,x*q-y*p)/scale
    for(let j=i;j<i+3;j++)widths[triangles[j]]=max(widths[triangles[j]],width)
  }
  let marked=0
  for(let i=0;i<nv;i++){
    const offset=10*i,k=i*20+14
    if(!widths[i]||b[k+3]||b[k+1]||b[k+2])continue
    const x=v[offset]-shell.x,z=v[offset+2]-shell.z
    const y=(v[offset+1]-shell.y)*shell.vertical
    const inv=1/max(.0001,hypot(x,y,z))
    v[offset+4]=x*inv
    v[offset+5]=z*inv
    // Distinguish the .302 m high principal roll from the .103 m
    // subsidiary one by its signed distance above the fitted plate.
    const height=.5*inv*(x*x+z*z+y*(v[offset+1]-shell.y)-shell.radius*shell.radius)
    const major=height>.109
    b[k+1]=(major?-1:1)*min(32767,max(1,round(10000*widths[i])))
    b[k+2]=shell.slot
    b[k+3]=rollTag
    marked++
  }
  return marked
}
