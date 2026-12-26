import test from 'node:test'
import assert from 'node:assert/strict'
import {integrateInterface,furnaceSize} from '../src/native/furnace.js'

// Integrate over the incoming hemisphere, independently of the renderer's
// visible-normal sampler. A uniform environment has radiance one everywhere.
function hemisphere(view,rough,f0){
  const {PI,sqrt,cos}=Math
  const zSteps=320,azSteps=512
  const x=sqrt(1-view*view),a=rough**4
  const root=t=>sqrt(a+(1-a)*t*t)
  const phases=Array.from({length:azSteps},(_,i)=>cos(2*PI*(i+.5)/azSteps))
  let energy=0
  for(let j=0;j<zSteps;j++){
    const z=(j+.5)/zSteps
    const l=sqrt(1-z*z)
    const weight=.5*z/(z*root(view)+view*root(z))
    for(const u of phases){
      const vl=x*l*u+z*view
      const vh=sqrt((1+vl)/2),nh=(view+z)/(2*vh)
      const distribution=a/(PI*(nh*nh*(a-1)+1)**2)
      energy+=weight*distribution*(f0+(1-f0)*(1-vh)**5)
    }
  }
  return energy*2*PI/(zSteps*azSteps)
}

test('the lighting grid preserves lamp data and conserves reflected energy',()=>{
  const grid=new Float32Array(4*furnaceSize**2).fill(-1)
  integrateInterface(grid)
  for(let i=0;i<grid.length;i+=4){
    assert.equal(grid[i],-1)
    assert.equal(grid[i+1],-1)
    const gain=grid[i+2],bias=grid[i+3]
    assert.ok(gain>=0&&bias>=0&&gain+bias<=1.000001)
  }
  assert.throws(()=>integrateInterface(grid.subarray(0,-1)),/too small/)
})

test('grazing reflections on paving and bronze agree with a uniform sky',()=>{
  const n=furnaceSize,grid=new Float32Array(4*n*n)
  integrateInterface(grid)
  for(const [x,y,f0] of [[8,21,.037],[13,17,.037],[20,23,.04],[31,26,.75],[24,16,.52]]){
    const i=(x+y*n)*4
    const exact=hemisphere((x/(n-1))**2,y/(n-1),f0)
    const lookup=grid[i+2]*f0+grid[i+3]
    assert.ok(Math.abs(exact-lookup)<.003,`hemisphere ${exact}, grid ${lookup}`)
  }
})
