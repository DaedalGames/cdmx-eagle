// Project the near water onto the tide plane. In level flight at height
// the old chart was often wholly below the gate. Do not rotate, rescale
// or interpolate the chart. Its samples belong to the same 125 mm grid
// in world space, including through bank reversals and a vertical dive.
export function pressureAnchor(c,d,tanHalf){
  const t=Math.min(1,Math.max(0,(c.y-7)/14))
  // Centring on the lower tenth of the gate keeps the foreshortened
  // paddle wake in view before the pilot is over the first wave.
  const projection=Math.max(.25,.8*tanHalf*Math.hypot(d.x,d.z)-d.y)
  const advance=t*t*(3-2*t)*Math.min(80,c.y/projection)
  return {x:Math.round((c.x+advance*d.x)*8)/8,y:c.y,z:Math.round((c.z+advance*d.z)*8)/8}
}
