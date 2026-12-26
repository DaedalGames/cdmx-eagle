// The terminal pier was set out square to the colonnade. The bridge
// under it is skew. Fit just the foot against the stone of the arch.
// Everything above the plinth, and the game's contact volumes, stay put.
export function dressReturn(models,bytes){
  const pier=models.find(q=>q.name==='E/area/r304-acqua')
  if(!pier)return
  const v=new Float32Array(bytes.buffer,bytes.byteOffset,bytes.byteLength/4)
  const a=.7679236503481687,b=.6405413860446049
  let fitted=0
  for(let i=pier.v*10;i<(pier.v+pier.nv)*10;i+=10){
    const x=v[i]-4.445,y=v[i+1],z=v[i+2]+13.245
    const u=a*x+b*z,w=b*x-a*z
    if(u<27.96||u>29.11||w< -117.29||w> -116.99||y<1.11||y>1.679)continue
    // Relieve the underside over the springing. The wider square
    // plinth stops flush with the skew, below the crown of the vault.
    if(w> -117.144&&y<1.149){
      v[i+1]=1.866
    }else{
      const dx=(-116.83-(u-28.05)*.224-w)+(1.66-y)*.37
      v[i]+=b*dx
      v[i+2]-=a*dx
    }
    fitted++
  }
  if(!fitted)throw Error('Missing terminal pier of Ca Dolfin')
}

// Individual casements visible within arm's reach. Seat the old modular
// inserts behind the masonry where the taller carved reveals replace them.
// The base release and transform indices remain untouched. Selection is by
// the instance in this particular edition, with a geometry cross-check.
const replaced=[
  // The paired Gothic lights over the cloth merchant.
  ...Array.from({length:30},(_,i)=>202702+Math.floor(i/3)*5+i%3),
  // Ca' del Fico. First balcony, marble strip, continuous cornice.
  268451,268455,268459,268463,268467,268471,268475,268479,
  268452,268456,268460,268464,268468,268472,268476,268480,
  268469,268473,268477,268481,
  // Opposite the little warehouse and the dyer's court.
  190489,190492,190495,190498,190501,
  190490,190493,190496,190499,190502,
  191424,191428,191425,191429,191426,191430,
  // The red corner under the chimney.
  192815,192820,192825,192816,192821,192826,192817,192822,192827,
  // Two returns on the climb, including the entire uppermost floor.
  268364,268369,268365,268370,268301,268306,268311,268316,
  268302,268307,268312,268317,268440,268444
]
export function dressOpenings(models,T,B,aerialBays){
 if(T.length<20*268482||!models.some(p=>p.name==='E/area/r304-acqua'))return
 // These palace fronts face the lens across long reaches of water.
 // Keep the modeled windows and sills while the bird looks back.
 // The other side of each block still uses the original visibility.
 const architectural=models.map(m=>/^E\/(?:shutter|oculus|gothic|door)/.test(m.name))
 for(let j=0,k=0;j<B.length;j+=8,k+=20){
   if(!architectural[B[j+6]])continue
   const x=T[k+3]-4.445,z=T[k+11]+13.245
   const u=.76792365*x+.64054139*z,v=.64054139*x-.76792365*z
   const nx=.76792365*T[k+2]+.64054139*T[k+10]
   const nz=.76792365*T[k+10]-.64054139*T[k+2]
   const quay=u> -614&&u< -115&&v>87&&v<155&&nz>.27
   const end=u> -139&&u< -83&&v>17&&v<118&&nx>.58
   const far=u> -287&&u< -95&&v>538&&v<626&&nz>.1
   const facing=u> -223&&u< -101&&v>136&&v<174&&nz>.41
   if(quay||end||far||facing)B[j+5]=Math.max(B[j+5],far?1172:984)
 }
 // Five independent castings are replaced by the belfry set.
 // Keep their positions in the native array for the other draw lists.
 for(const [i,key] of [[684396,'E/lionBronze'],[684482,'E/lionBronze'],[684439,'E/prophet'],[684525,'E/prophet'],[684526,'E/angel']]){
   if(models[B[8*i+6]]?.name!==key)throw Error('Unrecognised casting '+i)
   B[8*i+4]=1e5;B[8*i+5]=1e5+1
 }
 // Cargo bales on the landing at (-689.6, 349.0) (Luce G): seat the stack on the deck (top 1.00 m),
 // step by the bale height (.52 m) so they stop interpenetrating, and keep the corner off the edge.
 for(const [n,i] of [721083,721084,721085].entries()){
  if(models[B[8*i+6]]?.name!=='E/bundle'||Math.abs(T[20*i+3]+689.613)>.05)continue
  const shift=[-.24,1.0+.52*n-T[20*i+7],-.18]
  for(let j=0;j<3;j++){T[20*i+4*j+3]+=shift[j];B[8*i+j]+=shift[j]}
  if(n===2){B[8*i+4]=1e5;B[8*i+5]=1e5+1} // two high reads as cargo; three was a tower from the water
 }
 for(const i of [...aerialBays,...replaced]){
  const k=i*20
  const name=models[B[8*i+6]]?.name
  if(!name?.startsWith('E/shutter'))throw Error('Unrecognised insert '+i+': '+name)
  for(let j=0;j<3;j++){
    const v=k+4*j
    const delta=-1.209*T[v+2]
    T[v+3]+=delta;B[8*i+j]+=delta
  }
 }
}
