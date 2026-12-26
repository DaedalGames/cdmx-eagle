// The waterside art places each standard as a mast followed by its cloth.
// Read those same transforms for the pilot, the lens and the height map.
// This is before the district draws merge and before any culling or light pass.
export function landColours(ground,districts){
  const bank=districts.find(q=>q.names.includes('bank_sill'))
  if(!bank)throw Error('Missing waterside standards')
  const {names,values,bounds,count}=bank
  const mast=names.indexOf('bank_sill')
  const {cover}=ground
  for(let i=0;i<count;i++){
    if(bounds[i*8+6]!==mast)continue
    if(!names[bounds[(i+1)*8+6]]?.startsWith('bank_drape'))throw Error('Unpaired quay standard')
    const k=i*20
    // Keep the orchard landing open. Move the pair south along the same
    // coping, past the stack of cargo, retaining its complete wind rig.
    const x=values[k+3]
    if(Math.abs(x-11.449)<.001&&Math.abs(values[k+11]-247.934)<.001){
      for(const row of [i,i+1]){
        values[row*20+11]+=19
        bounds[row*8+2]+=19
      }
    }
    const z=values[k+11],h=values[k+5],yaw=Math.atan2(values[k+2],values[k])
    const bx=values[k+23],by=values[k+27],bz=values[k+31]
    cover.block(x,1.594,z,.669,.47*h,.668,yaw,'wall')
    cover.block(x,1.597,z,.436,1.281*h,.44,yaw,'wall')
    cover.post(x,1.619,z,.138,7.931*h,'post')
    cover.block(bx,by-.056*h,bz,2.413,.237*h,.199,yaw,'post')
    cover.block(bx,by-3.132*h,bz,1.696,3.052*h,.099,yaw,'cloth')
    const a=1.226
    ground.add(bx-a,bz-.193,bx+a,bz+.193,1.6+7.936*h,null,false)
  }
}
