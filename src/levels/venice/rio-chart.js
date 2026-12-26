// Local axes for each packed Cycles scene. The city is Y up. Authoring
// space is Z up with the upstream direction along Y, in metres.
// Use a single basis for intact poses, swept piles, broken hulls and eyes.
// Blender sun in Eagle coordinates. Derived from the packed scenes by
// (xx*u + xy*v, z, xy*u - xx*v), using each scene's own survey angle.
export const fontegoSun=Object.freeze([-.3087935142,.9049236178,.2928477286])
export const vesproSun=Object.freeze([-.7357492553,.2359902194,.6348083566])
export function vesproLight(v){
  return v.every((x,i)=>Math.abs(x-vesproSun[i])<.00001)
}
// This selects the direction in the embedded radiance pages. It must
// remain fixed even in a development view with a different live sky.
export const lowCanal=typeof __EAGLE_DAYLIGHT__==='undefined'||!__EAGLE_DAYLIGHT__
const oldRialtoSun=[-.92516628,.37800238,.03437376]
const rioSun=[-.72895247,.29904079,.61579455]
export function castSun(rialto,hasCourt,low=lowCanal){
  if(!rialto)return rioSun
  if(!hasCourt)return oldRialtoSun
  return low?vesproSun:fontegoSun
}
export const pantalon=Object.freeze({
  name:'San Pantalon',ox:-914.927,oz:254.785,xx:-.93041757,xy:-.36650123,
  upstream:512,bias:0,person:4,people:10,pile:16,capacity:32,cord:48,
  fragment:80,fragments:112,boats:[-1.843,3.47,-4.699],reach:112
})
export function siteFrame(meta){
  const s=meta?.site
  if(!s)return pantalon
  const {datum:{origin:[ox,oz],yaw},units,shift,boats,people}=s
  const court=people.length===114
  if(s.name!=='Rialto'||(!court&&people.length!==81)||boats.length!==14||
     units.join()!=='512,360,512'||shift.join()!==(court?'9.5,24,0':'0,24,0')||
     ![ox,oz,yaw,...boats.map(b=>b[1])].every(Number.isFinite))throw Error('Invalid Grand Canal datum')
  const person=16,pile=person+people.length,capacity=64,cord=pile+capacity,fragment=cord+capacity
  return {name:s.name,ox,oz,xx:-Math.cos(yaw),xy:-Math.sin(yaw),
    upstream:units[1],offset:shift[0],bias:shift[1],court,person,people:people.length,pile,
    capacity,cord,fragment,fragments:512-fragment,boats:boats.map(b=>b[1]),reach:134}
}
export function sitePiles(chart,piles=[]){
  const posts=piles.filter(p=>(p.x-chart.ox)**2+(p.z-chart.oz)**2<chart.reach**2)
  const slots=new Map(posts.map((p,i)=>[p.id,i]))
  return {slots,posts:posts.map((p,id)=>({...p,id}))}
}
// Static sizes keep the original Pantalon uniforms small. All upper
// limits are checked here and in the export tool before writing bits.
export function siteConstants(c,low=lowCanal){
  if(c.fragment+c.fragments>512||c.person+c.people>c.pile||c.pile+c.capacity>c.cord||
     c.cord+c.capacity>c.fragment)throw Error('Overlapping pose fields')
  return `
const rioAnchor=vec3f(${c.ox},0.,${c.oz});
const rioAcross=vec2f(${c.xx},${c.xy});
const rioUpriver=vec2f(${c.upstream}.0,${c.bias}.0);
const rioLateral=${(c.offset||0).toFixed(1)};
const rioFirstActor=${c.person}u;
const rioPeople=${c.people}u;
const rioFirstPile=${c.pile}u;
const rioMaxPiles=${c.capacity}u;
const rioFirstTie=${c.cord}u;
const rioFirstPiece=${c.fragment}u;
const rioMaxPieces=${c.fragments}u;
const rioHubs=array<f32,${c.boats.length}>(${c.boats.map(x=>x.toFixed(5)).join(',')});
const rioBoatCount=${c.boats.length}u;
const rioGrand=${c.person===16};
const rioCourt=${!!c.court};
const rioLow=${!!c.court&&low};
const rioKey=vec3f(${castSun(c.person===16,c.court,low).join(',')});
`
}

// Cull actual model bounds for each pass, including the upside-down eye.
// Never replace a boat with its coarse proxy as it crosses a clip plane.
// Neighbouring ranges remain a single indexed command.
export function chartRanges(meta,chart,hulls){
  const {xx,xy,ox,oz}=chart
  const entries=meta.records.map(([name,group,start,count,x0,y0,z0,x1,y1,z1])=>{
    const u=.5*(x0+x1),v=.5*(y0+y1),a=.5*(x1-x0),b=.5*(y1-y0)
    const key=name.startsWith('Voga · ')?name.slice(7):name.split(' · ')[0]
    const pad=group==='05'?4.15:group==='08'?.622:.151
    return {x:ox+xx*u+xy*v,z:oz+xy*u-xx*v,y:.5*(z1+z0),
      w:Math.abs(xx)*a+Math.abs(xy)*b+pad,d:Math.abs(xy)*a+Math.abs(xx)*b+pad,h:.5*(z1-z0)+pad,
      start,count,hull:hulls?.has(key)?key:null}
  })
  const walls=new Float64Array(4*7)
  function plane(m,i,axis,sign){
    const k=i*7
    for(let j=0;j<4;j++){
      const q=m[j*4+3]+sign*m[j*4+axis]
      walls[k+j]=q
      if(j!==3)walls[k+4+j]=Math.abs(q)
    }
  }
  function inside(e){
    for(let i=0;i<28;i+=7){
      const d=walls[i]*e.x+walls[i+1]*e.y+walls[i+2]*e.z+walls[i+3]
      if(d+walls[i+4]*e.w+walls[i+5]*e.h+walls[i+6]*e.d<0)return false
    }
    return true
  }
  return function submit(pass,m,lost){
    if(m){
      plane(m,0,0,-1);plane(m,1,0,1)
      plane(m,2,1,-1);plane(m,3,1,1)
    }
    let first=0,n=0,total=0
    for(const e of entries){
      if((e.hull&&lost(e.hull))||(m&&!inside(e)))continue
      if(first+n!==e.start){
        if(n)pass.drawIndexed(n,1,first)
        first=e.start;n=0
      }
      n+=e.count;total+=e.count
    }
    if(n)pass.drawIndexed(n,1,first)
    return total/3
  }
}
