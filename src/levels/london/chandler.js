import {register} from './register.js'
const street=register('chandler')
const bank=register('bank')
// Two measured survey pages with the old blind windows removed, then
// the new work. The rest of each chunk retains the old material and
// collision flags. Retire the coarse copy as well as the near geometry.



// One register feeds both air and stone. Keeping a second hard-coded key
// in these shaders left the street moon facing the sunlit side of the city.
export function courtHeader({moon,lamps},deck){
  if(moon.direction.some((v,i)=>Math.abs(v-deck.moon[i])>1e-6))throw Error('Street sky differs from the cloud key')
  const {x,columns}=streetApertures(lamps.length)
  const globes=lamps.filter(row=>row[6]>row[4])
  if(globes.length<1||globes.length>4)throw Error('Missing or unexpected opal arc')
  const f=x=>x.toFixed(8),vec=v=>'vec3f('+v.map(f).join(',')+')'
  const source=lamp=>{
    const [x,y,z,r,red,green,blue]=lamp
    if(!(lamp.every(Number.isFinite)&&r>.05&&Math.abs(red/blue-.654)<.003&&Math.abs(green/blue-.847)<.003))
      throw Error('Incompatible carbon light')
    return 'vec4f('+[x,y,z,blue].map(f).join(',')+')'
  }
  // The near scatter integral has a finite 13.64 m support. Ambiguous
  // placement would illuminate a hood twice in a single marching step.
  for(const [i,a]of globes.entries())for(const b of globes.slice(i+1)){
    if(Math.hypot(a[0]-b[0],a[1]-b[1],a[2]-b[2])<30)throw Error('Overlapping opal arcs')
  }
  return [
    'const streetIris=vec2u('+x+'u,'+columns+'u);',
    'const suspendedCount='+globes.length+'u;',
    'const suspendedArcs=array<vec4f,'+globes.length+'>('+globes.map(source).join(',')+');',
    'fn arcBurner(id:u32)->bool{return '+globes.map(a=>'id=='+lamps.indexOf(a)+'u').join('||')+';}',
    'const vintrySun='+vec(moon.direction)+';',
    'const vintryKey='+vec(moon.rgb.map(v=>v*moon.energy))+';',
    'const vintryCone='+f(.25*moon.angle*moon.angle)+';'
  ].join('\n')+'\n'
}
// A depth cell uses 240 pixels on a side, a hood aperture 64. Pack
// the apertures into the gap after the last row of the five depth rows.
export function streetApertures(count){
  if(!Number.isInteger(count)||count<96||count>110)throw Error('Incomplete winter lighting')
  const x=(count-96)*240,columns=Math.floor((5760-x)/64)
  if(Math.ceil(count/columns)*64>240)throw Error('Winter aperture overflow')
  return {x,columns}
}
export const courtLighting=courtHeader(street,bank)
export function openUpperRooms(plan,pages,cache){
  const chunks=plan.chunks.slice()
  for(const name of ['winter.corner','winter.row']){
    const page=pages.find(p=>p.name===name)
    if(!page||!page.replaces||street.pages[name]!==page.sha256)throw Error('Missing street page '+name)
    const i=chunks.findIndex(c=>c.name===page.replaces)
    const old=chunks[i]
    if(!old||old.actors||old.instances||old.nv!==page.nv||old.ne!==page.ne+page.cut*3)throw Error('Changed openings '+name)
    cache?.retire(i,page)
    chunks[i]={...old,...page,name:old.name}
  }
  return {...plan,chunks}
}
export const drift=street.drift.map(d=>'  {let q=(p-vec3f('+d.slice(0,3)+'))/vec3f('+d.slice(3,6)+');fog+='+d[6]+'*(1.-smoothstep(.188,.942,length(q)));}').join('\n    ')
export const winterFile=street.energy.file
const cluster=1152,cellCount=128*16*8,samples=1024*1024*4
const area=5760*1200*2
export function pigments(count,raw){
  if(!raw)return new Float32Array(count*24)
  if(count>1024||raw.byteLength!==samples*3+area+cellCount*24*2)
    throw Error('Incomplete winter lighting')
  const spec=new Float32Array((cluster+cellCount)*24)
  street.lamps.forEach((jet,i)=>spec.set(jet,(1024+i)*24))
  // Twelve lamp indices and twelve distances, parallel to the storage
  // records of a material. Values are positive finite binary16.
  const half=new Uint16Array(raw,samples*3+area)
  const scale=Array.from({length:32},(_,e)=>2**(Math.max(1,e)-25))
  for(let i=0;i<half.length;i++){
    const h=half[i]
    spec[cluster*24+i]=scale[h>>10]*((h&1023)+(h>1023?1024:0))
  }
  return spec
}
export function doorLight(device,texture,first,raw){
  device.queue.writeTexture({texture,origin:[0,first,0]},new Uint8Array(raw,samples*3,area),{bytesPerRow:11520},[5760,1200])
}
export function laneMaterials(device,texture,first,size,raw){
  for(let i=0;i<3;i++){
    let src=new Uint8Array(raw,i*samples,samples)
    if(size===512){
      const half=new Uint8Array(samples/4)
      for(let y=0;y<512;y++)for(let x=0;x<2048;x++){
        const p=y*8192+((x&~3)<<1)+(x&3)
        half[y*2048+x]=(src[p]+src[p+4]+src[p+4096]+src[p+4100]+2)>>2
      }
      src=half
    }
    device.queue.writeTexture({texture,origin:[0,0,first+i]},src,{bytesPerRow:size*4},[size,size])
  }
}
