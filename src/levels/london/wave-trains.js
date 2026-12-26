// Deterministic linear wave components travelling across the ebb.
// Each band is a periodic tile with its own physical fetch in metres.
// The occupied harmonics are integers. Both value and gradient wrap.
const bands=[
  {extent:8.64,short:.263,long:.768,slope:.0168,spread:.642},
  {extent:2.27,short:.074,long:.267,slope:.0134,spread:.537},
  {extent:.594,short:.0182,long:.072,slope:.0083,spread:.716}
]
const {sin,cos,sqrt,PI,hypot,round,log}=Math
const tau=PI*2
const count=40
// Three directional sectors per band share the same 40 modes. The tile
// origin is repeated by one texel at every edge. A change of viewing
// angle can hide wave-trains travelling towards the eye while crosswise
// crests of the same wavelength stay fully resolved.
export const sectors=[0,12,28,40]
function statistics(modes,scale){
  let along=0,across=0,xx=0,xz=0,zz=0
  for(const {amplitude,u,v,k} of modes){
    const w=.5*(amplitude*scale)**2
    along+=w*u*u
    across+=w*v*v
    xx+=w*k*k*u*u
    xz+=w*k*k*u*v
    zz+=w*k*k*v*v
  }
  const mass=along+across
  return {along,across,xx:xx/mass,xz:xz/mass,zz:zz/mass}
}
export function rippleTrains(){
  let seed=14958
  const random=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)+.5)/4294967296
  const rows=new Float32Array(bands.length*count*5)
  const records=[]
  const energy=[]
  for(const band of bands){
    const modes=[],occupied=new Set()
    let weighted=0
    for(let i=0;i<count;i++){
      let kx,kz,index
      do{
        const a=band.spread*(random()+random()+random()+random()-2)*1.36
        const length=band.long*(band.short/band.long)**((i+random())/count)
        kx=round(cos(a)*band.extent/length)
        kz=round(sin(a)*band.extent/length)
        index=kx*128+kz
      }while(occupied.has(index))
      occupied.add(index)
      const radial=hypot(kx,kz)
      const k=tau*radial/band.extent
      const u=kx/radial,v=kz/radial
      // Gamma over density is 0.000074 m³/s² for cold river water.
      const omega=sqrt(k*(9.81+.000074*k*k))
      const phase=random()*tau
      const amplitude=.42+sqrt(-log(random()))
      modes.push({kx,kz,k,u,v,omega,phase,amplitude})
      weighted+=amplitude*amplitude*.5
    }
    const scale=band.slope/sqrt(weighted)
    modes.sort((a,b)=>Math.atan2(a.v,a.u)-Math.atan2(b.v,b.u))
    const groups=sectors.slice(1).map((end,i)=>statistics(modes.slice(sectors[i],end),scale))
    let along=0,across=0,frequency=0,height=0
    for(const mode of modes){
      const {kx,kz,k,u,v,omega,phase}=mode
      const slope=mode.amplitude*scale
      const variance=slope*slope*.5
      along+=variance*u*u;across+=variance*v*v
      frequency+=variance*k*k;height+=variance/(k*k)
      const index=records.length
      const slot=(index>>>2)*20+(index&3)
      rows[slot]=tau*kx;rows[slot+4]=tau*kz
      rows[slot+12]=u*slope;rows[slot+16]=v*slope
      records.push({slot:slot+8,omega,phase})
    }
    energy.push({along,across,k:sqrt(frequency/(along+across)),height:sqrt(height),groups})
  }
  function at(time){
    for(const {phase,slot,omega} of records)rows[slot]=(phase-omega*time)%tau
    return rows
  }
  return {rows:at(0),at,energy,bands}
}

// Compile the exact second moments of each train into the matching
// pixel shader. Never drift out of sync with the phase generator.
export function windProjection(){
  const deck=rippleTrains()
  return deck.energy.map(({groups},i)=>{
    const vector=k=>'vec3f('+groups.map(g=>g[k].toPrecision(10)).join(',')+')'
    return '    sectorWaves(fract(local/'+bands[i].extent+')*192.+vec2f('+
        (194*i+1)+'.,1.),slant,scale,\n        '+
        ['xx','xz','zz','along','across'].map(vector).join(',\n        ')+')'
  }).join('+\n')
}
