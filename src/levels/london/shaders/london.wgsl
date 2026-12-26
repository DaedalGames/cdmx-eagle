// Winter light over the Pool. Geometry, rig and lens use the same carrier
// formats as the first two cities. Local fields follow the measured docks.
struct Matter {
  base:vec4f, hearth:vec4f, day:vec4f, period:vec4f, scale:vec4f, wear:vec4f,
}
@group(0) @binding(11) var<storage,read> lightBins:array<u32>;
@group(0) @binding(6) var<storage,read> matter:array<Matter>;
@group(0) @binding(7) var<storage,read> bones:array<mat4x4f>;
@group(0) @binding(8) var<storage,read> gas:array<Mantle>;
@group(0) @binding(9) var clouds:texture_2d_array<f32>;
@group(1) @binding(0) var wardShadows:texture_depth_2d_array;
@group(1) @binding(1) var closeShadows:texture_depth_2d;
@group(1) @binding(2) var shadeSampler:sampler_comparison;
@group(1) @binding(3) var skyShadows:texture_depth_2d;
@group(2) @binding(6) var wingShadows:texture_depth_2d;
@group(1) @binding(8) var<storage,read> incidentLamp:array<vec4f,12>;
@group(1) @binding(7) var smog:texture_2d_array<f32>;
@group(1) @binding(5) var wingWake:texture_2d_array<f32>;
@group(2) @binding(0) var mirrorColour:texture_2d<f32>;
@group(2) @binding(1) var mirrorDepth:texture_depth_2d;
@group(2) @binding(2) var smoothTex:sampler;
fn dark()->bool{return f.hearth.x>.5;}
fn hour()->f32{return f.hearth.x;}
fn gasCount()->u32{return u32(f.hearth.y);}
fn dusk(a:vec3f,b:vec3f)->vec3f{return mix(a,b,hour());}
fn plane(t:vec3f)->vec3f{return vec3f(ndcToUv(t.xy),t.z);}
fn skyRay(uv:vec2f)->vec3f{
  let h=f.inv*vec4f(2.*uv.x-1.,1.-2.*uv.y,0.,1.);
  return unit(h.xyz-h.w*f.eye.xyz);
}
// Overcast Soil, photographed in linear radiance. Project the lower
// cloud from a point above the Pool. Multiplying by elevation before
// normalising gives finite parallax even on a horizontal sight line.
// The reflected and direct views query the same moving field.
fn stratus(origin:vec3f,d:vec3f)->vec3f{
  let travel=origin.xz-vec2f(618.,-25.)-f.eye.w*vec2f(3.61,2.17);
  let a=travel*max(.0,d.y)/max(761.,1472.-origin.y);
  let dir=unit(d+vec3f(a.x,.0,a.y));
  let uv=vec2f(.5+(atan2(dir.z,dir.x)+1.269)/TAU,.5-asin(clamp(dir.y,-1.,1.))/PI);
  let pic=textureSampleLevel(clouds,envFilter,uv,2,0.);
  let low=16.*pic.rgb*pic.rgb*pic.a*pic.a;
  let density=dot(low,luminance);
  let edge=smoothstep(.43,1.41,density);
  // Separate the blue underside from the nearly neutral folds of
  // sunlit vapour. Keep the exposure continuous across the terminator.
  let colour=mix(vec3f(.256,.361,.487),vec3f(.52,.616,.709),edge);
  return low*colour*(1.-.294*smoothstep(.407,.922,d.y));
}
// Rotate the measured high cloud until its brightest patch (1227,294
// in the 2048 x 1024 RGBM vault) is centred on the astronomical light.
// The lower, wind-borne layer moves through that fixed direction.
fn moonVault(d:vec3f)->vec3f{
  let axis=vec2f(.97478928,.22312746);
  let along=dot(d.xz,axis);
  let h=along*.99893262+d.y*.04619121;
  let q=d.xz+axis*(h-along);
  let y=d.y*.99893262-along*.04619121;
  let uv=vec2f(.5+(atan2(q.y,q.x)+.39930854)/TAU,.5-asin(clamp(y,-1.,1.))/PI);
  let v=textureSampleLevel(clouds,envFilter,uv,1,0.);
  return 32.*v.rgb*v.rgb*v.a*v.a;
}
fn winterBank(origin:vec3f,d:vec3f)->vec3f{
  let moon=moonVault(d);
  let mu=max(.0,dot(d,f.sun.xyz));
  // Extend the view ray to the underside of the sheet. Homogeneous
  // coordinates keep the grazing ray finite. This point also supplies
  // the aperture in highLayer() when the viewer looks into the light.
  let room=358.-origin.y;
  let span=max(21.,room);
  let drift=origin.xz-vec2f(91.,-32.)-f.eye.w*vec2f(3.61,2.17);
  let level=max(.0,d.y);
  let xz=d.xz+drift*(level/span);
  let ray=unit(vec3f(xz.x,5.58*level,xz.y));
  let tile=vec2f(.5+(atan2(ray.z,ray.x)+2.096)/TAU,.5-asin(clamp(ray.y,-1.,1.))/PI);
  let cap=textureSampleLevel(clouds,envFilter,tile,2,0.);
  let folds=dot(16.*cap.rgb*cap.rgb*cap.a*cap.a,luminance);
  let thin=smoothstep(.539,2.617,folds);
  let lining=smoothstep(1.84,4.31,folds);
  // At a shallow angle the sight line crosses a train of cloud banks.
  // Preserve the photographic folds, integrate the small openings.
  var trans=.171;
  let through=smoothstep(.104,.318,level);
  if(through>.0){
    let hit=origin.xz+d.xz*(span/level);
    trans=mix(trans,scud(hit),through);
  }
  let needle=exp2(-29.*(1.-mu));
  let light=trans*(.083+.917*needle);
  let deep=vec3f(.047,.036,.031);
  let roll=vec3f(.429,.354,.288)*thin;
  let silver=vec3f(.671,.587,.541)*lining;
  let soft=(deep+roll+silver)*(.691+.399*trans+.453*pow5(mu));
  let high=moon*vec3f(.76,.829,.891);
  let clear=mix(soft,high,light)+needle*(.238+.319*thin)*trans;
  // The underside beyond the spires receives the measured upward
  // flux of the city seen below it. Dense cloud bounces more back.
  let cone=min(1048.,span/max(.065,level));
  let basin=streetFlux(origin.xz+d.xz*cone,256.);
  let haze=basin*(.382+.618*smoothstep(.236,.721,basin));
  let flux=haze*(1.-smoothstep(.058,.363,level))*(1.-.77*trans);
  let amber=vec3f(.424,.12,.025)*flux*(1.-.642*thin);
  return mix(high,clear+amber,smoothstep(0.,86.,room));
}
fn cloudsFrom(origin:vec3f,d:vec3f)->vec3f{
  if(dark()){return winterBank(origin,d);}
  let yaw=.314159;
  let dir=unit(d);
  let uv=vec2f(.5+(atan2(dir.z,dir.x)+yaw)/TAU,.5-asin(clamp(dir.y,-1.,1.))/PI);
  let v=textureSampleLevel(clouds,envFilter,uv,0,0.);
  let natural=64.*v.rgb*v.rgb*v.a*v.a;
  let lead=stratus(origin,d);
  // Look *through* the wet cloud, never along a zero-thickness sheet.
  // At grazing angles the visible ray integrates many kilometres of
  // cloud. Only the direct solar path has a well-defined piercing point.
  // A photograph supplies the fine edges on both sides of that opening.
  let mu=saturate(dot(d,f.sun.xyz));
  let gap=stormWindow(origin,f.sun.xyz);
  let broad=pow5(mu);
  let lower=1.-smoothstep(.102,.472,d.y);
  let key=exp2(-21.7*(1.-mu))*(.24+.76*gap);
  let grey=dot(lead,luminance);
  let open=smoothstep(.223,.669,grey);
  let under=mix(lead,lead*vec3f(1.73,1.182,.843),lower*broad);
  let haze=vec3f(.103,.128,.164)*(.333+.446*lower);
  let trans=.043+.056*lower+.114*broad+.451*key+(.071+.243*key)*open;
  let silver=natural*mix(vec3f(.71,.81,.889),vec3f(1.),broad);
  return mix(under+haze,silver,saturate(trans));
}
fn horizon(d:vec3f)->vec3f{
  let lobe=pow(max(.0,dot(d,f.sun.xyz)),12.);
  let reverse=1.-smoothstep(-.681,.238,dot(d,f.sun.xyz));
  return dusk(mix(vec3f(.35,.33,.322),vec3f(.157,.197,.259),reverse)+lobe*vec3f(.103,.083,.064),
             vec3f(.017,.022,.033)+vec3f(.005,.002,.001)*lobe);
}
fn overcast(d:vec3f,disc:f32)->vec3f{
  if(stormSeason()){
    let city=litStreet(f.eye.xyz);
    let field=nightVault(d,disc);
    return mix(field,field*vec3f(.75,.84,.93)+vec3f(.00076,.00089,.00144),city);
  }
  var image:vec3f; // night-steam: squall.wgsl on the Christmas night
  if(squallLevel()>0.){image=squallBank(f.eye.xyz,d,disc);}else{image=cloudsFrom(f.eye.xyz,d);}
  let reverse=1.-smoothstep(-.74,.219,dot(d,f.sun.xyz));
  let sky=reverse*(.122+.878*smoothstep(.884,1.671,image.b/max(.001,image.r)));
  let cloud=image*dusk(mix(vec3f(.591,.528,.450),vec3f(.41,.50,.582),sky),vec3f(.081,.129,.218));
  let forward=max(0.,dot(d,f.sun.xyz));
  let height=d.y*(1.+.582*reverse);
  let h=.719*smoothstep(.007,.101,height)+.281*smoothstep(.019,.226,height);
  let light=vec3f(1.,.835,.603)*(pow(forward,53.)*.093+pow(forward,346.)*.032+pow(forward,1781.)*.0037*disc);
  let graded=mix(cloud*clamp(pow(max(.004,dot(cloud,luminance)),.296),.58,1.45),cloud,hour());
  if(squallLevel()>.0){
    let smoke=vec3f(.0088,.0131,.0236)+vec3f(.0048,.0023,.0008)*forward;
    let reach=.62*smoothstep(.003,.074,height)+.38*smoothstep(.017,.207,height);
    return mix(smoke,graded,reach);
  }
  return mix(horizon(d),graded,h)+light*(1.-hour());
}
fn obscuration(clip:vec4f,field:texture_depth_2d,bias:f32)->f32{
  let p=plane(clip.xyz/clip.w);
  let edge=max(abs(p.x-.5),abs(p.y-.5));
  if(edge>.499||p.z<.0||p.z>=1.){return 1.;}
  return textureSampleCompareLevel(field,shadeSampler,p.xy,p.z-bias);
}
// A low-frequency approximation to the visible upper hemisphere. The
// overhead shadow map separates the deck from the intrados and suppresses
// lamps seen through a roof. Integrate the visibility over a physical area,
// not a hard binary edge crossing each dressed stone on the vertical wall.
fn headroom(p:vec3f)->f32{
  let shot=f.shadow[2]*vec4f(p,1.);
  let edge=max(abs(shot.x),abs(shot.y));
  let local=obscuration(shot,skyShadows,.00055);
  if(edge<.672){return local;}
  let deep=basinRoof(p,wardShadows,shadeSampler);
  return mix(local,deep,smoothstep(.672,.986,edge));
}
fn vault(p:vec3f,n:vec3f)->f32{
  let u=p+.262*n+vec3f(0.,.071,0.);
  let L=f.shadow[2]*vec4f(u,1.);
  let p0=plane(L.xyz/L.w);
  let edge=max(abs(L.x),abs(L.y));
  if(edge>.987){return basinRoof(p+.85*n,wardShadows,shadeSampler);}
  let d=vec2f(.00145,.00093);
  let b=vec2f(-d.y,d.x);
  var value=textureSampleCompareLevel(skyShadows,shadeSampler,p0.xy,p0.z-.00055)*.264;
  value+=textureSampleCompareLevel(skyShadows,shadeSampler,p0.xy+d,p0.z-.00055)*.184;
  value+=textureSampleCompareLevel(skyShadows,shadeSampler,p0.xy-d,p0.z-.00055)*.184;
  value+=textureSampleCompareLevel(skyShadows,shadeSampler,p0.xy+b,p0.z-.00055)*.184;
  value+=textureSampleCompareLevel(skyShadows,shadeSampler,p0.xy-b,p0.z-.00055)*.184;
  if(edge>.672){
    return mix(value,basinRoof(p+.85*n,wardShadows,shadeSampler),smoothstep(.672,.987,edge));
  }
  return value;
}
fn lampPath(p:vec3f,n:vec3f,delta:vec3f,radius:f32,tile:vec4f,spin:vec4f)->f32{
  var access=1.;
  if(tile.z>.5){
    let l=unit(delta);
    let bias=(.006+.015*length(delta))*(1.-saturate(dot(n,l)));
    access=.043+.957*wickVisibility(n*bias-delta,tile,spin);
    if(tile.w<.0001){return access;}
  }
  if(delta.y<1.1){return access;}
  let high=headroom(p+delta+vec3f(0.,radius+.832,0.));
  if(high<.03){return access;}
  let first=headroom(p+.19*n+.183*delta);
  let mid=headroom(p+.498*delta);
  let close=headroom(p+.759*delta);
  let blocked=1.-min(first,min(mid,close));
  return access*(1.-high*blocked*smoothstep(1.1,2.87,delta.y)*.993);
}
// Integrated over the registered London HDRs by tools/dome-light.py.
fn dayScatter(d:vec3f)->vec3f{
  return max(vec3f(0.),
       vec3f(0.24420261,0.24246485,0.25093484)
      +vec3f(0.16544839,0.09581468,0.03755865)*(d.x)
      +vec3f(0.22205385,0.23616564,0.25898113)*(d.y)
      +vec3f(0.03768753,0.01952204,0.00768451)*(d.z)
      +vec3f(0.09749735,0.06338935,0.03655996)*(d.x*d.x)
      +vec3f(-0.02404417,-0.01307484,-0.00146997)*(d.y*d.y)
      +vec3f(0.12359102,0.09184711,0.05422281)*(d.x*d.y)
      +vec3f(0.05555278,0.03792075,0.02800820)*(d.x*d.z)
      +vec3f(0.03167473,0.02542731,0.01804315)*(d.y*d.z));
}
fn nightScatter(d:vec3f)->vec3f{
  return max(vec3f(0.),
       vec3f(0.01156867,0.01772872,0.03060673)
      +vec3f(0.00381840,0.00648635,0.01132587)*(d.x)
      +vec3f(0.01196944,0.01873813,0.03271155)*(d.y)
      +vec3f(0.00015001,0.00170025,0.00440757)*(d.z)
      +vec3f(0.00178466,0.00263392,0.00379799)*(d.x*d.x)
      +vec3f(0.00036349,0.00090274,0.00184282)*(d.y*d.y)
      +vec3f(0.00244172,0.00444357,0.00814670)*(d.x*d.y)
      +vec3f(0.00199966,0.00324677,0.00603734)*(d.x*d.z)
      +vec3f(0.00017719,0.00130803,0.00325439)*(d.y*d.z));
}


// The single ray to zenith is blocked just below projecting eaves.
// The rest of the upper hemisphere may still be visible across a
// broad river or through a gap on the opposite side of the street.
// Project receiver-relative probes into the overhead depth field.
fn wallOpening(p:vec3f,n:vec3f,zenith:f32)->f32{
  let slope=1.-smoothstep(.184,.734,abs(n.y));
  if(slope<.004){return zenith;}
  let forward=normalize(vec3f(n.x,0.,n.z));
  let tangent=vec3f(-forward.z,0.,forward.x);
  let mid=p+forward*4.23+vec3f(0.,4.72,0.);
  let doorway=headroom(p+forward*1.34+vec3f(0.,1.66,0.));
  let flank=headroom(mid+2.30*tangent)+headroom(mid-2.30*tangent);
  let beyond=headroom(p+forward*10.47+vec3f(0.,5.31,0.));
  let partial=.296*doorway+.237*flank+.230*beyond;
  return mix(zenith,partial,.885*slope);
}
// A receiver under a bridge sees the sky in the tide beyond the road.
// Intersect the reflected moon direction with the water, then integrate
// the solid shadow across a patch of restless water. The wake buffer is
// shared with the wings and is ready before either pass over the stones.
fn waterDeflection(q:vec2f)->vec2f{
  let k=max(abs(q.x-f.lake.x),abs(q.y-f.lake.y));
  let hull=tideAtWing(q).xy*(1.-smoothstep(32.,45.9,k));
  let chopXY=chop(q-f.eye.w*vec2f(.68,.14),.103).xy;
  return .093*chopXY+clamp(hull,vec2f(-.18),vec2f(.18));
}
fn moonOnStone(p:vec3f,n:vec3f)->vec3f{
  let distance2=dot(p-f.focus.xyz,p-f.focus.xyz);
  if(p.y<=.0||p.y>18.||n.y>.305||distance2>=171.*171.){return vec3f(.0);}
  let l=f.sun.xyz;
  let ray=vec3f(l.x,-l.y,l.z);
  let along=saturate(dot(n,ray));
  if(along<.001){return vec3f(.0);}
  let q=p.xz+l.xz*(p.y/l.y);
  let wet=district(q,.76).x*district(mix(p.xz,q,.42),.51).x;
  if(wet<.01){return vec3f(.0);}
  let reach=wet*(1.-smoothstep(122.*122.,171.*171.,distance2));
  let axis=normalize(l.xz);
  let right=vec2f(-axis.y,axis.x);
  let width=.35+.106*p.y;
  let wave=waterDeflection(q);
  let spot=q-(2.12*p.y)*wave;
  let hit=vec3f(spot.x,.039,spot.y);
  let across=width*vec3f(right.x,.0,right.y);
  let trail=width*1.38*vec3f(axis.x,.0,axis.y);
  let up=vec3f(.0,1.,.0);
  let gate=.328*visibility(hit,up)+.168*(visibility(hit+trail,up)+visibility(hit-trail,up)
        +visibility(hit+across,up)+visibility(hit-across,up));
  if(gate<=.0){return vec3f(.0);}
  let incidence=clamp(l.y-dot(wave,l.xz),.4,.94);
  let reflected=waterReflectance(incidence);
  let scatter=mix(.52,1.,1.-smoothstep(11.,18.,p.y));
  return f.beam.xyz*(along*reach*gate*solarDimmer(hit)*scatter*reflected/PI);
}

// A vertical bank receives broad skylight and a smaller return from
// the water. Use a footprint in the outward hemisphere so both the
// direct and the mirrored object read the same light field.
fn bankLight(p:vec3f,n:vec3f,zenith:f32)->vec3f{
  let height=max(.0,p.y);
  if(height>83.){return vec3f(.0);}
  let size=10.5+.97*height;
  let at=(p.xz+n.xz*(size*.684)-f.probes.xy)*f.probes.zw;
  let uv=clamp(at,vec2f(.007),vec2f(.993));
  let water=textureSampleLevel(quays,envFilter,uv,log2(size*.25)).x;
  let seen=water*(.667+.333*zenith)*(1.-smoothstep(21.,83.,height));
  let side=1.-.786*smoothstep(.368,.971,abs(n.y));
  // Exposed faces already receive the open sky. The lower hemisphere
  // contributes the silt colour and the water's grazing Fresnel return.
  // Keep the established warm secondary light for sheltered soffits.
  let open=zenith*smoothstep(-.62,-.078,n.y);
  // Broad return from turbid water. The strong directional reflection
  // is integrated independently below. Diffuse water should never
  // illuminate an unlit facade more than an open hemisphere of sky.
  let returnSky=vec3f(.091,.102,.105)*(.43+.57*zenith)*(1.-.25*open);
  let diffuse=dusk(returnSky,vec3f(.0058,.0097,.0162))*(seen*side);
  if(dark()||height>18.||seen<.011||n.y>.284){return diffuse;}
  // A low ray can reach the intrados after reflecting from the river
  // beyond the arch. Integrate its aperture across the rough water,
  // keeping the reflected bearing fixed to the sun in both views.
  let l=f.sun.xyz;
  let ray=vec3f(l.x,-l.y,l.z);
  let nl=saturate(dot(n,ray));
  if(nl<.001){return diffuse;}
  let hit=p+ray*(height/l.y);
  let source=district(hit.xz,.86).x;
  let channel=district(mix(p.xz,hit.xz,.303),.59).x;
  let path=source*channel*seen*(1.-smoothstep(10.,18.,height));
  if(path<.001){return diffuse;}
  let outward=unit(vec3f(l.x,0.,l.z));
  let sideAxis=vec3f(-outward.z,0.,outward.x);
  let delta=(.39+.229*height)*(.789*outward+.572*sideAxis);
  let up=vec3f(0.,1.,0.);
  let access=.412*visibility(hit,up)+.294*(visibility(hit-delta,up)+visibility(hit+delta,up));
  if(access<=.0){return diffuse;}
  let reflectance=.021+.979*pow5(1.-l.y);
  let energy=nl*path*access*solarDimmer(hit)*reflectance*(.673/PI);
  return diffuse+f.beam.xyz*energy;
}
fn wetSky(p:vec3f,ray:vec3f,rough:f32)->vec3f{
  // The solar disk is already accounted for in distribution(). Blurring
  // an HDR sky with the microfacet cone excludes that delta source here.
  let broad=mix(dusk(vec3f(.364,.398,.438),vec3f(.021,.030,.049)),horizon(ray),1.-smoothstep(.02,.46,ray.y));
  if(rough>.56){return broad;}
  if(stormSeason()){
    // Parallax of the reflecting point relative to the optical centre.
    // The very distant field wraps once per 3072 metres.
    let top=max(.0,ray.y);
    let moved=unit(ray+clamp(p-f.focus.xyz,vec3f(-181.),vec3f(181.))*(top/max(73.,247.-p.y)));
    let weather=stormView(moved);
    let overhead=weather.rgb+vec3f(.035,.062,.112)*weather.a;
    let local=mix(horizon(ray),min(overhead,7.11*broad),smoothstep(-.047,.179,ray.y));
    return mix(local,broad,smoothstep(.083,.57,rough));
  }
  let cloud=cloudsFrom(p,ray)*dusk(vec3f(.59,.54,.476),vec3f(.081,.129,.218));
  let local=mix(horizon(ray),min(cloud,6.29*broad),smoothstep(-.047,.214,ray.y))+breakGlow(ray); // night-steam
  return mix(local,broad,smoothstep(.101,.56,rough));
}
fn filteredSky(ray:vec3f,rough:f32)->vec3f{
  return wetSky(f.eye.xyz,ray,rough);
}
// The underside of the railway is open to a long reach of water on
// each side. Zenith visibility alone blacks out the castings. Trace
// the lower part of the sky lobe past the outermost plate at +/-20.055 m.
// A ray which enters the tide sees the sky through a second moving lobe.
fn wharfSky(p:vec3f,r:vec3f,rough:f32,side:vec2f,bank:f32)->vec3f{
  let toward=dot(r.xz,side);
  let run=max(.0,20.055-bank*sign(toward))/max(abs(toward),.041);
  let high=p.y+run*r.y;
  let head=9.7216-smoothstep(.0,107.06,abs(dot(p.xz-cannonOrigin,stationAxis)))*.2032;
  let through=(1.-smoothstep(head-.431,head+.217,high));
  let free=smoothstep(19.307,20.027,bank*sign(toward));
  let gate=mix(through,1.,free);
  let radius=.044+.68*rough*rough;
  let sky=smoothstep(.016-radius,.161+radius,r.y);
  var response=vec3f(.0);
  if(sky*gate>.001){
    let check=p+r*(run+15.7);
    let clear=headroom(check)*headroom(p+r*(run+37.5));
    response+=gate*sky*clear*wetSky(p,r,rough);
  }
  let water=smoothstep(-.082-radius,.091+radius,-r.y);
  if(water>.001&&p.y>.0){
    let span=min(74.,p.y/max(.063,-r.y));
    let q=p.xz+r.xz*span;
    let aperture=district(q,.76).x*district(mix(p.xz,q,.369),.39).x;
    if(aperture>.013){
      let lean=waterDeflection(q);
      let w=normalize(vec3f(-lean.x,1.,-lean.y));
      let gaze=reflect(r,w);
      let meet=vec3f(q.x,.025,q.y);
      let past=max(.0,run-span);
      let freeSky=headroom(meet+gaze*(past+26.5))*(1.-smoothstep(head-1.03,head+.38,past*gaze.y));
      let incidence=max(.087,-dot(r,w));
      let sheen=waterReflectance(incidence)*freeSky;
      let incoming=wetSky(meet,gaze,max(.397,rough));
      response+=water*aperture*sheen*incoming;
    }
  }
  return response;
}
fn visibility(p:vec3f,n:vec3f)->f32{
  let a=f.shadow[0]*vec4f(p+n*.128,1.);
  let b=f.shadow[1]*vec4f(p+n*.033,1.);
  let edge=max(max(abs(b.x),abs(b.y)),2.*abs(b.z-.5));
  if(edge<.819){return obscuration(b,closeShadows,.000107);}
  let coarse=districtSun(p+.578*n,vec3f(a.xy,a.z-.000156),wardShadows,shadeSampler);
  if(edge>.996){return coarse;}
  let fine=obscuration(b,closeShadows,.000107);
  return mix(fine,coarse,smoothstep(.819,.993,edge));
}
fn air(col:vec3f,p:vec3f)->vec3f{
  if(f.screen.z<1.5){return col;}
  let distanceM=length(p-f.eye.xyz);
  let d=(p-f.eye.xyz)/max(.001,distanceM);
  let nearWater=exp(-max(0.,.493*(p.y+abs(f.eye.y)))*.22);
  let k=max(.0,distanceM-11.)*(mix(.00046,.00061,hour())+.00034*nearWater);
  return mix(col,horizon(d),1.-exp(-k));
}
fn pecan(p:vec3f)->f32{
  return noise(p.xz*.469+p.y*.281)*.623+noise(p.xy*.171-p.z*.331)*.377;
}
// Both emissive coatings and masonry are viewed from the river too.
// World space keeps streaks continuous across individual quoins. The
// vertical frequency is .19 of the horizontal, as on quarry.py's wash.
@group(2) @binding(9) var occupancy:texture_3d<u32>;
@group(2) @binding(10) var transport:texture_3d<f32>;
fn indoorReturn(p:vec3f,n:vec3f,ray:vec3f,diff:vec3f,spec:vec3f,rough:f32)->vec3f{
  if(!dark()){return vec3f(0.);}
  let field=reflectedCity(p+n*.71,occupancy,transport,envFilter);
  let l=field.axis;
  let energy=field.energy;
  let u=clamp(dot(l,n),-1.,1.);
  let diffuse=max(.0,.25+.5*u+.25*square(max(.0,u)));
  let glance=clamp(dot(l,ray),-1.,1.);
  var reflected=max(.0,.235+.687*glance+.96*square(max(.0,glance)));
  // The stored first moment points back to the pane or first bounce.
  // A single well-defined source can streak across a wet surface. Fit a
  // spherical lobe to that moment, widening it with the GGX slope variance.
  // Bound concentration for the two-metre probes and unresolved sashes.
  let m2=min(1.,dot(l,l));
  if(m2>.09&&rough<.85){
    let m=sqrt(m2);
    let k=m*(3.-m2)/(1.-.819*m2+1.25*m2*square(square(rough)));
    let focused=.5*k*exp(k*(min(1.,glance/m)-1.))/(1.-exp(-2.*k));
    let weight=smoothstep(.09,.64,m2)*(1.-smoothstep(.37,.85,rough));
    reflected=mix(reflected,focused,weight);
  }
  return energy*(diff*diffuse*1.29+spec*reflected*1.47);
}
// Beyond the reach of single lamps a street is still lit from end to end.
// Near them this adds only the part they drop: their far tails and the light
// thrown up from the paving on to eaves, stacks and gables.
@group(2) @binding(12) var streetFallMap:texture_3d<f32>;
fn streetReturn(p:vec3f,n:vec3f,ray:vec3f,diff:vec3f,spec:vec3f)->vec3f{
  if(!dark()||p.y>66.){return vec3f(0.);}
  let field=gasfall(p+n*2.6+vec3f(0.,.5,0.),streetFallMap,envFilter);
  if(field.gas<.00005){return vec3f(0.);}
  let far=smoothstep(140.,250.,length(p-f.focus.xyz));
  let face=saturate(.5-.5*field.rise*n.y);
  let seen=saturate(.42-.58*field.rise*ray.y);
  return gasColour*(field.gas*mix(mix(.60,1.25,field.ward),1.,far)/PI)*(diff*face+spec*(.62*seen));
}
@group(2) @binding(7) var weathering:texture_3d<f32>;
fn skyResponse(optical:vec2f)->vec2f{
  let level=min(3u,textureNumLevels(quays)-1u);
  let uv=clamp(1.+32.*optical,vec2f(1.5),vec2f(32.5))/vec2f(textureDimensions(quays,level));
  return textureSampleLevel(quays,envFilter,uv,f32(level)).ga;
}
fn rainField(p:vec3f,dx:vec3f,dy:vec3f,k:vec3f)->vec4f{
  let a=dx*k;let b=dy*k;
  let level=.5*log2(max(.0001,4096.*max(dot(a,a),dot(b,b))));
  return textureSampleLevel(weathering,repeatTex,p*k,max(.0,level));
}
fn grime(w:f32)->vec3f{
  let dense=vec3f(.26,.226,.195);
  let worn=vec3f(.73,.711,.67);
  let pale=vec3f(1.18,1.2,1.22);
  return dense+vec3f(.173,.151,.138)*(saturate((w-.24)/.14)-1.)+
    (worn-dense)*saturate((w-.38)/.08)+(pale-worn)*saturate((w-.46)/.09)+
    vec3f(.43,.36,.28)*saturate((w-.55)/.138);
}
fn oxidation(w:f32)->f32{
  return .29+.26*saturate((w-.25)/.155)+.64*saturate((w-.405)/.125)+.71*saturate((w-.53)/.19);
}
fn distribution(n:vec3f,v:vec3f,l:vec3f,rough:f32,f0:vec3f)->vec3f{
  let nv=max(.018,dot(n,v));let nl=max(.0,dot(n,l));
  let h=unit(v+l);let nh=saturate(dot(h,n));let hv=saturate(dot(h,v));
  let F=mix(f0,vec3f(1.),pow5(1.-hv));
  let a2=square(max(.0064,square(rough)));
  let D=ggxDensity(nh,a2,1e-8);
  let V=.5/(smithDenominator(nv,nl,a2)+1e-7);
  return min(vec3f(12.),F*D*V*nl);
}
// Vector irradiance of an edge of the opening, on the receiving
// hemisphere. The subtended angle stays finite at the sill, where a
// sampled point proxy would produce a hot spot or miss the return.
fn openingEdge(a:vec3f,b:vec3f)->vec3f{
  let wedge=cross(a,b);
  let span=max(.000001,length(wedge));
  return wedge*(atan2(span,dot(a,b))/span);
}
fn aisleReturn(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f,g:Mantle,fade:f32)->vec3f{
  let delta=g.p.xyz-p;
  let side=vec3f(g.orientation.x,.0,g.orientation.y);
  let depth=-dot(delta,side);
  if(depth<=.003){return vec3f(.0);}
  let r=.5*g.orientation.z;
  let half=.5*g.orientation.w;
  let across=vec3f(side.z,.0,-side.x);
  let top=vec3f(.0,1.,.0);
  let base=delta-top*(half-.052);
  let spring=delta+top*(half-r);
  let x=(r-.052)*across;
  let y=(r-.052)*top;
  let a=base-x;
  let b=spring-x;
  let c=spring+.7071*(y-x);
  let d=spring+y;
  let e=spring+.7071*(y+x);
  let h=spring+x;
  let j=base+x;
  let area=.5*(openingEdge(a,b)+openingEdge(b,c)+openingEdge(c,d)+openingEdge(d,e)
               +openingEdge(e,h)+openingEdge(h,j)+openingEdge(j,a));
  let cover=length(area);
  let sill=max(.0,dot(area,n));
  let roll=.087*cover*(.5+.5*dot(n,side));
  // Rough metal and wet stone see a softened image of the actual
  // aperture. It moves with the eye, even when the eagle turns back.
  let ray=reflect(-v,n);
  let facing=-dot(ray,side);
  let path=depth/max(.002,facing);
  let hit=path*ray-delta;
  let spread=max(.021,1.11*path*square(rough));
  let q=vec2f(dot(hit,across),hit.y+half);
  let border=min(q.y,r-length(vec2f(q.x,max(.0,q.y-2.*half+r))));
  let glass=smoothstep(-spread,spread,border)*smoothstep(.0,.09,facing);
  let fresnel=mix(f0,vec3f(1.),pow5(1.-saturate(dot(n,v))));
  let spec=glass*fresnel*(r*r/(r*r+spread*spread))*(1.-.808*smoothstep(2.1,6.91,q.y));
  let distanceMask=square(1.-square(dot(delta,delta)/g.energy.w));
  let drop=1.-.697*smoothstep(-1.,half,-delta.y);
  let strength=fade*.139*distanceMask*smoothstep(.003,.072,depth);
  return g.energy.rgb*strength*(diff*(drop/PI)*(sill+roll)+spec);
}
// In the surveyed wards the recorded emission is measured on the
// outside of the opening. Give part of that radiance to its wet
// glass. The rest resolves the furniture, curtains and the flame at
// depth. Bound the gain on dim paper and preserve a direct view of
// an exposed wick even when the room is exceptionally bright.
fn throughGlass(p:vec3f,room:vec3f)->vec3f{
  let frost=smoothstep(.0,.62,wardGround(p.xz));
  let y=dot(room,vec3f(.631,.317,.052));
  let transmission=.33+.883/(y+.098);
  return mix(room,vec3f(.206)+room*transmission,frost);
}
// The deep window recess is a tall, warm source. Integrate three parts
// of the luminous glass, with more weight near the gas ring below the
// springing. Each projects only through the outward side of its wall.
// The shadow page shares the original proxy and the real portico.
fn arcadeWindow(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f,g:Mantle,reach:f32)->vec3f{
  let side=g.orientation.xy;
  let wide=g.orientation.z;
  let high=g.orientation.w;
  let drum=high>6.;
  let gap=select(.491,.464,drum);
  let offset=g.p.xyz-p;
  let shift=select(1.653,1.563,drum);
  let edge=offset-vec3f(side.x*gap,shift,side.y*gap);
  let depth=-dot(edge.xz,side);
  if(depth<=.001){return vec3f(.0);}
  let gate=lampPath(p,n,offset,g.p.w,g.tile,g.orientation);
  let access=saturate((gate-.043)/.957);
  let size=wide*high*.309;
  let limit=square(1.-square(dot(offset,offset)/g.energy.w));
  let soft=select(.272,.492,drum);
  var response=vec3f(.0);
  for(var q=0;q<3;q++){
    let band=(f32(q)+.5)/3.;
    let u=edge+vec3f(.0,band*high,.0);
    let r2=dot(u,u);
    let l=u*inverseSqrt(max(.000001,r2));
    let angle=saturate(depth*inverseSqrt(r2+.087*size));
    let sr=size*angle/(r2+size*.319);
    let face=dot(n,l);
    let wrap=saturate(.45*size/(r2+size));
    let lambert=max(.0,(face+wrap)/(1.+wrap));
    let width=sqrt(sqrt(min(1.,square(square(rough))+.041*sr)));
    let spec=distribution(n,v,l,width,f0);
    let lit=access*((diff/PI)*lambert+spec);
    // Portland stone returns a little light onto the outward-facing
    // flutes. This bounce is broad, carries no image of the flame and
    // cannot travel backwards through the structural cylinder.
    let bounce=diff*(.143/PI)*vec3f(1.,.81,.598)*(.333+.667*gate);
    response+=sr*(1.593-1.186*band)*(lit+bounce);
  }
  return g.energy.rgb*(reach*soft*limit)*response;
}
fn carriedLight(index:u32)->bool{
  return index>=u32(f.hearth.z)&&index<u32(f.hearth.w);
}
// The vessel atlas measures the housing, mast, cargo, rail and deck
// around each wick. A longer ray must stop at the end of that page
// when testing the rig. Water and stone retain the true path length.
fn towVisibility(g:Mantle,delta:vec3f,d:f32)->f32{
  let limit=.962*sqrt(g.energy.w);
  if(g.tile.z<=.5){return 1.;}
  return wickVisibility(delta*min(1.,limit/max(.001,d)),g.tile,g.orientation);
}
fn towOnStone(g:Mantle,p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f)->vec3f{
  let u=g.p.xyz-p;
  let d=length(u);
  let sector=screenedLight(g.sector,-u.xz);
  if(sector<=.0||d<.001||d>=24.){return vec3f(.0);}
  let l=u/d;
  let nl=saturate(dot(l,n));
  let cover=1.-smoothstep(14.,24.,d);
  var light=vec3f(.0);
  if(nl>.0){
    let open=towVisibility(g,-u,d);
    let width=clamp(rough+.038,.19,1.);
    let direct=distribution(n,v,l,width,f0);
    light=cover*(open*(direct+diff*(nl/PI))+.034*diff)/(.04+d*d);
  }
  // Located on the actual ray to the specular image in the Thames.
  // The tide is rough, so a tight flame becomes a broader moving band.
  let height=p.y+g.p.y;
  if(height>.063&&p.y>.0&&n.y<.43){
    let image=vec3f(u.x,-height,u.z);
    let path=length(image);
    let b=image/path;
    let facing=saturate(dot(n,b));
    if(facing>.0&&path<24.){
      let water=p.xz+u.xz*(p.y/height);
      let seen=district(water,.25).x;
      let bend=waterDeflection(water);
      let slant=vec2f(.0)-u.xz*(g.p.y/height);
      let fromLamp=vec3f(slant.x,-g.p.y,slant.y);
      let open=towVisibility(g,fromLamp,length(fromLamp));
      let incidence=saturate(-b.y-dot(b.xz,bend));
      let flicker=waterReflectance(max(.092,incidence));
      let spec=distribution(n,v,b,max(rough,.41),f0);
      let rollOff=1.-smoothstep(14.,24.,path);
      light+=seen*open*rollOff*flicker*(spec+diff*(facing/PI))/(.18+path*path);
    }
  }
  return g.energy.rgb*(light*sector);
}
fn chapterReturn(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f)->vec3f{
  var sum=vec3f(0.);
  let cell=vec2i(floor((p.xz+vec2f(136.,504.))*.25));
  if(p.y<=14.||p.y>=72.||any(cell<vec2i(0))||cell.x>=56||cell.y>=40){return sum;}
  let base=lightBins[arrayLength(&lightBins)-1u];
  if(base==0u){return sum;}
  let at=base+u32(cell.x+cell.y*56);
  let stop=lightBins[at+1u];
  for(var i=lightBins[at];i<stop;i++){
    let g=gas[lightBins[i]];
    let delta=g.p.xyz-p;
    if(dot(delta,delta)>=g.energy.w){continue;}
    if(g.orientation.w>6.6){
      sum+=aisleReturn(p,n,v,diff,rough,f0,g,1.);
    }else{
      sum+=arcadeWindow(p,n,v,diff,rough,f0,g,1.);
    }
  }
  return sum;
}
// The sky visibility above a moving panel can approach zero even as
// the whole face of the fire illuminates its underside. Keep the
// direct paths from the grate separate through both shading passes.
struct LocalLight{
  room:vec3f,
  grate:vec3f,
}
fn surfaceLamps(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f,water:f32,granite:bool)->vec3f{
  let incident=mountedLamps(p,p,n,v,diff,rough,f0,water,granite);
  return incident.room+incident.grate;
}
fn mountedLamps(p:vec3f,contactPoint:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f,water:f32,granite:bool)->LocalLight{
  var grate=vec3f(.0);
  if(!dark()){return LocalLight(vec3f(.0),grate);}
  var sum=chapterReturn(p,n,v,diff,rough,f0);
  if(gasCount()==0u){return LocalLight(sum,grate);}
  let offset=p-f.focus.xyz;
  let view2=dot(offset,offset);
  if(view2>=square(266.)||p.y>85.){return LocalLight(sum,grate);}
  // Retain the extended reach only where the low lamps can be read
  // across the water or along a street. Do this before any bin reads.
  let outer=smoothstep(151.,186.,max(abs(offset.x),abs(offset.z)));
  let low=(1.-smoothstep(18.,32.,p.y))*(1.-smoothstep(34.,76.,f.focus.y));
  // The cathedral has lit openings well above the shop fronts. Tall
  // bays remain visible across the same outer cells as the river lamps.
  let gallery=smoothstep(32.,36.,p.y)*(1.-smoothstep(71.,77.,p.y));
  let fade=(1.-smoothstep(square(235.),square(266.),view2))*mix(1.,max(low,gallery),outer);
  if(fade<=0.){return LocalLight(sum,grate);}
  // Select one list. The inner 4 m grid ends between 188 and 196 m
  // from the eye along each axis. Outside it, reuse the 6 m air grid.
  // Both contain every source inside 12 m, in exactly the same order.
  let grid=(p.xz-f.lightField.xy)*f.lightField.z;
  var tile=vec2i(floor(grid));
  var row=0u;
  let side=u32(f.lightField.w);
  if(any(tile<vec2i(0))||any(tile>=vec2i(i32(side)))){
    tile=vec2i(floor((grid+.25*f.lightField.w)/1.5));
    if(any(tile<vec2i(0))||any(tile>=vec2i(i32(side)))){return LocalLight(sum,grate);}
    row=side;
  }
  var base=u32(tile.x)+side*(row+u32(tile.y));
  // The 96 m table sits at the same centre as the outer lists. Source
  // order and light falloff are identical at every boundary.
  let inner=vec2i(floor((p.xz-f.lightField.xy-144.)/1.5));
  if(all(inner>=vec2i(0))&&all(inner<vec2i(64))){
    base=2u*side*side+u32(inner.x)+64u*u32(inner.y);
  }
  let end=lightBins[base+1u];
  for(var i=lightBins[base];i<end;i++){
    let index=lightBins[i];
    let u=gas[index].p.xyz-p;let d2=dot(u,u);
    if(outer>=1.&&d2>=144.){continue;}
    let g=gas[index];
    if(granite&&carriedLight(index)&&d2<576.){
      let lane=1.-smoothstep(113.*113.,148.*148.,view2);
      if(lane>.0){sum+=lane*towOnStone(g,p,n,v,diff,rough,f0);}
      if(lane>=1.){continue;}
    }
    if(d2>g.energy.w){continue;}
    // The fixed aperture table already accounted for every rectangle.
    if(g.orientation.w>1.5){continue;}
    if(g.sector.w< -1.){
      let reach=fade*(1.-outer*smoothstep(81.,144.,d2));
      grate+=footplateLight(contactPoint,n,v,diff,rough,f0,g,reach);
      continue;
    }
    if(all(g.sector.xy==vec2f(.0))&&g.sector.w>1.&&d2<5.8){
      // The cream ceiling and the two timber bulkheads see the lamp
      // even when a luggage rack hides the wick. Reconstruct this
      // finite enclosure around the real burner in carriage coordinates.
      let turn=2.*cross(g.orientation.xyz,u);
      let q=abs(u+g.orientation.w*turn+cross(g.orientation.xyz,turn))/g.tile.w;
      let x=1.-smoothstep(g.sector.z-.056,g.sector.z+.022,q.x);
      let z=1.-smoothstep(g.sector.w-.061,g.sector.w+.003,q.z);
      let deck=smoothstep(-.34,-.18,u.y)*(1.-smoothstep(1.51,1.69,u.y));
      let cell=x*z*deck;
      let cove=.38+.62*saturate(.78-dot(n,vec3f(.0,-.5,.0)));
      // The wick has a bright reflector and a milk glass shade, not a
      // bare flame. The reflected component reaches the partition tops
      // first, then the rack. Keep its lower edge in shade.
      let spread=1./(1.+.32*square(q.z)+.81*square(q.y));
      let rack=1.-smoothstep(.25,.35,u.y)*smoothstep(g.sector.z-.49,g.sector.z-.28,q.x);
      sum+=g.energy.rgb*vec3f(2.83,2.24,1.65)*(diff/PI)*(cove*spread*cell*fade*(.61+.39*rack));
    }
    // A mantle beyond the tangent plane cannot illuminate this side of
    // an opaque face. Leave the broad indirect return to the room probes.
    // Taper across the angular extent of the flame so a rounded moulding
    // never acquires a hard terminator where its centre slips behind it.
    let facing=dot(n,u);
    if(facing<= -g.p.w){continue;}
    let visibleDisc=smoothstep(-g.p.w,g.p.w,facing);
    var reach=fade*(1.-outer*smoothstep(81.,144.,d2));
    if(granite&&carriedLight(index)){reach*=smoothstep(113.*113.,148.*148.,view2);}
    let radius2=square(g.p.w);
    let x=d2/g.energy.w;
    let possible=screenedLight(g.sector,-u.xz)*square(1.-x);
    if(possible*reach<.00000199*(d2+radius2)){continue;}
    let path=lampPath(p,n,u,g.p.w,g.tile,g.orientation);
    let fall=possible*reach/(d2+radius2);
    if(fall*path<.000002){continue;}
    let l=u*inverseSqrt(d2+.000001);
    let nl=saturate(dot(l,n));
    let flux=g.energy.rgb*fall;
    // A flame behind masonry still has a small diffuse return. It
    // cannot form a second, sharp filament on the far face of a shop
    // or in the pavement outside. Resolve that indirect fraction
    // separately, before evaluating a visible disc or moving shadows.
    let line=saturate((path-.043)/.957);
    let scattered=max(.0,path-line);
    let soft=visibleDisc*(scattered*(.264+.592*nl)+.074*line);
    sum+=flux*(diff/PI)*soft;
    if(nl<=.0||line<=.0){continue;}
    var transmission=1.;
    if(roadWeight>.003&&l.y>.001&&flux.r*line>.0015){
      transmission=shaftThroughStreet(p,u,g.p.w);
    }
    // The emitting portion of a lantern occupies about half its radius.
    // Convolve its disc with the half-vector lobe on close highlights.
    let disc=radius2/(d2+radius2);
    let hv2=max(.0625,.5+.5*dot(v,l));
    let width=sqrt(sqrt(square(square(rough))+.015625*disc/hv2));
    // A lamp that is resolved in the tidal slope distribution contributes
    // its diffuse and foam terms here, but only one specular reflection.
    let local=select(1.,1.-water,water>.0&&(g.tile.w<-.5||carriedLight(index)));
    let spec=local*distribution(n,v,l,clamp(max(rough+g.p.w*.117,width),.142,1.),f0);
    // Preserve inverse square longer on clear paths using (1-x²)².
    let direct=line*(1.+smoothstep(.043,1.,path)*x*(2.+x));
    sum+=flux*(transmission*direct)*((diff/PI)*nl+spec);
  }
  return LocalLight(sum,grate);
}
fn gaslight(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f)->vec3f{
  return surfaceLamps(p,n,v,diff,rough,f0,.0,false);
}
// Return of the ten arc lamps and the gas off the boards, vaults
// and platform, together with the light through the high windows.
// The direct lamp shadows and moving fire stay live in both passes.
fn openHall(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f)->vec3f{
  if(f.fittings.x<=.0||p.y<11.||p.y>43.||textureNumLevels(streetFallMap)<2u){return vec3f(.0);}
  let d=p.xz-cannonOrigin;
  let across=vec2f(stationAxis.y,-stationAxis.x);
  let q=vec3f(dot(d,stationAxis),p.y,dot(d,across));
  let along=smoothstep(101.,110.,q.x)*(1.-smoothstep(312.,321.,q.x));
  let side=1.-smoothstep(29.9,32.6,abs(q.z+3.4-.0198*(q.x-125.)));
  let mask=along*side*smoothstep(11.,12.5,q.y)*(1.-smoothstep(40.,43.,q.y));
  if(mask<=.0){return vec3f(.0);}
  let direction=vec3f(dot(n.xz,stationAxis),n.y,dot(n.xz,across));
  let field=shedField(q+hallProjection.x*direction,streetFallMap,envFilter);
  let matte=diff*max(.0,1.+2.*dot(field.axis,direction));
  // The probe stores pi times mean radiance and the first moment.
  // Recover a unit-mean spherical lobe for the varnish and polished
  // iron. Variance from roughness and finite probe spacing keeps the
  // lobe finite even next to a single pane. The stationary light
  // sources themselves are excluded and handled by stationLight.
  let ray=reflect(-v,n);
  let r=vec3f(dot(ray.xz,stationAxis),ray.y,dot(ray.xz,across));
  let m2=clamp(dot(field.axis,field.axis),.00000001,.99999);
  let m=sqrt(m2);
  let k=m*(3.-m2)/max(.05,1.-.944*m2+1.25*square(square(rough)));
  let cosine=clamp(dot(field.axis,r)/m,-1.,1.);
  let lobe=2.*k*exp(k*(cosine-1.))/(1.-exp(-2.*k));
  let response=skyResponse((sqrt(vec2f(saturate(dot(n,v)),rough))*31.+.5)/32.);
  let mirror=(interfaceReflection(f0,vec2f(response.x,square(response.y))))*lobe;
  return (f.fittings.x*mask/PI)*field.power*(matte+mirror);
}
// The same measured sky film and conductor lobe that pick up nearby
// gaslight also see the hanging arcs. Keep the angular width of the
// opal globe in the BRDF on a metal handrail or the flank of a tank.
fn stationLight(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f)->vec3f{
  let span=shedSpan(p);
  var sum=vec3f(.0);
  for(var burner=span.x;burner<span.y;burner++){
    let i=shedSlot(burner,span);
    let u=f.arc[i].pos.xyz-p;
    if(dot(n,u)<=.0){continue;}
    let flux=arcPower(p,n,i,wardShadows,shadeSampler,smog);
    if(flux.r<=.0){continue;}
    let l=unit(u);
    let area=.034/(dot(u,u)+.034);
    let hv=max(.0625,.5+.5*dot(v,l));
    let width=sqrt(sqrt(square(square(rough))+.022*area/hv));
    let spec=distribution(n,v,l,clamp(width,.147,1.),f0);
    sum+=flux*((diff/PI)*saturate(dot(n,l))+spec);
  }
  return sum;
}
// Intersect the five widening aprons, in the axes of the two approach
// curves. The knots are fitted to the exported edges in rail.platforms.0.
// Leave the intervening track wells dark even in grazing reflections.
fn apronSpread(hit:vec3f,radius:f32)->f32{
  let axis=normalize(vec2f(.30517,-.95230));
  let delta=hit.xz-vec2f(426.304,179.737);
  let s=dot(delta,axis);
  if(s<113.||s>296.){return .0;}
  let t=dot(delta,vec2f(axis.y,-axis.x))-.0198*(s-156.);
  let bend=.00207*square(max(.0,154.-s));
  let end=.0198*max(.0,s-242.);
  let lo=vec4f(-28.905,-19.608,-3.906,4.694)+bend*vec4f(1.19,1.,.592,.217)-vec4f(0.,0.,0.,end);
  let hi=vec4f(-26.365,-13.804,1.666,10.027)+bend*vec4f(1.046,.616,.216,-.088)-vec4f(0.,0.,end,0.);
  let edge=min(vec4f(t)-lo,hi-vec4f(t));
  let near=max(max(edge.x,edge.y),max(edge.z,edge.w));
  let last=min(min(t-16.73,20.623-t),s-137.31);
  let shape=max(near,last);
  let endCap=smoothstep(115.,119.,s)*(1.-smoothstep(293.,295.,s));
  return endCap*smoothstep(-radius,radius,shape);
}
fn reflectedApron(p:vec3f,ray:vec3f,rough:f32,spec:vec3f,old:vec3f)->vec3f{
  let head=p.y-13.3426;
  if(head<.021||ray.y>-.024){return old;}
  let d=head/(-ray.y);
  if(d>15.){return old;}
  let hit=p+d*ray;
  let w=.114+.028*d+min(1.,rough*rough*d*.91);
  let alpha=apronSpread(hit,w)*(1.-smoothstep(10.,15.,d))*smoothstep(.024,.124,-ray.y);
  if(alpha<.0001){return old;}
  // Trace the broad lobe below the camera and beyond the screen.
  // The same moving shadows, chimney volume and cut-off of each lamp
  // are sampled at the surface of the platform. Convolve the wet setts
  // and the tank coating before the high-frequency screen correction.
  let up=vec3f(.0,1.,.0);
  let stone=vec3f(.314,.259,.177);
  let f0=vec3f(.023);
  let blur=sqrt(.096+rough*rough);
  let gas=gaslight(hit,up,-ray,stone,blur,f0);
  let arc=stationLight(hit,up,-ray,stone,blur,f0);
  let bounce=(gas+arc)*spec;
  return mix(old,bounce,alpha);
}
struct Stone {
  @builtin(position) h:vec4f,
  @location(0) p:vec3f,@location(1) n:vec3f,@location(2) uv:vec2f,
  @location(3) color:vec3f,@location(4) @interpolate(flat) mat:u32,
  @location(5) prior:vec4f,
  @location(6) measure:vec4f,@location(7) radius:f32,
}
struct Film {
  @location(0) light:vec4f,@location(1) flow:vec4f,
}
fn finishPlate(c:vec3f,tag:f32,h:vec4f,prev:vec4f)->Film{
  let duv=ndcToUv(prev.xy/max(prev.w,.001))-h.xy/f.screen.xy;
  return Film(vec4f(c,1.),vec4f(clamp(duv,vec2f(-.44),vec2f(.44)),prev.w,tag));
}
fn waterlineDistance(p:vec3f)->f32{
  let height=f.bank.x+dot(p.xz-f.focus.xz,f.bank.yz);
  return p.y-height+select(.074,-.047,f.bank.w>.0);
}
@vertex fn slab(m:Mesh,@builtin(instance_index) id:u32)->Stone{
  return projectMasonry(m,id);
}
fn projectMasonry(m:Mesh,id:u32)->Stone{
  var r=projectSurface(m,id);
  if(m.joint.x==706&&m.joint.y== -1895&&dark()){return hollyPane(m,r);}
  if((materialSet&256u)!=0u&&dark()){
    r.measure=vec4f(vec2f(m.joint.yz),.0,m.rim.a);
    r.color=m.rim.rgb*m.rim.rgb*m.rim.rgb;
    if(m.joint.y<0||m.joint.z<0){return hollyPose(m,r);}
    return r;
  }
  if((materialSet&128u)!=0u&&dark()){
    if(m.joint.w>=6100&&m.joint.w<=6108){
      r.measure=vec4f(.0,.0,-1.875,f32(m.joint.w-6100));
      r.color=m.p;
      return r;
    }
    r.color=m.rim.rgb;
    let n=unit(r.n);
    r.radius=glassReturn(r.p,n);
    let yard=yardField(r.p+.83*n,sanctuaryWall,wallFilter);
    // The two fitted bases recover the cosine-weighted moment of
    // diffuse light. Only the aisle window needs the original UV.
    r.measure.w=max(.0,.25*(yard.z+yard.w)+.5*n.y*(yard.z-yard.w));
    if(r.measure.z!= -1.25){r.uv=yard.xy;}
  }
  return r;
}
fn projectSurface(m:Mesh,id:u32)->Stone{
  let actor=castPoint(m,id);
  if(m.joint.w>=8192){return threadBody(m,id,actor);}
  if(m.joint.w==6350){
    return Stone(f.clip*vec4f(actor.now,1.),actor.now,actor.normal,m.uv,m.p,u32(m.joint.x),
      f.previous*vec4f(actor.prior,1.),vec4f(m.uv,-1.5625,1.),.0);
  }
  if(m.joint.w>=6330&&m.joint.w<=6332){
    let delta=vec3f(m.uv.x,f32(m.joint.y)*.001,m.uv.y);
    let lamp=vec4f(f32(m.joint.w-6330),.0,-1.46875,f32(m.joint.z)*.001);
    return Stone(f.clip*vec4f(actor.now,1.),actor.now,actor.normal,vec2f(.0),delta,u32(m.joint.x),
      f.previous*vec4f(actor.prior,1.),lamp,.0);
  }
  if(m.joint.w>=6320&&m.joint.w<=6326){
    let offset=vec3f(m.uv.x,f32(m.joint.y)*.0001,m.uv.y);
    // The lamp stores its measured opal area in joint.z. Glazing stores
    // a section code in joint.w. A zero area is not the section.
    let section=select(f32(m.joint.w-6320),f32(m.joint.z)*.0001,m.joint.w==6320);
    let tag=select(vec4f(0.),vec4f(.0,.0,-1.3125,section),dark());
    return Stone(f.clip*vec4f(actor.now,1.),actor.now,actor.normal,m.uv,offset,u32(m.joint.x),
      f.previous*vec4f(actor.prior,1.),tag,.0);
  }
  if(m.joint.w==6200&&dark()){
    // S and cross-platform metres from the actual edges of this quad.
    return Stone(f.clip*vec4f(actor.now,1.),actor.now,actor.normal,m.uv,m.p,u32(m.joint.x),
      f.previous*vec4f(actor.prior,1.),vec4f(m.uv,-1.4375,f32(m.joint.y)*.001),.0);
  }
  if(m.joint.w>=6300&&m.joint.w<6310+i32(yardCount)){
    let slot=select(m.joint.w-6300,i32(yardStart)+m.joint.w-6310,m.joint.w>=6310);
    // Physical lamp glass, registered to an individual projector. Its
    // copper rim and safety straps intercept the luminous area per eye.
    return Stone(f.clip*vec4f(actor.now,1.),actor.now,actor.normal,m.uv,m.p,u32(m.joint.x),
      f.previous*vec4f(actor.prior,1.),vec4f(.0,.0,-1.375,f32(slot)),.0);
  }
  if(m.joint.w==4101&&dark()){
    // The entire arch shares its two dimensions, even across its fan
    // of triangles. Preserve the same plate in the river camera.
    let shape=vec2f(m.joint.yz)*.001;
    return Stone(f.clip*vec4f(actor.now,1.),actor.now,actor.normal,shape,m.p,u32(m.joint.x),
      f.previous*vec4f(actor.prior,1.),vec4f(m.uv,-1.25,1.),.0);
  }
  if(m.joint.w==4110){
    // The three oil chimneys share glass. Their measured flame colour
    // and energy follow the mounting through its full range of motion.
    return Stone(f.clip*vec4f(actor.now,1.),actor.now,actor.normal,m.uv,m.p,u32(m.joint.x),
      f.previous*vec4f(actor.prior,1.),vec4f(.0,.0,-1.40625,f32(m.joint.y)/256.),.0);
  }
  if(m.joint.w==4097||m.joint.w==4098||m.joint.w==4102){
    // The side lantern lens, measured from the same wick as the
    // corresponding gas projection. The tide mirror preserves XZ.
    let root=poses[id].current;
    let lamp=vec4f(m.uv.x,m.p.y+f32(m.joint.y)*.0001,m.uv.y,1.)*root;
    let axis=normalize(vec2f(root[0].x,root[2].x));
    let side=vec2f(-axis.y,axis.x)*select(-1.,1.,m.joint.w==4098);
    let guide=m.joint.w==4102;
    let sector=select(vec4f(side,axis*.923879533+side*.382683432),
        vec4f(side-axis,-side-axis)*.70710678,guide);
    let visible=screenedLight(sector,f.eye.xz-lamp.xz);
    let place=vec4f(actor.now,1.);
    return Stone(f.clip*place,actor.now,actor.normal,vec2f(.0),vec3f(1.),u32(m.joint.x),
      f.previous*vec4f(actor.prior,1.),vec4f(.0,.0,select(-.5,-.875,guide),visible),.0);
  }
  if(m.joint.w==4094){
    let place=vec4f(actor.now,1.);
    let clip=f.clip*place;
    let sheet=vec3f(m.uv.x,sqrt(max(.0,1.-dot(m.uv,m.uv))),m.uv.y);
    let pixels=f.optic.x/max(f.optic.y,clip.w);
    let width=.0001*abs(f32(m.joint.y))*pixels;
    // The principal crown of each roll is .332 m across. A pixel
    // straddling two facets still sees the crown's brighter zinc.
    let crown=select(.0,saturate(.332*pixels),m.joint.y<0);
    let cover=mix(smoothstep(.176,1.43,width),1.,.164*crown);
    let n=unit(mix(sheet,actor.normal,.047+.953*cover));
    let weight=mix(saturate(width),1.,.482*crown);
    return Stone(clip,actor.now,n,vec2f(0.),vec3f(1.),u32(m.joint.x),
      f.previous*vec4f(actor.prior,1.),vec4f(weight,f32(m.joint.z),-2.,1.),.0);
  }
  if(m.joint.w==4096){
    // At the quay a real flame is less than a pixel across. Integrate
    // a subpixel aperture into its original 3D body, not a camera-facing
    // disc. Preserve the power by dividing by the change in footprint.
    var offset=vec3f(vec2f(m.joint.yz)*.00001,m.uv.y).xzy;
    var radius=m.uv.x;
    var local=offset;
    if(id!=0u){
      let basis=poses[id].current;
      local=vec4f(offset,0.)*basis;
      radius*=length(vec4f(1.,0.,0.,0.)*basis);
    }
    let d=(f.clip*vec4f(actor.now-local,1.)).w;
    let px=radius*f.optic.x/max(f.optic.y,d);
    let width=min(3.75,sqrt(1.+square(.739/max(.001,px))));
    let height=1.+.183*(width-1.);
    let shift=local*vec3f(width-1.,height-1.,width-1.);
    let power=smoothstep(.021,.156,px)/(width*height);
    let place=vec4f(actor.now+shift,1.);
    return Stone(f.clip*place,actor.now,actor.normal,vec2f(0.),vec3f(1.),u32(m.joint.x),
      f.previous*vec4f(actor.prior+shift,1.),vec4f(.0,.0,-1.,power),.0);
  }
  let arch=m.joint.w==4101||m.joint.w==6200;
  let edge=select(vec2f(m.joint.yz)*.0005,vec2f(.0),arch);
  let p=vec4f(actor.now,1.);
  // A rigid surface has a material colour, so its spare colour varying
  // can carry the original mesh coordinates through the moving placement.
  // A skinned actor still uses the authored pigment of each vertex.
  let local=select(m.p,castPigment(m),m.joint.w<0);
  // Negative joint indices denote articulated surfaces, never mitres.
  // Keep the coordinates on a moving door, tank or spectacle plate.
  let detail=select(edge,m.p.xy,m.joint.w<0);
  let size=select(abs(edge),vec2f(.0,m.p.z),m.joint.w<0);
  return Stone(f.clip*p,p.xyz,actor.normal,select(m.uv,vec2f(.0),arch),local,u32(m.joint.x),
    f.previous*vec4f(actor.prior,1.),vec4f(detail,size),select(f32(m.joint.w)*.001,.0,arch));
}
@vertex fn solarDepth(m:Mesh,@builtin(instance_index) id:u32)->@builtin(position) vec4f{
  return f.clip*vec4f(castDepth(m,id),1.);
}
struct WingShape {
  @builtin(position) h:vec4f,
  @location(0) uv:vec2f,@location(1) @interpolate(flat) material:u32,
}
@vertex fn shadeWing(m:Mesh)->WingShape{
  let p=skin(m,0u)*vec4f(m.p,1.);
  return WingShape(f.clip*p,m.uv,u32(m.pigment.w*255.+.5));
}
@fragment fn vanes(v:WingShape){
  if(v.material==9u||v.material==26u){
    let layer=select(0,1,v.material==26u);
    if(textureSampleLevel(atlas,repeatTex,v.uv,layer,1.68).a<.36){discard;}
  }
}
@vertex fn fly(m:Mesh)->Stone{
  let bind=skin(m,0u);
  let prev=skin(m,86u);
  let mat=u32(m.pigment.w*255.+.5);
  var rest=m.p;
  if(mat==64u){rest=rachis(m,bind,f.focus.xyz,f.optic.x);}
  let p=bind*vec4f(rest,1.);
  let a=bind[0].xyz;let b=bind[1].xyz;let c=bind[2].xyz;
  let n=mat3x3f(cross(b,c),cross(c,a),cross(a,b))*m.n.xyz;
  let color=4.*m.pigment.rgb*m.pigment.rgb;
  // The true neck attachment on the artist's rig interpolates through
  // the collar. Keep this available for the projected nape sample.
  let skull=mix(select(.0,1.,m.joint.x==57),select(.0,1.,m.joint.y==57),f32(m.joint.z)/16384.);
  return Stone(f.clip*p,p.xyz,n,m.uv,color,mat,f.previous*(prev*vec4f(rest,1.)),m.rim,skull);
}
fn uvLocal(p:vec3f,n:vec3f)->vec2f{
  let a=abs(n);
  let uv=select(select(p.xy,p.zy,a.x>a.z),p.xz,a.y>max(a.x,a.z));
  return uv*vec2f(1.,-1.);
}
fn bump(N:vec3f,x:vec3f,y:vec3f,du:vec2f,dv:vec2f,delta:vec2f)->vec3f{
  let det=du.x*dv.y-du.y*dv.x;
  let t=unit(x*dv.y-y*du.y)*sign(det);
  let b=unit(y*du.x-x*dv.x)*sign(det);
  return unit(N+t*delta.x-b*delta.y);
}
// Centred rectangular strip, area-filtered in the tangent plane. As the
// moving footprint crosses a course the integrated area stays constant.
fn roofStrip(phase:f32,width:f32,foot:f32)->f32{
  let span=max(.058,foot);
  let d=abs(fract(phase+.5)-.5);
  let hit=clamp((.5*(width+span)-d)/span,.0,min(1.,width/span));
  return mix(hit,width,smoothstep(.36,.79,span));
}
// Project the sight line into the lower aisle study in Blender.
// All positions are metres from the sill. The glass, leading and
// structure stay fixed. The lamp and its screen move in parallax.
fn aisleWindow(p:vec3f,face:vec3f,v:vec3f,q:vec2f,shape:vec2f,size:vec2f)->vec3f{
  let r=shape.x*.5;
  let spring=shape.y-r;
  let u=normalize(vec2f(face.z,-face.x));
  let origin=p.xz-u*q.x;
  let seed=hash(round(origin*2.))+hash(round(origin*2.)+vec2f(13.2,-4.96))*.64;
  let ray=-vec2f(dot(v.xz,u),v.y)/max(.12,abs(dot(v,face)));
  let foot=max(.006,max(size.x,size.y));
  let far=smoothstep(.083,.345,foot);
  let channel=1.-smoothstep(.43,.993,foot);
  let above=q.y-spring;
  let fromArch=vec2f(q.x,max(.0,above));
  let frame=min(q.y,r-length(fromArch));
  let back=q+ray*1.116;
  let clearance=min(back.y,r-length(vec2f(back.x,max(.0,back.y-spring))));
  let inside=smoothstep(-.04-foot,.133+foot,clearance);
  let rim=smoothstep(.0,.376+foot,frame);
  // Low absorption in the thrice-bent crown sheets. Narrower bronze
  // ties run between the coarser, physical iron bars in the model.
  let rows=select(16.,20.,shape.y>7.3);
  let cols=select(12.,14.,shape.y>7.6);
  let lattice=vec2f(cols/shape.x,rows/spring);
  let at=(q+vec2f(r,.0))*lattice;
  let stamp=floor(at);
  let colour=hash(stamp+vec2f(67.172,-19.13)*seed);
  let ruby=hash(stamp.yx+vec2f(21.75,-18.5));
  let sizeUV=lattice*size;
  let cames=roofStrip((at.x-.999)*.5,.017,.5*sizeUV.x)+roofStrip((at.y-.999)*.5,.018,.5*sizeUV.y);
  let polar=length(fromArch)/r;
  let radius=min(abs(polar-.338),abs(polar-.864))*r;
  let ring=1.-smoothstep(.003,.018+foot,radius);
  let arch=smoothstep(-foot,foot,above);
  let metal=mix(cames,ring*.029/(.029+foot),arch)*(1.-.583*far);
  let margin=1.-smoothstep(.275-.5*foot,.346+foot,frame);
  let tinted=mix(vec3f(.643,.797,.934),vec3f(1.11,.484,.137),smoothstep(.318,.647,ruby));
  let neutral=mix(vec3f(.728,.768,.733),vec3f(1.17,1.027,.877),colour);
  let tint=mix(mix(neutral,tinted,.742*margin),vec3f(.883,.833,.759),far);
  let flux=mix(.691,1.26,.616*seed);
  let bay=q+ray*8.46;
  let end=q+ray*6.24;
  let pillar=abs(fract((end.x-1.43)/4.76+.5)-.5)*4.76;
  let depth=foot*(1.51+.433*length(ray));
  let jamb=1.-smoothstep(.356-depth,.524+depth,pillar);
  let band=min(abs(bay.y-4.496),abs(bay.y-5.215));
  let shelf=smoothstep(.043-depth,.204+depth,band);
  let board=1.-smoothstep(-1.86-depth,-1.56+depth,q.y+ray.y*4.9);
  let rail=smoothstep(.0,.093+depth,abs(q.y+ray.y*4.76+.799));
  let bracket=q+ray*3.25;
  let branch=floor((bracket.x+.83)/4.433+.5);
  let arm=bracket-vec2f(4.433*branch-.83+.459*(seed-.82),1.81+.29*cos(1.532*(branch+1.)));
  let chain=1.-(1.-smoothstep(.0,.024+foot,abs(arm.x)))*smoothstep(-.41,.13,arm.y)*(.027/(.027+foot));
  let direct=1./(1.+.784*dot(arm,arm));
  let onWall=vec2f(fract((bay.x+.83)/4.433+.5)-.5,(bay.y-1.1)*.202);
  let light=1./(1.+4.96*dot(onWall,onWall));
  let value=.111+.215*direct+.507*light;
  let plaster=value*(1.-.598*jamb)*(.197+.803*shelf);
  let screen=chain*(1.-.912*board)*(.323+.677*rail);
  let width=.0064+square(.744*foot);
  // Three etched gas shades. Integrate over the pixel at distance.
  var fire=.0;
  for(var i=0u;i<3u;i++){
    let theta=f32(i)*TAU/3.+.351;
    let offset=arm+ray*(.412*sin(theta))-vec2f(.412*cos(theta),-.04);
    fire+=exp(-dot(offset,offset)/width)*(.0064/width);
  }
  // At the head the reveals and the deep stone arch cut off the gas
  // ring below. A separate narrow ledge marks the dark wainscot.
  let vaultShadow=1.-.791*smoothstep(.37*spring,spring+.57,q.y+.16*ray.y);
  let shade=.051+.471*exp(-.41*square(above+3.63));
  let wall=vec3f(.841,.501,.347)*shade*(.256+.367*rim);
  let flame=vec3f(8.51,6.98,5.59)*fire;
  let ledge=smoothstep(.033,.097+depth,abs(end.y-.83));
  let railShade=(.46+.54*smoothstep(.57-depth,.83+depth,end.y))*(.37+.63*ledge);
  let vault=vec3f(1.052,.772,.686)*plaster*screen*vaultShadow*railShade;
  let image=mix(wall,vault+flame,inside);
  let reduced=mix(image,vec3f(.262,.179,.146)*vaultShadow,far*.568);
  let transmission=(.144+.856*rim)*(1.-.937*saturate(metal));
  return mix(vec3f(.216,.145,.109),tint*reduced*transmission,channel)*flux;
}
struct Course {
  tilt:vec2f, lip:f32, variance:f32,
  cavity:f32, colour:f32, edge:f32,
}
fn slateCourse(uv:vec2f,du:vec2f,dv:vec2f,clay:f32,toEave:f32)->Course{
  let gauge=vec2f(18.5,29.);
  let span=sqrt(du*du+dv*dv)*gauge/.92;
  let tilt=(square(.091)+square(.095))/24.;
  let edge=.5*square(.189);
  // A thin cleft slate and the heavier fired roof have different
  // noses. Below an eave more of the projecting cut face is visible.
  let lengthY=mix(.059,.102,clay)*clamp(.93+.68*toEave,.52,1.61);
  let joint=mix(.021,.038,clay);
  let horizon=.82*lengthY+.65*joint;
  if(span.y>=1.){return Course(vec2f(.0),.0,tilt+edge*.146*.854,horizon,.0,.0);}
  let q=uv*gauge+vec2f(.0,.04);
  // Integrate the narrow returning edge of the slate. The
  // positive and negative turns balance over a whole course.
  let width=max(.091,span.y);
  let along=abs(fract(q.y+.5)-.5);
  let overlap=clamp((.5*(width+.146)-along)/width,.0,min(1.,.146/width));
  let resolved=1.-smoothstep(.46,.854,width);
  let lap=(overlap-.146)*resolved;
  // Taper the tilt to zero at the joint and below a pixel.
  let tile=vec2f(q.x+fract(.5*floor(q.y)),q.y);
  let margin=.5-abs(fract(tile)-.5);
  let inside=smoothstep(vec2f(.0),.028+.57*span,margin);
  let piece=inside.x*inside.y*(1.-smoothstep(.38,1.,max(span.x,span.y)));
  let fault=vec2f(hash(floor(tile)),hash(floor(tile)+vec2f(71.,37.)))-.5;
  // The projecting cut edge catches a narrow line of light just
  // before the shadow on the next course. Stagger the vertical joints
  // and blend adjacent courses where the pixel crosses a lap.
  let over=roofStrip(q.y-.5*lengthY,lengthY,span.y);
  let toe=roofStrip(q.y+.049,.081,span.y)-.081;
  let neighbour=saturate(.5-margin.y/max(.039,span.y));
  let slot=mix(roofStrip(tile.x,joint,span.x),roofStrip(tile.x+.5,joint,span.x),neighbour);
  let gap=mix(.82*over+.65*slot,horizon,smoothstep(.44,.87,span.y));
  let shade=hash(floor(tile)+vec2f(11.,61.))-.5;
  let chip=shade*piece;
  // The overlap profile is a trapezoid. Transfer its missing
  // second moment and the lost face tilts into the GGX width.
  let narrow=min(.146,width);
  let moment=square(narrow/width)*(max(.146,width)-narrow/3.);
  let lost=.146*.854-square(resolved)*max(.0,moment-square(.146));
  return Course(fault*piece,lap,tilt*(1.-square(piece))+edge*lost,min(.914,gap),chip,toe);
}
// The three-inch City sett has a rounded crown and an open, irregular
// joint. Long edges cross the line of wheels. Metric coordinates keep
// the joint and the reflected light locked to the same stone.
struct Granite {
  slope:vec2f,
  tint:f32, crown:f32, seam:f32, polished:f32, resolved:f32,
}
fn cartCourses(p:vec2f)->vec3f{
  let q=p-vec2f(-79.245,-302.);
  // Axis through the surveyed east and west kerbs between the Carter
  // Lane crossing and the bend at the wine merchant.
  let godliman=vec2f(.994627*q.x-.103526*q.y,.103526*q.x+.994627*q.y);
  if(abs(godliman.x)<2.53&&godliman.y>-26.7&&godliman.y<13.4){
    let end=smoothstep(-26.7,-24.9,godliman.y)*(1.-smoothstep(11.8,13.4,godliman.y));
    return vec3f(godliman,end*(1.-smoothstep(2.22,2.51,abs(godliman.x))));
  }
  return vec3f(p,.0);
}
fn settFace(q:vec2f,x:vec2f,y:vec2f)->Granite{
  let pixel=abs(x)+abs(y);
  let pitch=.0762+.0062;
  let detail=1.-smoothstep(.024,.094,pixel.y);
  let row=floor(q.y/pitch);
  let batch=hash(vec2f(row,.412));
  let width=.185+.063*batch;
  let at=vec2f(q.x/width+.5*row+.38*batch,q.y/pitch);
  let key=floor(at);
  let size=vec2f(width,pitch);
  let grain=hash(key)-.5;
  let tool=hash(key+vec2f(387.,-98.))-.5;
  let local=fract(at)-.5;
  let span=pixel/size;
  let joint=vec2f(.0069,.0062)/size;
  let gapX=roofStrip(at.x,joint.x,span.x);
  let gapY=roofStrip(at.y,joint.y,span.y);
  let seam=mix(joint.x,gapX,detail)*(1.-gapY)+gapY;
  let foot=(.5-abs(local))*size;
  let shoulder=1.-smoothstep(vec2f(.0019),vec2f(.0149)+tool*.004,foot);
  let crown=.617+detail*(.204*grain-.232*dot(local,local)-.111*max(shoulder.x,shoulder.y))-.399*seam;
  // Uneven bedding has a longer correlation than the cleft in the scan.
  // The displaced normals follow the stone even at a grazing reflection.
  let faces=vec2f(.123,.134)*local+sign(local)*shoulder*shoulder*.121;
  let tilt=vec2f(tool,.7*grain+.3*tool)*.086;
  let slope=(faces+tilt)*(1.-seam)*detail;
  let tint=detail*(.625*grain+.149*tool);
  return Granite(slope,tint,crown,seam,saturate(.5+.82*tool*detail-.39*seam),detail);
}
// A stone nosing beside each rail, with vitrified paving between. The
// coupling line, tread and mineral fleck all stay registered as the
// platform flares through the throat. Filter the joints in metres.
struct Landing {
  normal:vec2f, wear:f32, face:f32, joint:f32, tone:vec3f, variance:f32,
}
fn platformCourse(q:vec2f,width:f32,cx:vec2f,cy:vec2f,chip:vec2f)->Landing{
  let area=abs(cx)+abs(cy);
  let a=min(q.y,width-q.y);
  let side=select(1.,-1.,q.y*2.>width);
  let shell=min(.493,width*.211);
  let w=max(.006,area.y*.63);
  let cap=1.-smoothstep(shell-w,shell+w,a);
  let trim=1.-smoothstep(.0,.013+w,abs(a-shell));
  let jointTrim=trim*.009/(.011+.51*w);
  let blocks=vec2f(.276,.135);
  let grid=(q+vec2f(.179,-shell)+chip*.008)/blocks;
  let tile=vec2f(grid.x+fract(.5*floor(grid.y)),grid.y);
  let gauge=area/blocks;
  let close=1.-smoothstep(.42,.988,max(gauge.x,gauge.y));
  let vertical=roofStrip(tile.x,.026,gauge.x);
  let across=roofStrip(tile.y,.055,gauge.y);
  let seam=across+mix(.026,vertical,close)*(1.-across);
  let key=floor(tile);
  let local=fract(tile)-.5;
  let tool=hash(key)-.5;
  let soot=hash(key.yx+vec2f(931.,74.))-.5;
  let shoe=(.5-abs(local))*blocks;
  let tilt=1.-smoothstep(vec2f(.0032),vec2f(.014)+.005*soot,shoe);
  let cleft=sign(local)*tilt*tilt*.237;
  let piece=vec2f(.106,.135)*local+cleft+vec2f(soot,tool)*.089;
  let course=piece*close*(1.-seam);
  let line=q.x/1.178+.331*side+.009*chip.y;
  let end=roofStrip(line,.012,area.x/1.178);
  let at=fract(line)-.5;
  let raise=hash(vec2f(floor(line),side))-.5;
  let stone=vec2f(raise*.027+.027*at,side*(.021+.039*raise));
  let bevel=vec2f(.143*sign(at)*end,.167*side*trim);
  let resolve=1.-smoothstep(.284,.629,max(area.x,area.y));
  let slope=mix(course,(stone+bevel)*resolve,cap);
  let groove=max(jointTrim,mix(seam,end,cap));
  let wash=vec3f(.153,.117,.091)*(1.+.56*soot*close);
  let slip=mix(wash,vec3f(.091,.082,.079),smoothstep(.114,.406,tool)*close);
  let flag=vec3f(.32,.283,.238)*(1.+.289*raise*resolve);
  let tone=mix(slip,flag,cap)*(1.-.798*groove);
  let tread=mix(.5+.789*tool*close,.48+.46*raise*resolve,cap);
  let crown=.612+.172*(tread-.5)-.132*dot(local,local)*close*(1.-cap)-.523*groove;
  let variation=(1.-cap)*(.00119+.0023*(1.-close))+.0027*groove;
  return Landing(slope,tread,crown,groove,tone,variation);
}
// The upload has already inspected every vertex of this draw. A ferry
// has no tiled gables, and a warehouse has no moving, tarred hull. Keep
// exactly one shade function for the street and its reflected image.
override materialSet:u32=63u;
// Most of a fishtail's image is spread through the ground glass.
// Normalize by the integral over the closed enclosure. A small clear
// component follows the eye ray past the wick. Preserve the integral
// of that component as the footprint grows towards the far platform.
fn stationJet(toGlass:vec3f,p:vec3f,N:vec3f,v:vec3f,pixel:f32,area:f32,mean:vec3f)->vec3f{
  let hit=toGlass+vec3f(.0,.027,.0);
  let offset=hit-v*dot(hit,v);
  let dist=max(.0001,dot(hit,hit));
  let scale=1./(.0031+min(.078,pixel*pixel)*.56);
  let falloff=exp2(-(dot(offset.xz,offset.xz)+.369*square(offset.y))*scale);
  let flux=abs(dot(N,hit))*inverseSqrt(dist)/dist;
  let print=flux*(area/(4.*PI));
  let tint=noise(p.xz*3.287+p.y*.386);
  let smut=smoothstep(.092,.333,toGlass.y+.065*tint);
  let frost=(1.-.35*smut)*(.911+.178*tint);
  let core=(1.-.618*smut)*(.0031*scale)*falloff;
  let body=mix(1.,print,.43)*frost+vec3f(.678,.728,.86)*core;
  if(yardCount>0u){
    // The exterior of a fishtail is smoke stained. At a very low
    // grazing angle the eye sees little light through the thick edges.
    // A bright tongue remains visible between the real corner straps.
    let path=1.-abs(dot(N,v));
    let edge=1.-.49*path*path;
    let smoke=1.-.53*smut;
    return mean*opalTint*body*(edge*smoke);
  }
  return mean*body;
}
// Resolve distant paint and glass with the same material, wetness and
// view-dependent mirror as the foreground. The two diffuse integrals
// and the broad image of the City come from stationary receivers.
fn pitchedLight(p:vec3f,v:vec3f,N:vec3f,n:vec3f,alb:vec3f,metal:f32,wet:f32,rough:f32,sleeve:vec3f)->vec3f{
  let q=parishLight(p,N,streetFallMap,envFilter);
  let access=parishSkyline(q.sky,n);
  let background=saturate(.42+.53*n.y)*mix(.62,1.,smoothstep(2.,26.,p.y));
  let open=mix(background,access,q.held);
  let gas=gasColour*(q.held/(PI*dot(gasColour,luminance)));
  // The blocked half of the sky is replaced by wet masonry and
  // the return from the low cloud. A bare diffuse patch needs its
  // hemispherical illumination. The mirror still sees the narrow sky.
  let sky=vec3f(.0108,.0176,.0326)*open;
  let radiance=sky+gas*parishWick(q.lamp,n)+sleeve;
  let nv=saturate(max(dot(v,n),dot(v,N)*.826));
  let response=skyResponse((sqrt(vec2f(nv,rough))*31.+.5)/32.);
  let outer=mix(.037,.0204,saturate(wet*(1.-metal)*(.33+.67*saturate(N.y+.22))));
  let f0=mix(vec3f(outer),alb,metal);
  let spec=interfaceReflection(f0,vec2f(response.x,square(response.y)));
  let ray=reflect(-v,n);
  let visible=mix(background,saturate(1.44*parishSkyline(q.sky,ray)),q.held);
  let environment=mix(vec3f(.0014,.0013,.00143),wetSky(p,ray,rough),visible*smoothstep(-.33-.2*rough,.34+.2*rough,ray.y));
  let caustic=gas*parishWick(q.lamp,ray);
  let diffuse=alb*(1.-metal)*(1.-.094*wet);
  let beam=mix(1.,saturate(1.39*parishSkyline(q.sky,wardRift)),q.held);
  let spread=max(.283,rough);
  let transfer=diffuse*(saturate(dot(wardRift,n))/PI)+distribution(n,v,wardRift,spread,f0);
  return radiance*diffuse+spec*(environment+caustic)+transfer*roofsLight*(beam*f.params.y);
}
fn shade(m:Stone,film:ptr<function,f32>,returnY:ptr<function,f32>,front:bool)->vec3f{
  if((materialSet&128u)!=0u&&dark()){return cathedralLight(m,film);}
  let yard=(materialSet&512u)!=0u;
  let articulated=!yard&&m.radius<0.;
  let mat=matter[m.mat];
  let p=m.p;let v=unit(f.eye.xyz-p);
  var N=unit(m.n)*select(-1.,1.,dot(m.n,v)>=0.);
  let id=select(-1,i32(mat.period.w),(materialSet&1u)!=0u);
  let roofing=(materialSet&2u)!=0u&&abs(mat.scale.w)==3.;
  let timber=(materialSet&5u)!=0u&&abs(mat.scale.w)==4.;
  let vessels=(materialSet&4u)!=0u;
  let plated=vessels&&(mat.scale.w== -7.||mat.scale.w== -8.)&&!articulated;
  let silk=mat.scale.w== -10.&&articulated;
  let engine=dark()&&articulated&&(mat.scale.w== -12.||mat.scale.w== -13.);
  if(engine){N=cabCrown(m.measure,N);} // night-steam
  let blacking=engine&&mat.scale.w== -12.;
  let castIron=dark()&&mat.scale.w== -14.;
  let quaySide=vec2f(stationAxis.y,-stationAxis.x);
  let bank=dot(p.xz-cannonOrigin,quaySide);
  let atBridge=castIron&&p.y<15.6&&abs(bank)<23.4&&abs(dot(p.xz-cannonOrigin,stationAxis))<108.;
  let afloat=vessels&&(plated||(timber&&id<0))&&!articulated;
  let districtWall=(materialSet&16u)!=0u&&mat.wear.z>=0.;
  let fired=mat.scale.w== -2.||abs(mat.scale.w)==5.;
  let stock=mat.scale.w== -2.&&m.measure.z>.711;
  let sideWall=m.measure.xy+m.measure.zw;
  var uv=select(uvLocal(p/mat.period.xyz,N),m.uv/mat.period.xy*vec2f(1.,-1.),mat.scale.w>.5);
  // In the survey the small pitched roof swatch is 29 laid courses.
  // The wider rolled sheets and untextured lead have their own finish.
  let slate=roofing&&id>=0&&mat.period.x<3.&&N.y>.18&&N.y<.99;
  var roofMetres=mat.period.xy;
  if(slate){
    // The thicker plain tiles have a shorter gauge. The two close
    // pitches expose about 103 and 158 mm, respectively. The mapped
    // wards carry real distances from the eave in their UVs already.
    roofMetres*=mix(1.79,1.33,smoothstep(.0032,.0061,mat.wear.y));
    var metric=m.uv*vec2f(1.,-1.);
    if(mat.scale.w<.0){
      let rise=length(N.xz);
      metric=vec2f(dot(p.xz,vec2f(N.z,-N.x))/rise,-p.y/rise);
    }
    uv=metric/roofMetres;
  }
  // Shared world origin keeps the brick courses aligned where an
  // upper gable and the party wall meet. Tangent length is in metres
  // even when the frontage is oblique to the map axes.
  if(mat.scale.w== -2.&&abs(m.n.y)<.041){
    let tangent=normalize(vec2f(m.n.z,-m.n.x));
    uv=vec2f(dot(p.xz,tangent),-p.y)/mat.period.xy;
  }
  // Align the market setts to the two measured walls. Drainage runs
  // down the shallow floor toward the quay, independently of the tide.
  var channel=false;
  if((materialSet&32u)!=0u&&mat.wear.w< -2.5&&N.y>.81&&f.arcade[3].z>0.){
    let hall=hallPoint(p);
    let axial=hall.y+f.arcade[3].x;
    let grade=4.409+axial*.021706;
    channel=abs(hall.x-f.arcade[2].x)<33.8&&abs(axial-30.36)<30.48&&abs(p.y-grade)<.09;
    if(channel){uv=vec2f(hall.x,axial)/mat.period.xy;}
  }
  let dressed=(materialSet&32u)!=0u&&mat.scale.w== -9.&&N.y>.89&&!channel;
  var course=vec2f(.0);
  var rut=.0;
  var dressing=vec4f(.5);
  var tyre:WheelCut;
  let dx=dpdx(p);let dy=dpdy(p);
  if(dressed){
    let road=cartCourses(p.xz);
    // The same undulations that interrupt a joint set the spill
    // height. No two adjacent stones get different copies of an edge.
    dressing=rainField(p,dx,dy,vec3f(.219,.037,.219));
    course=road.xy+(dressing.rb-.5)*vec2f(.071,.026);
    rut=road.z;
    if(dark()&&squallLevel()>.0){
      tyre=wheelWear(p.xz,dressing.zy,max(length(dx),length(dy)));
    }
    uv=course*vec2f(.43,-.91)/mat.period.xy;
  }
  let du=dpdx(uv)*.92;let dv=dpdy(uv)*.92;
  let cx=dpdx(course);let cy=dpdy(course);
  let localDx=dpdx(m.color);let localDy=dpdy(m.color);
  let roofUV=uv;
  if(slate){
    // Keep the flashing at the head of the survey photograph out of
    // the middle of a pitch. Wrap on the measured lap, after taking
    // gradients. There is at least a whole course beyond either edge.
    uv.y=(2.96+25.*fract((29.*uv.y+.04)/25.))/29.;
  }
  let panel=m.measure.xy;
  let casement=(materialSet&8u)!=0u&&mat.scale.w==6.&&m.measure.z>.15&&m.measure.w>.19&&m.uv.y>=.999;
  let lantern=casement&&m.uv.y>=4.;
  let slit=m.radius>.0635;
  let r=m.radius-select(0.,.064,slit);
  let dxLocal=dpdx(panel);let dyLocal=dpdy(panel);
  let acrossDx=dpdx(m.measure.w);let acrossDy=dpdy(m.measure.w);
  let room=(materialSet&256u)!=0u&&dark();
  // The new upper rooms have real depth. Neighbouring shop windows
  // still look into the parallax rooms through their own curved glass.
  var lane=0.;
  if(!yard){lane=select(select(litStreet(p),.0,casement),1.,room);}
  if(room&&m.measure.x<-.5){return hollyInterior(m,N,dx,dy,film);}
  if(lane>=.9999&&!districtWall){return vintryLight(m,N,dx,dy,room,film,returnY);}
  var n=N;var alb=select(mat.base.rgb,m.color,articulated);
  let landing=m.measure.z== -1.4375;
  let paved=((materialSet&32u)!=0u&&mat.wear.w< -1.5)||landing;
  let blocks=mat.wear.w< -2.5;
  // Start with the dry substrate for both flights. The author's second
  // roughness is the wetted finish, not a different material at dusk.
  let receiverSkin=paved||roofing||timber||plated||silk||engine||atBridge||(id>=0&&mat.wear.w<1.5);
  var rough=select(mix(mat.base.w,mat.day.w,hour()),mat.base.w,receiverSkin);
  var surfaceFilm=.0;
  var freeWater=.0;
  var pore=.55;
  var grain=.72;
  var grainVariance=.0;
  var roadPolish=.0;
  var bedding=.0;
  var glassMask=.0;
  var cascade=.0;
  var roofShed=.56;
  var roofCover=.0;
  var roofAxis=N;
  var roofVariance=.0;
  var roofJoint=.0;
  var roofToe=.0;
  var metal=mat.hearth.w;
  if(m.measure.z< -1.5){
    // Under a pixel, the raised roll shares a footprint with the
    // adjacent plate. Preserve its bright edge at full resolution.
    let plate=matter[u32(m.measure.y)];
    let cover=m.measure.x;
    alb=mix(plate.base.rgb,alb,cover);
    rough=mix(mix(plate.base.w,plate.day.w,hour()),rough,cover);
    metal=mix(plate.hearth.w,metal,cover);
  }
  var windowReturn=vec3f(.0);
  var throughPane=vec3f(.0);
  var glowing=dusk(mat.day.rgb,mat.hearth.rgb);
  if(m.measure.z<0.){glowing*=m.measure.w;}
  if(dark()&&(m.mat==404u||m.mat==399u)&&squallLevel()>.0&&glowing.x>.0005){
    let light=garret(p,N,v,dx,dy);
    glowing*=light*mix(1.,3.2,wardGround(p.xz));
  }
  let riverside=hour()*riverBank(p);
  if(dark()&&m.mat>=611u&&m.mat<=615u&&(!yard&&atTug(p))){
    glowing*=select(12.28,1.78,m.mat==611u);
    if(m.measure.z== -1.40625){glowing=vec3f(1.,m.uv)*m.measure.w;}
  }
  if(riverside>.0&&(m.mat==255u||m.mat==258u||m.mat==261u)){
    glowing*=mix(1.,4.61,riverside);
  }
  if(m.measure.z== -1.3125){
    glowing=stationJet(m.color,p,N,v,max(length(dx),length(dy)),m.measure.w,mat.hearth.rgb);
    alb=vec3f(.162,.123,.081);
    rough=.276;
    metal=.02;
  }
  if(m.measure.z== -1.5625){
    // Ground opal lit inside the clock case. Hands, stops and letters
    // are the original castings standing just proud of the glass.
    let radius=length(m.uv);
    let lip=smoothstep(.76,1.027,radius);
    let pool=.37+.091*exp2(-1.8*dot(m.uv,m.uv));
    glowing=vec3f(1.,.597,.247)*(pool*(.91+.13*noise(m.uv*4.2)-.421*lip));
    rough=.393;
    metal=.012;
  }
  if(m.measure.z== -1.375){
    let lamp=f.arc[u32(round(m.measure.w))];
    let d=p-lamp.pos.xyz;
    let angle=saturate(dot(N,v));
    let foot=exp2(-square((d.y+.021)*8.63));
    // The upper reflectors concentrate their flux into 32–34 degrees.
    // Their small glass jackets show the same crater as the pendants.
    let beam=dot(lamp.energy.xyz,vec3f(.2126,.7152,.0722));
    let drop=select(.32,.108,m.measure.w>=f32(yardStart));
    let opal=select(1.,min(drop,47./max(.01,beam)),yardCount>0u);
    glowing=f.fittings.x*lamp.energy.xyz*(opal*(.029+.083*foot)*(.31+.69*angle));
    metal=.025;
    rough=.264;
  }
  if(m.measure.z== -1.25){
    glowing*=aisleWindow(p,unit(m.n),v,panel,m.uv,abs(dxLocal)+abs(dyLocal));
    metal=.194;
    rough=.147+.15*rough;
  }
  // The oil wick is seen through coloured glass. Account for the loss
  // before the sensor response, otherwise even the port light clips
  // through to yellow. The screen still cuts the same ten points.
  let screenedLens=m.measure.z<.0&&m.measure.z>-.75;
  if(screenedLens&&dark()){glowing*=.392;}
  if(casement){
    let across=unit(vec3f(m.n.z,.0,-m.n.x));
    let width=max(length(dxLocal),length(dyLocal));
    var room:Parlour;
    if(lantern){
      room=underLantern(panel,m.measure.zw,m.uv,across,v,N,width);
      if(dark()&&squallLevel()>.0){
        let bars=glazingBars(panel,m.measure.zw,width);
        // One lamp hangs somewhere under each light, or on the landing
        // below it. Soot and rain lie on the outside of the glass.
        let up=unit(cross(N,across));
        let heart=p-across*(panel.x+m.uv.x)-up*panel.y;
        let turn=.5+.5*sin(dot(heart,vec3f(3.71,1.93,5.37)));
        let soot=rainField(vec3f(dot(p,across),dot(p,up),heart.x),vec3f(dot(dx,across),dot(dx,up),0.),vec3f(dot(dy,across),dot(dy,up),0.),vec3f(.29,.071,.19));
        let grimed=smoothstep(.38,.61,.72*soot.r+.28*soot.g);
        room.light*=bars*(.13+1.02*turn*turn)*mix(.36,1.12,grimed);
        room.body*=.62+.38*bars;
      }
    }else{
      room=behindSash(panel,m.measure.zw,m.uv,across,v,N,width);
    }
    // Light from behind the pane crosses the glass once. Use the
    // existing room's colour and switch, even on a reflected facade.
    let lamp=max(mat.hearth.x,mat.hearth.y);
    let flame=mix(1.,.476,smoothstep(.65,4.72,lamp));
    if(dark()&&!lantern&&lamp>=.025){room.light=throughGlass(p,room.light);}
    glowing*=room.light*flame;
    // The ground glass behind the lower sashes returns some of
    // the light of a room towards the dark side of its partitions.
    if(!lantern){
      let floor=1.-smoothstep(7.2,13.6,p.y);
      glowing+=mat.hearth.rgb*(.061+.179*floor)*litStreet(p);
    }
    // Keep reflected sky outside the pane. The wall and any piece
    // of furniture visible through it have their own diffuse response.
    alb=select(room.daylight,alb*room.body,dark());
    throughPane=room.sun;
    metal=.0;
    let field=rainField(p,dx,dy,vec3f(.689,.049,.689));
    let face=saturate(dot(N,normalize(vec3f(-2.48,8.12,-1.59))));
    let rain=rainReach(p+N*.074)*rainAmount(p);
    let water=saturate((.314+1.88*face)*(.39+.61*rain));
    let smear=smoothstep(.41,.719,field.r+.183*(field.b-.5));
    // A wavy sheet behind the glazing bars, with a faint second image
    // from its inner face. Keep the bow in pane coordinates as the eye
    // travels along a curved terrace. Shelter controls the running film.
    let pitch=panel*vec2f(5.18,3.14)+m.uv.x*vec2f(17.,29.);
    let tilt=(.0091*sin(pitch.x+.82*sin(pitch.y))+.0047*sin(1.54*pitch.x))*exp2(-18.*width*width);
    let sag=.0074*sin(pitch.y+.47*pitch.x)*exp2(-9.*width*width);
    let putty=min(m.measure.z-abs(panel.x),m.measure.w-abs(panel.y));
    let bead=1.-smoothstep(.015,.053+width,putty);
    let bend=(field.gb-.5)*water*.052;
    n=unit(N+across*(tilt+bend.x)+vec3f(.0,sag+bend.y*.44,.0));
    rough=mix(.186,.077,water*smear)+.044*field.a+.157*bead;
    surfaceFilm=.54*water;
    if(lantern){
      // Local strips of rain run down the slope to the edge putty.
      // Distort the cloud image in the glass plane, even in a bank.
      let slope=unit(cross(N,across));
      let sheet=rainField(vec3f(panel+vec2f(m.uv.x,.0),m.uv.y),
        vec3f(dxLocal,.0),vec3f(dyLocal,.0),vec3f(.537,.059,.038));
      let run=smoothstep(.291,.744,sheet.a+.14*(sheet.g-.5));
      let wash=water*(.424+.576*run);
      let dust=bead*(.377+.38*sheet.r);
      n=unit(N+across*(tilt+.051*wash*(sheet.g-.5))+slope*(sag+.013*wash*(sheet.b-.5)));
      rough=.19+.147*dust-.095*wash+.059*sheet.g;
      surfaceFilm=.43*water+.52*wash;
      freeWater=.71*wash;
      glowing*=(1.-dust)*(.81+.365*sheet.r);
    }
  }
  let mist=pecan(p*vec3f(.62,.176,.62));
  if(id>=0){
    var reveal=1.;
    var screened=1.;
    let turf=mat.wear.w>1.5&&mat.wear.w<2.5;
    let gravel=mat.wear.w>2.5;
    if(districtWall){
      let paint=baySample(uv,p,N,v,i32(mat.wear.z),du,dv,dx,dy);
      uv=paint.uv;reveal=paint.shade;screened=paint.flame;
    }
    var rgb:vec4f;
    var data:vec4f;
    if(turf||gravel||(mat.scale.w== -1.&&N.y>.65)){
      let q=patchAt(uv);
      rgb=patchValue(atlas,q,id,du,dv);
      data=patchValue(surface,q,id,du,dv);
    }else{
      rgb=textureSampleGrad(atlas,repeatTex,uv,id,du,dv);
      data=textureSampleGrad(surface,repeatTex,uv,id,du,dv);
    }
    alb=rgb.rgb*mat.scale.xyz*reveal*shedBrick(m.mat,p); // night-steam
    if(articulated){alb*=m.color/max(mat.base.rgb,vec3f(.0001));}
    if(districtWall){
      let g=data.g;
      glassMask=g;
      // Integrate warm panes to the area of a pixel. Applying the emission
      // exponent to a whole distant facade would extinguish its small lit sashes.
      let paneArea=saturate((length(du)+length(dv))*9.2);
      let pitch=vec2f(textureDimensions(surface));
      let paneFilter=smoothstep(1.,2.,min(length(du*pitch),length(dv*pitch)));
      let integrated=max(.0,data.b-.5*(1.-rgb.a));
      let light=mix(pow(max(.0,data.b),1.42),integrated,paneFilter);
      metal=mix(metal,.39,g);rough=mix(rough,.078,g);
      let remote=smoothstep(.137,.936,paneArea);
      let lantern=mix(vec3f(1.,.239,.068),vec3f(1.,.562,.229),saturate(light*screened));
      let gold=mix(lantern,vec3f(.914,.416,.192),remote*.731);
      var seen=screened;
      if(dark()&&light>.0001&&screened>0.){
        seen=mix(throughGlass(p,vec3f(screened)).x,screened,.68*remote);
      }
      glowing+=gold*(2.44*light*hour()*seen*(1.-.313*remote));
      if(dark()){
        // The same authored lit-pane mask supplies the low-order return
        // onto the reveals and the surrounding brick. Integrate a sleeve
        // of roughly one metre. The light stays with this wall as it turns.
        let footprint=log2(max(1.,pitch.x*.047));
        let panes=textureSampleLevel(surface,repeatTex,uv,id,footprint).b;
        let sleeve=max(.0,panes-.143*light)*(.89+.26*screened);
        windowReturn=mix(vec3f(.36,.147,.042),.36*gold,.47)*sleeve*(1.-.817*g);
      }
      let d=1./pitch;
      let sx=textureSampleGrad(surface,repeatTex,uv+vec2f(d.x,0.),id,du,dv).r-data.r;
      let sy=textureSampleGrad(surface,repeatTex,uv+vec2f(0.,d.y),id,du,dv).r-data.r;
      n=bump(n,dx,dy,du,dv,vec2f(-sx,sy)*.92);
    }else{
      pore=data.a;grain=data.b;
      let rawSlope=data.rg*2.-1.;
      let depth=clamp(mat.wear.y*239.,.142,.875);
      // Remove the scan's mean tilt without losing its slope variance.
      let slope=(rawSlope+select(vec2f(.0),vec2f(.126,.106),slate))*depth;
      n=bump(n,dx,dy,du,dv,slope);
      // The mean axis sets the highlight direction. Only the unresolved
      // variance contributes to the width of the microfacet lobe.
      let variance=max(.0,1.-rgb.a-dot(rawSlope,rawSlope))*square(depth);
      var retained=1.;
      rough=clamp(rough+(data.b-.59)*select(.361,.218,paved),.09,1.);
      if(blocks){
        let seal=1.-smoothstep(.379,.599,data.a);
        alb*=mix(1.156,.496,seal);
        if(channel){
          // Washed stone retains a damp sheen under cover in daylight.
          alb*=vec3f(.763,.92,1.116);
          rough=mix(rough,.354+.076*seal,.644);
        }
        if(dressed){
          let slab=settFace(course,cx,cy);
          let skim=slab.resolved;
          bedding=slab.seam;
          roadPolish=slab.polished;
          // Keep the mineral and fine cleft of the scan, replacing
          // its square tessellation with the laid profile.
          let heart=mix(mat.base.rgb,rgb.rgb*mat.scale.xyz,.369);
          let washed=vec3f(.893,.954,1.087)*(1.+slab.tint);
          alb=heart*washed*(1.-.72*bedding);
          pore=slab.crown+.239*(data.a-.615);
          grain=.773+.331*(data.b-.812)-.115*roadPolish;
          let tooth=(rawSlope-vec2f(.02))*.192;
          // Additional crossfall only inside the two registered kerbs.
          // Longitudinal grade already comes from the survey triangle.
          let crown=.037*clamp(course.x/2.16,-1.,1.)*rut;
          n=bump(N,dx,dy,cx,cy,(slab.slope+tooth+vec2f(crown,.0))*vec2f(1.,-1.));
          retained=.258+.074*skim;
          rough=clamp(.728-.213*roadPolish+.119*bedding+.159*(data.b-.805),.41,.941);
        }
      }
      if(gravel){
        let band=noise(spin(p.zx*.82,.644));
        let chip=noise(spin(p.xz*5.44,-1.037));
        let area=saturate(.673*band+.669*chip-.181);
        alb=mix(mat.base.rgb,alb,.432)*mix(.618,1.408,area);
        n=unit(mix(n,N,.637));retained=.363;
        rough=clamp(rough+.227*(.5-area),.271,.942);
      }
      if(turf){
        let wide=noise(spin(.351*p.xz,.694));
        let broad=noise(1.12*p.zx+31.39);
        let detail=noise(spin(12.706*p.xz,-.567));
        let season=saturate(.812*wide+.484*broad+.361*detail-.314);
        alb*=mix(vec3f(.643,.624,.551),vec3f(1.396,1.148,.958),season);
        n=unit(mix(n,N,.539));retained=.461;
      }
      if(roofing){
        // The exposed pitches shed rain in narrow runs. Cooler, smooth
        // wet slates sit among drier courses rubbed dull by soot. Vary
        // the long bedding angle separately from the tile's fine grain.
        let cell=roofUV*roofMetres;
        let extent=max(length(dx),length(dy));
        let detail=1.-smoothstep(.351,1.816,extent);
        let bed=noise(cell*vec2f(.67,1.42)+spin(p.xz*.101,.6));
        let stream=noise(cell*vec2f(1.173,.37)+spin(p.xz*.137,-.634));
        let fine=(vec2f(bed,stream)-.5)*detail;
        let broad=1.-smoothstep(2.25,6.42,extent);
        let basin=(pecan(.574*p)-.5)*broad;
        let drain=(noise(cell*vec2f(.359,.237)+.344*p.yy)-.5)*broad;
        let runoff=saturate(.556+1.226*basin+.697*drain+.837*fine.y+.757*(.856-N.y));
        let shift=vec2f(.161*basin,.13*drain)+.123*fine;
        roofShed=runoff;
        if(slate){
          let clay=smoothstep(.0032,.0061,mat.wear.y);
          let downhill=unit(N*N.y-vec3f(.0,1.,.0));
          let course=slateCourse(roofUV,du,dv,clay,dot(v,downhill)/max(.25,dot(v,N)));
          let lap=course.lip;
          let rake=vec2f(.091,.095)*course.tilt-vec2f(.0,.189*lap);
          roofAxis=bump(N,dx,dy,du,dv,shift+rake);
          n=unit(n+roofAxis-N);
          // The blue channel of this scan is saturated everywhere.
          // Use its measured mineral colour and cleft for local polish.
          let stone=clamp(2.11*(dot(rgb.rgb,luminance)-.163)+3.8*(pore-.372),-.5,.5);
          let split=.513*stone+.224*course.tilt.x+.524*course.colour;
          grain=clamp(.694-.371*split+.133*lap,.39,1.);
          rough=clamp(rough+.361*(grain-data.b),.15,1.);
          roofShed=saturate(runoff+.68*split+.214*course.edge-.385*course.cavity);
          // A worked slate edge exposes blue-grey mineral. Fired plain
          // tiles wear back to iron-rich clay. Wash the upper faces and
          // leave the blackest deposits in the joint and along the lap.
          let mineral=mix(vec3f(.914,1.081,1.335),vec3f(1.292,1.104,.902),clay);
          let exposed=saturate(.49+.71*runoff+.72*course.colour);
          let bedding=mix(vec3f(.82,.811,.793),mineral*1.372,exposed);
          alb*=bedding*(1.+.357*course.colour+.591*course.edge-.134*lap);
          roofVariance=course.variance;
          roofJoint=course.cavity;
          roofToe=course.edge;
        }else{
          n=bump(n,dx,dy,du,dv,shift);
        }
        alb*=1.+.26*(runoff-.5);
        if(dark()&&squallLevel()>.0){
          // Thin, wet and sooted: it shows the slate through it and sits
          // in a dark margin of its own water.
          let unresolved=smoothstep(.23,.95,29.*length(vec2f(du.y,dv.y)));
          let courseHeight=select(.0,mix(fract(roofUV.y*29.),.5,unresolved),slate);
          let snow=roofSnow(p,N,dx,dy,courseHeight);
          roofCover=snow.x;
          let margin=4.*roofCover*(1.-roofCover);
          // After a day of rain the stone is soaked through, not only glazed.
          alb*=mix(.74,.56,runoff);
          let flakes=mix(vec3f(.27,.29,.32),vec3f(.62,.655,.70),snow.y);
          alb=mix(alb*(1.-.22*margin),flakes,roofCover);
          n=unit(mix(n,N,.64*roofCover));
        }
      }
      grainVariance=.47*variance*square(retained);
      alb*=mix(.762,1.149,data.a);
    }
  }
  if(landing){
    let chip=rainField(p,dx,dy,vec3f(1.719,.01,1.719));
    let flags=platformCourse(panel,m.measure.w,dxLocal,dyLocal,chip.rg-.5);
    let coal=rainField(p,dx,dy,vec3f(.343,.1,.343));
    let grit=clamp((alb.r-.393)*1.4,-.224,.326);
    let walked=saturate(.291+1.216*(coal.r-.354)+.287*flags.wear);
    let dirt=clamp(1.+grit-.82*(coal.b-.4),.382,1.282);
    alb=flags.tone*dirt*vec3f(.939,.951,.978);
    roadPolish=saturate(.223+.471*walked+.491*flags.wear-.409*flags.joint);
    bedding=flags.joint;
    pore=flags.face+.08*grit;
    let profile=flags.normal+vec2f(.014,-.018)*(coal.ba-.5);
    n=bump(unit(mix(n,N,.721)),dx,dy,dxLocal,dyLocal,profile*vec2f(1.,-1.));
    rough=.716-.217*roadPolish+.137*bedding;
    grainVariance=flags.variance+.098*grainVariance;
  }
  // Integrate the shaded chamfer over the pixel. A groove that falls
  // below the pixel pitch still has area, without turning into white pinpricks.
  var contact=(1.-roofJoint)*(1.-.364*bedding);
  if(r>.0005){
    let boundary=max(vec2f(0.),m.measure.zw-abs(panel));
    let span=max(vec2f(.00001),abs(dxLocal)+abs(dyLocal));
    let lo=max(vec2f(0.),boundary-.5*span);
    let hi=min(vec2f(r),boundary+.5*span);
    let cover=clamp((hi-lo)/span,vec2f(0.),vec2f(1.));
    let corner=(1.-cover.x)*(1.-cover.y);
    let edgeSlope=sign(panel)*cover*clamp(1.34-(lo+hi)/r*.58,vec2f(.13),vec2f(1.));
    n=bump(n,dx,dy,dxLocal,dyLocal,edgeSlope*vec2f(.574,-.574));
    contact*=mix(.42,1.,corner);
    alb*=mix(.796,1.,corner);
    rough=mix(max(rough,.574),rough,corner);
  }
  // A return inside the barrel sees only the opening across the slot.
  // Mean diffuse strip view factor .5*(1-(hypot(9,10.8)-10.8)/9)
  // is .319. Include one low-albedo bounce from the opposite face.
  if(slit){contact*=.379;}
  if(!paved&&mat.wear.w<-.5){
    let level=1.-smoothstep(1.47,2.27,p.y+.21*mist-.13*pecan(3.7*p));
    alb*=mix(vec3f(1.),vec3f(.26,.294,.207),level);
    rough=mix(rough,.374,level);
  }
  // The sign separates the authored patina of rolled metal or paint
  // from the wash on a photographed wall. Moving actors retain their
  // own pigments. Use the coarse wash when the fine scale is unresolved.
  let stain=select(mat.wear.x,.57,districtWall);
  if(atBridge&&p.y<8.73&&abs(bank)>14.19){
    // Lighter weathered stone colour on the two exposed rows of
    // fluted cylinders. Leave the deep girders, coping and gilt alone.
    // Each row retains the brush marks of its own paint campaign.
    let s=dot(p.xz-cannonOrigin,stationAxis);
    let start=select(-17.284,17.168,bank>.0);
    let centre=clamp(floor(s/44.958),-2.,1.)*44.958+22.479;
    let radius=vec2f(s-centre,bank-start);
    let r=length(radius);
    let ring=p.y+.2032*square(centre/107.0864);
    let shaft=smoothstep(.13,.44,ring)*(1.-smoothstep(7.92,8.06,ring));
    let band=smoothstep(8.215,8.267,ring)*(1.-smoothstep(8.527,8.602,ring));
    let flute=smoothstep(1.723,1.816,r+.0113*ring);
    let grain=rainField(p,dx,dy,vec3f(.187,.034,.187));
    let chips=smoothstep(.722,.912,grain.a);
    let dampBand=smoothstep(.6,2.47,ring+.191*(grain.b-.5));
    let ochre=vec3f(.632,.52,.355);
    let shade=mix(.525,1.,dampBand)*(.53+.21*grain.g+.261*flute);
    let intact=step(r,2.243)*saturate(shaft+band)*(1.-.844*chips);
    alb=mix(alb,ochre*shade,intact);
    metal=mix(metal,.021,intact);
  }
  if(stain<0.&&!articulated){
    let strength=-stain;
    let rain=rainField(p,dx,dy,vec3f(1.,.19,1.)*(1.55/8.));
    let swirl=rainField(p.zxy,dx.zxy,dy.zxy,vec3f(5.2/8.));
    let wash=mix(rain.r,swirl.g,.3);
    alb*=mix(1.,oxidation(wash),strength*.832);
    // Roughened outer skin remains on oxidised lead even after rain.
    // Add its lobe width in quadrature, with the varnished surface
    // contributing less as the metal takes up water.
    let surface=clamp(rough+.512*(swirl.g-.52),.132,.92);
    rough=sqrt(min(1.,square(surface)+strength*.337*mix(1.,.327,hour())*metal*smoothstep(.273,.47,mat.base.w)));
    let change=vec3f(swirl.b-.5,rain.a-.5,swirl.a-.5);
    n=unit(n+change*(.187*strength));
  }else if(stain>0.&&mat.wear.z<0.&&!paved&&!roofing&&mat.wear.w<1.5&&!articulated){
    let rain=rainField(p,dx,dy,vec3f(1.,.19,1.)*(.64/8.));
    let wash=.488+.581*(rain.r-.505)+.242*(mist-.5);
    if(stock){
      // Coal gathers in the lee of a parapet and down broken courses.
      // A narrow, slowly meandering stream cleans the centre of a wet
      // seam. The margins retain sulphate and soot beyond the wet face.
      let drop=sideWall.y;
      let width=2.*m.measure.z;
      let corner=min(sideWall.x,width-sideWall.x);
      let extent=max(length(dx),length(dy));
      let detail=1.-smoothstep(.112,.673,extent);
      let scale=1.-smoothstep(.624,1.892,extent);
      let crowd=rainField(p,dx,dy,vec3f(.031,.04,.031));
      let runoff=rainField(p+vec3f(.08*(mist-.5)),dx,dy,vec3f(1.07,.025,1.07));
      let apron=(1.-smoothstep(.05,.473+.916*rain.g,corner))*.919;
      let cap=1.-smoothstep(.21,.353+2.04*crowd.g,drop+max(.0,-m.uv.y));
      let deposit=1.-smoothstep(.242,.564,.697*rain.r+.303*crowd.r);
      // Water travels along the bedding joints before it spills over.
      // The crust catches light in mottled bands beneath the drain path.
      let course=floor((p.y+.021*runoff.r)/.301);
      let batch=noise(vec2f(floor((sideWall.x+.39*rain.g)/.91)-.61*floor(17.63*m.measure.z+.173*m.measure.w+.217*course),course));
      let brick=smoothstep(.52,.769,.617*crowd.g+.231*rain.r+.152*batch);
      let band=detail*(batch-.5)*(.074+.119*brick);
      let wet=clamp(.49+1.89*(runoff.g-.5)+1.341*(rain.r-.5),.0,1.);
      let streak=wet*mix(1.,.426,smoothstep(1.,9.,drop))*detail;
      cascade=saturate(.77*streak+.25*apron+.31*cap);
      let tone=.367+.196*(1.-deposit)+.122*(mist-.5)+.427*(crowd.g-.5);
      let leak=wash+scale*(tone-.5-.057*apron-.128*cap)+.118*streak-.061*detail+band;
      let salt=smoothstep(.492,.672,.486*crowd.r+.28*rain.a+.234*mist)*scale;
      alb*=mix(vec3f(1.),grime(leak),stain*1.281);
      let lime=(.21+.79*brick)*salt;
      let dust=scale*smoothstep(.467,.674,.486*crowd.g+.28*rain.r+.234*mist);
      alb=mix(alb,vec3f(.29,.223,.154),.083*salt+.449*lime);
      alb=mix(alb,vec3f(.057,.048,.043),.34*dust);
      alb=alb*mix(vec3f(1.),vec3f(1.316,1.33,1.368),hour()*(.418+.582*(1.-streak)));
      if(m.uv.x>.0){
        let light=sideWall-m.uv;
        let delta=max(vec2f(.0),abs(light)-vec2f(.566,.681));
        let glow=1./square(1.+4.061*dot(delta,delta));
        let sill=smoothstep(.597,1.022,light.y)*exp(-max(.0,light.y)*.619);
        let stain=1.-smoothstep(.01,.156,abs(abs(light.x)-.578+.033*(runoff.a-.5)));
        alb*=1.-detail*.77*sill*stain;
        // The window glass sits barely outside the brick face. A
        // grazing ray falls away rapidly beyond the lit reveal.
        windowReturn=hour()*vec3f(.184,.091,.035)*glow;
      }
    }else{
      alb*=mix(vec3f(1.),grime(wash),stain);
    }
  }else{
    alb*=1.+max(0.,stain)*clamp((mist-.5)*1.21,-.64,.37);
  }
  // Wet pores absorb light before a continuous liquid interface forms.
  // Drive both from the same storm, and resolve the two sides of a wall
  // independently using the actual incoming velocity of the rain.
  if(receiverSkin&&N.y> -.53){
    let falling=normalize(vec3f(-2.48,8.12,-1.59));
    let impact=saturate(dot(N,falling));
    let upFace=smoothstep(.067,.912,N.y);
    let amount=saturate(rainAmount(p)*rainReach(p+N*.109))*smoothstep(-.53,-.065,N.y);
    let damp=sqrt(amount);
    let extent=max(length(dx),length(dy));
    let far=smoothstep(.08,1.24,extent);
    let fresh=mat.day.w;
    var uptake=.0;
    var smoothCoat=.0;
    var liquidNormal=N;
    if(paved){
      // The low parts between individual setts join larger hollows as
      // they fill. Keep the raised crown and the uneven mortar separate.
      // Only a nearly horizontal face can hold a standing sheet.
      let bed=rainField(p,dx,dy,vec3f(.061,.027,.061));
      var worn=dressing;
      if(!dressed){worn=rainField(p,dx,dy,vec3f(.219,.037,.219));}
      let top=smoothstep(.919,.998,N.y);
      let low=(bed.r-.5)*1.461+(worn.g-.5)*.842;
      let relief=(pore-.555)*select(.382,.792,blocks);
      let gutter=1.-smoothstep(.123,.193,fresh);
      // Stone retains water between gusts. Integrate two earlier
      // positions of the moving rainfall along the same storm track.
      // Open headroom catches drift and roof runoff in a narrow mews.
      // The interior of a covered market receives neither.
      let prior=.66*rainAmount(p+vec3f(21.08,.0,13.515))+.34*rainAmount(p+vec3f(71.92,.0,46.11));
      let opening=headroom(p+N*.193);
      var supply=max(amount,prior*opening*(.65+.28*top));
      if(landing){
        // A roof stops fresh impact. Wind-blown rain at the entrance,
        // carriage runoff and moisture carried off the steps remain.
        let edge=min(panel.y,m.measure.w-panel.y);
        let sill=1.-smoothstep(.168,.913,edge);
        let approach=1.-smoothstep(111.,151.,panel.x);
        let apron=1.-smoothstep(.05,.63,abs(edge-.881-.136*(worn.b-.5)));
        let tracked=saturate(.611+1.73*(worn.r-.5)+1.46*(bed.b-.53));
        let carried=prior*(.073+.385*approach+.241*apron+.408*sill)*square(tracked);
        supply=max(amount,carried);
      }
      let stored=sqrt(supply);
      // Shallow wheel wear gathers water into long irregular strips
      // in the registered passage. Spills from the footway collect
      // at both kerbs. Enclosed surfaces cannot fill without supply.
      var head=low-relief+.303*supply+.139*stored-.236+.209*gutter-select(.0,.094,timber);
      var tracks=vec4f(.0);
      var width=.047+.159*far;
      if(dressed){
        let track=abs(course.x+.119*(bed.g-.5));
        let wheels=1.-smoothstep(.043,.232,abs(track-.763+.076*(worn.r-.5)));
        let edge=smoothstep(1.528,1.996,track)*(1.-smoothstep(2.123,2.52,track));
        // A paved hill drains even in hard rain. The crown sheds
        // water first. A worn joint or the sheltered side of a wheel
        // rut can still fill to the top of the neighbouring stone.
        let drop=smoothstep(.006,.063,length(N.xz));
        let crown=(1.-smoothstep(.07,1.78,track))*.074;
        let cut=rut*(.129*wheels+.175*edge-crown);
        let wear=(roadPolish-.5)*.044+.039*bedding;
        // Small connected hollows span several courses. The long side
        // follows the grade while the wheel line intermittently floods.
        let reach=rainField(p,dx,dy,vec3f(.206,.053,.114));
        let drift=.93*(reach.r-.5)+.368*(worn.g-.5)+.41*(bed.r-.5);
        head=drift-.88*relief+.177*supply+.167*stored-.115-.097*drop+wear+cut*stored;
        if(dark()&&squallLevel()>.0){
          tracks=tyre.marks;
          head+=.246*tracks.x*stored;
          roadPolish=saturate(roadPolish+.285*tracks.y);
          alb*=1.-.32*saturate(tracks.y);
        }
        // Subpixel changes in height become fractional water cover.
        width=.069+.102*smoothstep(.021,.098,extent)+.132*far;
      }
      if(landing){
        head=low+.27*(roadPolish-.5)-.348*(pore-.534)+.517*supply-.257;
      }
      let pool=top*smoothstep(.103-width,.103+width,head);
      let standing=pool*(1.-square(1.-stored));
      freeWater=standing;
      let crown=saturate(.58+.64*(bed.g-.5)+.575*(grain-.74)+.39*(pore-.5));
      let carried=stored*(.284+.716*upFace);
      let saturated=max(carried,select(.0,.37,channel));
      surfaceFilm=mix(saturated*(.786-.451*crown),1.,standing);
      let finish=clamp(fresh-.039+.184*crown+.104*(grain-.74)+select(.0,.094,timber),.172,.567);
      let coat=mix(rough,finish,saturate(1.22*saturated));
      rough=mix(coat,.088+.046*crown+.136*far,standing);
      smoothCoat=mix(.343*saturated,.963,standing);
      uptake=(.327+.203*(1.-crown)+select(.0,.048,timber))*saturated+.257*standing;
      liquidNormal=mix(N,vec3f(.0,1.,.0),.881*standing);
      if(dressed){
        // Retain tilted crowns above the film. Running water follows
        // the street grade while collecting in hollows between them.
        let tilt=vec3f(tracks.z,.0,tracks.w);
        n=unit(n+tilt);
        liquidNormal=mix(N+tilt,vec3f(.0,1.,.0),.61*standing);
        smoothCoat=mix(.204*saturated,.872,standing);
        surfaceFilm=mix(stored*(.46+.381*roadPolish),1.,standing);
        let cleft=.434-.195*roadPolish+.077*bedding+.097*(worn.g-.5);
        rough=mix(mix(mat.base.w,cleft,saturated),.106+.045*crown+.136*far,standing);
      }
      if(landing){
        let dragged=stored*(.354+.582*roadPolish);
        surfaceFilm=mix(dragged,.912,standing);
        smoothCoat=mix(.214*dragged,.851,standing);
        let scuff=.661-.348*roadPolish-.32*dragged+.131*bedding;
        rough=mix(clamp(scuff,.18,.73),.128+.143*far,standing);
        uptake=.541*dragged+.155*standing;
      }
      if(standing>.011&&extent<.33){
        // The thin film levels the joints. Evolve small slopes through
        // the third axis of a mip-filtered field, without translating
        // a wave pattern down the road.
        let beat=rainField(p+vec3f(.0,.361*f.eye.w,.0),dx,dy,vec3f(.361,.387,.361));
        let slope=(beat.ba-.5)*.046*(1.-smoothstep(.083,.33,extent))+puddleWind(p,extent,amount);
        liquidNormal+=standing*vec3f(slope.x,.0,slope.y);
      }
    }else if(roofing){
      // Slates shed water down the pitch. Keep the long bedding angle
      // while letting a thin slick drown the cleft in the slate itself.
      // A lee pitch continues to drain after the crest has taken
      // the wind. Keep that reservoir attached to the slate. A roof
      // under another roof never receives the earlier shower.
      let open=saturate(.355+.34*upFace+.398*impact);
      let lifted=p+vec3f(11.16,.0,7.155);
      let recent=rainAmount(lifted)*headroom(p+N*.234)*upFace;
      let washed=max(damp*open,sqrt(recent)*(.44+.36*upFace));
      let sheet=smoothstep(.313,.745,.759*roofShed+.167*pore+.074*mist);
      freeWater=washed*sheet;
      surfaceFilm=washed*(.42+.58*sheet);
      var polish=clamp(fresh-.178*sheet+.071*(grain-.73),.137,.413);
      smoothCoat=surfaceFilm*(.28+.438*sheet);
      uptake=(.291+.272*sheet)*washed*(1.-.56*metal);
      if(slate){
        // A moving skin fills the cleft but follows the bedding of
        // each piece. The exposed shoulder drains before the lap.
        liquidNormal=roofAxis;
        smoothCoat=washed*(.316+.61*sheet);
        polish=clamp(fresh+.041-.254*sheet+.175*(grain-.694)-.087*roofToe+.187*roofJoint,.117,.517);
        uptake=washed*(.157+.323*sheet)*(1.-.56*metal);
        freeWater*=1.-roofJoint;
        surfaceFilm*=1.-roofJoint;
      }
      rough=mix(rough,polish,saturate(1.27*washed));
      if(roofCover>.0){
        let bare=1.-roofCover;
        surfaceFilm*=bare;smoothCoat*=bare;freeWater*=bare;uptake*=bare;
        rough=mix(rough,.62,roofCover);
      }
    }else if(silk){
      // A stretched panel carries a film on the crown. The lower
      // portions drain down the ribs. Let the moving panel normals
      // resolve the gas flame and sky in the same lobe as the street.
      let wetting=saturate(damp*(.71+.39*impact)+.12*upFace);
      let pool=wetting*(.32+.68*upFace)*smoothstep(-.11,.39,N.y);
      surfaceFilm=.89*pool;
      freeWater=.49*pool*impact;
      rough=mix(.481,.287-.063*pool,wetting);
      uptake=.274*wetting;
    }else if(engine){
      // Steam condenses on cold tanks even inside the shed. Old rain
      // adheres to the lacquer and drains down the side as it moves.
      // The elevated arc and the low street return share the same film.
      let q=m.measure.xyw;
      let qx=vec3f(dxLocal,acrossDx);
      let qy=vec3f(dyLocal,acrossDy);
      let bead=rainField(q,qx,qy,vec3f(.659,.539,.641));
      let run=rainField(q+vec3f(.0,.081*f.eye.w,.0),qx,qy,vec3f(.421,.037,.39));
      let grime=rainField(q+vec3f(.792),qx,qy,vec3f(.17,.133,.21));
      let rivulet=smoothstep(.476,.778,.64*run.r+.36*bead.b);
      let patina=smoothstep(.354,.794,.72*grime.b+.28*bead.g);
      let sooted=patina*(1.-.58*rivulet);
      let stored=.556+.193*upFace+.237*rivulet-.263*sooted;
      let filmDepth=mix(stored,.987,damp*(.321+.48*impact));
      surfaceFilm=filmDepth;
      rough=clamp(.222+.115*sooted-.109*filmDepth+.052*bead.r,.137,.38);
      if(blacking){
        // Japanned sheet has an insulating, reflective coat over iron.
        // Only the fine chips should take the colour of the substrate.
        metal*=.027+.61*smoothstep(.661,.789,bead.a)*patina;
        alb*=.894+.181*grime.g+.092*bead.r;
      }
      let slope=vec3f(run.g-.5,bead.r-.5,run.a-.5)*.04+(grime.bgr-.5)*.054;
      n=unit(n+slope*(1.-.819*far));
      uptake=.08*filmDepth*(1.-metal);
    }else if(atBridge){
      // A thin streaked film on red lead, heavier in the splash band
      // and at meeting flanges. Retained moisture survives below the lip.
      let run=rainField(p,dx,dy,vec3f(.347,.018,.347));
      let peel=rainField(p,dx,dy,vec3f(.121,.162,.121));
      let channels=smoothstep(.413,.733,.79*run.g+.21*peel.b);
      let spray=1.-smoothstep(.117,1.35,p.y+.53*(peel.g-.5));
      let exterior=smoothstep(14.14,20.05,abs(bank));
      let wetting=max(spray,sqrt(rainAmount(p))*(.289+.612*exterior));
      let moisture=max(damp*impact,wetting)*(.682+.318*channels);
      let edge=smoothstep(.452,.775,peel.a);
      let scuff=saturate(.57*peel.r+.43*run.b);
      surfaceFilm=moisture;
      rough=mix(.371+.171*edge,.173+.093*edge+.072*(1.-channels),moisture);
      let colour=mix(.79,1.13,scuff);
      alb*=colour;
      uptake=moisture*.16;
      smoothCoat=moisture*.287;
      liquidNormal=unit(N+vec3f(run.r-.5,peel.a-.5,run.b-.5)*.068);
    }else if(plated){
      // Let water run down the plates, preserving the broken paint
      // and streaks in vessel coordinates as the hull turns and heels.
      let q=m.color;
      let run=rainField(q,localDx,localDy,vec3f(.372,.035,.372));
      let patina=rainField(q+vec3f(7.4,.0,.0),localDx,localDy,vec3f(.093,.186,.094));
      let track=smoothstep(.431,.722,.781*run.g+.219*patina.r);
      let waterline=(1.-smoothstep(.093,.696,p.y+.26*(patina.b-.5)));
      let current=saturate(.736*damp+.281*impact+.227*upFace);
      let retained=.242+.361*track+.221*patina.g;
      let amountWet=max(waterline,mix(retained,1.,current));
      let worn=mat.scale.w== -8.;
      let oxidation=smoothstep(.498,.785,.752*patina.a+.248*run.b);
      surfaceFilm=amountWet*(.552+.448*track)*(1.-.241*oxidation);
      let polish=select(.124,.168,worn)+.102*oxidation+.046*(.84-run.r);
      rough=mix(rough,polish,amountWet*(.616+.384*track));
      uptake=amountWet*select(.168,.074,worn)*(1.-.66*metal);
      let streak=.804+.291*patina.g-.131*track*run.r;
      alb*=vec3f(streak)*(1.-.27*waterline);
      // Wherry's rolled plate carries an explicit pigment value and a
      // measure of exposed primer in the otherwise unused mapping pair.
      if(m.uv.y< -16383.){
        let wear=saturate((-m.uv.y-16384.)*(.54+patina.a+.38*run.r));
        alb=mix(alb*m.uv.x,vec3f(.187,.074,.034)*streak,wear);
        rough=mix(rough,.442,wear*.72);
        surfaceFilm*=1.-.49*wear;
      }
      let tangent=unit(vec3f(N.z,.0,-N.x));
      let distortion=(run.ba-.5)*vec2f(.061,.029)+(.5-patina.rb)*.027;
      n=unit(n+(tangent*distortion.x+cross(N,tangent)*distortion.y)*(1.-.717*far));
    }else if(timber){
      // Water darkens the sawn grain and drains through plank seams.
      // Keep the scanned fibre structure even on a horizontal deck.
      if(afloat){
        let fibre=rainField(m.color,localDx,localDy,vec3f(.047,.641,.493));
        grain=saturate(.74+.57*(fibre.a-.52));pore=fibre.r;
        alb*=.773+.372*fibre.g;
      }
      let soak=max(damp*saturate(.364+.438*impact+.247*upFace),select(.0,.286,afloat));
      let grainMask=saturate(.54+1.27*(grain-.73)+.657*(.54-pore));
      surfaceFilm=soak*(.725-.374*grainMask);
      rough=mix(rough,clamp(.429*fresh+.102+.178*grainMask,.203,.523),soak);
      smoothCoat=.123*soak;
      uptake=soak*(.31+.094*grainMask);
    }else{
      // Vertical runnels follow a longer path along gravity than across
      // it. Crowns of dressed parapets collect a sheen, whereas porous
      // brick and its recessed mortar take up most of that water.
      let trails=rainField(p,dx,dy,vec3f(.254,.014,.254));
      let run=saturate(.58*cascade+smoothstep(.454,.692,trails.g+.187*(pore-.55)));
      let soak=damp*saturate(.271+.541*impact+.297*upFace+.354*run);
      let porous=select(.0,1.,fired);
      let face=soak*(1.-glassMask);
      let hold=.176+.459*upFace+.289*run;
      surfaceFilm=face*hold*(1.-.465*porous);
      let finish=clamp(fresh+.093+.123*porous-.129*upFace-.103*run,.219,.684);
      rough=mix(rough,finish,saturate(face*1.12));
      smoothCoat=.296*surfaceFilm;
      uptake=face*(.237+.196*porous+.046*run);
    }
    alb*=1.-uptake;
    n=unit(mix(n,liquidNormal,smoothCoat));
    grainVariance*=square(1.-smoothCoat);
  }
  // Fold unresolved slope variance into the final lobe after filling
  // pores. Distant mortar must not turn into moving pinpoints of light.
  rough=sqrt(sqrt(min(1.,square(square(rough))+grainVariance+roofVariance)));
  // These sheets are dimensioned in architectural bays. Keep the
  // author's UVs, reveals, dampness and light behind each pane. Let
  // the local street do the rest of the illumination.
  if(lane>=.9999&&districtWall){
    let finish=GroundLight(n,alb,rough,metal,.327*surfaceFilm,.206);
    return roomFlux(m,N,finish,glowing,false,false,false,film,returnY);
  }
  var bankLightWeight=.0;
  var bankLightValue=vec3f(.0);
  if(dark()&&!articulated&&lane<=0.&&f.nearby.w<.5&&m.measure.z!= -1.46875){
    let distanceM=length(p-f.eye.xyz);
    bankLightWeight=smoothstep(87.,111.,distanceM);
    // A solid wall under a measured pitch can use the surface field
    // closer than a transparent room or the pitch itself. Retain
    // individual lamp images in reach of streets, windows and the quay.
    var wall=.0;
    if(!paved&&!casement&&!roofing&&!atBridge&&!yard&&abs(N.y)<.48){
      let district=wardGround(p.xz);
      let lift=smoothstep(8.,15.,p.y)*(1.-smoothstep(44.,54.,p.y));
      let street=smoothstep(25.,46.,distanceM);
      let limits=smoothstep(79.,107.,distance(p.xz,walkCentre.xz));
      wall=district*lift*street*limits*(1.-smoothstep(.19,.48,abs(N.y)));
      bankLightWeight=max(bankLightWeight,wall);
    }
    if(bankLightWeight>.0){
      let indirect=pitchedLight(p,v,N,n,alb,metal,surfaceFilm,rough,windowReturn);
      let lamp=glowing*select(1.,2.21,!casement&&m.measure.z!= -1.3125&&max(mat.hearth.r,mat.hearth.g)>3.);
      // Surface probes already see the occluding building. Only
      // high-frequency joints and reveals need a second contact term.
      let signal=lamp+mix(contact,.63+.37*contact,wall)*indirect;
      bankLightValue=max(vec3f(.00001),air(signal,p));
      if(bankLightWeight==1.){
        *film=1.+saturate(dot(lamp,luminance)/max(.0001,dot(signal,luminance)));
        return bankLightValue;
      }
    }
  }
  let zenith=vault(p,N);
  let opening=wallOpening(p,N,zenith);
  let skyOcclusion=(1.-.364*exp(-max(0.,p.y)*.31))*(.37+.63*max(zenith,opening));
  // Sample the cosine lobe that actually faces out of the facade.
  // The low aperture is blocked by neighbouring roofs. The oblique
  // lobes still admit part of the high vault over a narrow street.
  let exposedFace=saturate(1.-abs(N.y));
  let eyeHeight=max(0.,p.y);
  let bankAspect=exposedFace*(1.-smoothstep(28.,84.,eyeHeight));
  let toward=f.sun.xz;
  let favour=saturate(.5+.5*dot(toward,N.xz));
  var returnWarm=.0;
  var openSide=opening;
  if(bankAspect>.035){
    let anchor=p+N*1.27;
    let offset=vec3f(toward.x,.0,toward.y)*9.74;
    let zen=vec3f(.0,6.42,.0);
    let face=vec3f(N.x,.0,N.z)*6.22;
    let away=headroom(anchor+face-offset+zen);
    let nearSun=headroom(anchor+face+offset+zen);
    let escape=mix(away,nearSun,.26+.48*favour);
    openSide=mix(opening,opening*(.31+.69*escape),bankAspect);
    // Sunlight from behind the wall strikes the opposing facade. A
    // low-order diffuse return uses the solidity of this hemisphere,
    // its upstream opening and the material of London stock brick.
    returnWarm=(1.-favour)*nearSun*(1.-escape)*bankAspect;
  }
  let l=f.sun.xyz;var sun=visibility(p,N);
  if(!articulated){sun=penumbra(p,N,sun,m.h.xy);}
  if(sun>.0){sun*=solarDimmer(p);}
  let wet=surfaceFilm;
  let up=.5+.5*n.y;
  let ray=reflect(-v,n);
  let floorRadiance=dusk(vec3f(.072,.062,.049),vec3f(.0014,.0013,.00143));
  let exposed=.043+.957*max(zenith,opening);
  let skyWeight=exposed*smoothstep(-.336-.2*rough,.339+.2*rough,ray.y);
  let airy=smoothstep(19.,56.,p.y);
  let lowSky=mix(floorRadiance,dusk(vec3f(.219,.197,.188),vec3f(.012,.017,.026)),airy);
  var env=mix(lowSky,wetSky(p,ray,rough),skyWeight);
  // A stone parapet sees the street obliquely. Its underside receives
  // a broad diffuse return. The wet conductor, by contrast, images only
  // the quarter below its particular ray and loses it as the ray lifts.
  var town=vec3f(.0);
  if(dark()&&p.y>21.&&p.y<238.&&opening>.001){
    let height=p.y-13.;
    let disk=smoothstep(21.,38.,p.y)*(1.-smoothstep(117.,238.,p.y));
    let apron=streetFlux(p.xz+.782*height*N.xz,height*1.513);
    let lower=.5*(1.-N.y);
    let light=vec3f(.068,.024,.0067)*disk*opening;
    town=light*(apron*lower);
    if(ray.y<.219&&skyWeight<.997&&metal+wet>.03){
      let path=height/max(.329,-ray.y);
      let reflected=streetFlux(p.xz+path*ray.xz,path*(.31+1.237*rough));
      let broadReturn=mix(reflected,apron,smoothstep(.264,.798,rough));
      let lift=1.-smoothstep(-.34,.219,ray.y);
      env+=light*(broadReturn*lift*(1.-skyWeight)*1.54);
    }
  }
  if(afloat&&ray.y<.103&&p.y<9.){
    // A face looking down from the rail can see the water even when
    // the sky is blocked by the same ship. Mirror its broad incident
    // lobe once off the tide. Occlusion at the river masks the return.
    let runout=min(48.,max(.0,p.y)/max(.081,-ray.y));
    let contactPoint=p.xz+ray.xz*runout;
    let hit=vec3f(contactPoint.x,.133,contactPoint.y);
    let aperture=headroom(hit)*district(contactPoint,1.).x;
    let reflection=wetSky(hit,vec3f(ray.x,abs(ray.y),ray.z),max(.38,rough));
    let grazing=.021+.92*pow5(1.-saturate(abs(ray.y)));
    let tide=mix(dusk(vec3f(.012,.013,.011),vec3f(.00072,.00083,.00098)),reflection,grazing);
    let reach=aperture*(1.-smoothstep(-.17,.103,ray.y))*(1.-smoothstep(5.2,9.,p.y));
    env=mix(env,tide,reach);
  }
  // A thin skin of rain is a dielectric. Let wetness narrow its
  // lobe, rather than increase normal-incidence reflectivity. Metal
  // keeps the conductor underneath and its own measured specular hue.
  let rainSkin=saturate(wet*(1.-metal)*(.33+.67*saturate(N.y+.22)));
  // A clear sheet reflects light at two boundaries. The second return
  // passes the outer surface twice. Absorption and scatter in the old
  // green glass suppress it most at the thicker edges of the crown.
  let outer=mix(.037,.0204,rainSkin);
  let glassBack=select(.0,.029*square(1.-outer),casement);
  let f0=mix(vec3f(outer+glassBack),alb,metal);
  // The moon reaches a wet pitch through the cloud deck. In half-vector
  // space its apparent solid angle scales as 1/(4 dot(v,h)). Fold the
  // width of the cloud aureole into the GGX area. This leaves the sky
  // reflection, every local lamp and the fine surface normal independent.
  var solarRough=rough*(1.-.173*rainSkin);
  let weathered=dark()&&squallLevel()>.0;
  let pitched=weathered&&(roofing||m.mat==401u||m.mat==405u);
  let cobbles=weathered&&paved&&N.y>.63;
  var moonlight=1.;
  var windowToSky=vec3f(.0);
  if(dark()&&roofing){
    let hv=max(.144,dot(v,unit(v+l)));
    let spread=.163+.054*mist;
    if(!pitched){solarRough=sqrt(sqrt(min(1.,square(square(solarRough))+.25*square(spread)/hv)));}
  }
  if(pitched){
    let hv=max(.144,dot(v,unit(v+l)));
    let winter=roofReturn(p,N,ray,dx,dy,wet,rough,roofShed,m.mat==401u||m.mat==405u,opening);
    solarRough=sqrt(sqrt(min(1.,square(square(solarRough))+winter.spread/hv)));
    moonlight=winter.clear*(1.-.82*roofCover);
    windowToSky=winter.cloud*(1.-.93*roofCover);
  }
  if(cobbles){
    // A whole wheel run falls in a single pixel over the wards. It can
    // return a broad glow but never a flat, polished image of the moon.
    // The close water sheet keeps its normal and the actual lamp image.
    let area=length(cross(dx,dy));
    let spread=smoothstep(.00091,.0181,area);
    let variance=spread*(.071+.064*(1.-freeWater));
    solarRough=sqrt(sqrt(min(1.,square(square(solarRough))+variance)));
    moonlight=1.-.79*spread;
  }
  let direct=distribution(n,v,l,solarRough,f0)*moonlight;
  let nv=saturate(max(dot(v,n),dot(v,N)*.826));
  // Integrate a white sky against the same masking and Fresnel terms
  // used for the beam. Spread the grazing views over the first columns.
  let optical=(sqrt(vec2f(nv,rough))*31.+.5)/32.;
  let response=skyResponse(optical);
  let spec=interfaceReflection(f0,vec2f(response.x,square(response.y)));
  // The walls of the wards, clear of the cathedral and its own light.
  var wardWall=0.;
  if(weathered&&!paved&&!roofing&&!slate&&!casement&&!articulated){
    wardWall=smoothstep(68.,96.,length(p.xz-walkCentre.xz))*(1.-smoothstep(.45,.7,abs(N.y)))*smoothstep(2.,5.,p.y);
  }
  if(wardWall>0.){
    // Fifty winters of coal smoke. No painted or rendered wall in the wards
    // stayed white, and a pale one shone like a cut-out against the night.
    let pale=max(0.,dot(alb,luminance)-.10);
    alb*=mix(vec3f(1.),vec3f(1.05,.97,.86)*((.10+pale/(1.+pale*13.))/(.10+pale)),wardWall*saturate(pale*25.));
  }
  let oldWall=wardWall*(1.-smoothstep(58.,84.,distance(p.xz,vec2f(340.,-66.))));
  if(oldWall>0.&&!fired&&!timber&&!plated){
    // The rendered returns on this street are lined out as stone. Soot runs down them in streaks between paler, lime-washed patches.
    let runs=rainField(p,dx,dy,vec3f(.47,.079,.47));
    let blots=rainField(p+vec3f(3.7),dx,dy,vec3f(.21,.19,.21));
    let drip=smoothstep(.42,.66,.62*runs.g+.38*blots.g);
    let bloom=smoothstep(.40,.62,.6*blots.r+.4*runs.a);
    let px=max(length(dx),length(dy));
    let row=floor(p.y/.42);
    let jy=(.5-abs(fract(p.y/.42)-.5))*.42;
    let jx=(.5-abs(fract(dot(p.xz,normalize(vec2f(-N.z,N.x)))/1.02+.5*fract(.5*row))-.5))*1.02;
    let ruled=max(1.-smoothstep(.004,.006+px,jy),1.-smoothstep(.004,.006+px,jx))*saturate(.010/max(.001,px));
    let coat=mix(vec3f(.92,.97,1.04),vec3f(1.08,1.,.88),bloom)*(mix(1.16,.58,drip)*mix(.78,1.16,bloom)*(1.-.52*ruled));
    alb*=mix(vec3f(1.),coat,oldWall);
  }
  var diff=alb*(1.-metal)*(1.-wet*.094);
  if(slate||paved){
    // Reserve the sky integral and the return below the liquid layer
    // before lighting the stone. In particular a grazing wet pitch
    // cannot also give back its whole diffuse reflectance.
    let front=.0204+.9796*pow5(1.-nv);
    let beneath=freeWater*square(1.-front)*.0161;
    diff*=max(vec3f(.0),1.-spec-beneath);
  }
  var mantle=vec3f(.0);
  if(dark()&&p.y<54.){
    let field=district(p.xz+2.27*N.xz,.74);
    let distanceY=square((p.y-9.)*.0616);
    let above=smoothstep(-.48,.27,N.y);
    let pool=field.a*field.a/(1.+distanceY);
    // Street-scale return from real fixed lamps. Keep it from bleeding
    // beneath the deck or through an enclosed wall.
    mantle=vec3f(.054,.022,.0056)*pool*above*zenith;
  }
  let ambientAccess=.119+.881*openSide;
  let exposure=(1.-.52*exp(-eyeHeight*.22))*ambientAccess;
  let floorBounce=dusk(vec3f(.076,.063,.05),vec3f(.0056,.0038,.0031))*(1.-up);
  // Above most of the coal and smoke column the unoccluded receiver
  // approaches the cosine integral of the physical sky. Keep sheltered
  // alleys and bridge vaults on the street-level sky transmission.
  let high=smoothstep(16.,47.,p.y)*(.57+.43*opening);
  // The blue opening above roof height also grazes the flanks of
  // heavy stone. No additional return reaches enclosed vaults.
  let blue=vec3f(.048,.278,.579)*high*(1.-.683*nv*nv);
  let skyTerm=dusk(dayScatter(n)*mix(vec3f(.462,.587,.803),vec3f(.731,.864,1.025),high),
                   nightScatter(n)*(vec3f(mix(.501,.832,high))+.824*blue));
  let granite=dark()&&!paved&&mat.wear.w<-.5;
  var waterTerm=bankLight(p,N,opening);
  if(granite||atBridge){waterTerm+=moonOnStone(p,n);}
  if(atBridge){
    let face=dot(n.xz,quaySide)*sign(bank);
    let reach=max(.0,20.055-abs(bank));
    let clearance=max(.0,9.7216-p.y);
    let cone=clearance/(.197+sqrt(square(reach)+square(clearance)));
    let outside=smoothstep(19.23,20.07,abs(bank));
    let aperture=mix(cone,1.,outside)*smoothstep(-.245,.893,face);
    let contour=vec3f(quaySide.x*sign(bank),.353,quaySide.y*sign(bank));
    let broad=nightScatter(unit(contour));
    let transmission=1.-smoothstep(14.67,15.6,p.y);
    waterTerm+=aperture*transmission*(.612*broad+.293*horizon(contour));
  }
  let courtBounce=vec3f(.145,.074,.039)*returnWarm*(1.-hour());
  let pall=select(1.,underPall(p),dark());
  let incident=stockfish(p,N,town+mantle+windowReturn+waterTerm+exposure*(skyTerm*pall+floorBounce)+courtBounce);
  // A paving stone in a street may be open to zenith but cannot
  // reflect sky through the opposite frontage. Test the reflected fan
  // and let the local throw of the windows fill the screened sector.
  var through=1.;
  var nearWall=1.;
  let coatMask=mix(smoothstep(.06,.34,wet),1.,hour());
  if(coatMask>.001&&(paved||articulated||roofing)){
    let side=vec3f(ray.z,0.,-ray.x);
    let centre=p+11.43*ray;
    let flank=headroom(centre-side*2.08)+headroom(centre+side*2.08);
    let top=headroom(p+18.28*ray);
    let sector=.28*flank+.44*top;
    through=mix(1.,mix(.197,1.,sector),coatMask);
    nearWall=mix(1.,mix(.717,1.,sector),coatMask);
  }
  // The specular ray and the diffuse sky cone can have very different
  // visibility on a wet pitch. Use the directional opening for the
  // narrow return. Do not screen it again by the entire hemisphere.
  let filmView=freeWater*(1.-smoothstep(.182,.434,rough));
  let exposedFilm=filmView*smoothstep(.0,.41,ray.y)*smoothstep(.014,.891,exposed);
  let skyReturn=mix(skyOcclusion*(.64+.36*openSide),1.,exposedFilm);
  var environment=spec*(env+windowToSky)*(skyReturn*through*pall);
  if(cobbles&&dressed&&wet>.023){
    let extent=max(length(dx),length(dy));
    let polish=saturate(1.17*freeWater+.728*surfaceFilm-.182);
    let fit=unit(mix(ray,reflect(-v,N),.336*(1.-polish)));
    let wall=opposingWindow(p,fit,extent,rough,polish);
    let broken=.61+.29*polish+.13*roadPolish;
    let view=spec*wall.rgb*(.271+.729*broken);
    let veil=mix(.221,.963,smoothstep(.0,.68,polish));
    environment=mix(environment*broken,view,wall.w*veil);
  }
  if(atBridge){
    let urban=wharfSky(p,ray,rough,quaySide,bank);
    environment=max(environment,spec*urban);
  }
  if(engine&&distance(p,f.eye.xyz)<72.){
    // The off-screen continuation is valid only on an outward flank.
    // Neither end of a coupled unit sees across the following vehicle.
    // Keep the ordinary depth test on those faces and inside the cab.
    let right=normalize(vec2f(.9523,.30517));
    let face=dot(n.xz,right);
    let exit=dot(ray.xz,right)*sign(face);
    let side=smoothstep(.413,.886,abs(face))*smoothstep(.091,.442,exit);
    let outer=smoothstep(.685,1.037,abs(m.measure.w));
    let coverage=side*outer*(1.-smoothstep(42.,72.,distance(p,f.eye.xyz)));
    if(coverage>.001){
      environment=mix(environment,reflectedApron(p,ray,rough,spec,environment),coverage);
    }
    let white=steamOverPaint(p,ray,rough);
    environment=environment*(1.-white.a)+spec*white.rgb;
  }
  if(casement){
    // The masonry above the recess can completely hide zenith from
    // the glass. Follow the outgoing ray over the sill. An opposite
    // warehouse can still screen this sky even in a well-lit street.
    let reach=p+.342*N;
    let window=headroom(reach+ray*6.57)*headroom(reach+ray*14.86);
    let clear=window*smoothstep(-.071,.29,ray.y);
    let low=exposed*mix(.816,1.13,openSide);
    let pavement=dusk(vec3f(.092,.083,.078),vec3f(.0031,.0036,.0052))*low;
    let reflected=mix(mix(pavement,lowSky,airy),env,clear);
    environment=spec*reflected;
  }
  if(freeWater>.01&&metal<.9){
    // Refraction into a shallow puddle or a full rivulet narrows the
    // visible cone of the mineral underneath. Integrate that return in
    // the broad lobe only, keeping the sharp image on the water above.
    let front=.0204+.9796*pow5(1.-nv);
    let enter=square(1.-front);
    let under=freeWater*(1.-metal)*enter*.0161;
    environment+=under*env*through*mix(skyOcclusion,1.,exposedFilm);
  }
  // Rough diffuse reflection on the porous substrate. The weak
  // retroreflection lives on rough, dry facets and falls away under
  // the water film. Keep the wet surface highlight in its own lobe.
  let nl0=saturate(dot(n,l));
  let halfway=.5+.5*clamp(dot(l,v),-1.,1.);
  let fd90=.5+2.*rough*halfway;
  let burley=(1.+(fd90-1.)*pow5(1.-nl0))*(1.+(fd90-1.)*pow5(1.-nv));
  let substrate=mix(1.,burley*(1.-.076*rough),saturate((1.-rainSkin)*(1.-metal)));
  let transmitted=select(diff*(nl0*substrate),throughPane,casement&&!dark());
  // Rain cloud spreads the moon. A ray strong enough to glint on slate drew single white gables on the skyline.
  // Its one direct path through the pall is longer than the mean of the sky.
  let incoming=sun*(transmitted/PI+direct)*f.beam.xyz*(f.params.y*(1.-.8*wardWall)*pall*pall);
  if(f.paving.w>.5&&paved&&N.y>.3){
    let at=roadUv(p);
    roadWeight=roadInside(at);
    if(roadWeight>.002){contact*=1.-.798*roadWeight*trafficSky(at,p.y);}
  }
  if(dark()&&f.paving.w>.5&&articulated){
    let weight=roadInside(roadUv(p));
    if(weight>.002){
      roadWeight=weight*.84;
      contact*=1.-.759*shelterAt(p,N)*weight;
    }
  }
  let receiver=select(p,p+N*.116,articulated);
  let filmRough=select(1.,mix(5.27,2.19,through),paved&&N.y>.81);
  // The bright side glass already represents the wick on its far side.
  // It cannot also be a front-lit reflector of the same flame.
  let late=front&&(materialSet&32u)==0u;
  let factor=select(1.,.167,screenedLens&&dark());
  var local=factor*(indoorReturn(p,N,ray,diff,spec*filmRough,rough)+streetReturn(p,N,ray,diff,spec*filmRough))+cabinReturn(p,n,v,diff,rough,f0);
  var grate=vec3f(.0);
  if(!late){
    let lamps=mountedLamps(receiver,p,n,v,diff,rough,f0,.0,granite||atBridge);
    grate=factor*lamps.grate;
    local+=factor*lamps.room
      +openHall(p,n,v,diff,rough,f0)+stationLight(p,n,v,diff,rough,f0);
  }else if(dark()){
    // The local illumination channel shows the incident term before
    // contact and lane coverage. Other debug channels never need lamps.
    let channel=i32(f.nearby.w);
    let share=select(contact*(1.-lane)*(1.-bankLightWeight),1.,channel==5);
    if(share>.0&&(channel==0||channel==5)){
      lateSurface=plateRecord(n,diff,f0,rough,share,N,articulated,granite||atBridge,screenedLens,roadWeight>.003);
    }
  }
  if(riverside>.0&&((m.mat>=950u&&m.mat<=952u)||(m.mat>=840u&&m.mat<=845u))){
    let fume=noise(vec2f(p.x+.471*p.z,p.y)*.327);
    let pane=mix(vec3f(.782,.583,.461),vec3f(1.154,1.021,.948),smoothstep(.173,.824,fume));
    glowing*=mix(vec3f(1.),pane*10.9,riverside);
  }
  let emit=glowing*select(1.,2.21,!casement&&m.measure.z!= -1.3125&&max(mat.hearth.r,mat.hearth.g)>3.);
  // Low-emission plates can see the street opposite. Encode an
  // azimuth in the unused half-float interval below the paving tags.
  // Keep the original source share on visibly luminous windows.
  if(casement&&!lantern&&f.screen.z<1.5&&f.nearby.w<.5&&(!dark()||mat.hearth.x<.025)){
    let azimuth=fract(atan2(n.z,n.x)/TAU);
    let bin=u32(round(azimuth*1024.))&1023u;
    *film=-unpack2x16float(0x3400u+bin).x;
    *returnY=-dot(environment,luminance)*contact;
  }
  if((plated||blacking)&&metal<.29&&abs(n.y)<.739&&f.screen.z<1.5&&f.nearby.w<.5){
    // A curved topside cannot be represented by a horizontal slope.
    // Keep the azimuth in alpha. The companion flow tag stores the
    // elevation, the return being replaced and seven lobe strengths.
    let lobe=wet*(1.-smoothstep(.201,.411,rough))*(1.-smoothstep(.576,.739,abs(n.y)));
    let strength=u32(round(7.*saturate(lobe)));
    if(strength>0u){
      let azimuth=fract(atan2(n.z,n.x)/TAU);
      let bearing=u32(round(azimuth*1024.))&1023u;
      let elevation=u32(round(saturate(.5+n.y/1.5)*255.));
      let old=max(.000001,dot(environment,luminance)*contact);
      let brightness=u32(clamp(round(log2(old)+16.),.0,15.));
      let packed=elevation+256u*brightness+4096u*(strength-1u);
      *film=-unpack2x16float(0x3000u+bearing).x;
      *returnY=-unpack2x16float(0x0400u+packed).x;
    }
  }
  // Preserve the normal of a liquid receiver until the camera has seen
  // the rest of the scene. One bit selects a narrow or pitched normal
  // cone. Seven reflectance levels separate slick joints and high crowns.
  // The payload is an exactly representable negative half float.
  if(f.screen.z<1.5&&(paved||roofing||timber||lantern||(blacking&&n.y>=.739))&&N.y>.61&&wet>.03&&f.nearby.w<.5){
    let coat=max(freeWater,wet*(1.-smoothstep(.246,.529,rough)))*smoothstep(.61,.864,N.y);
    let level=u32(round(7.*saturate(coat*1.172)));
    if(level>0u){
      let slopeWeight=select(.598,.649,dressed);
      let face=unit(mix(N,n,select(select(.287,.616,slate),slopeWeight,paved)));
      let slope=face.xz/max(.39,face.y);
      let pitch=max(abs(slope.x),abs(slope.y))>.143;
      let scale=select(.304,2.54,pitch);
      // Keep a true vertical code. A level pool must carry the image
      // through the horizon without a half-bin kick in both directions.
      let bits=select(3u,4u,pitch);
      let span=(32u<<bits)-2u;
      let grid=vec2u(round(saturate(slope/scale+.5)*f32(span)));
      let code=(grid.x>>bits)+32u*(grid.y>>bits)+1024u*u32(pitch)+2048u*level;
      *film=-unpack2x16float(0x3800u+code).x;
      // The low bits ride with the broad reflected energy. Use the
      // 30 normal half-float exponents, including the exact zero-light
      // bucket. The history decoder still sees a static surface.
      let mask=(1u<<bits)-1u;
      let lo=(grid.x&mask)|((grid.y&mask)<<bits);
      let old=max(.0,dot(environment,luminance)*contact);
      let stops=log2(1.+65536.*old);
      let y=u32(min(select(479.,119.,pitch),round(stops*select(24.,6.,pitch))));
      let data=lo|(y<<(bits*2u));
      *returnY=-unpack2x16float(0x0400u+data).x;
    }
  }
  switch(i32(f.nearby.w)){
    case 1:{return alb;}
    case 2:{return vec3f(min(1.,distance(p,f.eye.xyz)*.009));}
    case 3:{return incoming;}
    case 4:{return environment;}
    case 5:{return local+grate;}
    case 6:{return vec3f(zenith);}
    case 7:{return .5+.5*N;}
    case 8:{return diff*incident;}
    case 9:{return .5+.5*n;}
    case 10:{return vec3f(sun);}
    case 11:{return vec3f(select(.0,1.,slit));}
    case 12:{return vec3f(contact);}
    default:{}
  }
  // Between opposing dark facades the gaslit interiors contribute
  // directly. Reduce the return previously assigned to the whole street.
  let bounce=1.+f.weather.y*mix(.147,-.128,hour());
  var returnLight=diff*incident*bounce*nearWall;
  if(riverside>.0&&(yard||!atTug(p))){
    // Lamps, cargo and wet planks on the quay send a broad amber return up the brick and under the bridge girders.
    let climb=.34+.66*exp(-.062*max(0.,p.y-5.));
    let toward=.62+.38*saturate(.35-N.y);
    returnLight+=diff/(.72+5.2*dot(diff,luminance))*vec3f(.214,.122,.069)*(riverside*climb*toward*(.31+.69*contact));
  }
  let dockside=select(hour()*quayNear(p),0.,yard);
  if(dockside>.0){
    // Across the dock the brick sees open cloud. Down the lane it sees the wet stones and the lit rooms opposite.
    let lane=smoothstep(186.,194.,p.x);
    let climb=.62+.38*exp(-.055*max(0.,p.y-6.));
    let upright=1.-.88*smoothstep(.25,.85,N.y);
    let far=mix(1.,.46,smoothstep(-40.,-56.,p.z));
    let fill=mix(vec3f(.122,.132,.180),vec3f(.335,.215,.140)*(climb*far),lane);
    returnLight+=diff/(.72+5.2*dot(diff,luminance))*fill*(dockside*upright*(.34+.66*contact));
    returnLight+=spec*laneSky(ray,.09+.5*rough)*(dockside*smoothstep(.5,.9,N.y)*contact);
  }
  if(casement&&!dark()){
    // The room integral already includes the window's cosine, area
    // and depth. Use the radiance in the opening, independently of
    // the cosine on the vertical front wall and its dirt treatment.
    let highWindow=.13+.87*opening;
    let skyDoor=dayScatter(unit(N+vec3f(.0,.92,.0)));
    let opposite=vec3f(.124,.076,.047)*returnWarm;
    let windowField=highWindow*(skyDoor*vec3f(.968,1.026,1.061)+opposite);
    returnLight=diff*windowField;
  }
  var lodgings=vec3f(.0);
  if(m.measure.z== -1.46875){
    // A suspended gas pendant inside this particular room. The shade
    // cuts the upward cone. The sill, drapes and panes pass in front
    // in world space, including at the opposite end of the hall.
    let light=m.color;
    let l=unit(light);
    let red=vec3f(1.,.465,.178)*m.measure.w;
    let spread=dot(light,light)+.107;
    let shade=.128+.872*smoothstep(-.74,-.087,l.y);
    let beam=shade*5.831/spread;
    let at=dot(n,l);
    let cloth=m.measure.x==1.;
    let transmitted=select(.0,.389*saturate(.177-at),cloth);
    let flow=.103+beam*(saturate(at)+transmitted);
    let gloss=distribution(n,v,l,max(.327,rough),f0);
    lodgings=red*contact*(flow*diff/PI+beam*gloss);
    if(m.measure.x==2.){
      lodgings=red*4.25*(.47+.53*saturate(dot(n,v)));
    }
  }
  if(dark()&&(!yard&&atTug(p))&&m.mat>=530u&&m.mat<710u){
    let light=oilReturn(p+N*.106);
    let wetBrass=metal*mix(.177,.378,1.-nv);
    returnLight=returnLight*mix(.34,1.,light.w)+light.rgb*(1.77*diff+wetBrass*f0);
  }
  let coal=grate*select(contact,1.,articulated);
  let c=(returnLight+environment+incoming+local*mix(1.,bounce,.83))*contact+emit+lodgings+coal;
  // Camera-space occlusion estimates missing ambient light. It must
  // never darken an emitting pane between its own glazing bars. Alpha
  // carries the luminous share through the premultiplied glass pass.
  if(dark()&&*film>.5){
    let source=dot(emit+.674*(contact*local+coal),luminance);
    *film=1.+saturate(source/max(.0001,dot(c,luminance)));
  }
  let original=max(vec3f(.00001),air(c,p));
  if(lane>.0001){
    var gloss=1.;var tint=.0;
    var painted:vec3f;
    if(districtWall){
      let finish=GroundLight(n,alb,rough,metal,.327*surfaceFilm,.206);
      painted=roomFlux(m,N,finish,glowing,false,false,false,&gloss,&tint);
    }else{
      painted=vintryLight(m,N,dx,dy,room,&gloss,&tint);
    }
    if(lane>.5){*film=gloss;*returnY=tint;}
    return mix(original,painted,lane);
  }
  return mix(original,bankLightValue,bankLightWeight);
}
@fragment fn street(m:Stone)->SurfaceFilm{
  var coating=1.;
  var returnY=.0;
  let rgb=shade(m,&coating,&returnY,true);
  var result=finishPlate(rgb,returnY,m.h,m.prior);
  return printed(vec4f(result.light.rgb,coating),result.flow,lateSurface);
}
@fragment fn reflected(m:Stone)->@location(0) vec4f{
  var coating=1.;var returnY=.0;
  let c=shade(m,&coating,&returnY,false);
  trimReflection(m.p);
  return vec4f(c,1.);
}
// Both the material pass and the isolated rig witness use this coverage.
// Gradients come from the projected feather, including in a partial quad.
fn vanePaint(uv:vec2f,layer:i32,du:vec2f,dv:vec2f)->vec4f{
  let paint=textureSampleGrad(atlas,repeatTex,uv,layer,du,dv);
  if(paint.a<.36){discard;}
  return paint;
}
fn plumage(m:Stone)->vec3f{
  let p=m.p;let id=m.mat;let uv=m.uv;
  let u=dpdx(uv);let w=dpdy(uv);
  let dx=dpdx(p);let dy=dpdy(p);
  let v=unit(f.eye.xyz-p);
  let exposed=dot(m.n,v)>=0.;
  var ng=unit(m.n)*select(-1.,1.,exposed);
  let face=select(m.measure.yw,m.measure.xz,exposed);
  let occlusion=mix(.377,1.,mix(face.x,face.y,.316));
  let det=sign(u.x*w.y-w.x*u.y);
  let t=unit((dx*w.y-dy*u.y)*det);
  let b=unit((dy*u.x-dx*w.x)*det);
  var pigment=m.color;
  var n=ng;var rough=.632;
  var measures=vec4f(.5,.5,.641,.54);
  let tuft=id==26u;
  let vane=tuft||id==9u;
  let fibrous=tuft||(id==9u&&uv.x<.875);
  if(vane){
    let mesh=unit(cross(dy,dx));
    let visibleN=select(-mesh,mesh,dot(mesh,v)>0.);
    let mismatch=smoothstep(.073,.417,1.-dot(visibleN,ng));
    ng=unit(mix(ng,visibleN,.012+.887*mismatch));
    let layer=select(0,1,tuft);
    let footprint=paintWidth(id,1u);
    let du=u*footprint;let dv=w*footprint;
    let paint=vanePaint(uv,layer,du,dv);
    // The paired Blender look retains 34 percent of the underlying down
    // pigment. The wider flight feathers use their full painted pattern.
    let down=mix(vec3f(1.),paint.rgb,.66)*vec3f(1.37,1.32,1.25);
    pigment*=select(paint.rgb,down,tuft);
    n=ng;
    if(fibrous){
      measures=textureSampleGrad(surface,repeatTex,uv,layer,du,dv);
      if(tuft){
        let relief=measures.xy-.502;
        n=unit(ng+(t*relief.x+b*relief.y)*1.546*f.plumage.x);
        rough=measures.z;
      }else{
        let strands=vaneRidges(uv,u,w);
        let axis=unit(cross(ng,t));
        let parallel=axis*sign(dot(axis,b));
        let relief=(measures.xy-.502)*1.493+strands.xy;
        n=unit(ng+(t*relief.x+parallel*relief.y)*f.plumage.x);
        pigment*=1.+strands.z;
        rough=clamp(measures.z-.423*strands.z,.201,.976);
      }
    }
  }
  let pixel=max(length(u),length(w));
  if(id==37u){
    let form=rhamphotheca(uv,pixel,pigment);
    pigment*=form.z;
    rough=form.w;
    n=unit(ng+t*form.x+b*form.y);
  }
  castOnWeb(p,ng);
  if(airCover>.0){airCover*=solarDimmer(p);}
  let sunlit=airCover*pinionCover;
  let sky=featherIrradiance(n);
  if(fibrous){
    let axes=webAxes(n,b,t,uv,tuft);
    // Rain passes a fast bird almost head on. Coat the leading webs on
    // impact while the lee of the neck and the underside stay downy.
    // Retention changes slowly across the shower front. A brief transit
    // through the dark of a span cannot dry the overlapping primaries.
    let impact=max(.0,dot(ng,f.relativeRain.xyz));
    let impinging=impact/(8.12+.246*f.relativeRain.w);
    let incidence=impinging/(1.+impinging);
    let face=smoothstep(-.37,.83,ng.y);
    let saturation=(.52+.48*rainAmount(p))*(.068+.123*face+.229*incidence);
    let damp=saturation*select(1.,.719,tuft)*(.526+.474*occlusion);
    let groomed=max(.189,rough*(1.-.552*damp));
    return featherBSDF(p,n,ng,v,pigment,groomed,occlusion,axes[0],axes[1],uv,measures,tuft,damp,sunlit,sky,m.radius);
  }
  if(id==36u){
    let pupil=cornealAxis(ng,t,b,uv);
    return raptorEye(p,ng,v,t,b,uv,pixel,sunlit,featherIrradiance(pupil))+
           litWeb(p,ng,v,pigment,.153,.0);
  }
  let reflected=reflect(-v,n);
  let spec=distribution(n,v,eagleSun(),rough,vec3f(.041));
  let beam=sunColor()*sunlit*(pigment*saturate(dot(n,eagleSun()))/PI+spec);
  let film=featherSky(reflected,rough)*(.024+.177*pow5(1.-saturate(dot(v,n))));
  let c=(pigment*(sky+riverGlow(n))+beam+film+litWeb(p,n,v,pigment,rough,0.))*occlusion;
  return c+keratinBounce(p,n,v,pigment,rough,occlusion,id,uv);
}
@fragment fn wings(m:Stone)->SurfaceFilm{
  let wing=finishPlate(plumage(m),.0625,m.h,m.prior);
  return printed(wing.light,wing.flow,vec4u(0u));
}
@fragment fn echo(m:Stone)->@location(0) vec4f{return vec4f(plumage(m),1.);}
@fragment fn cloud(v:Screen)->@location(0) vec4f{return vec4f(overcast(skyRay(v.uv),0.),1.);}
@fragment fn sky(v:Screen)->Film{
  let d=skyRay(v.uv);
  return finishPlate(overcast(d,18.),0.,v.h,f.previous*vec4f(f.eye.xyz+5000.*d,1.));
}

fn aboveWater(p:vec3f,d:vec3f)->vec3f{return overcast(d,0.);}
fn crossing(axis:vec2f)->vec2f{return vec2f(-axis.y,axis.x);}
