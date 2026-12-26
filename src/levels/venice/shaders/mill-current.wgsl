// Advect two overlapping short exposures through the local velocity field.
// The reset of each is hidden by the peak of the other. A curl-dependent
// deflection pulls the borders into strands in the lee of the starlings.
fn grindEbb(q:vec2f,drift:vec2f,phase:f32,eddy:f32,detail:f32)->vec3f{
  let age=(phase-.5)*.895;
  let at=q-age*drift;
  let normal=vec2f(-drift.y,drift.x);
  let local=at+.084*age*age*eddy*normal;
  let tangle=noise(local*vec2f(2.11,3.94));
  let split=noise(local.yx*vec2f(7.26,3.32)+.735*tangle);
  let p=local+.137*vec2f(split,tangle);
  let rip=textureSampleLevel(lakeWind,lakeSampler,p*vec2f(.319,.639),0.);
  let skin=textureSampleLevel(lakeWind,lakeSampler,p.yx*vec2f(1.817,.846),0.);
  let crest=.484*tangle+.326*split+.19*noise(p*vec2f(12.11,19.8));
  return vec3f(2.04*rip.xy+1.63*skin.yx*detail,crest);
}
fn raceFacet(wind:vec4f,q:vec2f,d:f32,dx:vec2f,dy:vec2f)->vec4f{
  let wave=pierWave(q,d);
  let base=vec4f(wave.xyz+wind.xyz,wind.w);
  if(d>79.||wave.w<.001){return base;}
  let drift=(pierTile(q,0.)*255.-128.)/vec2f(31.,62.);
  let flow=pierTile(q,3.);
  let spin=(flow.x*255.-128.)/23.;
  let amount=flow.y;
  let footprint=sqrt(max(dot(dx,dx),dot(dy,dy)));
  let far=1.-smoothstep(.037,.195,footprint);
  let close=1.-smoothstep(.005,.072,footprint);
  let phase=f.eye.w/.895;
  let a=fract(phase);
  let b=fract(phase+.5);
  let w=smoothstep(0.,1.,1.-abs(2.*a-1.));
  let swash=mix(grindEbb(q+4.22,drift,b,spin,close),grindEbb(q,drift,a,spin,close),w);
  let froth=wave.w*mix(.611,.064+1.163*smoothstep(.368,.72,swash.z+.117*wave.w),far);
  let boil=swash.xy*(.587*wave.w+.773*amount)*(.22+.78*far)*smoothstep(.001,.058,wave.w);
  return vec4f(base.xy+boil,base.z,base.w+(1.-base.w)*saturate(froth));
}
