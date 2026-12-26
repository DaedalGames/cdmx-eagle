// The Victorian blocks have many more lit windows than surveyed lamps.
// Integrate their projected flux while the original triangles are in
// memory. This only illuminates airborne moisture. The direct lighting,
// working windows, gas shadows and angles of the glass stay independent.
const {min,max,floor,sqrt,round}=Math

// Mean of pow(blue/255, 1.42) over each original 6 x 5 sash mask,
// 1895/img/00-surface.png through 11-surface.png. Same loss as panes().
export const openGlass=[.01214,.01766,.00624,.02244,.01937,.01219,
  .00869,.00618,.01151,.00318,.01224,.00750]
const pitch=16

export function surveyGrid(plan){
  const land=plan.chunks.filter(c=>c.name.startsWith('grade.'))
  if(!land.length)return null
  const left=floor(min(...land.map(c=>c.min[0]))/4)*4
  const top=floor(min(...land.map(c=>c.min[2]))/4)*4
  const span=axis=>max(...land.map(c=>c.max[axis]))
  const width=Math.ceil((span(0)-left)/256)*64
  const height=Math.ceil((span(2)-top)/256)*64
  return {left,top,width,height}
}
export function lightCensus(plan){
  const grid=surveyGrid(plan)
  if(!grid)return null
  const {left,top}=grid
  const width=grid.width/4,height=grid.height/4
  const energy=new Float64Array(width*height)
  const strength=new Float32Array(plan.materials.length)
  for(const m of plan.materials){
    if(m.dayOnly)continue
    // Hemispherical exitance of a diffuse pane. Below the eaves only
    // a fraction of the upper half-space opens onto the sky.
    if(m.town>=0)strength[m.id]=2.44*openGlass[m.town]*.224
    else if(m.emission?.[0]>.0)strength[m.id]=min(3.,m.emission[0])*.158
  }
  function add(x,z,flux){
    const ax=(x-left)/pitch-.5,bz=(z-top)/pitch-.5
    const i=floor(ax),j=floor(bz)
    if(i<0||i+1>=width||j<0||j+1>=height)return
    const a=ax-i,b=bz-j,k=j*width+i
    energy[k]+=flux*(1-a)*(1-b)
    energy[k+1]+=flux*a*(1-b)
    energy[k+width]+=flux*(1-a)*b
    energy[k+width+1]+=flux*a*b
  }
  // Fixed gas lamps contribute above their hoods by wall bounce. Do
  // not freeze the positions of lamps carried on a boat or carriage.
  for(const l of plan.lights||[]){
    if(l.power>0&&!l.dayOnly&&Number.isFinite(l.pos[0]))add(l.pos[0],l.pos[2],.074*l.power)
  }
  function register(chunk,blob){
    if(chunk.instances?.length||chunk.actors||chunk.performers?.length||!chunk.ne)return
    const {nv,ne}=chunk
    const ids=new Uint16Array(blob,0,nv*20)
    const positions=new Float32Array(blob,0,nv*10)
    const tri=new Uint32Array(blob,nv*40,ne)
    for(let i=0;i<ne;i+=3){
      const a=tri[i]*10,light=strength[ids[a*2+14]]
      if(!light)continue
      const b=tri[i+1]*10,c=tri[i+2]*10
      const x=positions[a],y=positions[a+1],z=positions[a+2]
      const u=positions[b]-x,v=positions[b+1]-y,w=positions[b+2]-z
      const U=positions[c]-x,V=positions[c+1]-y,W=positions[c+2]-z
      const i0=v*W-w*V,j0=w*U-u*W,k0=u*V-v*U
      const area=.5*sqrt(i0*i0+j0*j0+k0*k0)
      add(x+(u+U)/3,z+(w+W)/3,light*area)
    }
  }
  return {register,width,height,left,top,energy}
}

// The blue channel in the base level holds the solar smoke projection.
// The sun reads it only at level zero. Beyond two levels use its space
// for skyward flux per square metre. Sum in linear units before encoding
// to avoid fading isolated lights as the angular footprint grows.
export function addSkyLight(field,tables,census){
  if(!census)return
  let {width,height,left,top,energy}=census
  if(left!==field.uniform[0]||top!==field.uniform[1]||4*width!==field.width||4*height!==field.height)
    throw Error('Sky light does not match survey grid')
  for(let m=2;m<tables.length;m++){
    const out=tables[m],area=(4<<m)**2
    for(let i=0;i<energy.length;i++){
      const v=energy[i]/area
      out[4*i+2]=round(255*v/(v+.019))
    }
    if(m+1===tables.length)break
    const coarse=new Float64Array(width*height/4)
    for(let j=0;j<height;j+=2)for(let i=0;i<width;i+=2){
      const k=j*width+i
      coarse[(j*width+2*i)/4]=energy[k]+energy[k+1]+energy[k+width]+energy[k+width+1]
    }
    energy=coarse
    width>>=1
    height>>=1
  }
}
