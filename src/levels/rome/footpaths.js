// A metre grid anchored to the city. Lanes have a source per metre of
// actual travel, weighted by pedestrian flux. A stall stirs much less dust
// than a thoroughfare. Seated spectators contribute none. In both the
// render and the survey, height is measured from the street under the feet.
import {pathPose} from './people.js'

export const streetWidth=1024
export function footprints({members,paths,lighting}) {
  const n=streetWidth
  const mass=new Float32Array(n*n),floor=new Float32Array(n*n)
  const {round,max,min,exp,abs}=Math
  function raise(x,y,z,strength,spread) {
    if(!Number.isFinite(x+y+z+strength)||strength<0)throw Error('Invalid dust source')
    const u=x+575.5,v=511.5-z
    const r=Math.ceil(spread*3.3)
    const gain=-.5/(spread*spread)
    const a=round(u),b=round(v)
    for(let j=max(1,b-r);j<=min(n-2,b+r);j++){
      const dj=(j-v)*(j-v)
      for(let i=max(1,a-r);i<=min(n-2,a+r);i++){
        const s=exp(gain*((i-u)*(i-u)+dj))*strength
        mass[i+j*n]+=s
        floor[i+j*n]+=y*s
      }
    }
  }
  const traffic=new Float32Array(paths.length)
  for(const row of members){
    const k=row[8]
    if(k>=0)traffic[k]+=abs(row[9])
    else if(row[11]!=='Cavea')raise(row[4],row[6],-row[5],.174,2.45)
  }
  const position=[0,0,0,0],walk=[0,1,1,0,0,0,0,0,0,1]
  for(let i=0;i<paths.length;i++){
    if(!traffic[i])continue
    const length=lighting.routes[i][2]
    if(!(length>0&&length<1e5))throw Error('Invalid pedestrian path length')
    const stations=Math.ceil(length/1.62)
    const flux=traffic[i]/stations
    walk[8]=i
    for(let j=0;j<stations;j++){
      pathPose(walk,j*length/stations,paths,position,0)
      raise(position[0],position[1],position[2],flux,3.24)
    }
  }
  const layer=new Uint8Array(n*n*2)
  for(let i=0;i<mass.length;i++){
    if(mass[i]>.00001){
      layer[2*i]=round(255*(1-exp(-.551*mass[i])))
      layer[2*i+1]=round(255*min(1,max(0,(floor[i]/mass[i]+16)/64)))
    }
  }
  return layer
}
