// Only the chosen survey opens its static lighting and motion tables. The
// material builder consumes these once, before creating any GPU resources.
let tables
export async function prepare(read,signal) {
  if(tables)return
  const raw=await read('1895/london/registers.json.gz')
  signal.throwIfAborted()
  let bytes=raw
  if(raw[0]===31&&raw[1]===139){
    const size=new DataView(raw.buffer,raw.byteOffset,raw.byteLength).getUint32(raw.length-4,true)
    if(!size||size>96*1024*1024)throw Error('Invalid London register length')
    const decoded=new Response(new Blob([raw]).stream().pipeThrough(new DecompressionStream('gzip'),{signal}))
    bytes=new Uint8Array(await decoded.arrayBuffer())
    if(bytes.length!==size)throw Error('Incomplete London registers')
  }
  signal.throwIfAborted()
  const fields=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(bytes))
  for(const name of ['gasfall','hall-light','errands','crossing-light','fluting','shell-pages']){
    if(!fields[name])throw Error('Missing London register '+name)
  }
  tables=fields
}

export function register(name){
  if(!tables||!Object.hasOwn(tables,name))throw Error('London register unavailable '+name)
  return tables[name]
}
