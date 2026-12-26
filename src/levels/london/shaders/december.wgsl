// Same logarithmic eye columns and Beer-Lambert integration as the Eagle
// atmosphere. Winter inversion and river mist replace the mountain layers.
@group(0) @binding(8) var<storage,read> gasRecords:array<Mantle>;
@group(0) @binding(11) var<storage,read> gasSquares:array<u32>;
@group(1) @binding(0) var smog:texture_2d_array<f32>;
@group(1) @binding(5) var mixing:texture_3d<f32>;
@group(1) @binding(6) var windFilter:sampler;
@group(1) @binding(7) var shelter:texture_depth_2d;

// Near motion, district geometry and the static city share a light axis.
fn transmission(p:vec3f)->f32{
  let b=vec4f(p,1.);
  let near=(f.shadow[1]*b).xyz;
  if(all(abs(near.xy)<vec2f(.994))&&near.z>0.&&near.z<1.){
    return textureSampleCompareLevel(localLight,sunTap,ndcToUv(near.xy),near.z);
  }
  let mid=(f.shadow[0]*b).xyz;
  return districtSun(p,mid,streetLight,sunTap);
}
// Resolve the occluded length of an eye segment with four samples.
// Each pair sees its own part of the advected solar column. This keeps
// the smoke on the lit side of a narrow gap from shadowing the other side.
fn sunInterval(p:vec3f,span:vec3f)->vec2f{
  // The direct source spans a finite angle. Stagger the four
  // integration points across its projected disk, particularly for
  // rays that would otherwise track a single edge of a catwalk.
  let axes=lightAxes();
  let radius=.00374*clamp(length(span)*25.,8.,89.);
  let u=radius*axes[0];
  let v=radius*axes[1];
  let a=transmission(p-1.5*span+v)+transmission(p-.5*span-u);
  let b=transmission(p+.5*span+u)+transmission(p+1.5*span-v);
  if(a+b<=.0){return vec2f(.0);}
  let first=p-span;
  let last=p+span;
  let smoke=vec2f(plumeTransmission(first),plumeTransmission(last));
  let veil=vec2f(cloudPath(first),cloudPath(last));
  let rays=.25*vec2f(a,b)*smoke;
  return vec2f(dot(rays,veil),rays.x+rays.y);
}

// Warm air moves out through the river opening and cools in the
// rain. Keep the density in station coordinates. In particular, the
// electric switch changes the incident light, never the water mass.
fn riverMouth(p:vec3f)->f32{
  let q=p.xz-vec2f(426.304,179.737);
  let station=dot(q,vec2f(.30517,-.95230));
  let across=dot(q,vec2f(-.95230,-.30517))+4.364;
  let front=station-110.43+.0198*across;
  if(front>17.||front< -45.||abs(across)>31.||p.y>29.||p.y<12.5){return .0;}
  // The coarser eddies drift at the mean wind speed. Smaller sheets
  // are pulled up by the rising condensate below the tie girder.
  let drift=p-vec3f(2.48,.264,1.59)*f.eye.w;
  let roll=textureSampleLevel(mixing,windFilter,drift*vec3f(.00273,.00461,.00219),.0).xyz-.5;
  let wake=drift+roll*vec3f(3.13,1.72,3.04)-vec3f(.41,.529,-.27)*f.eye.w;
  let torn=textureSampleLevel(mixing,windFilter,wake*vec3f(.0061,.0117,.0066),.0).xy;
  let layer=p.y-20.35+4.71*roll.g+.048*front;
  let path=(front+9.7+9.36*roll.x)/13.47;
  let entry=smoothstep(-45.,-27.,front)*(1.-smoothstep(2.,17.,front));
  let mouth=entry*(1.-smoothstep(21.,31.,abs(across)));
  let height=smoothstep(12.5,16.,p.y)*(1.-smoothstep(22.,29.,p.y));
  let curl=smoothstep(.285,.758,torn.x+.899*roll.z);
  let bank=exp(-square(path)-square(layer*.294))*(.071+.929*curl);
  let skin=exp(-square((layer+3.19*roll.r+1.04*(torn.y-.5))*.946)-square(path*.94));
  return rainAmount(p)*mouth*height*(.00357*bank+.00301*skin*(.238+.762*curl));
}

// A damp wind leaves cold droplets in the wake of a pier, a cabin or
// a moving plume. Follow air arriving from the west and two flanking
// paths through the same light field. Distances are metres, and the
// sampled solar visibility includes moving occluders on the near map.
fn coldPocket(p:vec3f)->f32{
  let wind=vec3f(2.48,.0,1.59);
  let across=vec3f(.731,.0,-1.14);
  let q=p-wind*.659;
  let r=p-wind*1.686;
  let left=q+across;
  let right=q-across;
  let clearA=transmission(q)*plumeTransmission(q);
  let clearB=transmission(r)*plumeTransmission(r);
  let clearC=transmission(left)*plumeTransmission(left);
  let clearD=transmission(right)*plumeTransmission(right);
  return 1.-dot(vec4f(.38,.25,.185,.185),vec4f(clearA,clearB,clearC,clearD));
}

fn roof(p:vec3f)->f32{
  let a=f.shadow[2]*vec4f(p,1.);
  let edge=max(abs(a.x),abs(a.y));
  if(edge>.986){return basinRoof(p,streetLight,sunTap);}
  let local=textureSampleCompareLevel(shelter,sunTap,ndcToUv(a.xy),a.z-.00044);
  if(edge<.672){return local;}
  return mix(local,basinRoof(p,streetLight,sunTap),smoothstep(.672,.986,edge));
}
// Optical integral through one lamp's influence. Set q = t² + s² and
// k = range² + softening. Integrate (k-q)²/q along the ray, weighting
// the result by the forward-scattering phase at t/sqrt(q). The phase is
// a fifth-degree fit to .069 + .333 HG(g=.461) over uniform ray angle.
// Group the even and odd moments into pairs. The second and third pairs
// carry the extra factors s²/q and (s²/q)². No midpoint angular sampling.
fn volumeLight(a:f32,b:f32,h2:f32,soft:f32,range2:f32,liquid:f32)->f32{
  let s2=h2+soft;
  let s=sqrt(s2);
  let d=b-a;
  let span=atan2(d*s,s2+a*b)/s;
  let k=range2+soft;
  let k2=k*k;
  let qa=s2+a*a;
  let qb=s2+b*b;
  let x=sqrt(qa);
  let y=sqrt(qb);
  let gap=d*(b+a)/(x+y);
  let xy=x*y;
  let sum=qa+qb+xy;
  let ends=vec2f(-a/qa,b/qb);
  let second=.5*(ends.x+ends.y+span);
  let a0=k2*span+d*(s2-2.*k+(b*b+b*a+a*a)/3.);
  let a1=gap*(k2/xy-2.*k+sum/3.);
  let b0=k2*second+s2*(d-2.*k*span);
  let b1=gap*s2*(k2*sum/(3.*xy*xy*xy)-2.*k/xy+1.);
  let c0=k2*(s2*.25*(ends.x/qa+ends.y/qb)+.75*second)+s2*(s2*span-2.*k*second);
  let fourth=qa*qa+qb*qb+xy*sum;
  let c1=gap*s2*s2/xy*(k2*fourth/(5.*qa*qa*qb*qb)-2.*k*sum/(3.*qa*qb)+1.);
  let even=vec3f(a0,b0,c0);
  let odd=vec3f(a1,b1,c1);
  let smoke=dot(even,vec3f(.13670680,-.10588716,.05520216))
          +dot(odd,vec3f(.06217231,-.09543773,.05563864));
  // Much of the apparent lantern halo in driving rain is forward
  // scatter. Reuse the six exact moments of the finite segment for a
  // normalized 6*((1+mu)/2)^5 / (4*pi) lobe. A drop between us and
  // the lamp is bright. A lamp behind the shoulder lights very little
  // of the air in front of it. No screen radius, angular sampling or
  // singularity as the camera crosses the plane of a light.
  let forward=.0149207759*(dot(even,vec3f(16.,-20.,5.))
                         +dot(odd,vec3f(16.,-12.,1.)));
  let scatter=mix(.514,.209,liquid)*smoke+mix(.031,.396,liquid)*forward;
  return max(0.,scatter)/(range2*range2);
}

// Signed distance to a screen at the closest point on the infinite
// eye ray, then slope along it. The volume primitive integrates in
// reverse ray order, so a positive slope clips its upper bound.
fn cutMist(span:vec2f,normal:vec2f,closest:vec2f,ray:vec2f)->vec2f{
  let side=dot(normal,closest);
  let slope=dot(normal,ray);
  if(abs(slope)<.000001){return select(vec2f(.0),span,side>=0.);}
  let hit=side/slope;
  if(slope>0.){return vec2f(span.x,min(span.y,hit));}
  return vec2f(max(span.x,hit),span.y);
}
// A ray skimming a lantern's shade sees both open air and shadow.
// Integrate the two sides of the crossing. A single closest approach
// would project the solid tin crown through the whole bank of fog.
fn lanternInRain(g:Mantle,radial:vec3f,d:vec3f,span:vec2f,rho:f32)->f32{
  let gap=sqrt(rho+.041+square(g.p.w));
  let near=span.x*inverseSqrt(square(span.x)+square(gap));
  let far=span.y*inverseSqrt(square(span.y)+square(gap));
  let a=mix(near,far,.179);let b=mix(near,far,.674);
  let left=gap*a*inverseSqrt(max(.0001,1.-a*a));
  let right=gap*b*inverseSqrt(max(.0001,1.-b*b));
  let u=wickVisibility(radial-d*left,g.tile,g.orientation);
  let v=wickVisibility(radial-d*right,g.tile,g.orientation);
  // Light reflected by the frosted chimney fills the very near
  // shadow. Past the lens the physical cut-offs still hold.
  let outer=1.-smoothstep(.45,5.74,rho);
  return mix(mix(u,v,.64),.61,outer*.87);
}
fn gasMist(p:vec3f,d:vec3f,step:f32,footprint:f32,liquid:f32)->vec3f{
  var energy=vec3f(0.);
  if(p.y>75.+.5*step||f.hearth.y<.5){return energy;}
  let lampsAhead=overApproach();
  // The second index table covers the same centre with six metre
  // cells. Include a finite segment of air on both sides of this point.
  let tile=vec2i(floor(((p.xz-f.lightField.xy)*f.lightField.z+.25*f.lightField.w)/1.5));
  if(any(tile<vec2i(0))||any(tile>=vec2i(i32(f.lightField.w)))){return energy;}
  let base=u32(tile.x)+u32(f.lightField.w)*(u32(f.lightField.w)+u32(tile.y));
  let end=gasSquares[base+1u];
  for(var i=gasSquares[base];i<end;i++){
    let g=gasRecords[gasSquares[i]];
    if(g.orientation.w>3.&&textureDimensions(sanctuary).x>1u){continue;}
    let delta=g.p.xyz-p;
    let t=dot(d,delta);
    let closest=clamp(t,-step*.5,step*.5);
    var relative=delta-d*closest;
    let range2=min(149.,g.energy.w);
    if(dot(relative,relative)>=range2){continue;}
    // Fade a whole lamp together, never its individual depth slices.
    // All three air grids integrate at least 267 m along the ray.
    let fromEye=g.p.xyz-f.focus.xyz;
    let view2=dot(fromEye,fromEye);
    if(view2>=square(254.)){continue;}
    let weight=1.-smoothstep(square(217.),square(254.),view2);
    let h2=max(.0,dot(delta,delta)-t*t);
    let support=sqrt(max(.0,range2-h2));
    var interval=clamp(t+vec2f(-.5,.5)*step,vec2f(-support),vec2f(support));
    if(any(g.sector.xy!=vec2f(0.))){
      let perpendicular=d*t-delta;
      interval=cutMist(interval,g.sector.xy,perpendicular.xz,d.xz);
      interval=cutMist(interval,g.sector.zw,perpendicular.xz,d.xz);
      if(interval.y<=interval.x){continue;}
      relative=d*clamp(.0,interval.x,interval.y)-perpendicular;
    }
    var gate=1.;
    let bank=riverBank(g.p.xyz);
    if(g.tile.z>.5){
      if(bank>.0&&h2<17.&&g.p.y<23.){
        let open=lanternInRain(g,d*t-delta,d,interval,h2);
        gate=mix(wickVisibility(-relative,g.tile,g.orientation),open,bank*(1.-smoothstep(9.,17.,h2)));
      }else{gate=wickVisibility(-relative,g.tile,g.orientation);}
    }
    if((g.tile.z<.5||g.tile.w>.0001)&&relative.y>2.){
      gate*=mix(1.,roof(g.p.xyz-.65*relative),roof(g.p.xyz+vec3f(0.,.85,0.)));
    }
    if(gate<=.0001){continue;}
    let soft=.121+g.p.w*g.p.w+footprint*footprint;
    let power=volumeLight(interval.x,interval.y,h2,soft,range2,liquid)/step;
    let cased=select(smoothstep(.222,.265,g.p.w),.724,g.tile.w>.0001);
    let glass=mix(1.,.742,cased);
    // Measured quay and deck flux already includes the lamp's mantle.
    // Keep the narrow, bright filament distinct from its halo.
    // The bridge lamps stand clear of the wall in open, drifting rain. Their whole halo is seen.
    let direct=select(mix(1.,mix(.143,.46,smoothstep(9.,14.,g.p.y)),bank),.153,g.tile.z==240.);
    // Between the warehouses each lamp keeps a small bright core of damp air. Its wide tail is lost, so the dark behind it stays dark.
    let onBridge=bank*smoothstep(13.6,15.,g.p.y)*(1.-smoothstep(19.,22.,g.p.y))*(1.-smoothstep(20.,30.,abs(lineAddress(g.p.xyz).y)));
    let quay=max(quayNear(g.p.xyz),.55*onBridge*beforeCabin()*smoothstep(8.,13.,f.focus.y));
    let core=mix(1.,.19+.66/(1.+1.7*h2),quay);
    // Wet glass and the hook above it scatter some light upwards. A hood cut out of the fog looked like a hole.
    gate=mix(gate,max(gate,.38),quay);
    // In thick mist the lit air above fills the shadow of the lantern's own floor.
    gate=mix(gate,.70,lampsAhead*(.72+.14*exp(-.012*h2)));
    energy+=g.energy.xyz*(gate*power*glass*weight*direct*core);
  }
  return energy;
}

// One sample per solar column, at a fixed world texel centre. Invert
// the two coordinates then intersect the column with the river datum.
@fragment fn stratusLight(v:Screen)->@location(0) vec4f{
  if(stormSeason()){return beamAtDeck(v.uv);}
  let axes=lightAxes();
  let q=lightBase(axes)+(v.uv-.5)*lightSpan;
  let point=axes[0]*q.x+axes[1]*q.y;
  let tide=point-f.sun.xyz*(point.y/f.sun.y);
  let sky=sheetLayer(tide);
  let haze=outflow(tide);
  return vec4f(sky*haze,sky,log(max(.000001,haze)),1.);
}
// A second deflection by the same suspended particles has Legendre
// moments (g^l)^2, i.e. a lobe of anisotropy g*g. The mixture is
// evaluated once per viewing direction. The optical path from the
// cloud to the parcel still depends on height and the local roof.
fn riftPhase(c:f32)->f32{
  let g=.62;
  return scattering(c,g)+.32*scattering(c,g*g);
}
@compute @workgroup_size(8,8)
fn integrateAir(@builtin(global_invocation_id) gid:vec3u){
  let size=textureDimensions(medium);
  if(any(gid.xy>=size.xy)){return;}
  let uv=(vec2f(gid.xy)+.5)/vec2f(size.xy);
  let ray=unit(projectBack(uv,.00025)-f.eye.xyz);
  let mu=dot(f.sun.xyz,ray);
  let solar=sunSpectrum()*f.params.y*mix(1.,.73,f.hearth.x);
  let night=f.hearth.x;
  let street=f.weather.y;
  let waterfront=night*overWharves();
  let approach=night*overApproach();
  // The near path through a cold air mass is illuminated from two
  // different hemispheres. Soot below the horizon absorbs the blue fill
  // that the sky supplies above it. Lamp scatter is integrated separately.
  let dome=saturate(.51+.46*ray.y);
  let winter=mix(mix(vec3f(.072,.068,.061),vec3f(.184,.232,.298),dome),
                 mix(vec3f(.0032,.0034,.0046),vec3f(.0062,.0105,.0191),dome),night);
  // At long optical paths near the roof line the light scattered
  // between layers approaches an angular mean. A distant cloud deck
  // is the upper hemisphere, the lower hemisphere is the soot basin.
  let coat=pow(saturate(mu),11.);
  let horizonView=1.-smoothstep(-.733,.264,mu);
  let multiple=mix(mix(vec3f(.342,.334,.324),vec3f(.157,.197,.259),horizonView)
                   +coat*vec3f(.125,.081,.037),
                   vec3f(.0102,.0146,.0241)+coat*vec3f(.003,.002,.0011),night);
  let rayleigh=solar*(.05968*(1.+mu*mu))*vec3f(.387,.755,1.43);
  // Redistribute a small part of the broad aerosol phase into the
  // forward lobe of humid winter air. The same measured shadow maps
  // and smoke transmission gate both parts of the beam.
  let narrow=.0575*(1.-night);
  // Broaden the strongly forward lobe in the smoke and mist.
  // Changing g keeps each phase function's angular integral fixed.
  let airborne=solar*((.591-narrow)*scattering(mu,mix(.516,.578,night))
      +.043*scattering(mu,mix(.728,.789,night))+narrow*scattering(mu,.775)+.019);
  let riverFog=solar*(.559*scattering(mu,mix(.591,.651,night))+.093*scattering(mu,mix(.711,.78,night))+.009);
  // Large, falling water drops concentrate their scattering into a
  // narrower angle than the suspended harbour mist. Do not add another
  // white veil. Exchange part of the broad lobe for the narrow one.
  let rainLight=solar*(.407*scattering(mu,.618)+.245*scattering(mu,.739)+.009);
  // The narrow break falling across the gallery is on the far side
  // of the dome. The two populations scatter it at different angles.
  let galleryAxis=clamp(dot(ray,highKey),-1.,1.);
  let washed=highLight*sprayTint*(scattering(galleryAxis,.424)*f.params.y*f.air.y);
  let airborneSpray=highLight*sprayTint*(scattering(galleryAxis,.478)*f.params.y*f.air.y);
  let litCity=select(.0,highFieldReach(f.focus.xyz),stormSeason());
  let highTint=vec3f(.93,.945,.96);
  let skyIncident=overcastMist(ray)*highTint;
  let returningSky=skyColumn(ray.y);
  let airKey=f.params.y*f.air.y*highTint;
  let northRays=airKey*ludgateLight*riftPhase(dot(ray,westRift));
  let southRays=airKey*roofsLight*riftPhase(dot(ray,wardRift));
  // House coal absorbs and redirects light differently from droplets.
  // Use the same two orders and the coal albedo of the chimney survey.
  let sootColour=vec3f(.80,.78,.76);
  let toSouth=dot(ray,wardRift);
  let coalSky=sootColour*overcastCoal(ray);
  let coalBeam=sootColour*roofsLight*(f.params.y*f.air.y)*
      (scattering(toSouth,.38)+.32*scattering(toSouth,.1444));
  // A break in the deck exposes a silvery layer of rain. The part
  // facing the moon scatters most strongly. Leave the warmer gas-lit
  // intervals and the extinction of the same parcel independent.
  let wetBeam=.128+.154*smoothstep(-.41,.774,mu);
  let source=mix(.473,wetBeam,night);
  // A forward lobe from larger suspended droplets. Only the first
  // sunlit portion of a damp opening receives this component.
  let forwardMist=solar*scattering(mu,.679);
  let wind=vec3f(2.48,.017,1.59)*f.eye.w;
  let drift=vec3f(.68,.051,.14)*f.eye.w;
  // Among close lamps the eye no longer sees the lit haze of the whole town between it and the clouds.
  let close=night*max(quayReach(f.focus.xyz),.75*overLines());
  var radiant=vec3f(0.);
  var remaining=1.;
  var distanceM=0.;
  let coalPhase=dot(f.eye.xyz-coalOrigin-.5*coalSpan,ray);
  var lastFlue=vec2f(-1.e4,.0);
  let jitter=fract(ig(vec2f(gid.xy))+.618034*(f.sun.w%32.));
  for(var k=0u;k<size.z;k++){
    let next=airDistance((f32(k)+.5)/f32(size.z));
    let step=next-distanceM;
    let midpoint=distanceM+.5*step;
    let p=f.eye.xyz+ray*midpoint;
    let h=max(0.,p.y);
    // Once below the tide or above the local layer, carry the completed
    // path through the guard slices for trilinear reconstruction.
    // The visible sky already contains the storm beyond the 140 m
    // inversion. A rising ray that has left the basin cannot return.
    let above=night>.5&&ray.y>=.0&&f.eye.y+ray.y*distanceM>=140.;
    if(above||h>463.||p.y< -1.74-.027*midpoint||remaining<.003){
      for(var last=k;last<size.z;last++){
        textureStore(medium,vec3u(gid.xy,last),vec4f(radiant,remaining));
      }
      return;
    }
    let layerNoise=textureSampleLevel(mixing,windFilter,(p-wind)*vec3f(.000244,.000491,.000216),0.);
    var bands=vec3f(.5);
    if(midpoint<576.){
      bands=textureSampleLevel(mixing,windFilter,((p-drift)+layerNoise.xyz*7.)*vec3f(.00122,.00311,.000954),0.).rgb;
    }
    let upper=exp(-h*.00874);
    let wet=exp(-max(0.,p.y-1.86)*.188);
    let puddle=.334+.975*smoothstep(.173,.813,.39*layerNoise.r+.61*bands.z);
    let inversion=exp(-square((p.y-21.-13.*layerNoise.g)*.0273));
    let soot=.424+1.126*smoothstep(.166,.878,layerNoise.b*.53+bands.x*.47);
    let lifted=exp(-square((h-89.)*.0223));
    // Valley-scale haze is sparse at the lantern of St Paul's. Below
    // that level the accumulation follows the actual chimney positions.
    // Puff envelopes are projected vertically and into the sun separately.
    let gust=.342+1.32*smoothstep(.342,.694,.68*layerNoise.b+.32*bands.x);
    let pool=.000055+.000216*gust;
    let chimneyLayer=lifted*mix(pool,.000289+.000612*soot,night)*(1.-.895*night);
    let outer=exp(-square((h-66.)*.0086));
    let outerSmoke=outer*(.63+.74*layerNoise.b);
    // Below the inversion, bands of scavenged soot follow the wind.
    // A lit margin has both milky water and a dark core of absorbed
    // light. At grazing angles the eye looks through several such banks.
    // Project the denser streaks along the direction of the falling rain.
    let site=p.xz+vec2f(2.48,1.59)*(p.y/8.12-f.eye.w);
    let crosswind=.54*site.x-.842*site.y;
    let downwind=.842*site.x+.54*site.y;
    let filament=.5+.5*sin(.024*crosswind+.0049*downwind+7.25*layerNoise.x);
    let front=smoothstep(.371,.697,.518*layerNoise.b+.279*layerNoise.g+.203*filament);
    let top=47.+57.*layerNoise.x;
    let ceiling=exp(-square((h-top)*.0263))*smoothstep(15.,49.,h);
    let sootBank=ceiling*(.128+1.324*front)*(.00049+.00067*night);
    let base=mix(.000148,.000226,night)*upper+chimneyLayer+
        mix(.000047,.000141,smoothstep(329.,1420.,midpoint))*outerSmoke;
    var chimney=0.;
    var moist=0.;
    var lamps=0.;
    if(h<83.&&midpoint<944.){
      let at=p.xz+(layerNoise.rg-vec2f(.5))*9.7;
      let info=district(at,smoothstep(114.,461.,midpoint)*1.42);
      let load=coalLoad(info.g);
      let streak=.366+1.287*smoothstep(.183,.812,.631*bands.y+.369*layerNoise.a);
      let crest=38.3+9.61*(layerNoise.x-.5)+4.74*(bands.z-.5);
      let column=exp(-square((h-crest)*.0621));
      let feather=1.-smoothstep(513.,944.,midpoint);
      // River moisture trapped below the smoke inversion. Use the
      // surveyed water fraction and the moving layer, and keep this
      // broad, lifted bank separate from the thin vapour at the tide.
      let vapour=exp(-square((h-13.7-(layerNoise.b-.5)*8.13)*.0672));
      let humid=.172+.828*smoothstep(1.76,9.64,h);
      // Keep a broken cold band near the tide instead of filling the
      // whole river prism. Open reaches should retain their dark banks.
      let barrier=smoothstep(.27,.74,.48*bands.r+.37*bands.g+.15*layerNoise.g);
      moist=.00062*info.r*vapour*humid*feather*(.18+1.28*barrier)*(.91-.74*night);
      chimney=.001449*load*column*streak*feather*(1.-.472*night);
      lamps=info.a*exp(-square((h-15.)*.0591))*feather;
    }
    let trapped=street*exp(-max(0.,h-21.)*.163)*(1.-smoothstep(42.,139.,midpoint));
    let dry=(.000361*inversion+.000071*upper)*soot*(1.+trapped*mix(.407,.227,night));
    let ribbon=smoothstep(.421,.779,.529*bands.y+.471*layerNoise.x);
    let bank=exp(-square((p.y-2.1-1.56*bands.g)*.512));
    let spray=exp(-max(.0,h-.48)*1.21);
    let runoff=.00026*soot*inversion*bands.z+.000164*ribbon*upper;
    // A canopy keeps the river's own mist, but removes the moving
    // sheet of rain. Keep its extinction local. This direction of fall
    // is shared with individual drops and the break-up of wet paving.
    var shower=.0;
    if(midpoint<151.&&h<158.){
      let z=upwindClip(p);
      let edge=max(max(abs(z.x),abs(z.y)),2.*abs(z.z-.5));
      let fade=smoothstep(51.,82.,midpoint);
      var visible=1.;
      if(edge<.998&&fade<1.){
        let open=textureSampleCompareLevel(streetLight,sunTap,ndcToUv(z.xy),4,z.z-.000126);
        visible=mix(open,1.,max(fade,smoothstep(.889,.998,edge)));
      }
      let strength=rainAmount(p);
      // A low sheet moves above the tide. Its broken edge is attached to
      // the same wind trajectory as the individual drops. Keep the grain
      // broad enough for the 3D grid at the far end of this short reach.
      let cloud=vec3f(crosswind*.0041,downwind*.00165,h*.00031)+.072*layerNoise.xyz;
      let flow=textureSampleLevel(mixing,windFilter,cloud,.0);
      let curtain=smoothstep(.38,.718,.643*flow.x+.211*flow.y+.146*bands.y);
      let soft=(1.-smoothstep(58.,151.,midpoint))*(1.-smoothstep(71.,158.,h));
      let gap=(.63+.37*strength)*(.217+.783*curtain*curtain);
      shower=visible*soft*strength*gap*(.001731-.000417*trapped);
    }
    var condensate=.0;
    var wards=.0;
    var quayside=.0;
    var bridgeside=vec2f(.0);
    var trackSmoke=.0;
    let cone=.274*midpoint*f.screen.x/(f32(size.x)*f.optic.x);
    var swept=vec2f(.0);
    var cathedral=.0;
    var streets=WardAir();
    if(night>.5){
      streets=wardAir(p,ray,step,midpoint,.3+1.4*smoothstep(.30,.70,.58*bands.y+.42*layerNoise.a),
        mix(mix(2.6,.55,waterfront),3.9,approach),coalPhase,&lastFlue);
      wards=streets.smoke;
      quayside=wharfAir(p,midpoint,waterfront);
      bridgeside=bridgeAir(p,midpoint,approach);
      let veil=churchMist(p,midpoint);
      cathedral=veil.y;
      condensate=nightMist(p,midpoint)+wards+streets.mist+veil.x+veil.y+quayside+bridgeside.x+dockMist(p,midpoint)+reachMist(p,midpoint);
      swept=gallerySpray(p,ray,step,midpoint,cone);
      condensate+=swept.x;
      trackSmoke=lineSmoke(p,midpoint);condensate+=trackSmoke;
      if(f.booking.y>.0){condensate+=riverMouth(p)*(1.-.6*min(1.,f.booking.z));}
      if(h<27.&&midpoint<173.){
        condensate+=.671*washAt(p,layerNoise.xyz)*(1.-smoothstep(121.,173.,midpoint));
      }
    }
    let fog=(.000264+.000369*night)*wet*puddle+bank*ribbon*(.00101-.000246*night)
        +spray*puddle*(.00172+.00143*ribbon)+runoff*.84+shower+condensate;
    // The enclosed market has moisture from the wet floor and an
    // illuminated upper volume under its three glazed roof strips.
    let hall=roomAir(p)*mix(.00261,.000681,night);
    // Above the slates the city inversion opens into the single
    // air column of the winter print. Cloud water, soot and rain
    // share its mass instead of counting the same mist three times.
    // Retain additional sources tied to actual chimneys and lamps.
    let highAir=night*smoothstep(27.,59.,h);
    // Constant extinction in the upper layer of the Ringers study.
    // Clip the actual line segment, including rays looking down into
    // town. A test at the midpoint leaves bands in the distant sky.
    let column=mix(.00062,.000358,night);
    let basin=mix(1.,saturate(.5+(140.-h)/max(.001,step*abs(ray.y))),night);
    let cold=1.-.872*highAir;
    // Where we integrate the measured flue gas and water, their own
    // extinction replaces the district estimates. The air column has
    // the sea-level extinction and integrated mass of the four layers.
    let below=1.-streets.measured;
    let clearColumn=column*exp(-h/(.42*55.+.30*120.+.18*250.+.10*520.));
    let aerosol=mix(mix(base,column,highAir),clearColumn,streets.measured);
    let dustMass=dry*cold*below;
    let wetBank=sootBank*(1.-.905*highAir)*below;
    let wetFilm=mix(condensate,mix(fog,condensate+.193*shower,highAir),below);
    let showerMass=shower*(1.-.807*highAir)*below;
    chimney*=below;
    moist*=below;
    let total=aerosol+dustMass+wetFilm+chimney+moist+hall+wetBank;
    // Give the free air one optical depth. A shallow layer is carried
    // by the river and the gas courts. Above it the mixed air has a
    // longer mean free path, interrupted by the drifting combustion layer.
    let riverLayer=exp(-max(0.,h-.72)*.274);
    let broken=smoothstep(.46,.81,.41*front+.47*layerNoise.a+.12*bands.g);
    let residue=.363+.261*broken+.247*riverLayer;
    let clean=mix(1.,residue,night);
    let carried=hall+.76*trackSmoke+.71*bridgeside.x+.58*quayside;
    let extinction=(clean*total+(1.-clean)*carried)*f.weather.x*poolLane(p)*basin;
    let laneDensity=litStreet(p);
    var density=extinction;
    if(laneDensity>.0){density=mix(density,courtMist(p),laneDensity);}
    let tau=density*step;
    let local=1.-exp(-tau);
    let taps=ray*(.21*step);
    let shaft=night>.5&&mu>.0&&midpoint<176.&&h>6.&&h<147.;
    let shallow=(night<.5&&midpoint<391.)||shaft;
    let centre=p+taps*((jitter-.5)*select(.813,.316,shallow));
    var lit=.791;
    var opening=1.;
    var shelterFraction=.0;
    if(shallow){
      let pair=sunInterval(centre,ray*(.25*step));
      lit=pair.x;
      if(shaft){lit*=outflow(centre);}
      opening=roof(p);
      if(night<.5&&lit>.001&&midpoint<114.&&h<16.&&mu>.38){
        let displaced=coldPocket(centre);
        let openingSun=smoothstep(.35,.91,pair.y);
        // A high walkway shades the air, but cannot lift river
        // spray tens of metres. Restrict this stronger lobe to the
        // moist boundary layer at the tide, with a broad falloff.
        let localMist=(1.-smoothstep(52.,114.,midpoint))*(1.-smoothstep(4.,16.,h));
        shelterFraction=openingSun*localMist*smoothstep(.38,.82,mu)*smoothstep(.044,.564,displaced);
      }
    }else if(midpoint<391.){
      lit=(transmission(centre-taps)+transmission(centre+taps))*.5;
      opening=roof(p);
    }else{
      lit=transmission(centre);
    }
    if(!shallow&&lit>.001){
      if(midpoint<408.){lit*=plumeTransmission(centre);}
      if(midpoint<944.){lit*=mix(outflow(centre),1.,smoothstep(513.,944.,midpoint));}
    }
    // The broad layer attenuates every path to the sun. Below 62 m
    // there is additional absorption in the lower bank of smoke.
    var gray=1.-.372*inversion*layerNoise.a;
    if(!shallow&&lit>.0){
      if(night>.5&&midpoint<226.){gray*=cloudPath(centre);}
      else{gray*=highLayer(centre);}
    }
    if(night<.5&&h<62.&&midpoint<354.&&lit>.01){
      let sheet=p+f.sun.xyz*((62.-p.y)/max(.12,f.sun.y));
      let density=textureSampleLevel(mixing,windFilter,(sheet-wind)*vec3f(.000459,.000491,.00163),0.);
      let band=.373*density.g+.627*density.r;
      // Use optical depth for transmission through the lower inversion.
      // Shadow from the layer stays fixed on the rising solar ray and moves
      // with the same current as its density. The clear gaps stay clear.
      let opaque=smoothstep(.403,.692,band);
      let shade=exp(-1.86*opaque*opaque);
      let weight=(1.-smoothstep(22.,62.,h))*(1.-smoothstep(216.,354.,midpoint));
      gray*=mix(1.,shade,weight);
    }
    let distant=smoothstep(86.,381.,midpoint);
    let depthWeight=mix(mix(1.367,.181,distant),1.,night);
    // Only a clear lunar path can form a visible shaft through a
    // shower. The two ends of the interval see different occluders.
    let highRain=smoothstep(8.,44.,h)*(1.-smoothstep(98.,184.,h));
    let liftedRain=highRain*(1.-smoothstep(91.,246.,midpoint))*night;
    let beam=lit*source*gray*f.air.y*depthWeight*(1.+.58*liftedRain);
    // Over the high city, use the calculated light that escapes each
    // street, with a single return through the whole inversion.
    let north=1.-smoothstep(-387.,-270.,p.z);
    let upperTown=litCity*highAir*north;
    var glow=vec3f(.063,.024,.0071)*(night*lamps*lamps);
    if(night>.5&&h>11.&&h<201.&&upperTown<1.){
      // A wide patch of windows lights the underside of the smoke
      // canopy. As a parcel rises it sees a larger disk of the town.
      // Its angular extent stays attached to that parcel as we bank.
      let height=max(1.,h-12.);
      let upward=streetFlux(p.xz,height*1.508);
      // The luminous footprint grows above a street but is broken by
      // the moving underside of the rain. Spread lamp light at the
      // inversion, lose the short wavelengths in the lowest coal haze.
      let influence=smoothstep(11.,29.,h)*(1.-smoothstep(47.,161.,h));
      let crest=exp(-square((h-top*.768)*.0243));
      let curtain=smoothstep(.328,.792,.41*front+.34*layerNoise.a+.25*bands.y);
      let highStreet=smoothstep(.364,.978,upward);
      let surround=upward*(.123+.877*highStreet)*crest*(.119+.881*curtain);
      let core=vec3f(.016,.00691,.00226)*upward;
      let column=vec3f(.117,.0463,.0138)*surround;
      glow+=(core+column)*influence*.671;
    }
    // The arched soffit cuts off upper-hemisphere illumination.
    // Extinction continues in the shadow of the masonry.
    let blends=(.643+.357*outer)*smoothstep(301.,1486.,midpoint);
    let diffuseField=mix(winter,multiple,blends);
    // Coal haze in the cool, elevated layer absorbs the long path
    // through street light. Keep individual local flares independent.
    let deep=night*smoothstep(27.,59.,f.eye.y)*smoothstep(66.,299.,midpoint);
    // Between the roofs of the wards the air sees little sky and much brick
    // that is lit from below. It is neither as bright nor as blue as the open.
    let hemmed=night*wardGround(p.xz)*(1.-smoothstep(34.,68.,h));
    let scatteredTown=glow*(1.-upperTown);
    var ambient=(diffuseField*(.148+.852*opening)+scatteredTown*(.5+.5*opening))*
        mix(vec3f(1.),vec3f(.373,.503,.717),deep)*mix(vec3f(1.),vec3f(.88,.64,.52),hemmed);
    // From the river the far roofs stand in the blue of the rain, not in the warmth of their own streets.
    // Cloud shadow colours a parcel equally from the quay or in flight.
    ambient*=mix(vec3f(1.),vec3f(.648,.872,1.03),night*(1.-.785*trapped));
    ambient*=vec3f(1.)-close*smoothstep(28.,125.,midpoint)*vec3f(.84,.73,.58);
    // Once above the absorption layer the parcel sees blue sky in
    // the downward hemisphere. The angular term still carries the
    // ephemeris and the shadow of the cloud, masonry and smoke.
    let openSky=mix(vec3f(.0069,.0123,.0244),vec3f(.0119,.0198,.038),dome);
    ambient=mix(ambient,openSky+scatteredTown*.104,.751*highAir);
    let clear=ambient+beam*(rayleigh*.47+airborne*.71);
    let dust=(.786*ambient+beam*airborne)*mix(vec3f(1.,.903,.797),vec3f(.945,.96,1.),night);
    let drops=1.06*ambient+beam*riverFog;
    let grime=ambient*vec3f(.513,.465,.399)+beam*airborne*vec3f(.973,.879,.771);
    // At this height river droplets also scatter the daylight returned
    // from the stock brick. Suppress the blue bias in sky-only fill.
    let lowMist=vec3f(1.16,1.047,.886)*ambient+beam*(.49*riverFog+.151*rayleigh);
    let market=mix(vec3f(.177,.182,.191),vec3f(.006,.008,.011),night);
    let falling=ambient*vec3f(.927,1.074,1.166)+beam*rainLight;
    let wetSoot=ambient*vec3f(.534,.565,.621)+beam*(.73*airborne+.216*rainLight);
    var scatter=(clear*aerosol+dust*dustMass+drops*(wetFilm-showerMass)+falling*showerMass+
                grime*chimney+lowMist*moist+market*hall+wetSoot*wetBank)/max(1.e-7,total);
    // Above the smoking pots, the high column is illuminated by the
    // sky on the same ray as the roofs. Exchange *its* incident flux
    // only. Local wisps, liquid, near fixtures and shadowed shafts
    // stay with their own lighting and share the one optical depth.
    var attic=.0;
    var crossLight=vec3f(.0);
    if(litCity*highAir>.0){
      let cover=highFieldPower(p);
      let exposed=mix(opening,1.,smoothstep(34.,79.,h));
      let clearBeam=exp(-.000877*max(.0,140.-h))*exposed;
      let key=mix(southRays,northRays,north)*clearBeam;
      let layer=clamp((h-69.)/71.,-1.,1.);
      let returned=highTint*(returningSky.centre+layer*returningSky.gradient);
      let incident=(skyIncident+returned)*cover*(.26+.87*exposed)+key;
      var lower=glow*(.64+.23*exposed);
      if(north>.0){
        // Where the closer volume already supplies direct gaslight
        // in the .00062 layer only the uncovered portion remains.
        let present=lightAboveTown(p,ray)*(1.-streets.gasFraction);
        lower=mix(lower,present,north);
      }
      let mass=litCity*highAir*aerosol;
      scatter+=(incident+lower-clear)*(mass/total);
      // The opening over the lantern lights the entire air column
      // through the drum, including the .00062 already present in
      // the city air. Project each parcel back to the same break in
      // the clouds. Exchange the two beams where their paths cross.
      attic=mass*galleryBreak(p);
      crossLight=key;
    }
    if(cathedral+swept.x+attic>.0){
      // Integrate only the mass of this water. keyOpening sees the
      // columns directly between it and the break in the overcast.
      let access=keyOpening(p);
      let soft=vec3f(.0034,.0064,.013)*(.37+.63*opening);
      scatter+=((washed*access-crossLight)*attic+
                (washed*access+soft-drops)*cathedral+
                (airborneSpray*access+soft-drops)*swept.x)/total;
    }
    // Use the transmitted solar term only. In a sheltered patch the
    // remaining scattering albedo can approach unity. Leave ambient
    // radiance, gas mantles and the optical thickness exactly as they were.
    if(shelterFraction>.0){
      let suspended=(wetFilm+moist+.51*chimney+.35*dustMass)/max(1.e-7,total);
      scatter+=forwardMist*(beam*(1.-source)/source*shelterFraction*suspended);
    }
    if(night>.5&&midpoint<282.){
      // Only the droplets already present in this segment add warm
      // scatter. A covered street has less open air than the embankment.
      let droplets=(wetFilm+moist)/max(1.e-7,total);
      // A row of mantles in a narrow lane shares the same mist. Hoods
      // and shop awnings cut the wide tails as the air column lengthens.
      // Keep a small pool round each wick while avoiding an orange veil
      // across the cool end of the street and the foreground bird.
      let alley=trapped*(.47+.53*smoothstep(2.8,17.,midpoint));
      let clearance=(.63+.37*opening)*(1.-.391*trapped)*(1.-.761*alley);
      let liquid=saturate(droplets+.374*showerMass/total);
      let light=gasMist(p,ray,step,cone,liquid);
      // Seen from between the warehouses, the haze of the far lamps does not hang in front of the sky.
      let farGas=1.-.62*quayReach(f.focus.xyz)*smoothstep(38.,125.,midpoint);
      scatter+=light*(6.12*farGas*clearance*(1.+.716*droplets)*shedGas(p));
      if(atTug(p)&&midpoint<122.){scatter+=oilReturn(p).rgb*1.31;}
      scatter+=blownLight(p,ray,step,liquid)*(8.41+3.77*liquid)*(1.-smoothstep(233.,282.,midpoint));
      let yard=yardField(p,sanctuary,windFilter);
      // Incident power intercepted along the path from the source to
      // this cell. The view path is integrated once below with local.
      var scattered=(yard.z+yard.w)/(4.*PI);
      for(var i=0u;i<2u;i++){
        if(yard[i]<=.0001){continue;}
        let beam=yardBeam(p,i,yard[i]);
        let g=mix(.34,.61,liquid)*(1.-.43*square(beam.sine));
        scattered+=beam.energy*scattering(clamp(dot(beam.axis,ray),-1.,1.),g);
      }
      scatter+=yardColour*(scattered*(1.-smoothstep(233.,282.,midpoint)));
      if(abs(h-72.7)<13.5&&midpoint<150.&&highWalk(p)){
        let baseAir=1.-saturate(swept.x/total);
        let lamp=gaselierMist(p,ray,step,liquid,cone)*baseAir;
        let indirect=vec3f(1.,.363,.108)*(.369*warmGallery(p,walkAddress(p)));
        scatter+=(lamp+indirect)*(1.-smoothstep(108.,150.,midpoint));
      }
      if(swept.y>.0){scatter+=lanternSource*(swept.y/total);}
      if(midpoint<190.&&byClock(p)){
        for(var i=0u;i<2u;i++){
          let beam=clockBeam(p,i);
          if(beam.energy<=0.){continue;}
          let g=mix(.34,.61,liquid)*(1.-.43*square(beam.sine));
          let phase=scattering(clamp(dot(beam.axis,ray),-1.,1.),g);
          scatter+=opalLight*(beam.energy*phase*(1.-smoothstep(140.,190.,midpoint)));
        }
      }
      if(midpoint<190.&&nearBelfry(p)){
        scatter+=ringersMist(p,ray,step,liquid,cone)*(1.-smoothstep(140.,190.,midpoint));
      }
      if(abs(h-61.484)<13.8&&midpoint<150.){
        scatter+=triforiumMist(p,ray,liquid)*(1.-smoothstep(108.,150.,midpoint));
      }
      // Return off window reveals, shopfronts and wet flagstones.
      // Only resolve it where the air grid spans a few metres.
      if(midpoint<132.&&h<57.){
        let nearField=(1.-smoothstep(87.,132.,midpoint))*(1.-smoothstep(42.,57.,h));
        scatter+=scatteredWindows(p,ray,liquid)*(2.637*nearField);
      }
      // Integrate the occluding lattice inside the froxel. A tap at
      // the midpoint alone would turn each bay into a single block
      // of light when looking lengthwise under the train shed.
      if((f.fittings.x+f.fittings.w+f.booking.x)>.0&&h<51.){
        // The electric arcs already use a finer local volume inside the train shed.
        var span=arcSpan(p);
        if(f.booking.z>.0){span.x=max(span.x,10u);}
        if(span.x<span.y){
          let sampleCount=select(1u,3u,step>.52);
          var arc=vec3f(.0);
          for(var slot=0u;slot<sampleCount;slot++){
            let s=(f32(slot)+.5)/f32(sampleCount)-.5;
            arc+=arcAerosol(p+ray*(step*s),ray,streetLight,sunTap,smog);
          }
          scatter+=arc*((.527+.795*liquid)/f32(sampleCount));
        }
      }
    }
    if(trackSmoke>0.){scatter+=cabinOnSmoke(p)*(trackSmoke/total);}
    if(wards>0.){
      // Replace the water share of this parcel, including its cold
      // crest, once. Only the exposed part sees the break in the sky.
      let seen=mix(opening,1.,smoothstep(29.,62.,h));
      let veil=exp(-.000877*max(.0,140.-h));
      let overcast=coalSky*highFieldPower(p)*(.25+.88*seen);
      let through=coalBeam*(seen*veil*(.68+.32*lit));
      scatter+=(overcast+through-drops)*(wards/total);
    }
    if(quayside>0.){
      // The whole wet sky fills this layer from above, in slate blue. Low down it also holds the gas of the quays, scattered many times.
      let low=exp(-max(0.,h-6.)/11.);
      scatter+=(vec3f(.0035,.0060,.0108)+vec3f(.0225,.0118,.0050)*low)*(quayside/total);
    }
    if(bridgeside.x>0.){scatter+=(vec3f(.0030,.0054,.0100)+vec3f(.106,.056,.029)*bridgeside.y)*(bridgeside.x/total);}
    // From the river the wards lie beyond the wharves. Their light stays under the roofs, and the haze above takes the blue of the sky.
    scatter+=streets.light/total+vec3f(.0030,.0092,.0190)*(waterfront*wards/total);
    if(night>.5&&midpoint>190.&&upperTown<1.){
      scatter+=(1.-upperTown)*mix(3.8*(1.-.92*waterfront),2.1*(1.7-.85*waterfront),approach)*farTown(p,ray,midpoint);
    }
    if(laneDensity>.0){
      let localAir=laneScatter(p,ray,step);
      scatter=mix(scatter,localAir+.279*scatter,laneDensity);
    }
    radiant+=remaining*local*scatter;
    remaining*=1.-local;
    textureStore(medium,vec3u(gid.xy,k),vec4f(radiant,remaining));
    distanceM=next;
  }
}
