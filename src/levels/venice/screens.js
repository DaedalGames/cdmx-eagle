import {buildPanels} from './panel.js'
// Lightweight laths fitted to the *existing* aperture, not a cut through
// an arbitrary wall. A frame remains on its hinges after the lattice fails.
// Most shops have one screen. A loading store can have independent
// screens at both ends of the same room with one passage score.
import {moment} from '../../native/encounters.js'
const {abs,min,max,sin,cos,sign}=Math
export function fitScreens(plan){
  for(const r of plan.rooms||[]){
    let seed=0
    for(const c of r.id)seed=(seed*31+c.charCodeAt(0))>>>0
    const entrance=r.pair?r.root:seed%5!==1
    r.screen={side:r.screenSide??r.sash?.side??(entrance?1:-1),seed:seed%379,paint:plan.id==='venice'?[0x415e52,0x724634,0x9b462b,0x496256][seed%4]:[0x78492f,0x855233,0x526960,0x673e2e][seed%4]}
    if(r.bothScreens)r.reverseScreen={id:r.id+'-far',side:-r.screen.side,seed:seed%379+71,paint:0x526752}
  }
  buildPanels(plan)
  for(const label of plan.labels||[]){
    if(label[3]==='house'&&label[4]==='reconstruction'&&label[5]?.startsWith('Open shutters')){
      label[5]='The openings, fragile wooden shutters and room furnishings are imagined. Hold E to fold your wings and break through.'
    }
  }
}
export function strikeScreen(s,r,v,dv,t,dx,dy,dz){
  if(!r.screen||!s.manual||!t)return
  strikeLeaf(s,r,r.screen,v,dv,t,dx,dy,dz)
  if(r.reverseScreen)strikeLeaf(s,r,r.reverseScreen,v,dv,t,dx,dy,dz)
}
function strikeLeaf(s,r,screen,v,dv,t,dx,dy,dz){
  const key=screen.id??r.id
  if(s.screens.has(key))return
  const side=screen.side,direction=sign(dv),slot=side>0?r.front:r.back
  // Sweep the beak, then test the contact *inside* both jambs and reveals.
  // Without this sweep the highest closing speeds can skip a thin lath.
  const plane=side*(r.half-.047)
  const a=(v+direction*.449-plane)/dv
  if(a<0||a>=1)return
  const du=dx*r.c-dz*r.s
  const u=(s.p.x-r.x)*r.c-(s.p.z-r.z)*r.s-du*a-slot.u
  const y=s.p.y-a*dy+.035
  if(abs(u)>=slot.width*.5-.029||y<=r.y+slot.sill||y>=r.y+slot.head)return
  const x=r.x+r.c*(slot.u+u)+r.s*plane,z=r.z-r.s*(slot.u+u)+r.c*plane
  const force=min(36,abs(dv/t))
  const hit=moment(s,'shutter',x,y,z,{room:r.id,side,direction,u,force,seed:screen.seed,closing:dv/t,across:du/t,up:dy/t})
  s.screens.set(key,hit)
  // Loose laths yield along the normal. A glancing wing alone cannot
  // punch straight through an adjacent solid wall or pull the pilot in.
  const loss=min(force*.036,.388)
  s.vx-=direction*r.s*loss
  s.vz-=direction*r.c*loss
}
