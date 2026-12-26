// Lamps of the far bank on the river. tideLight in thames.wgsl knows the
// lamps within 220 m of the water and lets go of them as the bird climbs, so
// from over the wharves the lit bank stood above black water. A rough river
// carries each lamp most of the way across in one long broken path. Its width
// and its breaks come from the same wave slopes as every other reflection.
const farLamps=array<vec4f,/* LAMPS */>(/* LAMP */);
fn farBank(p:vec3f,n:vec3f,v:vec3f,rough:f32,variance:vec2f,wind:vec2f)->vec3f{
  let nv=dot(v,n);
  if(nv<=.0){return vec3f(.0);}
  let held=1.-smoothstep(25.,42.,f.focus.y);
  let above=smoothstep(12.,34.,f.eye.y);
  var sum=.0;
  for(var i=0u;i</* LAMPS */u;i++){
    let u=farLamps[i].xyz-p;
    let d2=dot(u,u);
    if(d2>193600.){continue;}
    let l=u*inverseSqrt(d2);
    let bisect=l+v;
    let limit=dot(bisect.xz,bisect.xz);
    if(limit>=.18*bisect.y*bisect.y){continue;}
    let nl=dot(n,l);
    if(nl<=.0){continue;}
    let h=unit(bisect);
    let incidence=max(.028,dot(h,l));
    let axis=l.xz*inverseSqrt(max(.000001,dot(l.xz,l.xz)));
    let tilt=h.xz-h.y*n.xz/max(.25,n.y);
    let delta=vec2f(dot(tilt,axis),dot(tilt,crossing(axis)));
    let disc=.0004/(d2+1.);
    let width=mix(variance.yx,variance,square(dot(axis,wind)))+vec2f(disc,disc/square(incidence))+(.000041+.432*square(square(rough)));
    let q=dot(delta*delta,1./width);
    if(q>40.){continue;}
    let density=(.905*exp(-.5*q)+.01484*exp(-.078125*q))/(TAU*sqrt(width.x*width.y));
    let d=sqrt(d2);
    var share=1.;
    if(i</* TABLE */u){
      share=1.-held*(1.-smoothstep(141.,220.,d))*(1.-smoothstep(231.,282.,length(farLamps[i].xyz-f.focus.xyz)));
    }
    let smith=smoothstep(.0,.058,nl)*smoothstep(.0,.049,nv);
    let spec=density*waterReflectance(incidence)*smith/max(.216,4.*nv);
    let open=(1.-smoothstep(.10,.18,limit/square(bisect.y)))*(1.-smoothstep(330.,440.,d));
    let light=spec*farLamps[i].w*open*share*exp(-.0025*d)/(d2+40.);
    // Some burn low, some stand half behind a crane or a moored barge.
    let trim=.42+.95*hash(farLamps[i].xz*.37);
    sum+=trim*light/(1.+.35*light);
  }
  // Against a sky as bright as this one the film would lose these paths
  // before mid river. The eye keeps them, and so does a night exposure.
  let path=sum*mix(2.2,4.6,above);
  return vec3f(1.,.455,.140)*(path/(1.+3.2*path));
}
