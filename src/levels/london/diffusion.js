// Sigma in the reduced images of the four bands of the Cycles print.
// Sampling a pair of texels at its centre of mass gives the same sum as
// the two discrete taps, apart from the sampler's fractional precision.
export const widths=[1.6,2.37,3.15,5.1]
export function gaussianBand(sigma,dx,dy){
  const v=new Float32Array(4*(1+32))
  const pairs=Math.min(32,Math.ceil(2*sigma))
  const tap=i=>Math.exp(-.5*(i/sigma)**2)
  let sum=1
  for(let i=1;i<=pairs;i++){
    const at=2*i-1
    const a=tap(at),b=tap(at+1)
    const q=a+b
    const offset=at+b/q
    v.set([dx*offset,dy*offset,q],4*i)
    sum+=2*q
  }
  v.set([1/sum,pairs])
  for(let i=1;i<=pairs;i++)v[4*i+2]/=sum
  return v
}
export function lensBands(gpu,image,pipeline,sampler){
  const {flux}=image
  const layout=pipeline.getBindGroupLayout(0)
  const aux=image.spread=gpu.tex('Lens pass',flux.width,flux.height,flux.format,0,1,widths.length)
  const view=(t,i)=>t.createView({baseMipLevel:i,mipLevelCount:1})
  const out=[]
  for(const [i,s] of widths.entries()){
    const sigma=Math.max(.521,s*gpu.canvas.height/1080)
    const horizontal=gaussianBand(sigma,1/(flux.width>>i),0)
    const vertical=gaussianBand(sigma,0,1/(flux.height>>i))
    for(const [a,b,taps] of [[flux,aux,horizontal],[aux,flux,vertical]]){
      const key='Lens band '+out.length
      const u=image[key]=gpu.buffer(key,taps,GPUBufferUsage.UNIFORM)
      out.push({view:view(b,i),bind:gpu.group(key,layout,[view(a,i),sampler,u])})
    }
  }
  return out
}
