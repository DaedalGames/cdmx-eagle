// Lead. Tall stone on the Christmas night flight: domes, towers and steeples.
// The sky fill above the roofs was nearly the same on every side, so St Paul's
// stood evenly grey as if lit from inside. Rain cloud gives less light from the
// side away from the moon. Below the roofs nothing changes.
//   ?station=1&stone=0    Billpress
import {flightSearch} from './night-parts.js'
const city='Radiance, keratin and tide'
const at='  let granite=dark()&&!paved&&mat.wear.w<-.5;\n'
const sky='  let skyTerm=dusk(',fill=`  if(dark()&&id>=0){
    let tall=smoothstep(24.,44.,p.y);
    let away=dot(normalize(n.xz+vec2f(1e-4,.0)),normalize(f.sun.xz+vec2f(1e-4,.0)));
    // A wall turned from the moon keeps about a third, one facing it two thirds.
    let side=mix(.3,.68,smoothstep(-.75,.8,away));
    skyTerm*=mix(1.,mix(side,.8,smoothstep(.45,.95,n.y)),tall);
  }
`
export function highStone(programs,search=flightSearch()){
  const query=new URLSearchParams(search)
  if(!query.has('station')||query.has('place')||query.get('stone')==='0')return programs
  return programs.map(program=>{
    if(program[0]!==city)return program
    const [name,source,...rest]=program
    if(source.split(at).length!==2||source.split(sky).length!==2)throw Error('Tall stone has lost its place')
    return [name,source.replace(sky,'  var skyTerm=dusk(').replace(at,fill+at),...rest]
  })
}
