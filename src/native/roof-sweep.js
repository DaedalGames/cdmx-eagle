const {abs,min,max,sqrt,hypot}=Math
export function roofHeight(o,x,z){
  const a=o.slopes
  for(let i=0;i<a.length;i+=13){
    if(a[i]*x+a[i+1]*z>a[i+2]+.007)continue
    if(a[i+3]*x+a[i+4]*z>a[i+5]+.007)continue
    if(a[i+6]*x+a[i+7]*z>a[i+8]+.007)continue
    return (a[i+11]-a[i+9]*x-a[i+10]*z)/a[i+12]
  }
  return 0
}
export function hitRoof(out,o,x,y,z,dx,dy,dz,r,ry){
  const a=o.slopes
  let found=false
  slabs:for(let i=0;i<a.length;i+=13){
    let start=-1e5,end=min(1,out.at),nx=0,ny=0,nz=0
    for(let j=0;j<5;j++){
      const k=i+3*j
      const X=j===4?0:a[k],Z=j===4?0:a[k+1],Y=j===4?-1:j===3?a[k+3]:0
      const margin=j===4?ry:j===3?sqrt((X*X+Z*Z)*r*r+Y*Y*ry*ry):r
      const left=(j===4?-o.lo:a[k+2])+margin-X*x-Y*y-Z*z
      const rate=dx*X+dy*Y+dz*Z
      if(abs(rate)<1e-9){if(left<0)continue slabs;continue}
      const f=left/rate
      if(rate>0)end=min(end,f)
      else if(f>start){start=f;nx=X;ny=Y;nz=Z}
      if(start>end||end<0)continue slabs
    }
    if(start<=end&&end>=0){
      // Offsetting three edges alone leaves long spikes beyond narrow
      // eaves. In a vertex sector the horizontal sweep meets a circle.
      // Resolve the first contact on the arc, including a sweep that
      // begins inside the spike and travels towards the real corner.
      if(r>0){
        const at=max(0,start),px=x+at*dx,pz=z+at*dz
        for(let k=i;k<i+9;k+=3){
          const j=k===i+6?i:k+3
          const u=a[k],v=a[k+1],U=a[j],V=a[j+1]
          const f=u*px+v*pz-a[k+2],g=U*px+V*pz-a[j+2]
          if(f<=0&&g<=0)continue
          const c=u*U+v*V
          if(f<c*g||g<c*f)continue
          const det=u*V-v*U
          if(abs(det)<1e-10)break
          const X=(V*f-v*g)/det,Z=(u*g-U*f)/det
          const cut=X*X+Z*Z-r*r
          if(cut<=1e-10)break
          const towards=-(X*dx+Z*dz)
          if(towards<=0)continue slabs
          const disc=towards*towards-(dx*dx+dz*dz)*cut
          if(disc<0)continue slabs
          const t=cut/(towards+sqrt(disc))
          start=at+t
          if(start>end)continue slabs
          nx=(X+dx*t)/r;ny=0;nz=(Z+dz*t)/r
          break
        }
      }
      found=true;out.at=max(0,start);out.interior=start<-.0001
      out.nx=nx;out.ny=ny;out.nz=nz;out.o=o
    }
  }
  return found
}

// For each triangle, retain the three oriented vertical bounds and the
// actual inclined top. The collision test clips an expanded swept segment
// to the prism between this top and the eaves. Holes stay open.
export function slopes(space,points,tri){
  let x0=1e6,x1=-1e6,z0=1e6,z1=-1e6,lo=1e6,hi=-1e6
  for(const [x,y,z] of points){
    x0=min(x,x0);x1=max(x,x1);lo=min(lo,y);hi=max(hi,y);z0=min(z,z0);z1=max(z,z1)
  }
  const w=x1-x0,d=z1-z0
  if(w<.04||d<.04||!tri.length)return
  const o=space.block(.5*(x0+x1),lo-.183,.5*(z0+z1),w,hi-lo+.183,d,0,'roof')
  const planes=new Float64Array(13*tri.length/3)
  let k=0
  for(let j=0;j<tri.length;j+=3){
    const a=points[tri[j]],b=points[tri[j+1]],c=points[tri[j+2]]
    const u=b[0]-a[0],v=b[2]-a[2],y=b[1]-a[1],t=c[0]-a[0],s=c[2]-a[2],r=c[1]-a[1]
    const det=u*s-v*t
    if(abs(det)<.00001)continue
    const dx=(s*y-v*r)/det,dz=(u*r-t*y)/det
    if(abs(dx)>6||abs(dz)>6)continue
    const sign=det>0?1:-1
    for(let i=0;i<3;i++){
      const p=i===0?a:i===1?b:c,q=i===0?b:i===1?c:a
      const vx=q[0]-p[0],vz=q[2]-p[2],n=sign/hypot(vx,vz)
      const nx=vz*n,nz=-vx*n
      planes[k++]=nx;planes[k++]=nz;planes[k++]=p[0]*nx+p[2]*nz
    }
    const norm=1/sqrt(1+dx*dx+dz*dz)
    planes[k++]=-dx*norm;planes[k++]=-dz*norm;planes[k++]=(a[1]-a[0]*dx-a[2]*dz)*norm
    planes[k++]=norm
  }
  o.slopes=planes.subarray(0,k)
  if(points.length===6){
    const [x,y,z]=points[4],[X,Y,Z]=points[5],length=hypot(X-x,Z-z)
    if(length>2.86&&abs(y-Y)<.039&&abs(y-hi)<.039)o.ridge={x,y,z,u:(X-x)/length,w:(Z-z)/length,length}
  }
  o.lintel=true
  return o
}
