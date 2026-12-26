// Extract only wide, upright, fully opaque faces from unsplit fixed city
// meshes. Each rectangle is inscribed in two real triangles with the same
// diagonal. The shorter common height also works for sloping roof lines.
export function dockPanels(o,blob,materials){
  if(!o.name.startsWith('ward.')||o.instances||o.actors||o.performers||o.moving||o.live||
     o.dayOnly||o.nightOnly||o.glass||o.max[1]-o.min[1]<10)return null
  const p=new Float32Array(blob,0,10*o.nv),tags=new Int16Array(blob,0,20*o.nv)
  const index=new Uint32Array(blob,40*o.nv,o.ne),values=[]
  const upright=(a,b)=>p[a]===p[b]&&p[a+2]===p[b+2]
  for(let i=0;i+5<index.length;i+=3){
    if(index[i]!==index[i+3]||index[i+2]!==index[i+4])continue
    let a=index[i]*10,b=index[i+1]*10,c=index[i+2]*10,d=index[i+5]*10
    if(!upright(a,b)||!upright(c,d)){
      if(!upright(b,c)||!upright(d,a))continue
      const swap=a
      a=b;b=c;c=d;d=swap
    }
    const A=p[a+1],B=p[b+1],C=p[c+1],D=p[d+1]
    const lo=Math.max(Math.min(A,B),Math.min(C,D)),hi=Math.min(Math.max(A,B),Math.max(C,D))
    const dx=p[a]-p[c],dz=p[a+2]-p[c+2]
    // Smaller walls may be omitted. Never grow a wall to fill a gap.
    if(!((A-B)*(C-D)<0&&hi-lo>=10&&dx*dx+dz*dz>=16*16))continue
    const id=tags[2*a+14],m=materials[id]
    if(!m||m.glass||m.alpha<1||m.dayOnly||m.nightOnly||
       tags[2*b+14]!==id||tags[2*c+14]!==id||tags[2*d+14]!==id||
       Math.max(tags[2*a+17],tags[2*b+17],tags[2*c+17],tags[2*d+17])>=4096)continue
    // Choose endpoint order so increasing bearing means front-facing.
    const first=B>A?c:a,last=B>A?a:c
    values.push(p[first],p[first+2],p[last],p[last+2],lo,hi)
  }
  return values.length?new Float32Array(values):null
}

// Use a second perspective centred on the real eye, facing the dominant
// horizontal axis of the basin. A ray is specified by two slopes, sideways
// and vertical, per metre forward. Enclose ALL basin rays in a rectangle.
// Accept only nearer panels covering its full height at BOTH ends. Their
// upper and lower edges project to straight lines, so the full horizontal
// interval is blocked. Any remaining gap keeps the ordinary mirror.
export function behindStreets(pool,eye,level,records,clip,focal){
  if(!pool.enclosedHeight||!records||!clip||!(focal>0&&eye.y>level))return false
  const lo=pool.min,hi=pool.max
  const x=(lo[0]+hi[0])*.5-eye.x,z=(lo[2]+hi[2])*.5-eye.z
  const axis=Math.abs(x)>=Math.abs(z)?0:1,side=1-axis
  const sign=(axis?z:x)<0?-1:1,turn=axis?-sign:sign
  const origin=axis?eye.z:eye.x,lateral=axis?eye.x:eye.z
  const near=sign*((sign>0?lo:hi)[2*axis]-origin)-.01
  const far=sign*((sign>0?hi:lo)[2*axis]-origin)+.01
  if(!(near>32&&far>=near&&lo[1]>=level-.01&&hi[1]<=level+.01))return false
  // Stay well clear of the chase camera's near plane. Every point in the
  // target box is at least .25 * far in front of the lens. A covering
  // panel at axial distance >= 16 therefore reaches it at clip w >= 4.
  const w=clip[3]*(clip[3]<0?hi:lo)[0]+clip[7]*(clip[7]<0?hi:lo)[1]+
    clip[11]*(clip[11]<0?hi:lo)[2]+clip[15]
  if(!(w>.25*far))return false
  const left=turn*((turn>0?lo:hi)[2*side]-lateral)-.01
  const right=turn*((turn>0?hi:lo)[2*side]-lateral)+.01
  // Expand the water cone and inset each face against rounding and edge
  // rasterisation. Lower resolutions can only make the proof harder.
  const pad=.0003+.5/focal,edge=.0001+.1/focal
  const start=left/(left<0?near:far)-pad,end=right/(right>0?near:far)+pad
  const bottom=(level-.02-eye.y)/near-pad,top=(level+.02-eye.y)/far+pad
  if(!(start>=-1.5&&end<=1.5&&start<end&&bottom<top&&top<0))return false
  const spans=[]
  for(const {o,pages} of records){
    const p=o.dockPanels
    if(!p||pages||o.moving||o.live||o.bounds)continue
    for(let i=0;i<p.length;i+=6){
      const a=sign*(p[i+axis]-origin),b=sign*(p[i+axis+2]-origin)
      const first=Math.min(a,b),last=Math.max(a,b)
      if(!(first>=16&&last<near*.96&&p[i+4]+.35<eye.y+bottom*last&&
           p[i+5]-.35>eye.y+top*first))continue
      let l=(turn*(p[i+side]-lateral)+.35)/a+edge
      let r=(turn*(p[i+side+2]-lateral)-.35)/b-edge
      if(!(l<r&&l<end&&r>start))continue
      // Union disjoint intervals as we go, without quantising bearings
      // into bins that could close a narrow slit between two houses.
      for(let j=spans.length-2;j>=0;j-=2){
        if(l>spans[j+1]||r<spans[j])continue
        l=Math.min(l,spans[j]);r=Math.max(r,spans[j+1])
        spans[j]=spans[spans.length-2];spans[j+1]=spans[spans.length-1]
        spans.length-=2
      }
      if(l<=start&&r>=end)return true
      spans.push(l,r)
    }
  }
  return false
}
