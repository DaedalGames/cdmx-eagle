import {cannon,railStation} from './cannon.js'

// Only the two 110 ft 6 in long glazed sides. The gable and door
// lights use different glass and are bedded in a continuous timber end.
const length=110.5*.3048
const sill=cannon.steel+1.29+.877
const pitch=length/24
export function leverLights(chunk,buffer,glass){
  const n=new Int16Array(buffer,0,20*chunk.nv)
  const a=new Float32Array(buffer,0,10*chunk.nv)
  const points=[]
  const [x,z]=cannon.axis
  for(let j=0;j<chunk.nv;j++){
    const index=j*20+14
    if(n[index]!==glass)continue
    const i=j*10
    const s=railStation(a.subarray(i,i+3))-cannon.station
    const t=(a[i]-cannon.origin[0])*z-(a[i+2]-cannon.origin[1])*x-.36
    const bay=(t+length*.5)/pitch
    const top=(a[i+1]-sill)/1.613
    if(n[index+3]!==0||Math.abs(Math.abs(s)-2.587)>.0001||
       Math.abs(Math.round(bay)-bay)>.0001||bay<-.0001||bay>24.0001||
       Math.abs(top-Math.round(top))>.0001||top<-.0001||top>1.0001)
      throw Error('Changed sash in the lever room')
    points.push([i,index,Math.round(bay),Math.round(top)])
  }
  if(points.length!==192)throw Error('Expected both glazed faces of Cannon Street No. 1')
  for(const [i,index,u,v] of points){
    a[i+4]=3*u
    a[i+5]=v*2
    n[index+3]=6326
  }
  return [0,points.length]
}
