// night-steam. Mist for the wet Christmas night: broken banks low on the Thames and thinner cold air lying along the
// streets. It enters the existing coarse air grid as density only, so it takes the same sky, gaslight and shadow as the
// rest of the air. Banks are tens of metres long, drifting with the wind and leave open water between them.
// URL &haze=0 removes it. The level is the third number packed in booking.w, see squall.wgsl.
fn mistLevel()->f32{let n=floor(f.booking.w*.015625);return .25*(n-8.*floor(n*.125));}
fn nightMist(p:vec3f,away:f32)->f32{
  let level=mistLevel();
  if(level<=0.||p.y>17.||away>820.){return 0.;}
  let flow=p-vec3f(1.93,.0,1.24)*f.eye.w;
  let broad=textureSampleLevel(mixing,windFilter,flow*vec3f(.00046,.00170,.00046),0.);
  let curl=textureSampleLevel(mixing,windFilter,flow*vec3f(.0021,.0052,.0021)+.034*broad.yzw-vec3f(0.,.0011*f.eye.w,0.),0.);
  let bank=smoothstep(.41,.66,.60*broad.x+.40*curl.x);
  let water=district(p.xz,1.+smoothstep(80.,400.,away)).r;
  let top=1.5+4.6*broad.y+1.7*curl.y;
  let river=water*exp(-square(max(0.,p.y-.2)/top))*(.16+1.42*bank);
  let street=(1.-water)*exp(-max(0.,p.y-5.)*.29)*(.10+.90*bank);
  return level*(.0034*river+.00115*street)*(1.-smoothstep(560.,820.,away));
}

// The wards between the cathedral and the river. Hearth smoke hangs where the
// surveyed pots leave it, and damp air lies in the streets. Both are seen by
// the light of those streets, so a lit road stands up through the roofs and
// the courts beside it stay dark. The field is steady. Its lumps drift.
struct WardAir {
  smoke:f32,
  mist:f32,
  light:vec3f,
  measured:f32,
  gasFraction:f32,
}
// The same angular integral serves both layers. Mean incident
// radiance and its first moment are packed against the same scale.
// Apply the phase law for the type of particle actually present.
fn litParticles(c:vec4f,scale:f32,ray:vec3f,damp:f32,soot:f32)->f32{
  let power=scale*square(c.a)/max(.01,1.-square(c.a));
  let moment=(c.rgb-.5)/(.494*max(.012,c.a));
  let lengthM=length(moment);
  let focus=min(1.,lengthM);
  let mu=clamp(dot(moment,ray)/max(.001,lengthM),-1.,1.);
  let returns=soot*scattering(mu,.38*focus)+damp*scattering(mu,.61*focus);
  let onward=soot*scattering(mu,.1444*focus)+damp*scattering(mu,.3721*focus);
  return (returns+.36*onward)*power/dot(hazeGas,luminance);
}
fn lightAboveTown(p:vec3f,ray:vec3f)->vec3f{
  let q=(p-highStreetOrigin)/highStreetStep;
  let edge=min(q.xz,wardSize.xz-q.xz);
  let hold=smoothstep(.05,2.65,min(edge.x,edge.y));
  if(hold<=.0){return vec3f(.0);}
  let seam=wardSize.y-1.;
  let upper=select(.0,1.,q.y>seam+.5);
  let at=q-vec3f(.0,upper*seam,.0);
  let uv=clamp(at,vec3f(.5),wardSize-.5)/wardSize;
  let c=textureSampleLevel(streetFallMap,windFilter,streetAtlas(uv,1.+upper),2.);
  return hazeGas*(hold*litParticles(c,highStreetScale,ray,.945,.0));
}
fn wardAir(p:vec3f,ray:vec3f,step:f32,away:f32,drifting:f32,localGain:f32,
  phase:f32,saved:ptr<function,vec2f>)->WardAir{
  let level=mistLevel();
  if(level<=0.||p.y>70.||p.y<1.||away>940.){return WardAir();}
  let q=p.xz-vec2f(-25.05,-421.1);
  let along=dot(q,vec2f(.430,.903));
  let breadth=abs(dot(q,vec2f(-.903,.430)));
  if(along< -80.||along>414.||breadth>470.){return WardAir();}
  let area=smoothstep(-80.,42.,along)*(1.-smoothstep(330.,414.,along))*(1.-smoothstep(232.,470.,breadth))*
    (1.-smoothstep(660.,940.,away))*level;
  // The wind off the water keeps smoke from the last row of warehouses.
  let hearths=1.-smoothstep(206.,350.,along);
  if(area<=0.){return WardAir();}
  let movement=depositedExtent(p,along)*smoothstep(4.,12.,p.y)*(1.-smoothstep(61.,70.,p.y))*
    (1.-smoothstep(156.,304.,away))*select(.0,1.,textureDimensions(coalAge).x>1u);
  // The same integral now owns the flue gas before and after mixing.
  // A distant depth slice can be wider than the street below it.
  var plume=.0;
  if(movement>.0){
    plume=flueIntegral(ray,f.eye.xyz,phase,f.eye.w,away-.5*step,step,saved);
  }
  let n=clamp(u32(ceil(step/9.)),1u,3u);
  let atCell=(p-wardOrigin)/wardStep;
  let edge=min(atCell,wardSize-atCell);
  let inside=smoothstep(-.28,.78,edge.y)*smoothstep(.10,3.40,min(edge.x,edge.z));
  var smoke=0.;var mist=0.;var gasLight=0.;var panes=0.;
  for(var i=0u;i<n;i++){
    let at=p+ray*(step*((f32(i)+.5)/f32(n)-.5));
    let cell=gasfall(at,streetFallMap,windFilter);
    let s=mix(mix(.20*hearths,.44,inside)*cell.smoke*drifting,plume,movement);
    let m=.0026*exp(-max(0.,at.y-7.)*.105)*(.55+.45*drifting);
    // Close to a flame its own halo is drawn from the lamp, see gasMist.
    let gas=cell.gas/(1.+.42*cell.gas);
    let turn=scattering(-cell.rise*ray.y,.42);
    smoke+=s;mist+=m;
    gasLight+=(s+m)*(gas*turn);
    panes+=(s+m)*cell.window;
  }
  let k=1./f32(n);
  gasLight*=localGain*k;
  if(inside>0.){
    // The incident field includes lamps over a kilometre away. Its
    // first moment retains azimuth as well as elevation. The angular
    // convolution of two HG lobes multiplies their asymmetries.
    let address=clamp(atCell,vec3f(.5),wardSize-.5)/wardSize;
    let c=textureSampleLevel(streetFallMap,windFilter,streetAtlas(address,0.),2.);
    let damp=.945*(.00062+k*mist);
    let soot=.78*k*smoke;
    let energy=litParticles(c,wardScale,ray,damp,soot);
    gasLight=mix(gasLight,energy,inside);
  }
  let light=hazeGas*gasLight+paneColour*(localGain*k*panes*.07958);
  let measured=movement*min(1.,area)*smoothstep(44.,108.,along);
  return WardAir(area*smoke*k,area*mist*k,area*light,measured,area*inside);
}
// The wet winter air over the wharves in the Cycles study at 2153: three thousandths a metre at the quay, falling away
// over seventeen metres of height, in lumps the size of a warehouse. It parts one row of roofs from the next.
fn wharfAir(p:vec3f,away:f32,here:f32)->f32{
  let level=mistLevel();
  if(here*level<=0.||p.y>96.||away>700.){return 0.;}
  let flow=p-vec3f(.87,.05,.56)*f.eye.w;
  let far=smoothstep(110.,420.,away);
  let broad=textureSampleLevel(mixing,windFilter,flow*vec3f(.00118,.0026,.00118),0.);
  let lump=textureSampleLevel(mixing,windFilter,flow*vec3f(.0041,.0066,.0041)+.05*broad.yzw,0.).x;
  let body=mix(.62*broad.x+.38*lump,broad.x,far);
  let bank=.26+1.55*smoothstep(.30,.70,body);
  return here*min(1.,level)*(.00143*exp(-max(0.,p.y-5.)/12.7)*bank+.000171*exp(-max(0.,p.y-20.)/42.))*(1.-smoothstep(540.,700.,away));
}
// Wet air down the length of Southwark Bridge and its approach. Two rows of lamps light it from inside, so the far end of the
// road goes off into its own glow. Levels from the Cycles study at 3540: x is the density, y how much of the lamps it holds.
fn bridgeAir(p:vec3f,away:f32,here:f32)->vec2f{
  let level=mistLevel();
  if(here*level<=0.||p.y>74.||away>520.){return vec2f(0.);}
  let q=p.xz-vec2f(335.,-71.);
  let along=dot(q,vec2f(-.3202,.9474));let aside=dot(q,vec2f(.9474,.3202));
  let road=smoothstep(-70.,-20.,along)*(1.-smoothstep(300.,350.,along));
  if(road<=0.){return vec2f(0.);}
  let flow=p-vec3f(1.12,.0,.72)*f.eye.w;
  let lump=textureSampleLevel(mixing,windFilter,flow*vec3f(.0046,.0083,.0046)+vec3f(.17,.0,.41),0.).x;
  let bank=.42+1.16*smoothstep(.32,.68,lump);
  let h=max(0.,p.y-9.-5.*smoothstep(20.,130.,along));
  // Out over the water the wind keeps it thin. From there the river stays dark and the lamps keep small halos.
  let open=1.-.66*smoothstep(-26.,8.,f.focus.z);
  let body=here*open*min(1.,level)*road*bank*(1.-smoothstep(430.,520.,away));
  let held=exp(-square(aside/21.))*exp(-square(h/12.))*smoothstep(24.,150.,away);
  return vec2f(body*(.0033*exp(-square(aside/46.))*exp(-h/10.)+.0005*exp(-h/40.)),held);
}
// Vapour off the dock at Bull Wharf. It lies on the water in torn rolls a few metres long, stands taller where two of them
// meet and thins to nothing between them. A little of it spills over the coping and along the lane.
fn dockMist(p:vec3f,away:f32)->f32{
  let level=mistLevel();
  if(level<=0.||p.y>12.||away>190.){return 0.;}
  let place=quayNear(p);
  if(place<=0.){return 0.;}
  let now=f.eye.w;
  let flow=p-vec3f(1.12,.0,.72)*now;
  let broad=textureSampleLevel(mixing,windFilter,flow*vec3f(.0061,.0170,.0061)+vec3f(.31,.0,.17),0.);
  let curl=textureSampleLevel(mixing,windFilter,flow*vec3f(.0227,.0490,.0227)+.11*broad.yzw-vec3f(0.,.0071*now,0.),0.);
  let roll=smoothstep(.47,.61,.52*broad.x+.48*curl.x);
  let water=district(p.xz,1.).r;
  let h=max(0.,p.y-mix(3.9,.1,water));
  let top=.7+3.1*smoothstep(.36,.66,broad.y)+.9*curl.y;
  return level*.027*place*mix(.34,1.,water)*exp(-square(h/top))*(.04+1.1*roll)*(1.-smoothstep(120.,190.,away));
}

// Engine smoke and rain steam over the running lines at Cannon Street. It rolls out of the shed, spreads under the signal
// cabin and thins on the open bridge, so the rails nearest the eye stay sharp.
fn lineSmoke(p:vec3f,away:f32)->f32{
  let level=mistLevel()*beforeCabin();
  if(level<=0.||p.y<11.5||p.y>39.||away>300.){return 0.;}
  let at=lineAddress(p);
  if(at.x<2.||at.x>118.||abs(at.y+2.)>39.){return 0.;}
  let place=smoothstep(2.,48.,at.x)*(1.-smoothstep(98.,118.,at.x))*(1.-smoothstep(23.,39.,abs(at.y+2.)));
  let now=f.eye.w;
  // Out of the shed towards the river, then away with the wind.
  let flow=vec3f(at.x+2.3*now,p.y-.55*now,at.y+.7*now);
  let broad=textureSampleLevel(mixing,windFilter,flow*vec3f(.0031,.0083,.0046)+vec3f(.17,.0,.43),0.);
  let curl=textureSampleLevel(mixing,windFilter,flow*vec3f(.0123,.0231,.0157)+.09*broad.yzw,0.);
  let roll=smoothstep(.43,.64,.55*broad.x+.45*curl.x);
  let crest=21.+13.*broad.y+5.*(curl.y-.5);
  let rise=1.-smoothstep(crest-9.,crest+3.,p.y);
  return level*.0135*place*rise*(.05+1.15*roll)*(1.-smoothstep(230.,300.,away));
}
// Vapour lying on the river, seen across the roofs. It is what the gas of the
// bridge and the far bank has to shine on. Down on the water the wharf and dock
// air take over, so it is gone before the eye leaves the last warehouse.
fn overRoofs()->f32{
  let eye=dot(f.eye.xz-vec2f(-25.05,-421.1),vec2f(.430,.903));
  return smoothstep(24.,96.,eye)*(1.-smoothstep(292.,384.,eye));
}
fn reachMist(p:vec3f,away:f32)->f32{
  let level=mistLevel();
  if(level<=0.||p.y>46.||away<120.){return 0.;}
  let church=vec2f(-25.05,-421.1);let way=vec2f(.430,.903);
  let here=overRoofs();
  let along=dot(p.xz-church,way);
  if(here<=0.||along<384.||along>700.){return 0.;}
  let lump=textureSampleLevel(mixing,windFilter,(p-vec3f(.9,.0,.6)*f.eye.w)*vec3f(.0031,.0066,.0031),0.);
  let top=8.+15.*smoothstep(.34,.66,lump.y);
  return level*here*.0034*exp(-max(0.,p.y-2.)/top)*(.35+1.3*smoothstep(.34,.66,lump.x))*
    smoothstep(384.,446.,along)*(1.-smoothstep(590.,700.,along));
}
// Single halos stop at 282 m. From above the roofs the lit town goes on well
// past that, so the traced field takes over where they leave off: the bridge,
// the far bank and the streets along it warm whatever haze is already there.
fn farTown(p:vec3f,ray:vec3f,away:f32)->vec3f{
  let seen=smoothstep(27.,48.,f.eye.y)*smoothstep(190.,400.,away)*(1.-wardGround(p.xz));
  if(seen<=0.||p.y>150.||mistLevel()<=0.){return vec3f(0.);}
  // The field ends at sixty metres, just over the eye, and stopped the glow dead along the skyline. The light of a town
  // goes on up into the haze and thins out over about thirty metres.
  let cell=gasfall(vec3f(p.x,min(p.y,46.),p.z),streetFallMap,windFilter);
  let thin=exp(-max(0.,p.y-25.)/20.)*(1.-smoothstep(57.,113.,p.y));
  let gas=wardGas*cell.gas;
  let over=overRoofs();
  // The survey has no flame on open water, but the vapour there stands between
  // two lit quays and a lit bridge. In the study it holds their amber evenly.
  let along=dot(p.xz-vec2f(-25.05,-421.1),vec2f(.430,.903));
  let water=over*smoothstep(372.,440.,along)*(1.-smoothstep(640.,740.,along))*exp(-max(0.,p.y-6.)/26.);
  let held=gas/(1.+.42*gas)*(1.+.75*over)+.82*water;
  return hazeGas*(seen*thin*held*scattering(-cell.rise*ray.y,.42));
}
