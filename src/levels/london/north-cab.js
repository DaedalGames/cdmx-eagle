// Present the working side to the island platform. The driver, levers,
// fireman and fire irons move as complete assemblies. Wheel phasing,
// fire-door centre, tank, numbers and cab exterior stay as surveyed.
export const footplateFit={
  reach:[.567,0,.112],trim:[-.425,.07892,.09619],
  lower:[-2.17,1.34,-.91],upper:[-1.84,2.46,.91],gear:[13,40,42],teak:41
}

export function islandCrew(entry,blob){
  if(entry.rig!==45||entry.lod>1)return
  const {nv,ne}=entry
  const p=new Float32Array(blob,0,nv*10),n=new Int8Array(blob,0,nv*40)
  const tag=new Int16Array(blob,0,nv*20)
  const faces=new Uint32Array(blob,40*nv,ne)
  const {lower,upper,gear,reach,trim,teak}=footplateFit
  const turned=new Uint8Array(nv)
  let count=0
  for(let i=0;i<nv;i++){
    const m=tag[i*20+14],j=i*10
    const x=p[j],y=p[j+1],z=p[j+2]
    const crew=m>=500
    const part=m===teak||gear.includes(m)&&x>=lower[0]&&x<upper[0]&&
      y>=lower[1]&&y<upper[1]&&z>lower[2]&&z<upper[2]
    if(!crew&&!part)continue
    turned[i]=1
    count++
    p[j+2]=-z
    n[40*i+14]=Math.min(127,-n[40*i+14])
    // Clear the solid bunker behind the moving fireman. Shorten the
    // poker along its axis to leave it just shy of the copper pipes.
    if((crew||m===teak)&&z<0.){
      const tip=m===teak&&x> -2.1
      for(let k=0;k<3;k++)p[j+k]+=reach[k]+(tip?trim[k]:0)
    }
  }
  if(count!==[7522,1494][entry.lod])throw Error('Changed footplate assembly')
  for(let k=0;k<faces.length;k+=3){
    const a=faces[k],b=faces[k+1],c=faces[k+2]
    if(turned[a]!==turned[b]||turned[a]!==turned[c])throw Error('Incomplete regulator')
    if(turned[a]){faces[k+1]=c;faces[k+2]=b}
  }
}
