// Four files circulating around the shops. These are staging, in metres
// on the same axes as Cycles/Rialto/section.py with v = -Blender Y.
// Bend through the gaps between the porters and the parapet, never
// turning back on a flight. Outbound along the centre, inbound on a
// side walk (or the reverse). All four streams pass on their right.
const {min,max,hypot,abs,sin,cos,atan2}=Math
const edges=[
  [[3.36,9.79],[6.27,10.14],[11.38,10.18],[14.41,9.32],[17.01,10.724],[20.39,9.13],[22.6,9.29]],
  [[3.87,9.09],[5.99,8.95],[8.21,9.58],[10.12,10.16],[12.84,9.08],[15.34,9.53],[17.51,9.04],[20.48,10.72],[22.31,9.833]],
  [[3.77,10.21],[6.39,9.62],[10.42,10.29],[13.21,9.69],[16.21,9.44],[21.76,9.52]],
  [[3.53,9.44],[5.33,9.53],[8.91,10.66],[12.18,9.56],[16.46,9.37],[20.31,9.027],[22.62,9.22]]
]
function circuit(portal,i){
  const [,x0,,z0,a]=portal,c=cos(a),s=sin(a)
  const side=i<2?1:-1,hand=i%2?1:-1
  const width=hand<0?1.522:1.195
  const pts=[
    [3.2,.464],[22.84,.478],[25.072,.478],[25.072,3.01],
    [25.072,7.38],[25.072,edges[i].at(-1)[1]],
    ...edges[i].slice().reverse(),
    [width,hand<0?10.1:9.072],[width,7.557],
    [width,2.451],[width,.464]]
  if(side*hand>0)pts.reverse()
  const trace=[],run=[0],head=[]
  // A periodic quadratic B-spline. Integrate arc length so the long
  // straight and the turn around a pier get the same walking pace.
  for(let j=0;j<pts.length;j++){
    const [u,v]=pts[(j+pts.length-1)%pts.length], [w,k]=pts[j],
          [x,z]=pts[(j+1)%pts.length]
    const n=Math.ceil(6*(hypot(w-u,k-v)+hypot(x-w,z-k)))
    for(let m=0;m<n;m++){
      const b=m/n,A=1-b
      const U=hand*(w+((u-w)*A*A+(x-w)*b*b)*.5)
      const V=side*(k+((v-k)*A*A+(z-k)*b*b)*.5)
      const X=x0+U*c+V*s,Z=z0-U*s+V*c
      const dU=hand*((w-u)*A+(x-w)*b),dV=side*((k-v)*A+(z-k)*b)
      const last=trace.at(-1)
      if(last)run.push(run.at(-1)+hypot(X-last[0],Z-last[1]))
      trace.push([X,Z])
      head.push(atan2(dU*c+dV*s,dV*c-dU*s))
    }
  }
  run.push(run.at(-1)+hypot(trace[0][0]-trace.at(-1)[0],trace[0][1]-trace.at(-1)[1]))
  head.push(head[0]);trace.push(trace[0])
  return {bridge:1,rialto:true,c,s,x0,z0,x:x0,z:z0,dx:0,dz:0,
    corridor:.716,trace,run,head,length:run.at(-1)}
}
export function walkRialto(people,portal){
  const walkers=people.filter(p=>p.lane?.bridge===1)
  for(let i=0;i<4;i++){
    const lane=circuit(portal,i)
    const file=walkers.filter((p,j)=>j%4===i)
    for(let j=0;j<file.length;j++){
      const p=file[j]
      p.lane=lane
      p.speed=[.932,1.036,.967,1.088][i]
      p.phase=(j+.304+.168*i+.183*sin(p.seed))*lane.length/file.length
      p.rate=p.speed*2*Math.PI/(p.size*1.38)
      p.step=min(1.06,.78*p.speed)
      p.radius=27
    }
  }
}
const fall=5.48/(23.731-3.668)
export function onStairs(p,draw){
  const l=p.lane
  if(draw){
    // A flinch may turn the torso or send the body a short way along
    // the file. Keep the lateral displacement inside its clear width.
    const x=p.drawX-p.x,z=p.drawZ-p.z,r=sin(p.a),t=cos(p.a)
    const along=min(.374,max(-.374,x*r+z*t)),side=min(.164,max(-.164,x*t-z*r))
    p.drawX=p.x+along*r+side*t
    p.drawZ=p.z+along*t-side*r
    // The close response has already been included on the CPU. Do not
    // apply a second horizontal correction to the pose in passers.wgsl.
    p.authority=1
  }
  const x=(draw?p.drawX:p.x)-l.x0,z=(draw?p.drawZ:p.z)-l.z0
  const u=x*l.c-z*l.s,v=x*l.s+z*l.c
  const n=abs(v)>4?42:30
  const d=abs(u)-3.668
  const t=min(n,max(0,d*n/(23.731-3.668)))
  // The hips follow the mean of adjacent tread heights. The two
  // soles are placed independently in actors.wgsl.
  const angle=draw?p.drawA:p.a
  p.y=8.774-min(n,max(0,t+.5*min(1,2*t)))*5.48/n
  p.grade=d>0&&t<n?Math.sign(-u)*(sin(angle)*l.c-cos(angle)*l.s)*fall:0
}
