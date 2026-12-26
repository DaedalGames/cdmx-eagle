// Packed geometry and material coordinates, shared by the production
// player and the offline test against the collision plan.
export function decodeRio(bytes){
  const header=new Uint32Array(bytes,0,8)
  const [tag,version,nv,ne,width,pages,len]=header
  if(tag!==0x314f4952||version!==1||!nv||!ne||ne%3||width>8192||!pages||pages>8||
    32+len+nv*16+ne*4!==bytes.byteLength)throw Error('Incomplete Rio mesh')
  const meta=JSON.parse(new TextDecoder().decode(new Uint8Array(bytes,32,len)))
  const vertex=new Uint8Array(nv*16)
  let offset=32+len
  const v=new Uint8Array(bytes,offset,vertex.length)
  for(let i=0;i<16;i++)for(let j=0,k=i*nv;j<nv;j++)vertex[16*j+i]=v[k+j]
  offset+=nv*16
  const e=new Uint8Array(bytes,offset)
  const index=new Uint32Array(ne)
  let last=0
  for(let i=0;i<ne;i++){
    last+=e[i]|(e[ne+i]<<8)|(e[2*ne+i]<<16)|(e[3*ne+i]<<24)
    if(last<0||last>=nv)throw Error('Invalid Canal mesh index')
    index[i]=last
  }
  return {vertex,index,nv,ne,width,pages,meta}
}
export function decodeMetres(bytes,mesh,nv){
  if(bytes.byteLength!==32+nv*4)throw Error('Incomplete Metres stream')
  const name=Array.from(new Uint8Array(bytes,0,32),b=>b.toString(16).padStart(2,'0')).join('')
  if(name!==mesh)throw Error('Material coordinates belong to a different Cycles scene')
  const input=new Uint8Array(bytes,32),unpacked=new Uint8Array(nv*4)
  for(let i=0;i<4;i++)for(let j=0,k=i*nv;j<nv;j++)unpacked[j*4+i]=input[k+j]
  return unpacked
}
