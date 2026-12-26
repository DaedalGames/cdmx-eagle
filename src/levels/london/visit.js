import {loadLevel} from './index.js'
import {prepare} from './register.js'

export async function visit(session) {
  const {read,signal,progress}=session
  const begin=performance.now()
  const [pack]=await Promise.all([
    loadLevel({read,signal,progress:(v,text)=>progress(v*.09,text)}),
    prepare(read,signal)
  ])
  signal.throwIfAborted()
  const loads={plan:performance.now()-begin}
  pack.read=async (path,kind)=>{
    const bytes=await read(path)
    signal.throwIfAborted()
    if(kind==='blob') {
      const type=path.endsWith('.webp')?'image/webp':path.endsWith('.png')?'image/png':'application/octet-stream'
      return new Blob([bytes],{type})
    }
    if(kind==='json')return JSON.parse(new TextDecoder().decode(bytes))
    if(bytes.byteOffset===0&&bytes.buffer.byteLength===bytes.length)return bytes.buffer
    return bytes.slice().buffer
  }
  // Shader constants and draw ranges come from the selected lighting tables.
  const {waterfront}=await import('./waterfront.js')
  return waterfront(session,pack,loads,begin)
}
