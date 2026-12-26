// A slatted shop screen sits flush with the two adjacent masonry returns.
// A planted hand bears on the surface across the intact assembly. An axial
// strike goes through the existing opening and is handled by strikeScreen.
// No extra solid is ever added to body, wing, navigation or camera queries.
const {sin,cos,abs}=Math
export function buildPanels(plan){
 const panels=[]
 for(const r of plan.rooms||[]){
   const grip=r.sash
   if(!grip||!r.screen)continue
   for(const screen of r.reverseScreen?[r.screen,r.reverseScreen]:[r.screen]){
     const side=screen.side,slot=side===1?r.front:r.back
     const lo=r.y+slot.sill,hi=r.y+slot.head,s=sin(r.face),c=cos(r.face)
     const v=(r.depth*.5-grip.seat)*side
     const x=r.x+grip.centre*c+v*s,z=r.z-grip.centre*s+v*c
     const w=grip.width*.5,d=grip.thickness*.5,dx=abs(c)*w+abs(s)*d,dz=abs(s)*w+abs(c)*d
     panels.push({x,z,lo,hi,w,d,c,s,kind:'wall',round:false,x0:x-dx,x1:x+dx,z0:z-dz,z1:z+dz,stamp:0,dx:0,dz:0,screenId:screen.id??r.id})
   }
 }
 plan.sashes=panels
}
// Nearby intact shutters only, never a target or a steering correction.
export function braceShutters(s,panels,out){
 const {p}=s
 for(const wall of panels){
   if(p.y<wall.lo-.08||p.y>wall.hi+.08||p.x<wall.x0-4.1||p.x>wall.x1+4.1||p.z<wall.z0-4.1||p.z>wall.z1+4.1)continue
   if(!s.screens.has(wall.screenId))out.push(wall)
 }
}
