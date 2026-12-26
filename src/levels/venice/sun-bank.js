import {vesproLight} from './rio-chart.js'
import {smooth} from '../../native/math.js'

// In metres, the cloud column on the ray from the city datum at t=0.
// Only the weather front's overall translation changes between runs.
// The camera never controls which areas get direct sunlight.
const sites={
  mexica:[[1199.25,533.25],[1082.25,6.75]],
  venice:[[677.25,1550.25],[1208.25,641.25],[263.25,92.25]],
  london:[[1527.75,155.25],[182.25,596.25],[11.25,1658.25]]
}
export const weatherBase=339
export function sunBank(frame,sun,city){
  const [x,h,z]=sun
  if(!(h>.05&&Math.abs(Math.hypot(x,h,z)-1)<1e-5&&Object.hasOwn(sites,city)))
    throw Error('Invalid cloud illumination')
  // Resolve the beam spectrum and the projection once at load.
  const gain=smooth(.164,.476,h)
  // The southwest key in the low-sun Fontego study has the same
  // spectral ratio on the cloth, water, moving eagle and suspended mist.
  const vespro=city==='venice'&&vesproLight(sun)
  const energy=vespro?[11.86,9.34568,6.15534]:h>.6?[12.016,10.593,8.91]:[9.631+.579*gain,5.94+2.196*gain,2.898+2.963*gain]
  // For this bearing the original dawn bank eclipsed the canal between
  // both landings. One fixed offset opens a moving break east of Rialto
  // and a second on the Rio de la Crea. No view or route dependence.
  const [u,v]=vespro?[879.75,483.75]:sites[city][h>.6?1:h<.25&&city!=='mexica'?2:0]
  // Bound wave and light kernels uniformly at run time. Expanding
  // the complete two spectra inline exceeds the Metal pipeline budget.
  frame.set([...energy,26,u-weatherBase*x/h,v-weatherBase*z/h,x/h,z/h],304)
}
