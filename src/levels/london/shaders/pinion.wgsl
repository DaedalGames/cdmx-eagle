// night-steam. The eagle in lamplight, for the London Christmas night only (birdLevel in squall.wgsl, URL &feathers=0 removes it).
// A wet vane answers a lamp in four ways: brown pigment that faces it, a film of rain drawn out along the barbs,
// light that has crossed one thin web, and light caught by loose barbs on the outline. The last two scatter forwards,
// so they appear when the lamp stands behind the feather. Everything else on the bird is the open sky.
struct Quill{
  n:vec3f,ng:vec3f,barb:vec3f,pigment:vec3f,web:vec3f,fringe:vec3f,bead:vec4f,gloss:vec2f,coat:f32,
}
// The far side of the outline lies in the bird's own shadow. Lit all round, the wing looked cut out with scissors.
fn litSide(turned:f32)->f32{return smoothstep(-.20,.45,turned);}
// Unpolarised light at the air-water interface. On the way out the
// whole pigment lobe sees the film, but a reflected shaft sees it at
// its own half angle. That difference matters at the tips of a wing.
fn vaneFresnel(x:f32)->f32{
  let h=sqrt(.771561+x*x);
  let s=(x-h)/(x+h);
  let p=(1.771561*x-h)/(1.771561*x+h);
  return .5*(s*s+p*p);
}
// The broad opening in the southern cloud has an angular width of
// 0.4 radians. The narrow moon remains at the bearing of its shadow.
// A wet feather sees the opening in its own local tangent frame.
fn rainWing(n:vec3f,ng:vec3f,v:vec3f,barb:vec3f,paint:vec3f,film:f32,rough:f32,
    comb:f32,ao:f32,shaft:f32,sky:vec3f,image:vec3f,shade:f32)->vec3f{
  let face=unit(mix(ng,n,.89));
  let nv=saturate(dot(face,v));
  let power=roofsLight;
  let clouds=wardRift;
  let h=unit(v+clouds);
  // The circular opening broadens both lobes, allowing energy on
  // either side of the half-vector even on the smooth outer web.
  let spread=.10;
  let coat=sqrt(square(.153*.153)+square(spread));
  let base=sqrt(square(.353*.353)+square(spread));
  let reflection=vaneLobe(v,clouds,h,face,barb,.79*base,1.27*base);
  let water=vaneLobe(v,clouds,h,face,barb,coat,coat);
  let rain=.755*saturate(.42+1.64*film);
  let nl=saturate(dot(face,clouds));
  let vh=saturate(dot(v,h));
  let fr=vaneFresnel(nv);
  let mirror=vaneFresnel(vh);
  let below=.041+.959*pow5(1.-nv);
  let strength=1.-rain*fr;
  let slope=mix(.087,.34,rough);
  let mask=2.*nv/max(.001,nv+sqrt(mix(square(slope),1.,nv*nv)));
  // The beam already has Smith masking in vaneLobe. Only the
  // reflected environment needs a mask integrated over the sky.
  let rim=(.47+.53*ao)*(.78+.22*comb);
  let canopy=image*(below*strength*strength+rain*fr)*mask;
  let loss=1.-rain*mirror;
  let filmF=mirror/mix(.041,.85,pow5(1.-vh));
  let lobe=power*(reflection*loss*loss+water*(filmF*rain));
  let clear=vaneLobe(v,eagleSun(),unit(v+eagleSun()),face,barb,.15,.24);
  let direct=sunColor()*(shade*.0173*clear);
  let albedo=paint*vec3f(2.41,2.11,1.91);
  let incident=sky*.206+power*((1.-rain*vaneFresnel(nl))*nl/PI);
  let body=albedo*incident*(strength*(.25+.75*ao));
  // Grazing return of loose fibres above the glossy web.
  let fuzz=.28*vec3f(.753,.564,.392)*pow5(1.-vh);
  let sheen=fuzz*power*(.28+.72*nl);
  return body+(lobe+canopy+direct+sheen)*(rim*(1.-.54*shaft));
}
fn quillLight(l:vec3f,v:vec3f,q:Quill)->vec3f{
  let ahead=saturate(-dot(l,v));
  let a2=ahead*ahead;let a6=a2*a2*a2;
  var c=q.pigment*(.318*saturate(.91*dot(q.n,l)+.09));
  let turned=dot(q.ng,l);
  c+=q.web*(smoothstep(.17,-.31,turned)*(.085+.37*a2+1.72*a6*a6));
  c+=q.fringe*(litSide(turned)*(.035+.29*a2+1.18*a6));
  c+=vec3f(q.coat*vaneLobe(v,l,unit(l+v),q.n,q.barb,q.gloss.x,q.gloss.y));
  // A bead of rain holds a small image of each lamp.
  if(q.bead.w>.0){c+=vec3f(q.bead.w*pow(saturate(dot(reflect(-v,q.bead.xyz),l)),74.));}
  return c;
}
// Highlights roll off by luminance. Compressing the channels separately turned every gas lamp grey.
fn quillLimit(c:vec3f)->vec3f{return c/(1.+1.31*dot(c,luminance));}
// High over the wards the bird hangs between a dim sky and a lit town. It
// has no brighter share of that sky than the slates it crosses: a wet back
// drawn by its sheen, and the glow of the streets on whatever faces them.
// Street light at which walls have replaced half the cloud in a wet barb, and the share of it the bird takes.
const laneHalf=.05;
const laneGain=3.2;
fn overWards(p:vec3f)->f32{
  if(!dark()){return .0;}
  let clear=smoothstep(29.,47.,length(p.xz-walkCentre.xz));
  return clear*smoothstep(21.,33.,p.y)*(1.-smoothstep(96.,150.,p.y))*(1.-riverBank(p));
}
// Out of doors the whole overcast lights the bird. The paint is stored about four times darker than plumage, so here it gets its
// true reflectance: pale bases to the flight feathers, umber coverts, a golden nape. The broad light on the body is cloud lit from
// below by the town, less blue than the clear image on a wet edge, so brown stays brown inside a cold outline.
fn openPlumage(paint:vec3f,major:bool,tuft:bool,nape:f32,film:f32,ao:f32,n:vec3f,ng:vec3f,v:vec3f,facet:vec3f,r:vec3f,comb:f32,
      sky:vec3f,image:vec3f,aloft:f32)->vec3f{
  let pale=select(0.,smoothstep(.035,.10,dot(paint,luminance)),major);
  let tint=mix(mix(select(vec3f(1.42,.97,.60),vec3f(1.10,.88,.68),major),vec3f(2.5,1.38,.56),nape),vec3f(1.12,1.04,.92),pale);
  let depth=mix(4.+8.*pale,3.,nape);
  let albedo=1.-exp(-depth*paint*tint*exp(-film*vec3f(.16,.31,.52)*(1.-.7*pale)));
  let moon=eagleSun();
  let above=sky*(.72+.56*saturate(dot(n,moon)));
  let body=mix(above,dot(above,luminance)*vec3f(1.12,1.,.90),.6);
  let bright=.62+.8*exp2(-3.5*(1.-saturate(dot(r,moon))));
  let mirror=(.031+select(.35,.12,major)*film+.7*pow5(1.-saturate(dot(facet,v))))*(1.-.48*nape)*
    ((.45+.55*comb)*mix(.62,1.42,film)*(.40+.60*ao)*1.35*bright);
  // Loose barbs stand off the outline and gather the sky beyond it. Down is finer and the nape stays gold.
  let rim=1.4*pow(1.-saturate(dot(ng,v)),8.)*(.45+.55*ao)*select(1.,.75,tuft)*(1.-.8*nape)*bright;
  // Rough wet barbs shade one another at a grazing angle. Without this limit a wing seen edge-on turned to porcelain.
  return albedo*body*((.24+.76*ao)*mix(1.75,.62,aloft))+image*(mirror/(1.+1.67*mirror))+sky*(rim/(1.+1.67*rim));
}
fn nightPlumage(p:vec3f,n:vec3f,ng:vec3f,v:vec3f,paint:vec3f,rough:f32,occlusion:f32,strand:vec3f,transverse:vec3f,
      uv:vec2f,measure:vec4f,tuft:bool,retained:f32,shade:f32,sky:vec3f,head:f32)->vec3f{
  let st=fract(uv*select(vec2f(8.,4.),vec2f(6.,3.),tuft));
  let major=!tuft&&uv.x<.375;
  let u=2.*st.x-1.;let a=abs(u);let tip=st.y;
  let ind=smoothstep(-.064,.064,u)*2.-1.;
  let shaft=1.-smoothstep(.002,.025+.027*(1.-tip),a);
  let edge=max(smoothstep(.71,1.,a),smoothstep(.862,1.,tip));
  let barb=unit(strand+transverse*(ind*(select(.341,.559,major)-.217*tip*tip+.128*rough)));
  let ao=saturate((occlusion-.269)*1.368);
  let film=saturate(max(retained,f.dive.z*.9)*(.72+.52*noise(uv*vec2f(47.48,31.6)))*(1.212-.39*measure.w-.217*shaft));
  let nv=saturate(dot(n,v));
  let glance=1.-nv;
  let pixel=distance(p,f.eye.xyz)*1000./f.optic.x;
  // Umber flight feathers, tawny coverts, a golden nape. Rain deepens the pigment.
  let nape=select(.0,smoothstep(.03,.77,head),tuft);
  let brown=paint*mix(select(vec3f(1.22,.86,.56),vec3f(1.02,.80,.60),major),vec3f(2.35,1.42,.55),nape)*
    exp(-film*vec3f(.16,.31,.52));
  // Covered bases and the body are opaque. A spread primary is one web thick beyond its coverts.
  let single=select(select(.17,.035,tuft),.12+.88*smoothstep(.10,.70,tip),major);
  let open=single*(.42+1.05*saturate(3.1*(1.-measure.w)))*(1.-.90*shaft)*(.30+.70*ao);
  // The web behind the shaft is broad and thin, the one ahead of it narrow and stiff. Barbs lie in bundles across both.
  let bundle=.72+.56*noise(vec2f(st.y*37.+u*9.,u*2.3+floor(uv.x*8.)*5.1));
  let vane=mix(.52,1.34,smoothstep(-.55,.75,u))*bundle;
  let outline=glance*glance;
  // Down and frayed margins stand clear of the wing. They light up first when a lamp is behind the bird.
  let halo=outline*outline*outline*glance;
  var q:Quill;
  q.n=n;q.ng=ng;q.barb=barb;q.pigment=brown*(.35+.65*ao);
  q.web=mix(vec3f(.196,.083,.026),vec3f(.271,.155,.068),.6*edge)*(open*mix(1.,vane,select(.35,1.,major)));
  // Under the station roof lamps stand on every side, and the thin web would glow red all over.
  q.web*=1.-.6*enclosed;
  q.fringe=vec3f(.94,.73,.49)*((select(.018+.27*edge*edge,.074,tuft)*outline+.46*halo)*(.35+.65*ao));
  q.gloss=vec2f(mix(.34,.165,film),mix(.47,.295,film));
  q.coat=(.30+.86*film)*(.42+.58*square(1.-square(dot(barb,v))))*(.22+.78*ao);
  q.bead=vec4f(.0);
  if(pixel<6.4&&film>.05){
    let g=uv*select(vec2f(583.,1129.),vec2f(182.,225.),tuft)*.31;
    let cell=floor(g);
    let at=fract(g)-.5-.36*(vec2f(hash(cell+7.),hash(cell.yx-29.))-.5);
    let radius=.13+.19*hash(cell.yx+3.);
    let d=dot(at,at)/(radius*radius);
    let soft=.45+.32*pixel;
    let cover=(1.-smoothstep(1.-.5*soft,1.+soft,d))*step(.56,hash(cell+51.))*(1.-smoothstep(3.1,6.4,pixel));
    let xy=at/radius;
    q.bead=vec4f(unit(n+.95*(transverse*xy.x+strand*xy.y)),cover*film*(1.1+.7*pixel)*(.2+.8*ao));
  }
  // Overcast sky. The pigment takes the broad light, the wet barbs mirror what lies ahead of them.
  let facet=unit(mix(ng,n,.61));
  let r=reflect(-v,facet);
  let hidden=enclosed*mix(.916-.721*roofGap*smoothstep(-.424,.463,r.y),.967,enclosed);
  // Beside the great drum the church hides half the sky, and what is left is ink. Open cloud here turned the wing to frost.
  let lee=select(0.,(1.-smoothstep(24.,46.,length(p.xz-walkCentre.xz)))*smoothstep(40.,52.,p.y),dark());
  // Under the roof the wet barbs mirror the lamplit hall, which is brighter than its share of open sky.
  var image=mix(featherSky(r,rough),featherIrradiance(r)*2.6,hidden)*(1.-.82*lee);
  // Between houses the cloud is only a strip overhead. Beside the bird and below it the wet barbs mirror lit walls and a lit road,
  // so the blue leaves everything but the feathers that face straight up.
  var street=vec3f(0.);var walled=0.;
  let low=1.-smoothstep(.18,.86,r.y);
  // Integrate the open water in the downward cone. The survey still sees
  // the river under a bridge, so keep the road and the railway out of it.
  let waterShare=district(f.eagle.xz,log2(max(3.,.39*f.eagle.y))).x;
  let openReach=smoothstep(.49,.985,waterShare)*(1.-overApproach());
  let yardAt=p.xz-cannonOrigin;let yardAlong=dot(yardAt,stationAxis);
  let yard=smoothstep(-90.,10.,yardAlong)*(1.-smoothstep(330.,370.,yardAlong))*(1.-smoothstep(50.,90.,abs(dot(yardAt,vec2f(stationAxis.y,-stationAxis.x)))));
  let onWater=max(riverBank(p),openReach*(1.-yard));
  if(dark()&&p.y<32.&&enclosed<.99){
    let near=gasfall(p,streetFallMap,envFilter);
    // Out on the river there are no walls, and the shops of the wards do not reach that far.
    let water=onWater*(1.-quayNear(p));
    let shops=mix(1.,1./mix(1.,wardGas,near.ward),water);
    street=(gasColour*near.gas*shops+paneColour*near.window)*((1.-enclosed)*(1.-smoothstep(21.,32.,p.y))*(1.-.62*water));
    let lit=dot(street,luminance);
    walled=lit/(lit+laneHalf);
    image*=mix(vec3f(1.),mix(vec3f(.80,.72,.62),vec3f(.16,.13,.10),low),walled);
  }
  let fresnel=.031+.64*pow(1.-saturate(dot(facet,v)),3.3);
  let comb=square(1.-square(dot(barb,v)));
  // One level for all light on the bird (URL &feathers=, 1 as graded). It carries the fill a dark bird needs to keep its form.
  let level=birdLevel();
  let broad=(sky+riverGlow(n))*(1.-.74*lee);
  let aloft=overWards(p);
  var color=vec3f(0.);
  if(enclosed>.01){color=(brown*broad*(.10+.90*ao*ao)+image*(fresnel*(.30+.70*comb)*mix(.46,1.42,film)*(.16+.84*ao)))*2.1;}
  if(enclosed<.99){color=mix(openPlumage(paint,major,tuft,nape,film,ao,n,ng,v,facet,r,comb,broad,image,aloft),color,enclosed);}
  color*=level;
  color+=sunColor()*(shade*(1.-.78*lee))*quillLight(eagleSun(),v,q);
  // Lamps beyond the reach of the direct sum, as one broad source with a measured bearing.
  let mean=incidentLamp[1].xyz/max(.000001,incidentLamp[1].w);
  let focus=saturate(length(mean));
  let toward=mean/max(.045,length(mean));
  let across=saturate(-dot(toward,v));
  color+=incidentLamp[0].rgb*(q.pigment*(.318*(.5+.5*dot(n,mean)))
    +q.web*((.10+.42*focus*across*across)*(.62-.38*dot(ng,mean)))+q.fringe*(mix(.5,litSide(dot(ng,toward)),focus)*(.05+.33*focus*across*across)))*(1.7*level*(1.-.7*aloft));
  // The water has an open sky. The upper surface of the wing receives
  // it even where the water beneath reflects only a dark warehouse.
  let ice=unit(f.sun.xyz);
  let rimLight=quillLight(ice,v,q)*(.21+.79*ao);
  color+=quillLimit(f.beam.xyz*rimLight)*(.86*shade*(1.-enclosed));
  if(aloft>.0){
    let wet=rainWing(n,ng,v,barb,paint,film,rough,comb,ao,shaft,sky,image,shade);
    color=mix(color,level*wet,aloft*(1.-enclosed));
    // The field ends at sixty metres. Above that the town is one wide source
    // that loses little with height.
    let town=gasfall(vec3f(p.x,min(p.y-2.,55.),p.z),streetFallMap,envFilter);
    let glow=(gasColour*town.gas+paneColour*town.window)*(aloft*level*(1.-enclosed)*exp(-max(.0,p.y-57.)*.021));
    let under=saturate(.5-.5*n.y);
    let past=saturate(.5+.5*v.y);
    color+=glow*(q.pigment*(.42*under*under+.02)+q.web*(.05*past*saturate(.35+.65*ng.y))
      +q.fringe*(.7*litSide(-ng.y))+vec3f(q.coat*.034*saturate(-r.y)));
  }
  // The ring of lamps round the dome is the one bright thing ahead of the bird. It stands behind the wing as the lens sees it, so
  // it runs along the leading edges, reddens the thin webs and leaves the back alone.
  if(dark()&&p.y>52.&&p.y<86.){
    let to=walkCentre-vec3f(0.,2.5,0.)-p;let span=length(to);
    let reach=smoothstep(27.,40.,span)*(1.-smoothstep(120.,170.,span));
    var edge=q;edge.web*=vec3f(.22,.26,.32);edge.pigment*=.55;edge.coat*=.6;edge.fringe*=1.7;
    if(reach>0.){color+=quillLimit(vec3f(1.,.50,.19)*(level*reach*1500./(span*span+900.)*.30)*quillLight(to/span,v,edge));}
  }
  var lamps=vec3f(0.);
  let tile=vec2i(floor((p.xz-f.lightField.xy)*f.lightField.z));
  if(gasCount()>0u&&all(tile>=vec2i(0))&&all(tile<vec2i(i32(f.lightField.w)))){
    let cell=u32(tile.x)+u32(f.lightField.w)*u32(tile.y);
    let end=lightBins[cell+1u];
    for(var i=lightBins[cell];i<end;i++){
      let g=gas[lightBins[i]];
      let d=g.p.xyz-p;let d2=dot(d,d);
      if(d2>g.energy.w){continue;}
      let l=d*inverseSqrt(d2+.000001);
      let path=lampPath(p,select(-n,n,dot(n,l)>=.0),d,g.p.w,g.tile,g.orientation);
      let reach=screenedLight(g.sector,-d.xz)*square(1.-d2/g.energy.w)*path/(d2+g.p.w*g.p.w);
      if(reach>.0){lamps+=g.energy.rgb*(reach*quillLight(l,v,q));}
    }
  }
  // White carbon light on the wet film alone made the whole back a pale lavender. The plumage keeps its umber under the arcs, and
  // only the edges and the thin webs take their white.
  let arcs=shedSpan(p);
  color*=mix(vec3f(1.),mix(vec3f(.74,.58,.44),vec3f(.80,.69,.57),enclosed),yard);
  var dull=q;dull.coat*=.30;dull.gloss=min(vec2f(.6),q.gloss*1.5);dull.pigment*=vec3f(1.16,.98,.80);
  for(var burner=arcs.x;burner<arcs.y;burner++){
    let i=shedSlot(burner,arcs);
    let l=unit(f.arc[i].pos.xyz-p);
    let light=arcPower(p,select(-ng,ng,dot(ng,l)>.0),i,wardShadows,shadeSampler,smog);
    // A lamp behind the lens flattens a bird to chalk. From behind and beside, it draws the edges.
    if(light.r>.0){
      // Directly under an arc the light is many times what the film is set for. Wet dark feathers must not turn white there.
      let held=light/(1.+.62*dot(light,vec3f(.2126,.7152,.0722)));
      lamps+=held*quillLight(l,v,dull)*mix(1.,.24,smoothstep(-.25,.65,dot(l,v)));
    }
  }
  let docked=.92*quayNear(p);
  let river=max(onWater*(1.-smoothstep(8.,29.,p.y)),docked)*(1.-enclosed);
  if(river>.0){
    // Streaks of mercury from the cold opening overhead. The facing
    // faces on the raised primaries run in and out of the specular lobe.
    let high=unit(mix(f.sun.xyz,laneOpening,docked));
    // In the dock the strip of cloud is narrow. It draws a thin wet edge and leaves the back of the bird umber and dark.
    let skyPull=vec3f(.107,.166,.242)*mix(vec3f(1.),vec3f(.66,.53,.43),docked);
    let wetBarb=distribution(facet,v,high,.277,vec3f(.029));
    let light=skyPull*mix(.382,1.,shade)*(.364*(1.-.45*docked)*quillLight(high,v,q)+.72*(1.+1.03*docked)*wetBarb+
             1.43*pow5(1.-saturate(dot(facet,v)))*litSide(dot(facet,high))*(.16+.84*comb));
    color=mix(color,color*mix(vec3f(.463,.526,.627),vec3f(.225,.215,.215),docked)+quillLimit(light)*(.46+.54*ao),river);
    if(atTug(p)){color+=oilReturn(p).rgb*(.24*brown+.086*q.web);}
  }
  // Between the warehouses a dozen lamps stand within ten metres of the bird. Summed at full strength they paint it flat orange.
  // Against a lit road the back stays darker than the haze, as in the study, and the light belongs to its outline.
  color=color*mix(vec3f(1.),vec3f(.27,.245,.225),walled)+quillLimit(lamps*(mix(2.4,.914,river)*(1.-.68*docked)*level*(1.-.66*walled)));
  if(walled>0.){
    // What the whole street sends back: a sheen along the wet barbs, light through loose barbs on the outline with the bright road
    // beyond them, and a little on the pigment that faces down.
    let under=saturate(.5-.5*n.y);
    color+=quillLimit(street*(laneGain*level))*(vec3f(.24*fresnel*(.30+.70*comb)*(.35+.65*film)*low*(.25+.75*ao))
      +q.fringe*(2.1*(.30+.70*litSide(-ng.y)))+q.web*(.34*saturate(.5+.5*v.y))+q.pigment*(.02+.22*under));
  }
  if(highWalk(p)){
    // The wet upper contour reflects the break in the cloud while
    // the transmitted amber radiance is strongest across a single web.
    let t=walkAddress(p);
    let focusWalk=(1.-smoothstep(4.,12.7,abs(p.y-walkCentre.y)))*
        (1.-smoothstep(4.4,12.31,abs(length(p.xz-walkCentre.xz)-22.179)));
    let under=warmGallery(p,t);
    var nearGas=vec3f(.0);
    let first=u32(t+.5)-1u;
    for(var k=0u;k<3u;k++){
      let i=k+first;
      let jet=jetPosition(i).xyz-p;
      let rho=length(jet);
      let gain=burnerPower(i,-jet,rho,false);
      let inc=jet/max(.001,rho);
      let scattered=quillLight(inc,v,q);
      let glow=distribution(n,v,inc,.19,vec3f(.024))*q.coat;
      nearGas+=gain*(scattered+.305*glow);
    }
    // The high break illuminates the shoulders of the vane. The
    // reflection spreads across the barbs and narrows along the shaft.
    let grazing=1.-saturate(dot(facet,v));
    let splay=pow5(grazing)*litSide(dot(facet,highKey))*(.29+.71*ao);
    let sheen=distribution(facet,v,highKey,.274,vec3f(.028))*(.37+.63*ao);
    let edgeLight=highLight*(.268*quillLight(highKey,v,q)+1.01*sheen+
          splay*(.187+.517*film)*(.56+.44*bundle));
    let directKey=mix(.084,1.,keyOpening(p));
    // On the wet ends the moon fits into a much narrower mirror than the
    // diffuse cloud. The drum and each lamp bracket can cut that ray.
    let narrow=vaneLobe(v,highKey,unit(v+highKey),facet,barb,.079+.052*rough,.148+.092*rough);
    let flash=highLight*(narrow*(.23+1.6*film)*(.3+.7*ao)*(.55+.97*edge+.41*tip));
    let local=quillLimit(nearGas*cloisterGas*.44+(edgeLight*.305+flash)*directKey);
    let returnLight=under*cloisterGas*(brown+.24*q.web)*.24;
    let fill=vec3f(.208,.364,.536)*color;
    color=mix(color,fill+local+returnLight,focusWalk);
  }
  // Lit streets shine up through the primaries when the bird is over the roofs.
  if(p.y>19.){
    let height=max(13.,p.y-12.);
    let red=streetFlux(p.xz+height*r.xz*.79,height*1.508);
    // Where the web has already received the traced town, keep
    // only the light through the other, unmeasured hemisphere.
    let disk=smoothstep(19.,43.,p.y)*(1.-smoothstep(137.,263.,p.y))*(1.-.84*aloft);
    // Gas is amber before it meets the web. Taking the red of the web twice, and strongly, turned the whole bird salmon.
    color+=vec3f(.064,.033,.0135)*(red*disk*(1.-enclosed)*(1.-.45*overLudgate()))*(brown*(.62-.38*n.y)+q.web*mix(.75,1.9,smoothstep(63.,69.,p.y))+q.fringe*1.4);
  }
  // The traced street ends where the road turns up to the bridge. Past the last of its lamps the bird was a hole in the picture.
  let covered=litStreet(p)*(1.-smoothstep(296.,322.,p.x));
  if(covered>.0){
    color=mix(color,litQuill(p,v,q,facet,ao)+.043*color,covered);
  }
  if(film>.012&&p.y>-.174){
    let layer=select(1.,smoothstep(-.113,.063,p.y-waterLevelAt(p.xz)),p.y<.23);
    return soakedVane(uv,tuft,v,n,transverse,strand,film*layer,pixel,shade,image*(.66*level)*(1.-.86*covered),color);
  }
  return color;
}
