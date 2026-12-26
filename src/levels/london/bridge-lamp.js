import {railGrade,railStation} from './cannon.js'
// Fix one jet to the measured centre of each glass body. The photometry
// register groups opposing heads in a cluster. Each retains its own flame,
// even when a shared area source lights the pavement, the fog and the water.
const bridge=new Map([['iron.burners.0',46],['iron.lights.1.0',6],['iron.lights.-1.0',14],['rail.lamps.0',12]])
export function bridgeLamp(plan){
  const glass=plan.materials.find(m=>m.name==='Gas  /  Ground glass')?.id
  return (chunk,blob)=>{
    const count=bridge.get(chunk.name)
    if(!count||plan.edition!=='surveyZ')return 0
    const p=new Float32Array(blob,0,chunk.nv*10)
    const code=new Int16Array(blob,0,chunk.nv*20)
    const lantern=[]
    const bodies=[]
    for(let i=0;i<chunk.nv;i++){
      const k=i*20+14
      if(code[k]!==glass)continue
      if(code[k+3])throw Error('Occupied bridge burner')
      lantern.push(i)
    }
    // Each shell has four sloping panes and two closed ends between
    // the metal rims. Confirm both rings before writing.
    if(lantern.length!==24*count)throw Error('Incomplete bridge standard')
    // Vertices in the rail export are cache ordered. A glass hood is
    // under one metre across and the nearest pair are over 20 m apart.
    if(chunk.name!=='rail.lamps.0'){
      for(let i=0;i<lantern.length;i+=24)bodies.push(lantern.slice(i,i+24))
    }else for(const i of lantern){
      const group=bodies.find(([j])=>Math.hypot(p[10*i]-p[10*j],p[10*i+1]-p[10*j+1],p[10*i+2]-p[10*j+2])<1.31)
      if(group)group.push(i)
      else bodies.push([i])
    }
    if(bodies.length!==count||bodies.some(b=>b.length!==24))throw Error('Disconnected lamp shell')
    const jets=[]
    // ironrail.form_grade displaces each mesh vertex separately. Undo
    // the shallow parabolic grade before measuring the glass rings.
    const drop=(x,z)=>chunk.name==='rail.lamps.0'?railGrade(railStation([x,0,z])):0
    const level=k=>p[k+1]-drop(p[k],p[k+2])
    for(const body of bodies){
      const [x,y,z]=[0,1,2].map(d=>body.reduce((s,j)=>s+(d===1?level(j*10):p[j*10+d]),0)/24)
      const scale=Math.abs(level(body[0]*10)-y)*2/.617
      if(scale<1.05||scale>1.19)throw Error('Unexpected burner scale')
      // gas.py places the source at .354 m and the centre at .3545.
      const source=y-.0005*scale
      const rings=new Set()
      for(const j of body){
        const k=j*10,dx=p[k]-x,dy=p[k+1]-(source+drop(x,z)),dz=p[k+2]-z
        const height=(level(k)-source)/scale
        const radius=Math.hypot(dx,dz)/scale
        if(Math.abs(height-(dy<0?-.308:.309))>.00005||
          Math.abs(radius-(dy<0?.22:.319))>.00005)
          throw Error('Broken lamp glass')
        rings.add([dx,dy,dz].join())
        jets.push([k,20*j+14,dx,dy,dz])
      }
      if(rings.size!==8)throw Error('Inconsistent glass vertices')
    }
    for(const [k,i,dx,dy,dz] of jets){
      p[k+4]=dx;p[k+5]=dz
      code[i+1]=Math.round(dy*10000);code[i+3]=6320
    }
    return count
  }
}
