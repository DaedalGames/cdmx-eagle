// Several street models use a single sheet behind their real sash bars.
// Give those sheets local coordinates once during upload. Leave the
// transparent shops, individual stained lights and animated rigs alone.
export function roomSheet(m){
  if(m.tile||m.glass)return 0
  if(/^Fleet\s*\/\s*Near window\s*\d+$/.test(m.name))return 1
  if(/^(?:Upper Pool\s*\/\s*Wavy glass|Clink\s*\/\s*Deep mill glass)\s*\d+$/.test(m.name))return 2
  if(/^Pitches\s*\/\s*(?:Ridge glass|Roof lights|High skylight)$/.test(m.name))return 3
  return 0
}
const {abs,hypot,round,imul}=Math
function dye(x,y,z){
  let a=imul(round(x*37),73856093)^imul(round(y*37),19349663)^imul(round(z*37),83492791)
  a=imul(a^(a>>>16),0x7feb352d)
  a=imul(a^(a>>>15),0x846ca68b)
  return (a^(a>>>16))>>>0
}
export function measureLights(chunk,words,faces,candidates,families){
  if(!candidates.length||chunk.instances||chunk.actors||chunk.performers?.length)return 0
  const p=new Float32Array(words.buffer,words.byteOffset,words.byteLength/4)
  // Only allocate a reuse table in blocks containing eligible glazing.
  const uses=new Uint16Array(chunk.nv)
  for(let i=0;i<faces.length;i++)uses[faces[i]]++
  let rooms=0
  const panes=[]
  for(const k of candidates){
    const a=faces[k],b=faces[k+1],c=faces[k+2],d=faces[k+5]
    if(faces[k+3]!==a||faces[k+4]!==c||uses[a]!==2||uses[b]!==1||uses[c]!==2||uses[d]!==1)continue
    const kind=words[20*a+14]
    const unused=i=>words[20*i+14]===kind&&!words[20*i+15]&&!words[20*i+16]&&!words[20*i+17]&&p[10*i+4]===0&&p[10*i+5]===0
    if(!unused(a)||!unused(b)||!unused(c)||!unused(d))continue
    const x=p[10*a],y=p[10*a+1],z=p[10*a+2]
    const dx=p[10*b]-x,dz=p[10*b+2]-z,w=hypot(dx,dz),h=p[10*d+1]-y
    if(w<.31||w>6.6||h<=0||h>5.9||abs(p[10*b+1]-y)>.001)continue
    const ux=p[10*d]-x,uz=p[10*d+2]-z,run=hypot(ux,uz)
    if(abs(p[10*c]-x-dx-ux)+abs(p[10*c+2]-z-dz-uz)+abs(p[10*c+1]-y-h)>.001)continue
    if(run>.001){
      const rise=hypot(run,h)
      // A sloping sheet has a horizontal lower edge and a rising edge
      // perpendicular to it. Reject cheeks, eave strips and flat caps.
      if(run<.23||rise<.39||rise>4.8||h<.096||abs(ux*dx+uz*dz)>.0008*w||dz*ux-dx*uz<=0)continue
      panes.push({a,b,c,d,w,rise})
      continue
    }
    if(families[kind]===3||h<.42||w<.34||w>5.4||abs(ux)+abs(uz)>.001)continue
    const pattern=dye(x+.5*dx,y+.5*h,z+.5*dz)
    // Use two spare signed millimetre lanes in the same format as the
    // dressed returns. This changes no positions, grouping or frame bars.
    const set=(i,u,v)=>{
      words[20*i+15]=u*round(w*1000)
      words[20*i+16]=v*round(h*1000)
      p[10*i+4]=(pattern&65535)/65536
      p[10*i+5]=families[kind]+(pattern>>>16)/65536
    }
    set(a,-1,-1);set(b,1,-1);set(c,1,1);set(d,-1,1)
    ++rooms
  }
  if(panes.length){
    // Join the clear opening under a bank of adjacent panes. The real
    // glazing bars remain in the mesh, including along the shared seam.
    // Their common lamp and rafters must not restart at each piece of glass.
    const edge=(i,j)=>[i,j].map(k=>[0,1,2].map(n=>round(1000*p[10*k+n])).join(',')).join('/')
    const left=new Map(),right=new Map()
    for(const q of panes){
      left.set(edge(q.a,q.d),q)
      right.set(edge(q.b,q.c),q)
    }
    for(const first of panes){
      if(right.has(edge(first.a,first.d)))continue
      const strip=[]
      let length=0
      for(let q=first;q&&!q.done;q=left.get(edge(q.b,q.c))){
        q.done=true
        length+=q.w
        strip.push(q)
      }
      let offset=-.5*length
      for(const {a,b,c,d,w,rise} of strip){
        const set=(i,u,v)=>{
          words[20*i+15]=u*round(w*1000)
          words[20*i+16]=v*round(rise*1000)
          p[10*i+4]=offset+.5*w
          p[10*i+5]=4+length
        }
        set(a,-1,-1);set(b,1,-1);set(c,1,1);set(d,-1,1)
        offset+=w
        ++rooms
      }
    }
  }
  return rooms
}
