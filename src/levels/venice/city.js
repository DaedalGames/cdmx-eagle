import {blankCreel,reachDown,fishFeet} from '../../native/ports/fishing.js'
import {braceShutters} from './panel.js'
import {hearths} from './tideway.js'
import {quarters} from './quarters.js'
import {attachGround} from './city-ground.js'
export function buildCity(scene,ground,level){
  const plan=scene.pack.plan
  // Architectural contact is already in the walk and collision plan.
  // Pass only its dimensions to the ground shade pass.
  if(plan.plinths)for(const b of plan.plinths)scene.grounding.bases.push(...b)
  const {banks,wetMargin}=level
  const city={plan,level,waterfront:{blankCreel,reachDown,fishFeet,braceShutters},banks,wetMargin,occluders:[],foundations:[],standing:[],bridges:[],markets:[],boats:[],walks:[],canals:[],houses:[],towers:[],trees:[],islands:[],booths:[],standards:[],elevations:[],landings:[],nearby:[],
    flyThroughs:plan.rooms,stock:scene.stock,flightRadius:level.settings.flightRadius,
    smoke:hearths(plan,level.film.stacks)}
  attachGround(city,ground,scene)
  return city
}
export {quarters as inhabitants}
