import {register} from './register.js'
const siskin=register('tow-model')
const kestrel=register('kestrel-model')
const {shellPages}=register('shell-pages')



import {quayWidth} from './shell-house.js'

export function workingTows(plan){return plan.sailing?[siskin,kestrel]:[siskin]}

// Reuse the exact moving hull and scene units. The new brass, housing
// and card have their own draw range, so daylight keeps the original
// silhouette and other users of the tug mesh keep the original lights.
async function decode(text,bytes){
  const data=typeof Uint8Array.fromBase64==='function'?Uint8Array.fromBase64(text):Uint8Array.from(atob(text),c=>c.charCodeAt(0))
  const stream=new Blob([data]).stream().pipeThrough(new DecompressionStream('gzip'))
  const pixels=await new Response(stream).arrayBuffer()
  if(pixels.byteLength!==bytes)throw Error('Incomplete towing light study')
  return pixels
}
function check(field,fitting){
  const {start,size,tiles,base}=fitting
  const spare=base&&base[1]===field?.height&&base[0]>=quayWidth&&
    base[0]+size*Math.ceil(tiles/2)<=field.width&&size*2<=shellPages.landingSize
  const valid=base?spare:field?.size===size&&(start+tiles)<=field.cols*Math.floor(field.height/size)
  if(!valid||field?.source!==fitting.source||field.pages!==start)throw Error('Tow lamps do not fit this survey')
}
function address({start,size,base,tiles},{cols},i){
  // Keep Kestrel on the right, two deep. Both the writer and moving
  // lamp readers use the same integer origin for each depth tile.
  const n=Math.ceil(tiles/2)
  return base?[base[0]+(i%n)*size,base[1]+Math.floor(i/n)*size,size,0]:
    [((start+i)%cols)*size,Math.floor((start+i)/cols)*size,size,0]
}

export function registerTow(plan,field){
  const actors=plan.actors.slice()
  for(const {fitting} of workingTows(plan)){
    check(field,fitting)
    const {actor,lights,tiles,base}=fitting
    const tug=plan.actors[actor]
    if(tug?.id!==actor||tug.kind!==(base?'tug_low':'tug')||tug.job!=='tow lead'||tug.lamps.length+lights.length!==tiles)
      throw Error('Survey is missing the working tow')
    // Recast the four original wicks against both additional lamp
    // screens. Sister vessels continue to use their old pages.
    const lamps=[...(fitting.lens??tug.lamps),...lights].map((l,j)=>({...l,page:address(fitting,field,j)}))
    actors[actor]={...tug,lamps}
  }
  return {...plan,actors}
}

export async function towFittings({fitting,hardware}=siskin){
  const {nv,ne,min,max,actor}=fitting
  const chunk={name:'ship.working-tow.'+actor,actors:[actor],nightOnly:true,nv,ne,min,max}
  return {chunk,blob:await decode(hardware,nv*40+ne*4)}
}

// Identify the crown glass by its surveyed material and proximity to
// the burner. Other warm glass in this mesh belongs to the foremast.
export function markGuide(chunk,blob,plan,{fitting}=siskin){
  if(chunk.actors[0]!==fitting.actor)throw Error('Wrong guiding lamp mount')
  const light=fitting.lights.find(l=>l.type==='Guide')
  const id=plan.materials.find(m=>m.name==='Ship.Lamp.Warm').id
  const [x,y,z]=light.pos
  const i=new Int16Array(blob),p=new Float32Array(blob)
  let n=0
  for(let v=0;v<chunk.nv;v++){
    const a=v*20+14
    if(i[a]!==id||Math.hypot(p[v*10]-x,p[v*10+1]-y,p[v*10+2]-z)>.211)continue
    i[a+3]=4102
    i[a+1]=Math.round((y-p[v*10+1])*1e4)
    p[v*10+4]=x;p[v*10+5]=z
    n++
  }
  if(!n)throw Error('Missing guide light glass')
  return n
}

export async function projectTow(pixels,field,{fitting,distances}=siskin){
  check(field,fitting)
  const {tiles,size}=fitting
  const rays=new Uint16Array(await decode(distances,tiles*size*size*2))
  const image=new Uint16Array(pixels)
  const rows=field.height+(fitting.base?shellPages.landingSize:0)
  if(image.length!==field.width*rows)throw Error('Missing lamp field')
  for(let j=0;j<tiles;j++){
    const [x,y]=address(fitting,field,j)
    for(let row=0;row<size;row++){
      const at=(size*j+row)*size
      image.set(rays.subarray(at,at+size),(y+row)*field.width+x)
    }
  }
}
