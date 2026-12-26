// Recover the centre and section of the small lathed rails and castings
// built in foundry.py. Every strip must close around all four sides, carry
// the expected material and own its vertices. The original face stream
// remains intact for the near model, occluders and shadows.
const {abs,hypot,max,min}=Math
const corners=[0,1,2,5]
export function ironwork({gallery,panel,frame,faces,p,quad,same,isolated,mount,material,allowed,lines,depths}){
  function centre(row){
    const c=[0,0,0]
    for(const i of row){
      c[0]+=.25*p[i*10]
      c[1]+=.25*p[i*10+1]
      c[2]+=.25*p[i*10+2]
    }
    return c
  }
  function section(row){
    let low=Infinity,high=-Infinity,span=0
    for(const a of row){
      const z=p[a*10+2]
      low=min(low,z)
      high=max(high,z)
      for(const b of row)span=max(span,hypot(p[a*10]-p[b*10],p[a*10+1]-p[b*10+1]))
    }
    return [span*.5,(high-low)*.5]
  }
  function ring(start,step,offset=0){
    return [0,1,2,3].map(x=>faces[start+step*x+offset])
  }
  function closed(start,step,id,turned=false){
    for(let k=0;k<4;k++){
      const at=start+k*step,next=start+(k+1)%4*step
      if(!quad(at,id)||!same(faces[at+(turned?5:1)],faces[next])||!same(faces[at+2],faces[next+(turned?1:5)]))return false
    }
    return true
  }
  function cap(row,start,id){
    return quad(start,id)&&row.every(a=>corners.some(k=>same(a,faces[start+k])))
  }
  let count=0
  function sleeve(start,step,A,B,r,id,turned=false){
    for(let k=0;k<4;k++){
      const q=start+k*step
      mount(faces[q],A,r);mount(faces[q+1],turned?B:A,r)
      mount(faces[q+2],B,r);mount(faces[q+5],turned?A:B,r)
    }
    lines.push(...A,r,...B,id)
    count+=4
  }
  function hoop(i,id){
    // A lathe writes one full revolution of quads per profile side.
    // Find the seam geometrically and then follow the profile around it.
    let n=1
    while(n<=256){
      const q=i+(n-1)*6
      if(!quad(q,id))return 0
      if(same(faces[q+1],faces[i]))break
      if(!quad(q+6,id)||!same(faces[q+1],faces[q+6]))return 0
      n++
    }
    if(n<32||n>256||i+n*24>faces.length)return 0
    const step=6*n
    const stations=[]
    let radius
    for(let k=0;k<n;k++){
      const q=i+k*6
      if(!closed(q,step,id,true))return 0
      for(let a=0;a<4;a++){
        if(!same(faces[q+a*step+1],faces[i+(k+1)%n*6+a*step]))return 0
      }
      const row=ring(q,step)
      const y=row.map(a=>p[a*10+1])
      const h=(max(...y)-min(...y))*.5
      const b=row.map(a=>hypot(p[a*10]-p[row[0]*10],p[a*10+2]-p[row[0]*10+2]))
      if(abs(h-.0285)>.0001||abs(max(...b)-.045)>.0001)return 0
      radius=.0285
      stations.push(centre(row))
    }
    if(!isolated(i,4*n))return 0
    for(let k=0;k<n;k++)sleeve(i+6*k,step,stations[k],stations[(k+1)%n],radius,id,true)
    return 4*n
  }
  function casting(i,id){
    // Unlike a turned profile, a woven mould writes four sides first,
    // then the next segment, then two end caps. A straight bar starts
    // with both caps and finishes with its four sides.
    const bar=closed(i+12,6,id)
    const start=bar?i+12:i
    if(!bar&&!closed(start,6,id))return 0
    const rows=[ring(start,6)],points=[],radii=[]
    for(let k=0;k<16;k++){
      const q=start+24*k
      if(k&&(!closed(q,6,id)||!rows[k].every((v,j)=>same(v,faces[q+6*j]))))break
      rows.push(ring(q,6,5))
      if(bar)break
    }
    const n=rows.length-1
    const caps=bar?i:i+24*n
    if(!n||!cap(rows[0],caps,id)||!cap(rows[n],caps+6,id)||!isolated(i,n*4+2))return 0
    const depthsAt=[]
    for(const row of rows){
      const [radius,depth]=section(row),c=centre(row)
      if(radius<.018||radius>.03051||depth<.02299||depth>.056||abs(c[2])>.00001)return 0
      points.push(c);radii.push(radius);depthsAt.push(depth)
    }
    // Fixed section in the plane of the panel. Smooth curves are built
    // from the measured, slightly varying ellipse sections.
    for(let k=0;k<n;k++){
      const r=(radii[k]+radii[k+1])*.5
      depths[lines.length/8]=(depthsAt[k]+depthsAt[k+1])*.5
      sleeve(start+24*k,6,points[k],points[k+1],r,id)
    }
    for(const j of corners){
      mount(faces[caps+j],points[0],radii[0])
      mount(faces[caps+6+j],points[n],radii[n])
    }
    count+=2
    return 4*n+2
  }
  function moulding(start,id){
    // Structural stiles and rails, each formed by a closed box. Exclude
    // foot blocks, end caps and the six-sided finial between panels.
    if(!closed(start+12,6,id)||!cap(ring(start+12,6),start,id) ||
      !cap(ring(start+12,6,5),start+6,id)||!isolated(start,6))return 0
    const low=[Infinity,Infinity,Infinity],high=[-Infinity,-Infinity,-Infinity]
    for(let a=0;a<12;a++){
      const t=10*faces[start+a]
      for(let d=0;d<3;d++){
        low[d]=min(low[d],p[t+d]);high[d]=max(high[d],p[t+d])
      }
    }
    const [w,h,s]=low.map((v,k)=>high[k]-v)
    const upright=h>1.01&&w<.111
    if((!upright&&!(w>1.33&&h<.092))||s>.241||abs(high[2]+low[2])>.00001)return 0
    const axis=upright?1:0
    const r=(upright?w:h)*.5
    const mid=high.map((v,k)=>(v+low[k])*.5)
    const A=[...mid],B=[...mid]
    A[axis]=low[axis];B[axis]=high[axis]
    for(let a=0;a<36;a++){
      const v=faces[start+a]
      if(!low.every((q,d)=>q===p[10*v+d]||high[d]===p[10*v+d]))return 0
    }
    for(let a=0;a<36;a++){
      const v=faces[start+a]
      mount(v,p[10*v+axis]<mid[axis]?A:B,r)
    }
    depths[lines.length/8]=s*.5
    lines.push(...A,r,...B,id);count+=6
    return 6
  }
  if(gallery||panel)for(let i=0;i+23<faces.length;i+=3){
    const id=material(faces[i])
    if(!allowed.has(id)||!quad(i,id))continue
    const n=gallery?hoop(i,id):frame?moulding(i,id):casting(i,id)
    if(n)i+=6*n-3
  }
  return count
}
