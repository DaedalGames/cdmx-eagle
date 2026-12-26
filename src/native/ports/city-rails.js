// Measure the rail from the same stations used to loft the hull.
// Dimensions and offsets are in boat-local metres, before actor scaling.
export function section(t,W,h,barge,longBoat){
  const end=barge?.63:longBoat?.036:t<0?.464:.049
  const bell=Math.max(.014,1-(1-end)*Math.abs(t)**(barge?3.12:2.37))
  const radius=W*.5*bell
  const rise=h+(barge?.125:longBoat?(t<0?.544:.622):.127)*(.227*t*t+.773*t**6)
  return {radius,rise}
}
export function railAt(b,z){
  const barge=b.class%6===3||b.class%6===4
  const rocker=!barge&&!b.scull
  const size=b.size||1
  const t=Math.max(-1,Math.min(1,z*2*size/b.length))
  const {radius,rise}=section(t,b.width/size,b.deck/size,barge,rocker)
  return [radius,rise]
}
