// The lead and timber are in the opaque pass. The very slight ripples
// belong to the glass, so they travel with the building during a bank.
fn rioTransmission(v:RioPoint)->vec4f{
  let q=v.p-vec3f(-914.927,0.,254.785);
  let toEye=f.eye.xyz-v.p;
  let view=normalize(toEye);
  let r=q.xz+q.y*vec2f(.341,.927);
  let g=vec2f(noise(r*21.53),noise(r.yx*17.73))-.5;
  let norm=normalize(v.n+vec3f(g.x,g.y,-g.x)*.069);
  let ray=reflect(-view,norm);
  let edge=pow(1.-saturate(abs(dot(view,norm))),5.);
  let sky=smoothstep(-.164,.688,ray.y);
  let sun=pow(saturate(dot(ray,rioKey)),201.);
  let salt=noise(r*8.917);
  let reflection=mix(vec3f(.018,.022,.02),vec3f(.237,.286,.304),sky);
  let tint=vec3f(.033,.061,.039)*(.44+.79*salt);
  let sheen=mix(tint,reflection,.319+.66*edge)+vec3f(1.,.838,.57)*2.17*sun;
  let body=.129+salt*.058+edge*.523+.163*sun;
  return vec4f(aerial(sheen,-view,length(toEye),.5*(v.p.y+f.eye.y)),body);
}
@fragment fn rioCrystal(v:RioPoint)->@location(0) vec4f{
  return rioTransmission(v);
}
@fragment fn rioCrystalMirror(v:RioPoint)->@location(0) vec4f{
  if((v.p.y+.022)*select(1.,-1.,f.focus.y<-.014)<0.){discard;}
  return rioTransmission(v);
}
