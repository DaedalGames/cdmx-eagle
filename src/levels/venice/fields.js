// Native Play15 charts. Keep sky and indirect sunlight separate. Both are
// scene-linear RGB from a white diffuse receiver (E / pi), before exposure.
// Grid addresses rotate with the building, but illumination stays in world axes.
export function lightFields(layers) {
  const axes = ['+X','-X','+Y','-Y','+Z','-Z']
  const fields = []
  function add(name, page, size, centre, c,s, low, span, options) {
    const [x,y,z] = centre, [u,h,v] = low
    const origin = [x+c*u+s*v, y+h, z-s*u+c*v]
    const spacing = span.map((d,i) => d/(size[i]-1))
    fields.push({name,layer:page.layer,path:page.path,origin,size,spacing,
      basis:[[c,0,-s],[0,1,0],[s,0,c]],...options})
  }
  for (const page of layers) {
    for (const r of page.rooms) {
      const a = r.face ?? 0
      add(r.id,page,r.size,r.anchor,Math.cos(a),Math.sin(a),
        r.low.map((x,i)=>x-r.anchor[i]),r.high.map((x,i)=>x-r.low[i]),
        { kind:'room', texel:[r.offset,r.row??0], peak:[page.scale,page.scale], bias:.067 })
    }
    for (const key of ['canal','parish']) {
      const grid = page[key]
      if (!grid) continue
      const {group:[x,z,c,s],extent:[w,d,lo,hi],size,count,peak,sun} = grid
      for (let i=0;i<count;i++) {
        const part = layers.find(p=>p.layer===page.layer+i)
        if (!part) throw Error('Incomplete Venice light field')
        add(key+'-'+i,part,size,[x,0,z],c,s,[(i-count*.5)*w,lo,-d*.5],[w,hi-lo,d],
          {kind:key,texel:[0,0],peak,sun,bias:key==='canal'?.563:.241,feather:key==='canal'?13:4.6})
      }
    }
  }
  return {axes,fields}
}

// Inspect a native grid point without unpacking an entire volume. For
// continuous filtering use the original room-flux and canal-flux shaders.
export function readCell(field, bytes, x,y,z) {
  const {size:[nx,ny,nz],texel:[u,v],peak} = field
  if (bytes.length !== 1024*1024*4 || ![x,y,z].every((q,i)=>Number.isInteger(q) && q>=0 && q<field.size[i]))
    throw RangeError('Invalid Venice light cell')
  function sample(axis,term) {
    const i = 4*(u+x+nx*y + 1024*(v+z+(2*axis+term)*nz))
    const alpha = field.kind === 'room' ? 255 : Math.max(255*.045,bytes[i+3])
    return [0,1,2].map(k=>peak[term]*(bytes[i+k]/alpha)**2)
  }
  return Array.from({length:6}, (_,axis)=>({sky:sample(axis,0),bounce:sample(axis,1)}))
}
