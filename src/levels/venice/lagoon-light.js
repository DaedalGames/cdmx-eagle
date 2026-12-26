import {abrasion} from './abrasion.js'
import {suspension} from './district-air.js'
import interfaceCode from './shaders/coating.wgsl?raw'
import resolveCode from './shaders/temporal.wgsl?raw'
import filmCode from './shaders/film.wgsl?raw'
import meterCode from './shaders/meter.wgsl?raw'
import mistCode from './shaders/airlight.wgsl?raw'
// Keep the calibrated Play15 response with the lagoon's lighting data.
const negative=new URLSearchParams(globalThis.location?.search).get('look')==='base'
export const lagoonLight={abrasion,suspension,interfaceCode,mistCode,resolveCode,meterCode,
  filmCode:negative?filmCode.replace('const VENICE_PRINT=1.;','const VENICE_PRINT=0.;'):filmCode}
