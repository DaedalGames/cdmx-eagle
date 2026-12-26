// A footway is a single closed path sampled from several starting points.
// Each Londoner is a different height, but neighbours on the same footway
// pass the same paving stone with a constant delay. Join those overlapping
// tracks so the player never sees a walker reset at the end of the film.
const {min,max,floor,round,hypot}=Math
export function prepareRoot(out,walk,data,id,t){
  const f=max(0,min(walk.frames-1,t*walk.fps))
  const low=floor(f),high=min(walk.frames-1,low+1),w=f-low
  const a=12*(walk.actors*low+id),b=12*(walk.actors*high+id)
  for(let k=0;k<12;k++)out[k]=data[a+k]+w*(data[b+k]-data[a+k])
}
// Estimate each delay at several places along the shared path. A median
// suppresses the small chord errors around tight turns in the 10 Hz tracks.
function delay(walk,data,a,b){
  // Sparse traffic can put two walkers more than eighteen seconds apart.
  // Prefer the earliest valid overlap and grow only for the longer gaps.
  const limit=walk.frames-2
  if(limit<1)return 0
  let window=max(1,min(round(18*walk.fps),floor((walk.frames-1)*.49)))
  for(;;){
    const gap=estimate(walk,data,a,b,window)
    if(gap||window>=limit)return gap
    window=min(2*window,limit)
  }
}
function estimate({actors,frames,fps},data,a,b,window){
  const stride=actors*12
  const gaps=[]
  for(let j=0;j<9;j++){
    const frame=floor((frames-window-1)*j/8)
    const q=stride*frame+12*b
    let best=Infinity,value=0
    for(let i=0,k=stride*frame+12*a;i<window;i++,k+=stride){
      const dx=data[q+3]-data[k+3],dy=data[q+7]-data[k+7],dz=data[q+11]-data[k+11]
      const x=data[k+stride+3]-data[k+3],y=data[k+stride+7]-data[k+7],z=data[k+stride+11]-data[k+11]
      const m=x*x+y*y+z*z
      if(m<1e-12)continue
      const u=min(1,max(0,(x*dx+y*dy+z*dz)/m))
      const d=(dx-u*x)**2+(dy-u*y)**2+(dz-u*z)**2
      if(d>=best)continue
      const dot=data[q]*data[k]+data[q+4]*data[k+4]+data[q+8]*data[k+8]
      if(dot<=0)continue
      best=d;value=(i+u)/fps
    }
    if(best<.008**2&&value>1e-5)gaps.push(value)
  }
  return gaps.length>=5?gaps.sort((a,b)=>a-b)[gaps.length>>1]:0
}
// Ten-hertz chords through a tight corner shorten an interpolated axis.
// Restore the local orthonormal frame and the wearer's measured scale.
function fit(out,scale){
  const ax=out[0],ay=out[4],az=out[8],x=scale/hypot(ax,ay,az)
  const bx=ay*out[9]-az*out[5],by=az*out[1]-ax*out[9],bz=ax*out[5]-ay*out[1]
  const z=scale/hypot(bx,by,bz),y=x*z/scale
  out[0]=ax*x;out[4]=ay*x;out[8]=az*x
  out[2]=bx*z;out[6]=by*z;out[10]=bz*z
  out[1]=(by*az-bz*ay)*y;out[5]=(bz*ax-bx*az)*y;out[9]=(bx*ay-by*ax)*y
}
export function footways(walk,data,cast){
  const lanes=new Map(),tracks=[]
  const end=walk?(walk.frames-1)/walk.fps:0
  for(const a of cast){
    if(a.kind!=='foot'||a.pose||a.lane==null)continue
    if(!lanes.has(a.lane))lanes.set(a.lane,{name:a.lane,stations:[],period:0,error:0})
    const lane=lanes.get(a.lane),k=12*a.track
    const scale=hypot(data[k],data[k+4],data[k+8])
    lane.stations.push({track:a.track,scale,offset:0,span:0,shift:new Float64Array(12)})
  }
  const A=new Float64Array(12),B=new Float64Array(12)
  for(const lane of lanes.values()){
    const route=lane.stations
    if(route.length<2)continue
    let period=0
    for(let i=0;i<route.length;i++){
      const q=route[i],next=route[(i+1)%route.length]
      q.offset=period
      q.span=delay(walk,data,q.track,next.track)
      if(!q.span){period=0;break}
      period+=q.span
      prepareRoot(A,walk,data,q.track,end)
      prepareRoot(B,walk,data,next.track,end-q.span)
      // Match the original samples exactly at each join. The remaining
      // sub-frame error decays smoothly through the following interval.
      for(let k=0;k<12;k++)q.shift[k]=k%4===3?A[k]-B[k]:A[k]/q.scale-B[k]/next.scale
      lane.error=max(lane.error,hypot(q.shift[3],q.shift[7],q.shift[11]))
    }
    if(period&&lane.error<.018){
      lane.period=period
      for(const q of route)tracks[q.track]={lane,q}
    }
  }
  function at(out,id,time){
    const path=tracks[id]
    if(time<=end||!path)return prepareRoot(out,walk,data,id,time)
    const {lane,q}=path,route=lane.stations
    const t=(time-end+q.offset)%lane.period
    let a=0,b=route.length
    while(b-a>1){
      const i=(a+b)>>1
      if(route[i].offset<=t)a=i
      else b=i
    }
    const from=route[a],to=route[b===route.length?0:b]
    const delta=t-from.offset
    const u=1-delta/from.span,w=u*u*(3-2*u)
    prepareRoot(A,walk,data,to.track,end+delta-from.span)
    for(let k=0;k<12;k++){
      const shift=from.shift[k]*w
      out[k]=k%4===3?A[k]+shift:(A[k]/to.scale+shift)*q.scale
    }
    fit(out,q.scale)
  }
  return {at,lanes,end}
}
