// Put only like bytes beside one another. The interleaved 40-byte Eagle
// vertices are unchanged after decoding. This is deliberately reversible for
// every bit pattern, including repeated UVs, negative zero and very thin trim.
// A page has rows of fixed-size records, then an optional uint32 index stream.
function page(input,fields,rows,mode,reverse){
  if(!(input instanceof Uint8Array)||input.byteOffset%4||input.byteLength%4)throw Error('Unaligned Eagle page')
  const out=new Uint8Array(input.length)
  const data=reverse?out:input,packed=reverse?input:out
  const words=new Uint32Array(data.buffer,data.byteOffset,data.length/4)
  const prefix=fields*rows
  if(!Number.isInteger(fields)||fields<1||fields>8192||!Number.isInteger(rows)||rows<1||prefix>words.length||![0,1,2].includes(mode))throw Error('Invalid Eagle page dimensions')
  let offset=0
  for(let j=0;j<=fields;j++){
    const index=j===fields
    const n=index?words.length-prefix:rows,base=index?prefix:j,step=index?1:fields,predictor=index?2:mode
    let last=0
    if(reverse){
      for(let k=0;k<n;k++){
        const b=offset+k
        const d=packed[b]|packed[b+n]<<8|packed[b+n*2]<<16|packed[b+n*3]<<24
        last=predictor===0?d:predictor===1?(last^d):(last+d)|0
        words[base+k*step]=last
      }
    }else{
      for(let k=0;k<n;k++){
        const v=words[base+k*step],b=offset+k
        const d=predictor===0?v:predictor===1?v^last:v-last
        last=v
        packed[b]=d;packed[b+n]=d>>>8;packed[b+n*2]=d>>>16;packed[b+n*3]=d>>>24
      }
    }
    offset+=n*4
  }
  return out
}
export const encodeColumns=(input,fields,rows,mode=1)=>page(input,fields,rows,mode,false)
export const decodeColumns=(input,fields,rows,mode=1)=>page(input,fields,rows,mode,true)
