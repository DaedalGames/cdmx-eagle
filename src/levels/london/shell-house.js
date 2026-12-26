import {register} from './register.js'
const {fitting}=register('tow-model')
const {shellPages:shadow,rays}=register('shell-pages')
const rooms=register('shell-lights')
const bracket=register('landing-lights')
const counter=register('ledger-lights')
const abbey=register('abbey-lights')
// Real apertures through the return at Queenhithe. Install all five pages
// before registering the city for contacts, reflection, shelter or rain.






const landing=bracket.concat(counter)
const burners=rooms.concat(landing,abbey)
const aisleX=landing.length*shadow.landingSize
export const quayWidth=aisleX+Math.ceil(abbey.length/2)*shadow.aisleSize

const parcels=new Map([[56497,[8524,13164]],[31324,[9001,13719]],[3812,[31257,47919]],
  [13129,[18091,27717]],[2135,[28636,43170]]])
export function openWarehouses(plan,pages,cache){
  const shells=pages.filter(o=>o.name.startsWith('shell.'))
  if(shells.length!==parcels.size)throw Error('Incomplete Queenhithe waterfront')
  const iron=pages.filter(p=>p.name==='landing.queenhithe')
  if(iron.length!==1||iron[0].sha256!==shadow.surfaces[iron[0].name])
    throw Error('Unmatched Queenhithe landing')
  const replace=[]
  for(const [key,[nv,ne]] of parcels){
    const name='bankside.lot.'+key+'.0'
    const i=plan.chunks.findIndex(p=>p.name===name)
    const old=plan.chunks[i]
    const fresh=shells.find(o=>o.name==='shell.'+key)
    if(!old||old.instances||old.actors||old.performers||old.nv!==nv||old.ne!==ne||
        plan.chunks.some((v,j)=>j!==i&&v.name===name)||
        !fresh||fresh.replaces!==name||fresh.sha256!==shadow.surfaces[fresh.name]||
        fresh.file!=='additions/'+fresh.sha256.slice(0,12)+'/'+fresh.name+'.bin')
      throw Error('Unmatched Queenhithe warehouse '+name)
    for(const edge of ['min','max'])for(let k=0;k<3;k++){
      if(Math.abs(old[edge][k]-fresh[edge][k])>(k===1?.001:.236))throw Error('Warehouse moved '+name)
    }
    replace.push([i,fresh,name])
  }
  const chunks=plan.chunks.slice()
  for(const [i,fresh,name] of replace){
    cache?.retire(i,fresh)
    chunks[i]={...fresh,name}
  }
  return {...plan,chunks}
}

function verify(field){
  const {size,rows,first,old}=shadow
  if(!field||field.source!==shadow.source||field.size!==size||field.pages!==fitting.start||
      first!==fitting.start+fitting.tiles||field.width!==field.cols*size||
      (first+rooms.length)*size!==field.height*field.cols||new Set(rows).size!==rows.length||
      !Number.isInteger(shadow.landingSize)||shadow.landingSize<size||
      !Number.isInteger(shadow.aisleSize)||2*shadow.aisleSize!==shadow.landingSize||
      landing.length<1||!abbey.length||quayWidth>field.width||
      rows.length!==old.length+burners.length||rows.some((n,i)=>n!==(i<old.length?old[i].id:first+i-old.length)))
    throw Error('Queenhithe shadow register does not match London')
}
// Leave the archived rectangle intact. Upload the extra row after the
// carrier, crossing and indoor pages, without reindexing any old light.
export function warehouseHeight(field){
  verify(field)
  return field.height+shadow.landingSize
}
function page(k,{height,size,cols}){
  const i=k-shadow.first-rooms.length
  const j=i-landing.length
  // Two deep at the left of the tug block. The existing 512 squares
  // remain in their original positions for the close windows.
  if(j>=0)return [aisleX+Math.floor(j/2)*shadow.aisleSize,height+(j%2)*shadow.aisleSize,shadow.aisleSize,0]
  return i<0?[(k%cols)*size,Math.floor(k/cols)*size,size,0]:
    [i*shadow.landingSize,height,shadow.landingSize,0]
}
export function lightWarehouses(plan,field){
  verify(field)
  for(const {id,pos} of shadow.old){
    const lamp=plan.lights[id]
    if(!lamp?.page||lamp.pos.some((v,i)=>v!==pos[i]))throw Error('Reordered quay lamp '+id)
  }
  const added=burners.map((l,i)=>({...l,page:page(i+shadow.first,field)}))
  return {...plan,lights:plan.lights.concat(added)}
}

export async function projectWarehouses(pixels,field){
  verify(field)
  const {width,height}=field
  if(pixels.byteLength!==width*height*2)throw Error('Incomplete warehouse shadow register')
  const image=new Uint16Array(width*warehouseHeight(field))
  image.set(new Uint16Array(pixels))
  const bytes=typeof Uint8Array.fromBase64==='function'?Uint8Array.fromBase64(rays):Uint8Array.from(atob(rays),c=>c.charCodeAt(0))
  const pipe=new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'))
  const tiles=new Uint16Array(await new Response(pipe).arrayBuffer())
  const maps=shadow.rows.map(i=>page(i,field))
  if(tiles.length!==maps.reduce((n,t)=>n+t[2]*t[2],0))throw Error('Missing warehouse depth samples')
  let start=0
  for(const [left,top,size] of maps){
    let dst=left+top*width
    for(let y=0;y<size;y++,dst+=width){
      image.set(tiles.subarray(start,start+size),dst)
      start+=size
    }
  }
  return image.buffer
}
