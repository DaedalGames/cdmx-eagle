import {journey} from '../../native/journey.js'
import {loadCity} from './stock.js'
import {streetPasses} from './streets.js'
import {landscape} from './world.js'
import {control} from './control.js'

export async function loadLevel({read,player,progress}) {
  return loadCity(read,player,bytes=>progress(Math.min(.76,bytes/510000000),'Crossing the Forum'))
}

export async function visit(session) {
  const start=performance.now()
  const stock=await loadLevel(session)
  const assets=performance.now()-start
  session.signal.throwIfAborted()
  session.progress(.79,'Lighting the Sacred Way')
  const view=await streetPasses(session.gpu,stock)
  session.progress(.95,'Opening the sky')
  const world=landscape(stock)
  const flight=control(stock,world)
  return journey(session,{guide:stock.guide,view,world,flight,loads:{assets,setup:performance.now()-start}})
}
