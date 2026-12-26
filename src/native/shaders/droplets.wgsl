fn cloudPhase(mu:f32,g:f32)->f32{
  return (.25/PI)*(1.-g*g)/pow(1.+g*g-2.*g*mu,1.5);
}

// The angular width increases as droplets scatter the beam several
// times. Keep the diffuse return in shadow distinct from the narrow
// forward lobe. Use the same incident light on a roof as in its sky.
fn dropletPhase(mu:f32)->vec2f{
  let halo=.189*cloudPhase(mu,.618)+.752*cloudPhase(mu,.831)+.059*cloudPhase(mu,-.29);
  let second=.621*cloudPhase(mu,.54)+.379*cloudPhase(mu,-.104);
  return vec2f(halo,second);
}
fn rainSource(optical:vec4f,phase:vec2f,powder:f32,day:bool,sun:vec3f,detail:f32,below:f32)->vec3f{
  let T=optical.y;
  let beam=T*T*mix(.479,1.,T);
  let sky=optical.w;
  let rim=optical.z;
  let crown=sky*sky;
  // Lateral diffusion from bright inclines, then a much weaker
  // isotropic lobe from the interior of the bank.
  let single=phase.x*beam;
  let second=phase.y*(.424*T+.144*beam+.056*rim*rim);
  let fill=.0213*rim*rim+.0111*T*rim+.0107*crown;
  let bounced=(second+fill)*select(.8,1.06,day);
  let diffuse=select(vec3f(.289,.441,.819),vec3f(.221,.431,.924),day);
  let ambient=diffuse*((.098+.384*sky+.21*crown)*(.61+.73*detail));
  let ground=select(vec3f(.11,.092,.106),vec3f(.203,.194,.218),day);
  let lifted=ambient+ground*(.19+.163*below);
  return lifted+sun*(powder*(single*(.733+.56*detail)+bounced));
}
// March in coordinates of the measured condensate field, in metres.
// Return composed in-scatter and opacity. The air behind it, high ice
// and the solar disc are composited separately at the observing station.
fn deckLight(d:vec3f,eye:vec3f,solarAxis:vec3f,sun:vec3f,first:vec2f,
             facing:f32,time:f32,seed:f32)->vec4f{
  let h=d.y;
  let start=STORM_BASE-eye.y;
  let distanceToDeck=max(0.,start)/max(.018,h);
  if(h<.052||start<.1||distanceToDeck>5900.){return vec4f(0.);}
  let mu=clamp(dot(d,solarAxis),-1.,1.);
  let day=solarAxis.y>.6;
  let phase=dropletPhase(mu);
  let silver=.643*cloudPhase(mu,.637)+.281*cloudPhase(mu,.862)+.076*cloudPhase(mu,-.214);
  let fringe=pow(saturate(mu),19.);
  let steps=u32(ceil((23.+38.*(1.-smoothstep(.108,.59,h))+.391/h)*(.383+.763*facing)));
  let interval=STORM_DEPTH/(h*f32(steps));
  let delta=vec3f(d.xz*interval/STORM_SPAN,1./f32(steps));
  // Stratify the ray without locking the sample planes to the
  // camera's elevation. Longitude and elevation index a stable cone.
  let advect=vec3f(-.000831,.00211,-.002431)*time;
  var jitter=seed;
  var q=vec3f(first,0.)+delta*(.184+.632*jitter);
  var light=vec3f(0.);
  var remaining=1.;
  for(var i=0u;i<steps;i++){
    let medium=textureSampleLevel(cumulus,parcel,q,0.);
    jitter=fract(jitter+.7548777);
    if(medium.x>.009){
      // Erode the fringe at a different scale from the source column.
      // Sink the dark entrained air and entrain smaller bright wisps
      // into the advancing edge. Preserve the broad projected density.
      let swirl=textureSampleLevel(eddy,parcel,q*vec3f(14.,14.,1.75)+advect,0.);
      let small=textureSampleLevel(eddy,parcel,q*vec3f(43.,43.,5.375)
                         +vec3f(swirl.ba*.068,swirl.x*.041)+advect*2.23,0.);
      let shape=dot(swirl.xy,vec2f(.493,.241))+dot(small.xy,vec2f(.186,.08));
      let edgeWeight=1.-smoothstep(.217,.636,medium.x);
      let density=max(.0,medium.x-.037+(shape-.472)*(.263+.387*edgeWeight));
      let extinction=.0811*density;
      let screen=1.-exp(-11.71*density);
      let powder=.288+.712*screen;
      let slab=exp(-extinction*interval);
      var incident:vec3f;
      if(lagoonDrops){
        let ambient=select(vec3f(.313,.492,.834),vec3f(.211,.404,.838),day);
        let ground=select(vec3f(.116,.107,.117),vec3f(.152,.159,.186),day);
        let optical=medium.y;
        let through=optical*optical*mix(select(.68,.377,day),1.,optical);
        let cloudDepth=medium.w;
        let beam=powder*silver*through*(.654+.883*shape);
        // Lateral in-scattering carries light into the scalloped edges
        // of a deep cumulus, where direct transmission is already small.
        let fill=powder*(.049*through+.014*optical+.009*cloudDepth+.037*medium.z);
        let scatter=(.061+.629*cloudDepth)*(.493+.949*swirl.g);
        let lifted=ambient*scatter+ground*(.077+.174*(1.-q.z));
        let rim=fringe*optical*edgeWeight*.094*(.632+.917*small.x);
        incident=lifted+sun*(beam+rim+fill*select(.664,1.039,day));
      }else{
        let corona=fringe*medium.y*edgeWeight*.072*(.733+.611*small.x);
        incident=rainSource(medium,phase,powder,day,sun,shape,1.-q.z)+sun*corona;
      }
      light+=incident*(remaining*(1.-slab));
      remaining*=slab;
      if(remaining<.009){break;}
    }
    q+=delta*(.872+.256*jitter);
  }
  let gap=1.-remaining;
  // The eye already integrates extinction up to the base. Include
  // the residual above that depth inside the broken layer only.
  let column=1.-exp(-distanceToDeck*select(.000058,.000021,day));
  let horizon=select(
    select(vec3f(.601,.683,.843),vec3f(.507,.773,1.181),day),
    select(vec3f(.724,.785,.898),vec3f(.717,.963,1.272),day),lagoonDrops);
  let air=horizon+sun*min(.22,cloudPhase(mu,.73)*.113);
  let airLight=mix(light,gap*air,column);
  let blend=select(1.,.366,day)*smoothstep(.074,.164,h)*(1.-smoothstep(167.,STORM_BASE,eye.y));
  return vec4f(airLight*blend,blend*gap);
}
