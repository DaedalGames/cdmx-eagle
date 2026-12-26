import {register} from './register.js'
const fronts=register('vintry')
// Lift just the two lower edge loops of the original frontage, including
// their texture ordinates. The upper three-dimensional city, material ID,
// index order and original facade phase above the bressummer are retained.


export function openShops(chunk,blob){
  const f=fronts[chunk.name]
  if(!f)return
  const v=new Float32Array(blob,0,10*chunk.nv)
  const keys=[]
  for(const [index,x,y,u,w,sill,course,cut,head] of f){
    if(index<0 || index+3>=chunk.nv || !(cut>sill))throw Error('Bad shop opening '+index)
    for(const [offset,east,north] of [[0,x,y],[1,u,w]]){
      const i=10*(index+offset)
      if(v[i]!==Math.fround(east)||v[i+2]!==-Math.fround(north)||
         v[i+1]!==Math.fround(sill)||v[i+5]!==Math.fround(course))throw Error('Street data changed at '+index)
      keys.push([i,cut,head])
    }
  }
  for(const [i,cut,head] of keys){
    v[i+1]=cut
    v[i+5]=head
  }
}
