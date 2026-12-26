// Derive neutral footing, gait phase and the forward vector from a distance
// along the street. Identical circular arcs are used by the Blender workshop.
const {cos,sin,PI,min,max}=Math
export function pavement(x){
  if(x< -64)return max(-12,-4.1+.041*(x+64))
  if(x<3)return (x-3)*4.1/67
  if(x<13)return 0
  return -min(6.8,(x-13)*.041)
}
export function pathPose(row,t,paths,out,at) {
  let x=row[4],y=row[5],z=row[6],heading=row[7]
  const i=row[8]
  if(i>=0){
    const [ox,oy,b,length,r,base,grade]=paths[i]
    const dist=x+t*row[9]
    let u,v,h
    if(grade===2){
      const k=(length-r)/(length+r)
      const P=PI*(length+r)*(1+k*k/4+k**4/64)
      const m=2*PI*dist/P,phi=m+k*.5*sin(2*m)+k*k*.3125*sin(4*m)
      const d=y+.179*sin(row[3]*9+dist*.459)
      u=(length+d)*cos(phi);v=(r+d)*sin(phi)
      h=Math.atan2((r+d)*cos(phi),-(length+d)*sin(phi))
    }else{
      const full=2*(length+PI*r)
      const s=(dist%full+full)%full
      if(s<length){u=s;v=-r;h=0}
      else if(s<length+PI*r){h=(s-length)/r;u=length+r*sin(h);v=-r*cos(h)}
      else if(s<2*length+PI*r){u=2*length+PI*r-s;v=r;h=PI}
      else{h=PI+(s-2*length-PI*r)/r;u=r*sin(h);v=-r*cos(h)}
      if(y){
        const drift=y+.121*sin(2*PI*(row[3]+Math.round(full/12.5)*dist/full))
        u-=drift*sin(h);v+=drift*cos(h)
      }
    }
    x=ox+cos(b)*u-sin(b)*v
    y=oy+sin(b)*u+cos(b)*v
    heading=b+h+(row[9]<0?PI:0)
    z=base+(grade===1?pavement(x):0)
  }
  out[at]=x;out[at+1]=z;out[at+2]=-y;out[at+3]=heading-PI/2
}
// Each path is a ring of samples of the light arriving from the whole sphere.
// Match the metre clock used by pathPose, including a walker reversing direction.
// Interpolating on the CPU keeps both poses and the shadow passes identical.
export function incidentLight({members,paths,lighting,irradiance}) {
  const {routes,fixed,count}=lighting
  if(routes.length!==paths.length||!Number.isInteger(count)||count*24!==irradiance.length)
    throw Error('Incomplete street lighting')
  let slot=0
  for(const [start,n,period] of routes){
    if(start!==slot||!Number.isInteger(n)||n<2||!Number.isFinite(period)||period<=0)
      throw Error('Invalid street lighting path')
    slot+=n
  }
  if(slot!==fixed)throw Error('Missing street lighting')
  const seats=new Int32Array(members.length)
  for(let i=0;i<members.length;i++){
    const id=members[i][8]
    if(id<0)seats[i]=slot++*24
    else if(!routes[id])throw Error('Unknown street')
  }
  if(slot!==count)throw Error('Missing fixed lights')
  // Store a four-component dot product per colour channel per height.
  const c=new Float32Array(irradiance.length)
  for(let j=0;j<c.length;j+=12){
    for(let k=0;k<3;k++)for(let l=0;l<4;l++)
      c[j+k*4+l]=irradiance[j+l*3+k]
  }
  return function sample(i,t,target,at){
    const row=members[i],route=row[8]
    if(route<0){
      const a=seats[i]
      for(let j=0;j<24;j++)target[at+j]=c[a+j]
    }else{
      const [start,n,period]=routes[route]
      const d=(row[4]+row[9]*t)/period
      const x=(d-Math.floor(d))*n,k=Math.min(n-1,Math.floor(x))
      const a=(start+k)*24,b=(start+(k+1)%n)*24,u=x-k
      for(let j=0;j<24;j++)target[at+j]=c[a+j]+(c[b+j]-c[a+j])*u
    }
  }
}
export function production(people,buffer,U,g,planes,inside,v,e,motion) {
  const {models,members,paths}=people
  const sample=incidentLight(people)
  const stride=44,capacity=stride*members.length
  const scene=new Float32Array(capacity*3),meta=new Uint32Array(scene.buffer)
  const geometry=buffer('Clothing and skin',v,U.VERTEX)
  const index=buffer('Figures',e,U.INDEX)
  const samples=buffer('Measured gestures',motion,U.STORAGE)
  const instances=buffer('City life',scene.byteLength,U.STORAGE|U.COPY_DST)
  const passes=[0,1,2].map(()=>models.map(()=>new Int32Array(members.length)))
  const sizes=passes.map(()=>new Int32Array(models.length))
  const offsets=passes.map(()=>new Int32Array(models.length))
  const pose=new Float32Array(8*members.length)
  const isSeat=new Uint8Array(members.map(r=>+(r[11]==='Cavea')))
  function plan(t,previous,eye,sh,camera){
    const tests=[planes(sh[0]),planes(sh[1]),planes(camera)]
    const arena=(eye[0]-303.5)**2+(eye[2]+91.2)**2
    const hidden=arena>234**2||(eye[1]<21&&arena>78**2)
    for(const n of sizes)n.fill(0)
    for(let i=0;i<members.length;i++){
      if(isSeat[i]&&hidden)continue
      const row=members[i],a=i*8
      pathPose(row,t,paths,pose,a)
      const x=pose[a],y=pose[a+1]+.923,z=pose[a+2]
      const d2=(x-eye[0])**2+(y-eye[1])**2+(z-eye[2])**2
      if(d2>485**2)continue
      pathPose(row,previous,paths,pose,a+4)
      const ix=2*row[0]+(d2>38**2?1:0)
      for(let p=0;p<3;p++){
        if(p===1&&d2>254**2)continue
        if(!inside(tests[p],x,y,z,1.34))continue
        passes[p][ix][sizes[p][ix]++]=i
      }
    }
    let count=0
    for(let p=0;p<passes.length;p++)for(let k=0;k<models.length;k++){
      const n=sizes[p][k]
      if(!n)continue
      offsets[p][k]=count
      const [base,nv,,,start,samples,period]=models[k]
      const bucket=passes[p][k]
      for(let j=0;j<n;j++){
        const i=bucket[j],row=members[i],q=i*8,at=count++*stride
        for(let r=0;r<8;r++)scene[at+r]=pose[q+r]
        const dye=row[10]
        scene[at+8]=dye[0];scene[at+9]=dye[1];scene[at+10]=dye[2];scene[at+11]=row[1]
        meta[at+12]=base;meta[at+13]=nv;meta[at+14]=start;meta[at+15]=samples
        scene[at+16]=row[3]+t*row[2]/period
        scene[at+17]=row[3]+previous*row[2]/period
        if(p===2)sample(i,t,scene,at+20)
      }
    }
    if(count)g.write(instances,scene.subarray(0,count*stride))
  }
  function draw(p,pass,pipe,rig){
    pass.setPipeline(pipe);pass.setBindGroup(0,rig)
    pass.setVertexBuffer(0,geometry);pass.setIndexBuffer(index,'uint32')
    let count=0,faces=0
    for(let k=0;k<models.length;k++){
      const n=sizes[p][k]
      if(!n)continue
      const [v,,first,len]=models[k]
      pass.drawIndexed(len,n,first,v,offsets[p][k])
      count+=n;faces+=len*n
    }
    return [count,faces/3]
  }
  return {samples,instances,plan,draw}
}
