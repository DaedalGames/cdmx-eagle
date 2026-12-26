import {crew,passage} from '../../native/passage.js'
import {geometry,textures} from './survey1895.js'
import {renderer} from './thames.js'
import {compose} from './rehearsal.js'
import {contactCity} from './tide-contact.js'

export async function waterfront(session,pack,loads,begin) {
  const {gpu,progress,signal}=session
  const {plan,film,baked}=pack
  const team=crew(session,pack.eagle.models.wings,ground=>contactCity(ground,plan))
  const {camera,eagle,pilot,city}=team
  const reel=compose(film,baked,camera,eagle,pilot)
  const {fps,epoch}=film
  const toFrame=t=>1+t*fps
  pilot.reset(...film.track[0].pos)
  reel.pose(1)
  progress(.1,'Raising the river')
  let solids=0,paint=0
  function report(){
    progress(.1+.29*solids+.4*paint,solids===1?'Lighting the streets':'Raising the river')
  }
  const meshes=geometry(gpu,pack,n=>{solids=n;report()},city.contacts)
  const images=textures(gpu,pack,n=>{paint=n;report()})
  const draw=renderer(gpu,meshes,images,camera,eagle,city,(label,n)=>progress(n,label),film)
  const [scene,view]=await Promise.all([meshes,draw,images])
  signal.throwIfAborted()
  view.controls.night=session.query.get('light')!=='day'
  loads.lighting=performance.now()-begin
  const pose=t=>reel.pose(toFrame(t))
  const sequence={
    epoch,fps,count:film.frames,
    chapters:film.marks.filter(q=>q.frame<=film.frames).map(q=>[q.name,(q.frame-1)/fps]),
    seek:pose,pose,take:t=>reel.free(toFrame(t)),
    before:now=>scene.troupe.roads.advance(now),
    after:()=>reel.display(),
    paint:now=>city.contacts.frame(now,view.controls.night),
    stats:()=>({edition:plan.edition,objects:scene.objects.length,night:view.controls.night})
  }
  return passage(session,team,view,sequence,loads)
}
