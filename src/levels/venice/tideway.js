// Small craft passing under other surveyed London Bridge locks. These
// shorter reaches sit beside the long Queenhithe–Pool circuit. No ship
// is teleported into the line of the player or re-phased by a camera cut.
const {PI,sin,cos,max,min,hypot}=Math
function workLane(P,west,east,north,south,speed,count,reverse=false){
  const mark=i=>P.portals.find(q=>q[0]==='lock'+i)[3]
  const a=mark(north),b=mark(south)
  const radius=(b-a)/2,mid=(a+b)/2
  const pts=[]
  for(let j=0;j<=46;j++){
    const k=PI*j/46
    pts.push([west-radius*sin(k),mid+radius*cos(k)])
  }
  for(let a0=west+9;a0<east-3;a0+=9)pts.push([a0,a])
  for(let j=0;j<=46;j++){
    const k=PI*j/46
    pts.push([east+radius*sin(k),mid-radius*cos(k)])
  }
  for(let a0=east-9;a0>west+3;a0-=9)pts.push([a0,b])
  pts.push(pts[0])
  if(reverse)pts.reverse()
  return ['Locks '+south+' and '+north,speed,count,false,pts]
}
export function riverWork(plan){
  if(plan.id!=='london'||plan.harbour.lanes.some(r=>r[0]==='Locks 8 and 10'))return
  const h=plan.harbour
  h.lanes.push(workLane(plan,-193,137,10,8,2.235,24),
               workLane(plan,-172,164,5,3,2.46,22,true),
               workLane(plan,-163,99,16,14,2.119,18))
  if(plan.quays?.lanes)h.lanes.push(...plan.quays.lanes)
}
export function morningRush(P){
  if(P.id!=='london'||P.rush)return
  P.rush=true
  let total=0
  for(const row of P.walks){
    const [x,z,u,v,r,n,bridge]=row
    const a=(x+u)*.5,b=(z+v)*.5,D=hypot(u-x,v-z)
    // These lanes have already passed polygon and bank clearance tests.
    // Bridge decks use a different walking height so side streets cannot
    // be added by doubling up an approach segment over the river.
    const river=Math.abs(a)<615&&Math.abs(b)<283
    const east=a>338&&a<524&&b> -1139&&b< -987
    const playhouse=hypot(a+945,b+1580)<92
    const city=hypot(a+487,b+494)<166
    const factor=bridge?.367:east?.317:river?.192:playhouse?.191:city?.165:0
    if(!factor||D<4.9||r<.472)continue
    const count=max(n,min(Math.round(D*factor),Math.floor(D*.431)))
    row[5]=count
    total+=count-n
  }
  P.extraWalkers=total
}
// Older compiled room packs omitted the local z coordinate of several
// chimney outlets. Recover only the sources whose corresponding solid
// is known. The main builder now exports these positions directly.
export function restoreVents(plan){
  if(plan.id!=='london')return
  const missing=plan.fires.filter(row=>row[0]===null||row[2]===null)
  if(!missing.length)return
  const owners=new Map()
  for(const b of plan.blocks)if(b[8]&&!owners.has(b[8]))owners.set(b[8],b)
  if(missing.length!==plan.rooms.length)return
  for(const [i,r] of plan.rooms.entries()){
    const base=owners.get(r.id)
    if(!base||hypot(base[0]-r.x,base[2]-r.z)>.04)continue
    const u=-r.width*.278,v=base[5]*.27
    missing[i][0]=r.x+u*cos(r.face)+v*sin(r.face)
    missing[i][2]=r.z-u*sin(r.face)+v*cos(r.face)
  }
}
export function hearths(P,stacks){
  restoreVents(P)
  const london=P.id==='london',out=[]
  for(const [i,row]of P.fires.entries()){
    const [x,y,z,k,rate=1]=row
    if(![x,y,z,k,rate].every(Number.isFinite))throw Error('Unplaced chimney '+i)
    const central=london&&Math.abs(x)<293&&Math.abs(z)<335
    const a=(i+1)*2.3999632
    const lit=central?i%4!==1:i%Math.ceil(P.fires.length/1700)===0
    if(!lit)continue
    const strength=london?min(.872,max(.295,k*(.612+.184*sin(a+.87))*(.83+.17*rate))):min(.68,k*.463)
    out.push([x,y+.031,z,strength,'vent',.196*cos(a),.173*sin(a)])
  }
  if(P.id==='venice'){
    for(const [x,y,z,k] of stacks)out.push([x,y,z,k,'vent',-.129,.063])
  }
  return out
}
