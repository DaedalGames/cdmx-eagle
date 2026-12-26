// A few surveyed kerb stones have barely enough room for silk between
// the shop and the iron standard. The footprint follows the same arc
// in the film, in continued play and when viewed in a reflection.
export function passStandards(out,steps){
  const x=out[3],z=out[11]
  const fx=out[0],fz=out[8],rightX=out[2],rightZ=out[10]
  let tx=fx,tz=fz
  for(const [east,south,dx,dz,reach] of steps){
    const u=x-east,v=z-south
    const envelope=1-(u*u+v*v)/(reach*reach)
    if(envelope<=0)continue
    const bend=envelope*envelope*envelope
    out[3]+=bend*dx
    out[11]+=bend*dz
    // Follow the tangent of the sidestep. Keep the original grade,
    // stride clock, scale and vertical rise.
    const slope=-6*envelope*envelope*(u*fx+v*fz)/(reach*reach)
    tx+=dx*slope
    tz+=dz*slope
  }
  if(tx===fx&&tz===fz)return
  const inv=1/Math.sqrt((fx*fx+fz*fz)*(tx*tx+tz*tz))
  const c=(tx*fx+tz*fz)*inv,s=(tz*fx-tx*fz)*inv
  out[0]=c*fx-s*fz;out[8]=s*fx+c*fz
  const upX=out[1],upZ=out[9]
  out[1]=c*upX-s*upZ;out[9]=s*upX+c*upZ
  out[2]=c*rightX-s*rightZ;out[10]=s*rightX+c*rightZ
}
