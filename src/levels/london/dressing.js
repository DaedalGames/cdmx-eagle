import {candleBodies} from './tapers.js'
import {roomSheet,measureLights} from './room-light.js'
// Preserve authored sheets and enclosed shops in one object. A pane shares
// the vertex buffer and placement of its timber frame, but draws after it.
// All partitioning happens once while uploading the surveyed geometry.
const day=1,night=2,pane=4
const both=day|night
const layer=m=>(m.nightOnly?0:day)|(m.dayOnly?0:night)|(m.glass?pane:0)
// The sign keeps the artist's mapped XY pair (+) or world projection
// (-). The magnitude also identifies the substrate for the rain film.
// Derive it from the export, so adding an image cannot move wood or
// slate onto a different treatment by changing its atlas layer.
export function textureDomain(m){
  if(m.name==='Ship.Umbrella')return -10
  if(m.glass&&/^Ashford\s*\/\s*hand-ground plate$/.test(m.name))return -11
  if(!m.tile&&/^Ashford\s*\/\s*(?:Black japan|Raven black|Fine red line|Vermilion buffer beam|Inside wheels)$/.test(m.name))return -12
  if(!m.tile&&/^Ashford\s*\/\s*(?:Outer brasswork|Polished rod|Copper warming pipe|Bright cut tyre)$/.test(m.name))return -13
  if(!m.tile&&/^S\.E\.R\.\s*\/\s*(?:Accumulated bluff paint|Red primer polished through|Claret in smoke|Gilded foliate frieze|Red lead in shadows|Rivet edges|Rolled angle|Tidal paint|Tin edging)$/.test(m.name))return -14
  if(m.town>=0)return 2
  if(roomSheet(m))return 6
  if(/^Brickwork\s*\/\s*\d+ return$/.test(m.name)&&m.texcoord==='Object'&&m.tile?.includes('brick'))return -2
  const sign=m.texcoord==='UV'?1:-1,tile=m.tile||'',name=m.name||''
  if(/^Streets\s*\/\s*Dense granite setts$/.test(name)&&tile.endsWith('/cobblestone_square.webp'))return -9
  if(/(?:^|[/_])roof(?:[_.]|$)/i.test(tile)||/^(Welsh slate|Wren\s*\/\s*Lead roof)$/.test(name))return sign*3
  if(/(?:^|\/)\w*?wood_planks(?:_|\.)/i.test(tile)||/^Ship\.(Timber|Teak|Deck|Board|Oak|Pine|Dry oak)\b/.test(name))return sign*4
  // Paint over tar or iron absorbs little. Bare iron, brass and bronze
  // keep their conductor response through a discontinuous water film.
  if(!tile&&/^Ship\.(?:Bitumen|Black hull|Barge blue|Broad strake|Bulwark|Wet tar|Pitch|Hull grey|Rudder|Bilge|Strake|Lime|Boot|Gunwale|Hull red|Worn white|Sponson)$/.test(name))return -7
  if(!tile&&/^Ship\.(?:Blacklead|Bunker iron|Rail|Oxide|Oxide red|Mooring|Deadlight|Rivet|Iron|Rust|Brass|Copper|Bronze|Stud)$/.test(name))return -8
  if(/(?:^|\/)(?:brick_wall|(?:church|yellow|factory)_bricks?)(?:_|\.)/i.test(tile))return sign*5
  if(sign===1)return 1
  return m.tile?.endsWith('/grey_plaster_02.webp')?-1:0
}
export function surfaceCode(m){
  const setts=/channel stones|granite setts|small granite blocks|wood blocks/i.test(m.name)
  const paving=/^paving|^pavement|^channel|blue kerb|packed grit/i.test(m.name)
  const garden=/^Garden bed.*grass/i.test(m.name)
  return /gravel walk/i.test(m.name)?3:garden?2:m.glass?(m.alpha??.18):m.tide?-1:setts?-3:paving?-2:0
}
// Bounds on the work in one fragment program. Never guess from an
// object name. Even a material on one triangle must be represented.
// Moving actors and sidedness are assigned later, by the actual scene.
export function surfaceBits(m){
  const d=Math.abs(textureDomain(m))
  return (m.tile?1:0)|(d===3?2:0)|(d===7||d===8||d===4&&!m.tile?4:0)|
    (d===6?8:0)|(m.town>=0?16:0)|(surfaceCode(m)<-1.5?32:0)
}
const groups=[0,1,5,19,43,63]
export function surfaceProgramsFor(objects){
  // A few supersets limit program switches. Each bit only permits work,
  // it never forces the material to take that path.
  const present=new Map()
  for(const o of objects){
    const required=o.surfaceBits
    if(!Number.isInteger(required)||required<0||required>63)throw Error('Missing surface set on '+o.name)
    // Both the direct and reflected views consume the baked sky and
    // interior light. Reserve bit 7 for these static textured solids.
    if(o.cathedral&&(required&~3))throw Error('Unsupported cathedral material on '+o.name)
    let bits=o.illuminated?319:o.cathedral?131:groups.find(mask=>(mask&required)===required)
    const twoSided=!!(o.doubleSided||o.moving)
    // East of Vintry and above the tug, the large platforms and shed
    // walls have no actor skin, room interior or street perspective.
    // One pipeline serves them all. A single ineligible vertex keeps
    // the original program for the entire draw.
    if(o.yard&&!twoSided&&bits===1&&!o.moving&&!o.bounds&&!o.live)bits|=512
    const key=bits+(twoSided?64:0)
    if(!present.has(key))present.set(key,{bits,twoSided,index:present.size})
    o.surfaceProgram=present.get(key).index
  }
  return Array.from(present.values())
}
// Compile the survey's material families while its vertex pages travel.
// The final object list still decides the exact programs AND their order.
// A new combination of material and sidedness goes through the same cache.
// This cache belongs to one load and never retains an old device.
export async function streetPrograms(objects,compile){
  const pairs=new Map()
  function prepare(bits,twoSided){
    const key=2*bits+Number(twoSided)
    if(!pairs.has(key))pairs.set(key,compile(bits,twoSided))
    return pairs.get(key)
  }
  const ready=Promise.all([
    ...[...groups,131,513].map(bits=>prepare(bits,false)),
    ...[0,1,5,319].map(bits=>prepare(bits,true))
  ])
  const ordered=Promise.resolve(objects).then(list=>
    Promise.all(surfaceProgramsFor(list).map(({bits,twoSided})=>prepare(bits,twoSided))))
  const [views]=await Promise.all([ordered,ready])
  return {cityPass:views.map(v=>v[0]),mirrorPass:views.map(v=>v[1])}
}
export function fixedYard(o,blob){
  if(!o.min||o.min[0]<390||o.min[1]<8.2||o.instances||o.actors||o.performers||o.rig!=null)return false
  const tags=new Int16Array(blob,0,o.nv*20)
  for(let k=17;k<tags.length;k+=20){
    const joint=tags[k]
    // Exclude deforming meshes, expanded emissive quads, and wires.
    if(joint<0||joint===4096||joint>=8192)return false
  }
  return true
}
export function surfaceSet(chunk,blob,flags){
  const tag=new Int16Array(blob,0,chunk.nv*20)
  let bits=0
  for(let i=14;i<tag.length;i+=20){
    const id=tag[i]
    if(id<0||id>=flags.length)throw Error('Unknown material '+id+' in '+chunk.name)
    bits|=flags[id]
  }
  return bits
}
export function dressRegister(materials){
  const layers=new Uint8Array(materials.length),bevel=new Uint8Array(materials.length),arch=new Uint8Array(materials.length)
  const stock=new Uint8Array(materials.length)
  const room=new Uint8Array(materials.length)
  let lamp=-1
  let split=false,taper=-1
  for(const m of materials){
    if(m.id<0||m.id>=materials.length)throw Error('Invalid material reference '+m.id)
    const z=layer(m)
    if(!(z&both))throw Error('Conflicting light conditions for '+m.name)
    if(z!==both)split=true
    if(/^Taper\s*\/\s*Flame$/.test(m.name))taper=m.id
    layers[m.id]=z
    const domain=textureDomain(m)
    stock[m.id]=domain===-2?1:0
    room[m.id]=domain===6?roomSheet(m):0
    if(/^Pitches\s*\/\s*Roof lights$/.test(m.name)&&m.emission?.[0]>0)lamp=m.id
    if(/ashlar|voussoir|dressed granite/i.test(m.name))bevel[m.id]=18
    if(/Rennie.+Dartmoor ashlar/i.test(m.name))arch[m.id]=1
    if(/^Ship\.(Timber|Teak|Deck|Board|Oak|Pine|Dry oak)/.test(m.name))bevel[m.id]=6
    if(m.edgeMillimetres>0)bevel[m.id]=Math.min(43,Math.round(m.edgeMillimetres))
  }
  return {layers,bevel,arch,split,taper,stock,lamp,room}
}
// Each independent quad carries four signed corner distances in otherwise
// unused skeletal lanes. Keep both lengths at trapezoids and tapering voussoirs.
// Accept only the exporter's independent, consistently wound two-face pairs.
function mitres(chunk,words,faces,register){
  if(chunk.performers?.length)return 0
  if(!/^(masonry|ship|facade|shop)[._]/.test(chunk.name)&&!chunk.edgeFinish)return 0
  const V=new Float32Array(words.buffer,words.byteOffset,words.byteLength/4)
  const length=(a,b)=>{
    const p=10*a,q=10*b,x=V[q]-V[p],y=V[q+1]-V[p+1],z=V[q+2]-V[p+2]
    return Math.round(Math.sqrt(x*x+y*y+z*z)*1000)
  }
  let count=0
  for(let k=0;k+5<faces.length;k+=3){
    const a=faces[k],b=faces[k+1],c=faces[k+2],d=faces[k+5]
    if(a+1!==b||b+1!==c||c+1!==d||faces[k+3]!==a||faces[k+4]!==c)continue
    k+=3
    const material=words[20*a+14],limit=register.bevel[material]
    if(!limit||words[20*b+14]!==material||words[20*c+14]!==material||words[20*d+14]!==material)continue
    const u=length(a,b),v=length(b,c),s=length(c,d),t=length(d,a)
    const shortest=Math.min(u,v,s,t)
    if(shortest<37||Math.max(u,v,s,t)>32670)continue
    // In the exported barrel each 59 mm wedge is backed by the solid
    // bridge after 9 mm. Its radial walls sit inside a 10–11 mm mortar
    // slit. Tag those returns for their much smaller diffuse aperture.
    // Bits 0..5 retain the existing physical bevel in millimetres.
    const slit=register.arch[material]&&Math.abs(shortest-59)<=1
    const radius=Math.min(limit,Math.round(.112*shortest))|(slit?64:0)
    const mount=(id,x,y)=>{
      const i=id*20+15
      words[i]=x;words[i+1]=y;words[i+2]=radius
    }
    mount(a,-u,-t);mount(b,u,-v);mount(c,s,v);mount(d,-s,t)
    count++
  }
  return count
}
// Blank party walls have no mapped sash texture. The survey exports
// independent four-corner faces with zero UV and no rig. Measure each
// eligible face once in its own tangent plane so the runoff starts at
// the actual parapet and follows the returns on either side.
function measureReturns(chunk,words,faces,register){
  if(!chunk.name?.startsWith('ward.')||chunk.instances||chunk.actors||chunk.performers)return 0
  const use=new Uint16Array(chunk.nv)
  for(let k=0;k<faces.length;k++)use[faces[k]]++
  const V=new Float32Array(words.buffer,words.byteOffset,words.byteLength/4)
  // The attic lights are thin boxes. Only the outward rectangular
  // frontage can face an exposed return. Preserve the dimensions and
  // orientation of that face when looking for the nearest lit room.
  const dormers=[]
  if(register.lamp>=0)for(let k=0;k+5<faces.length;k+=3){
    const a=faces[k],b=faces[k+1],c=faces[k+2],d=faces[k+5]
    if(words[20*a+14]!==register.lamp||faces[k+3]!==a||faces[k+4]!==c)continue
    if([b,c,d].some(i=>words[i*20+14]!==register.lamp))continue
    const x=V[10*a],z=V[10*a+2],y=V[10*a+1]
    const dx=V[10*b]-x,dz=V[10*b+2]-z,width=Math.hypot(dx,dz)
    const h=V[10*d+1]-y
    if(width<.42||width>3||h<.54||h>3||V[10*b+1]!==y||V[10*b+2]!==V[10*c+2])continue
    dormers.push({x:x+dx/2,z:z+dz/2,y:y+h/2,tx:dx/width,tz:dz/width})
    k+=3
  }
  let count=0
  for(let k=0;k+5<faces.length;k+=3){
    const a=faces[k],b=faces[k+1],c=faces[k+2],d=faces[k+5]
    const material=words[20*a+14]
    if(!register.stock[material]||faces[k+3]!==a||faces[k+4]!==c||
      use[a]!==2||use[b]!==1||use[c]!==2||use[d]!==1)continue
    if(words[20*b+14]!==material||words[20*c+14]!==material||words[20*d+14]!==material)continue
    // Ground, ground, top, top. Reject trapezoids and shared vertices.
    const ia=10*a,ib=10*b,ic=10*c,id=10*d
    const height=V[id+1]-V[ia+1]
    if(height<2.67||height>32.76||V[ia+1]!==V[ib+1]||V[ic+1]!==V[id+1]||
       V[ia]!==V[id]||V[ia+2]!==V[id+2]||V[ib]!==V[ic]||V[ib+2]!==V[ic+2])continue
    const width=Math.hypot(V[ia]-V[ib],V[ia+2]-V[ib+2])
    if(width<1.51||width>32.76)continue
    const free=i=>V[i+4]===0&&V[i+5]===0&&!words[2*i+15]&&!words[2*i+16]&&!words[2*i+17]
    if(!free(ia)||!free(ib)||!free(ic)||!free(id))continue
    // A pane may lie in the short gable immediately above the stock
    // brick. Reject panes behind a different wall or across an alley.
    let along=0,drop=0,closest=Infinity
    const tx=(V[ib]-V[ia])/width,tz=(V[ib+2]-V[ia+2])/width
    for(const pane of dormers){
      if(tx*pane.tx+tz*pane.tz<.998)continue
      const dx=pane.x-V[ia],dz=pane.z-V[ia+2],depth=tx*dz-tz*dx
      if(depth<.008||depth>.29)continue
      const u=tx*dx+tz*dz,v=V[id+1]-pane.y,d=Math.abs(width*.5-u)+Math.abs(v)
      if(u<.05||u>width-.05||v< -2.47||v>height||d>=closest)continue
      along=u;drop=v;closest=d
    }
    const mount=(i,x,y)=>{
      V[i+4]=along;V[i+5]=drop
      words[2*i+15]=x*Math.round(width*1000)
      words[2*i+16]=y*Math.round(height*1000)
    }
    mount(ia,-1,1);mount(ib,1,1);mount(ic,1,-1);mount(id,-1,-1)
    count++
    k+=3
  }
  return count
}
export function surfaces(chunk,blob,register){
  const words=new Int16Array(blob,0,chunk.nv*20)
  const faces=new Uint32Array(blob,chunk.nv*40,chunk.ne)
  if(!chunk.illuminated)measureReturns(chunk,words,faces,register)
  const dressed=chunk.illuminated?0:mitres(chunk,words,faces,register)
  const common=layer(chunk)
  if(!(common&both))throw Error('No visible season for '+chunk.name)
  if(common===both&&!register.split&&!register.room.some(Boolean))return {faces,dressed}
  const candles=[],rooms=[],taper=chunk.performers?.length?-1:register.taper
  const count=new Uint32Array(8),key=new Uint8Array(chunk.ne/3)
  for(let k=0,i=0;k<faces.length;k+=3,i++){
    const material=words[20*faces[k]+14]
    if(register.room[material]&&k+5<faces.length&&faces[k]===faces[k+3])rooms.push(k)
    if(material===taper)candles.push(faces[k],faces[k+1],faces[k+2])
    const local=register.layers[material]
    if(!local)throw Error('Material '+material+' absent in '+chunk.name)
    const kind=((common&local)&both)|((common|local)&pane)
    key[i]=kind;count[kind]+=3
  }
  if(candles.length&&!chunk.illuminated)candleBodies(blob,candles)
  if(rooms.length&&!chunk.illuminated)measureLights(chunk,words,faces,rooms,register.room)
  if(count[both]===chunk.ne)return {faces,dressed}
  const pages={day:[],night:[],dayGlass:[],nightGlass:[]}
  const index=new Uint32Array(chunk.ne),cursor=new Uint32Array(8)
  let end=0
  for(let i=0;i<8;i++){
    if(!(i&both)||!count[i])continue
    const range={first:end,count:count[i]}
    const glass=!!(i&pane)
    if(i&day)pages[glass?'dayGlass':'day'].push(range)
    if(i&night)pages[glass?'nightGlass':'night'].push(range)
    cursor[i]=end
    end+=count[i]
  }
  for(let k=0,i=0;k<faces.length;k+=3,i++){
    const kind=key[i],j=cursor[kind]
    if(!(kind&both))continue
    index[j]=faces[k];index[j+1]=faces[k+1];index[j+2]=faces[k+2]
    cursor[kind]+=3
  }
  if(end!==chunk.ne)throw Error('Conflicting seasonal geometry on '+chunk.name)
  return {faces:index,dressed,pages,hasGlass:!!(pages.nightGlass.length+pages.dayGlass.length)}
}

// The Ashford carriage has two interfaces enclosing a lit compartment.
// For the detailed glass the two independent sightlines through the coat
// give 1 - (1 - alpha)^2 coverage. The reduced painted bay represents
// both faces with one colour and no seats, passengers or recess behind
// it. Split the available light between the two sides of that bay.
// Leave the authored six paint colours, source lamps and daytime intact.
export function compartmentLight(materials){
  const coverage=new Float32Array(materials.length).fill(1)
  const plate=materials.find(m=>m.glass&&/^Ashford\s*\/\s*hand-ground plate$/.test(m.name))
  if(!plate||!(plate.alpha>0&&plate.alpha<=1))return coverage
  const pair=plate.alpha*(2-plate.alpha)
  coverage[plate.id]=pair
  for(const m of materials)if(/^Ashford\s*\/\s*Carriage pane \d+$/.test(m.name))coverage[m.id]=.5*pair
  return coverage
}
