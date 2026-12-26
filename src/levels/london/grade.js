// Exact height on the surveyed terrain. This mesh deliberately has a
// cut-out at the waterline, so no inferred modern shoreline is needed.
const {min,max,ceil,floor,abs,sqrt}=Math
const step=16,inv=1/step
export function streetGrade(chunk,blob){
  const N=chunk.ne/3,points=new Float32Array(blob,0,10*chunk.nv)
  const idx=new Uint32Array(blob,40*chunk.nv,chunk.ne)
  const x0=floor(chunk.min[0]*inv)-1,z0=floor(chunk.min[2]*inv)-1
  const width=ceil(chunk.max[0]*inv)-x0+2,height=ceil(chunk.max[2]*inv)-z0+2
  const offset=new Uint32Array(width*height+1),faces=new Float32Array(9*N)
  const spans=new Int32Array(N*4)
  for(let i=0;i<N;i++){
    const a=10*idx[i*3],b=10*idx[i*3+1],c=10*idx[i*3+2]
    const x=points[a],y=points[a+1],z=points[a+2]
    const ax=points[b]-x,az=points[b+2]-z,bx=points[c]-x,bz=points[c+2]-z
    const area=ax*bz-az*bx
    if(abs(area)<.000001){spans[i*4+1]=-1;continue}
    const j=i*9
    faces[j]=x;faces[j+1]=y;faces[j+2]=z
    faces[j+3]=bz/area;faces[j+4]=-bx/area;faces[j+5]=points[b+1]-y
    faces[j+6]=-az/area;faces[j+7]=ax/area;faces[j+8]=points[c+1]-y
    const l=floor((x+min(0,ax,bx)-.0002)*inv)-x0,r=floor((x+max(0,ax,bx)+.0002)*inv)-x0
    const u=floor((z+min(0,az,bz)-.0002)*inv)-z0,v=floor((z+max(0,az,bz)+.0002)*inv)-z0
    const f=i*4
    spans[f]=l;spans[f+1]=r;spans[f+2]=u;spans[f+3]=v
    for(let zz=u;zz<=v;zz++)for(let xx=l;xx<=r;xx++)offset[zz*width+xx]++
  }
  const cursor=new Uint32Array(width*height)
  let total=0
  for(let i=0;i<cursor.length;i++){const n=offset[i];cursor[i]=offset[i]=total;total+=n}
  offset[cursor.length]=total
  const cells=new Uint32Array(total)
  for(let i=0;i<N;i++){
    const j=i*4
    for(let z=spans[j+2];z<=spans[j+3];z++)for(let x=spans[j];x<=spans[j+1];x++)cells[cursor[z*width+x]++]=i*9
  }
  let recent=-1
  function heightAt(j,x,z){
    const dx=x-faces[j],dz=z-faces[j+2]
    const a=dx*faces[j+3]+dz*faces[j+4]
    if(a<-.000002||a>1.000002)return 0
    const b=dx*faces[j+6]+dz*faces[j+7]
    if(b<-.000002||a+b>1.000002)return 0
    recent=j
    return faces[j+1]+a*faces[j+5]+b*faces[j+8]
  }
  function land(x,z){
    if(recent>=0){
      const h=heightAt(recent,x,z)
      if(h>0)return h
    }
    const i=floor(x*inv)-x0,j=floor(z*inv)-z0
    if(i<0||j<0||i>=width||j>=height)return 0
    const id=j*width+i,end=offset[id+1]
    for(let k=offset[id];k<end;k++){
      const h=heightAt(cells[k],x,z)
      if(h>0)return h
    }
    return 0
  }
  function lens(p,dx,dy,dz,r,reach){
    if(max(0,min(p.y,p.y+dy*reach))>chunk.max[1]+r+.05)return reach
    if(p.y<=land(p.x,p.z)+r)return reach
    const n=max(1,ceil(reach*sqrt(dx*dx+dy*dy+dz*dz)/.726))
    for(let i=1;i<=n;i++){
      let hi=i/n*reach
      if(p.y+dy*hi>=land(p.x+dx*hi,p.z+dz*hi)+r)continue
      let lo=(i-1)/n*reach
      for(let j=0;j<9;j++){
        const t=(lo+hi)*.5
        if(p.y+dy*t<land(p.x+dx*t,p.z+dz*t)+r)hi=t
        else lo=t
      }
      return lo
    }
    return reach
  }
  return {land,lens,faces:N,bytes:offset.byteLength+faces.byteLength+cells.byteLength,step}
}
