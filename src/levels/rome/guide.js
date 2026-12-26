// Keep the guide continuous with free flight. Solver, camera and anatomical
// transforms are identical under deterministic replay and the display clock.
export function guide(route,flight,{eagle:rig,camera}) {
  const sample=new Float64Array(route.stride)
  const duration=(route.count-1)/route.fps
  function at(time) {
    const t=Math.max(0,Math.min(route.count-1,time*route.fps))
    const i=Math.min(route.count-2,Math.floor(t)),f=t-i
    const offset=i*route.stride
    for(let k=0;k<sample.length;k++)sample[k]=flight[offset+k]*(1-f)+flight[offset+route.stride+k]*f
    return sample
  }
  function pose(dt,time,data=at(time)) {
    const [x,y,z,pitch,heading,bank,speed,yawRate,altitude,phase,strokePower,tuck,cx,cy,cz,px,py,pz,lens,liftG]=data
    rig.root.position.set(x,y,z)
    rig.root.rotation.set(pitch+.035,heading,bank)
    rig.update(dt,{time,elapsed:time,speed,pitch,bank,yawRate,altitude,phase,strokePower,tuck,liftG,skim:0,
        cadence:2.564,gust:.13*Math.sin(2*time)+.09*Math.sin(3.21*time),load:Math.max(0,liftG-1),shear:.06*Math.cos(1.3*time)})
    camera.position.set(cx,cy,cz)
    camera.rotation.set(px,py,pz);camera.fov=lens
    camera.update()
    return sample
  }
  function seek(time) {
    rig.reset()
    for(let i=Math.min(78,Math.round(time*60));i>=0;i--)pose(1/60,Math.max(0,time-i/60))
  }
  return {rig,camera,at,pose,seek,duration,route}
}
