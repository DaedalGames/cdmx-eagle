// The London level owns data only. The host owns fetch, lifetime, the
// WebGPU device, scene upload, light transport and the player's clock.
export const id='london'
export const title='London'
export const year=1895
const levelPath='1895/london/level.json'
const decode=new TextDecoder('utf-8',{fatal:true})
const demand=(ok,problem)=>{if(!ok)throw new Error('London 1895 · '+problem)}

function restorePlan(plan,links){
  // Some lights and moving objects share the same source record.
  const at=keys=>keys.reduce((x,key)=>{
    demand(Object.hasOwn(x,key),'unknown link in city plan')
    return x[key]
  },plan)
  for(const [dest,src] of links){
    const target=at(dest.slice(0,-1)),key=dest[dest.length-1]
    demand(Object.hasOwn(target,key)&&target[key]===null,'invalid city reference')
    target[key]=at(src)
  }
  return plan
}

async function prepare(read,signal,progress){
  const check=()=>signal?.throwIfAborted()
  const report=(v,text)=>{check();progress?.(v,text)}
  report(0,'Opening London')
  const json=bytes=>JSON.parse(decode.decode(bytes))
  const source=await read(levelPath)
  check()
  const d=json(source)
  demand(d.id===id&&d.version===1&&d.plan?.stride===40&&d.plan?.edition==='surveyZ','unrecognised survey')
  const plan=restorePlan(d.plan,d.links)
  const {files,guide,field,lighting}=d
  demand(guide.frames>0&&guide.epoch>=0&&guide.fps===60,'invalid flight')
  // Finish the small data dependency set before the host requests hull,
  // wardrobe and city mesh pages. Never issue all 2,500 requests at once.
  const names=Object.keys(files)
  const buffers=new Map()
  let next=0,received=0
  const total=names.reduce((n,key)=>n+files[key],0)
  demand(total>0,'empty survey')
  const worker=async()=>{
    while(next<names.length){
      check()
      const path=names[next++]
      const data=await read(path)
      check()
      demand(data instanceof Uint8Array&&data.byteLength===files[path],'missing or partial '+path)
      // Do not retain a whole archive behind a small view into a range.
      const bytes=data.byteOffset===0&&data.buffer.byteLength===data.byteLength?data:new Uint8Array(data)
      buffers.set(path,bytes)
      received+=bytes.length
      report(.04+.92*received/total,'Loading the Thames and Cannon Street')
    }
  }
  await Promise.all(Array.from({length:Math.min(6,names.length)},worker))
  check()
  const file=name=>{
    const data=buffers.get(name)
    demand(data,'missing '+name)
    return data
  }
  const raw=name=>file(name).buffer
  const floats=(name,count)=>{
    const bytes=raw(name)
    demand(bytes.byteLength===count*4,'invalid motion length in '+name)
    return new Float32Array(bytes)
  }
  const film=json(file(guide.trackFile))
  const eagle=json(file('eagle/bird.json'))
  demand(film.fps===60&&film.frames===guide.frames&&film.track.length===guide.frames&&film.epoch===guide.epoch,'flight mismatch')
  demand(eagle.models.wings.nv===d.wingVertices,'incompatible wing model')
  const baked=floats(guide.rigFile,film.frames*87*12)
  const samples=floats('1895/'+plan.motion.file,d.samples)
  const wake=json(file(d.kelvin))
  const kelvin={...wake,image:raw('river/'+wake.file)}
  const clips=new Map()
  function take(name,count){
    if(!clips.has(name)){
      const a=floats('1895/'+name,count*12)
      for(let j=0;j<a.length;j++)if(!Number.isFinite(a[j]))throw Error('Non-finite London animation '+name)
      clips.set(name,a)
    }
    const result=clips.get(name)
    demand(result.length===count*12,'cast layout mismatch in '+name)
    return result
  }
  const {walk,rigs}=plan
  const roots=walk?take(walk.file,walk.frames*walk.actors):null
  const library=rigs.map((r,i)=>{
    demand(r.id===i&&Number.isInteger(r.parts)&&r.parts>0&&r.parts<32768,'invalid actor rig')
    return r.clips.map(c=>({frames:c.frames,rate:c.fps/c.frames,samples:take(c.file,c.frames*r.parts)}))
  })
  const idle=rigs.map((r,i)=>{
    if(!r.idle)return
    const row=d.standing[i]
    demand(r.idle.frames===1&&row.target.length===r.parts,'invalid resting pose')
    const samples=take(r.idle.file,r.parts)
    return {target:row.target.map(x=>new Float32Array(x)),chains:row.chains,
      motion:new Float32Array(samples.length),rest:{samples,frames:1},blend:{samples:new Float32Array(samples.length),frames:1}}
  })
  const cast={roots,library,idle}
  report(1,'London ready')
  return {id,plan,film,field,baked,eagle,samples,kelvin,cast,tow:true,
    portland:raw(lighting.portland),veils:raw(lighting.veils),bank:raw(lighting.bank),
    motion:samples,lights:plan.lights}
}

export async function loadLevel({read,signal,progress}){
  const control=new AbortController()
  const stop=()=>control.abort(signal?.reason)
  signal?.throwIfAborted()
  signal?.addEventListener('abort',stop,{once:true})
  let finish
  const cancelled=new Promise((_,reject)=>{
    finish=()=>reject(control.signal.reason)
    control.signal.addEventListener('abort',finish,{once:true})
  })
  try{
    return await Promise.race([prepare(read,control.signal,progress),cancelled])
  }finally{
    signal?.removeEventListener('abort',stop)
    control.signal.removeEventListener('abort',finish)
    control.abort()
  }
}
