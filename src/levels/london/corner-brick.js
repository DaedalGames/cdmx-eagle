// The corner houses where Upper Thames Street meets Queen Street Place are
// rendered from the pavement to the eaves, and the eagle turns within seven
// metres of one. Like most of their neighbours they now keep the render to
// the first string course and show stock brick above it, the same brick as
// their own side walls. Only the material number changes, while the city loads.
import {lamplight} from './night-parts.js'
const render=373,stock=374,course=11.05
export function cornerBrick(piece,blob,on=lamplight().includes('masonry')){
  if(piece.name!=='court.wings'||!on)return 0
  const point=new Float32Array(blob,0,piece.nv*10),tag=new Int16Array(blob,0,piece.nv*20)
  let laid=0
  for(let i=0;i<piece.nv;i++)if(tag[20*i+14]===render&&point[10*i+1]>course){tag[20*i+14]=stock;laid++}
  if(!laid)throw Error('The render on the corner houses has moved')
  return laid
}
