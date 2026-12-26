// Surveyed river frontage, west to east. These are the same two OS
// registration points as geo/upper.py, expressed in Eagle coordinates.
// Local x runs east along the building and local y inland to the road.
const x0=936.423,z0=146.140,x1=989.038,z1=152.960
const d=Math.hypot(x1-x0,z1-z0)
const c=(x1-x0)/d,s=(z0-z1)/d
export const frontAngle=Math.atan2(s,c)
export const marketDepth=60.72
export const quayPoint=(x,y,h)=>[x0+c*x-s*y,h,z0-s*x-c*y]
export const inMarket=([x,h,z])=>[c*(x-x0)-s*(z-z0),-s*(x-x0)-c*(z-z0),h]
export const marketHeading=(east,inland)=>frontAngle-Math.atan2(east,inland)
export const floorGrade=y=>4.409+y*(5.727-4.409)/marketDepth
export const arcadeAxis=y=>9.81+.0085*(y+1)
export const arcadePoint=(y,h)=>quayPoint(arcadeAxis(y),y,h)
