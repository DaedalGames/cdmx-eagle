// One chain of shutters can have several pairs of leaves. Both render
// passes use the same pivot, impact and time. The opening and the
// breakable latch are still a single surveyed plane in the flight rig.
export function casementLeaves(r){
  if(!r.screen)return []
  if(r.reverseScreen){
    const {reverseScreen,...room}=r
    return [...casementLeaves(room),...casementLeaves({...room,id:reverseScreen.id,screen:reverseScreen})]
  }
  const {side,paint,seed}=r.screen,o=side>0?r.front:r.back
  const c=Math.cos(r.face),s=Math.sin(r.face),v=side*(r.depth*.5-.047)
  const w=o.width-.08,n=r.screenPairs||1,span=w/n
  const leaves=[]
  for(let i=0;i<n;i++){
    const offset=(i-(n-1)*.5)*span
    const x=r.x+c*(o.u+offset)+s*v,z=r.z-s*(o.u+offset)+c*v
    const fold=n===2&&r.screenStyle==='glazing'?Math.sign(offset):0
    leaves.push({r,id:r.id,side,seed:seed+i*41,paint,face:r.face,s,c,x,z,fold,
      y:r.y+o.sill+.032,h:o.head-o.sill-.077,half:span*.5,floor:r.y,offset})
  }
  return leaves
}
// Four leaves fold in pairs. The inner end slides along the sill while
// the joint follows the circle swept by the outer leaf. Keep both ends
// connected and let the stops absorb the first overshoot. See rulli.wgsl.
export function hingeMotion(rack,k,t,dir,impulse){
  const s=rack.half-.039
  let swing=t<0?0:1.491-1.491*Math.exp(-18*impulse*t)*Math.cos(17.5*t)+.118*Math.sin(27*t)*Math.exp(-3.7*t)
  if(rack.fold&&swing>1.51)swing=1.51-.34*(swing-1.51)
  const angle=k*dir*swing,f=Math.cos(angle),g=Math.sin(angle)
  const slide=rack.fold===-k?2*s*k*(f-1):0
  return {centre:k*s+slide,angle,f,g}
}
export function latchStrike(hit,bay){
  if(!hit||!bay.offset)return hit
  const u=hit.u-bay.offset
  // Both pairs are fastened to a common rod. The more distant latch
  // snaps slightly later, and the splinter cloud stays near the beak.
  const at=hit.at+Math.max(0,Math.abs(u)-bay.half)*.014
  return {...hit,u,at}
}
