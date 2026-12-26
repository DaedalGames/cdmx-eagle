// Hemispherical integral of the same correlated GGX distribution used
// for the main light. Schlick Fresnel splits into F0*A + B. The old
// product of two empirical roughness factors lost much of the reflected
// light from lead, even where a broad part of the sky is visible.
const {hypot,sqrt,PI,max,min,round,cos,sin}=Math
const size=32
const square=x=>x*x

function disk(count){
  const points=[]
  for(let i=0;i<count;i++){
    const r=sqrt((i+.5)/count)
    const theta=i*PI*(sqrt(5)-1)
    const x=r*cos(theta)
    points.push([x,r*sin(theta),sqrt(1-x*x)])
  }
  return points
}
function gather(points,rough,nv){
  const a=max(.0064,rough*rough)
  const vx=sqrt(max(0,1-nv*nv))
  // Sample the visible ellipsoid in the stretched view. Weight with
  // correlated masking divided by the masking in the sample density.
  const scale=hypot(vx*a,nv)
  const x=vx*a/scale,z=nv/scale
  const s=(1+z)*.5
  let base=0,edge=0
  for(let i=0;i<points.length;i++){
    const point=points[i]
    const u=point[0],v=(1-s)*point[2]+s*point[1]
    const w=sqrt(max(0,1-u*u-v*v))
    const hx=a*(w*x-v*z),hy=a*u,hz=max(0,v*x+w*z)
    const inv=1/sqrt(hx*hx+hy*hy+hz*hz)
    const hv=min(1,max(0,(vx*hx+nv*hz)*inv))
    const nl=2*hv*hz*inv-nv
    if(nl<=0)continue
    const light=sqrt(nl*nl*(1-a*a)+a*a)
    const visibility=nl*(nv+scale)/(nl*scale+nv*light)
    const tail=square(square(1-hv))*(1-hv)
    base+=visibility*(1-tail)
    edge+=visibility*tail
  }
  return [base/points.length,edge/points.length]
}
export function reflectedLight(){
  const points=disk(512)
  const data=new Uint8Array(2*size*size)
  for(let j=0;j<size;j++){
    for(let i=0;i<size;i++){
      const [base,edge]=gather(points,square(j/(size-1)),max(.00001,square(i/(size-1))))
      const p=2*(i+j*size)
      data[p]=round(255*base)
      data[p+1]=round(255*sqrt(edge))
    }
  }
  return data
}
// At a footprint of 32 metres only the river opening (R) and window
// flux (B) are sampled. The green and alpha channels hold the two
// coefficients of the sky integral. Lay them in after all reductions
// so that no neighbouring footprint can acquire these values.
export function installSkyResponse(page,width){
  if(width<size+2||page.length<4*width*(size+2))throw Error('Insufficient sky table')
  const values=reflectedLight()
  for(let y=0;y<size;y++)for(let x=0;x<size;x++){
    const from=2*(x+y*size)
    const to=4*(1+x+(1+y)*width)
    page[to+1]=values[from]
    page[to+3]=values[from+1]
  }
}
