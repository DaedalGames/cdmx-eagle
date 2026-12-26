// night-steam. The rain clouds over the city, for the London Christmas night only (URL &sky=0 restores the shipped deck).
// Three sheets of photographed cloud pass over one another: a high broken layer with the moon behind it, the rain
// cloud below, and torn scraps under that. Each opening follows the folds in the photograph, so its edge is a cloud's.
// Four levels share booking.w: the bird below 8, then the sky, the mist and the engine's paint in quarters, counted in 8, 64 and 512.
fn birdLevel()->f32{return f.booking.w-8.*floor(f.booking.w*.125);}
fn squallLevel()->f32{let n=floor(f.booking.w*.125);return .25*(n-8.*floor(n*.125));}
// A sheet at a real height. Camera parallax eases out in the far districts, and the wind turns the sheet slowly,
// so a long flight never winds the photograph up into a point.
fn cloudSheet(origin:vec3f,d:vec3f,height:f32,rise:f32,azimuth:f32)->vec2f{
  let level=max(0.,d.y);
  let room=max(40.,height-origin.y);
  let away=origin.xz-vec2f(380.,60.);
  let p=d.xz+away*(level/(room+.62*length(away)));
  let ray=unit(vec3f(p.x,rise*level,p.y));
  return vec2f(.5+(atan2(ray.z,ray.x)+azimuth)/TAU,.5-asin(clamp(ray.y,-1.,1.))/PI);
}
fn cloudLight(uv:vec2f)->f32{
  let c=textureSampleLevel(clouds,envFilter,uv,2,0.);
  return dot(16.*c.rgb*c.rgb*c.a*c.a,luminance);
}
// The same photograph four times finer. A whole number keeps the turn of the sky seamless, and folding its height
// keeps the sample clear of the stretched poles.
fn cloudGrain(uv:vec2f,phase:f32)->f32{
  return cloudLight(vec2f(4.*uv.x+phase,.18+.28*abs(2.*fract(6.2*uv.y+.5*phase)-1.)))-1.4;
}
// The storm breaks behind St Paul's. The photograph's own rift is drawn down to the dome, and through it stands the high bank that the
// moon lights from behind us. It belongs to the sheet, so it tears along the sheet's folds and drifts with them. &sky=.75 closes it.
fn breakShare()->f32{return saturate(4.*squallLevel()-3.);}
// What wet lead and slate mirror of it, too blurred to need the photograph.
fn breakGlow(ray:vec3f)->vec3f{
  let toward=dot(ray.xz,vec2f(-.469,-.883))/max(.05,length(ray.xz));
  return vec3f(.028,.042,.057)*(breakShare()*exp2(-12.*(1.-toward))*smoothstep(-.03,.15,ray.y)*(1.-smoothstep(.35,.75,ray.y)));
}
// Reflections pass no detail: ripples hide torn edges, so they save the two fine samples.
fn squallBank(origin:vec3f,d:vec3f,detail:f32)->vec3f{
  let level=max(0.,d.y);
  let mu=dot(d,f.sun.xyz);
  let near=exp2(-4.6*(1.-max(0.,mu)));
  let moon=dot(moonVault(d),luminance);
  var a=cloudSheet(origin,d,430.,3.9,2.3+.0021*f.eye.w);
  let b=cloudSheet(origin,d,215.,2.6,4.9+.0047*f.eye.w);
  let turn=fract(a.x-.03)-.5;let tall=a.y;
  let clear=breakShare()*exp2(-square(square(11.765*turn)))*smoothstep(.02,.30,tall)*(1.-smoothstep(.43,.56,tall));
  a-=vec2f(.03,.10)*clear;
  // Fine folds tear the edges. They fade towards the horizon, where the sheet is squeezed and they would shimmer.
  let fine=max(smoothstep(.03,.22,level),clear*smoothstep(.012,.07,level));
  var da=0.;var db=0.;
  if(detail>0.&&fine>0.){da=cloudGrain(a,.31)*fine;db=cloudGrain(b,.77)*fine;}
  let rain=cloudLight(a+vec2f(.008*da,.0048*db));
  let scraps=cloudLight(b+vec2f(.008*db,.0048*da));
  let thin=rain+clear*mix(.45,1.15,smoothstep(.30,.39,tall));
  // They bite only where the broad cloud is already thin, so a solid bank stays whole.
  let lower=scraps+.68*db*smoothstep(.70,1.20,scraps+.34*(thin-1.4));
  let opening=thin+.68*da*smoothstep(1.05,1.55,thin+.5*(scraps-1.4))+.5*(lower-1.4);
  let lit=max(near,.9*clear);
  var beyond=moon;
  if(clear>.01){
    var bank=.29;
    if(detail>0.){
      let c=textureSampleLevel(clouds,envFilter,vec2f(.12+2.8*turn+.004*da,.335+.8*(tall-.36)+.003*db),1,0.);
      bank=dot(32.*c.rgb*c.rgb*c.a*c.a,luminance)*(1.+.3*da);
    }
    beyond=mix(moon,.10+.66*pow(saturate(4.*(bank-.17)),1.25),saturate(1.6*clear));
  }
  // Exponential extinction through the low bank, above the outermost
  // reach of the froxel grid. The bright side of a break sees the upper
  // bank, and the low scud absorbs the sharpest part of its highlight.
  let folds=saturate((rain+.34*da-.28)*.348);
  let thickness=max(.0,2.12-opening);
  let oblique=1./(.39+.83*sqrt(level));
  let shade=exp(-2.29*thickness*oblique);
  let forward=exp2(-25.*(1.-mu));
  let fill=(.48+.65*near+.19*clear)*folds*folds;
  let bottom=vec3f(.021,.027,.036)+vec3f(.582,.743,.954)*fill;
  let upper=vec3f(.812,.953,1.134)*(beyond*(.681+.876*lit)/(1.+.51*beyond));
  // Each bright lining is the rim of a lit thickness, traced along the
  // projected moon rather than around the centre of the view.
  let side=vec2f(d.x*f.sun.z-d.z*f.sun.x,d.y*mu-f.sun.y);
  let ahead=cloudLight(a+vec2f(.009,.026)*side);
  let rim=smoothstep(.014,.509,ahead-rain+.13*da)*(.32+.68*near);
  let edge=exp(-square((opening-1.566)*3.15));
  let pearl=vec3f(.71,.882,1.17)*edge*(.097+.354*rim+.148*clear);
  let shaft=forward*shade*(.123+.421*folds);
  let deposit=vec3f(1.28,1.14,1.)*shaft;
  var c=mix(bottom,upper+deposit,shade)+pearl;
  // A second, lower sheet, edge-lit by the same narrow gaps.
  let torn=saturate((scraps+.289*db)*.395);
  let mass=(1.-smoothstep(.9,1.56,lower+.34*(thin-1.4)))*.935*smoothstep(.011,.13,level);
  let rag=vec3f(.025,.027,.036)+vec3f(.338,.457,.588)*torn*torn*(.48+.68*near);
  c=mix(c,rag,mass);
  let foot=.245+.23*smoothstep(-.14,.81,mu);
  // The amber foot of the cloud deck follows the density of gas-lit
  // streets beneath it. The high sky is lit from the opposite direction.
  let cone=min(1350.,max(21.,249.-origin.y)/max(.053,level));
  let basin=streetFlux(origin.xz+d.xz*cone,233.);
  let glow=basin*(.241+.759*smoothstep(.19,.727,basin))*(1.-smoothstep(.012,foot,level));
  let relief=.57+.73*saturate((scraps-.55)*.9+.35*db);
  let horizonFire=vec3f(.418,.136,.034)*(glow*(.72+.28*mass)*relief*(1.-.819*shade));
  return c+horizonFire;
}

// The bottom of the smog chart is a wraparound picture of the upper
// half of the sky. Half a texel of margin separates the two projections.
fn stormView(ray:vec3f)->vec4f{
  let border=.5/f32(textureDimensions(smog,0).x);
  let a=atan2(ray.z,ray.x+1e-8);
  let h=asin(saturate(ray.y));
  let uv=vec2f(.5+a/TAU,.5+clamp(.625*h/PI,border,.3125-border));
  return textureSampleLevel(smog,envFilter,uv,1,0.);
}
// The volume carries the lit cloud bank and optical transmission separately.
// The sunward face has a narrow coherent component and a much wider fringe.
// Reflection rays already receive the first of these in their slope integral.
// December cloud aperture
// Change the angular scale of the material without wrapping or folding
// the vertical coordinate. The fine folds move with their parent layer.
fn highTear(p:vec2f)->vec2f{
  let u=clamp(.5-p.y,0.,.5);
  return vec2f(3.*p.x+.883+.166*u,.418-2.32*u/(1.+3.76*u));
}
fn lowTear(p:vec2f)->vec2f{
  let u=clamp(.5-p.y,0.,.5);
  return vec2f(3.*p.x+.283-.166*u,.457-2.86*u/(1.+4.61*u));
}
fn rainPorosity(p:vec2f)->f32{
  let upstream=.5-p.y;
  let sky=.68+.949*smoothstep(.036,.252,upstream)+.122*smoothstep(.369,.455,upstream);
  let transmitted=cloudLight(p);
  return (transmitted-sky)/(.427+.482*transmitted);
}
fn nightVault(ray:vec3f,disc:f32)->vec3f{
  let h=max(.0,ray.y);
  let mu=clamp(dot(ray,f.sun.xyz),-1.,1.);
  let arc=1.-mu;
  let phase=smoothstep(.008,.079,h);
  let low=cloudSheet(f.focus.xyz,ray,194.,2.076,4.81+.0047*f.eye.w);
  let high=cloudSheet(f.focus.xyz,ray,352.,1.84,2.939+.0021*f.eye.w);
  let fine=saturate(disc)*smoothstep(.008,.067,h);
  let curl=fine*vec2f(rainPorosity(highTear(high)),rainPorosity(lowTear(low)));
  let highGap=rainPorosity(high+.0067*curl);
  let lowerGap=rainPorosity(low+.005*curl.yx);
  let shear=vec3f(curl.y+.3*curl.x,curl.x-.22*curl.y,curl.x-curl.y);
  let cloud=stormView(unit(ray+.014*phase*shear));
  let mass=1.-cloud.a;
  let front=exp(-11.8*arc);
  let soft=exp(-31.96*arc);
  let cold=exp(-87.42*arc);
  let close=exp(-451.*arc);
  // A half-degree moon behind the layer. Extinction in the optically
  // thick base removes its core, while the anisotropic aureole remains.
  let core=(1.-smoothstep(.0000075,.000014,arc))*saturate(disc);
  let discPower=core*smoothstep(.34,.84,cloud.a);
  // Distribute unresolved openings and torn scud around the true light
  // in the lower deck. Keep a moving fringe on closed edges as well.
  let halo=smoothstep(-.381,.51,1.46*highGap+.973*curl.x);
  let rags=smoothstep(-.452,.387,1.18*lowerGap+.739*curl.y);
  let edge=4.*rags*(1.-rags);
  let horizon=vec3f(.0064,.0094,.014)+vec3f(.018,.019,.023)*soft;
  let thin=saturate(.071*mass+.986*cloud.a+.321*halo);
  let blue=vec3f(.007,.017,.024)*(.182+.544*front);
  let wash=vec3f(.011,.026,.043)*soft;
  let source=vec3f(.039,.084,.119)*cold+
    vec3f(.316,.487,.615)*close+vec3f(1.21,1.34,1.5)*discPower;
  let distant=vec3f(.005,.009,.017)*(1.-.8*smoothstep(.04,.46,h));
  let beam=(distant+source)*(.037+.206*thin+.134*halo);
  let grey=cloud.rgb*(.393+1.88*halo)+blue*(.28+halo)+beam+wash;
  let silver=edge*(.013+.037*soft+.063*cold)*halo;
  let open=.135+.865*rags;
  let key=vec3f(.986,1.08,1.254);
  let near=vec3f(.0016,.0035,.0052)+vec3f(.006,.016,.024)*front;
  let lanes=(1.-smoothstep(.023,.18,h))*vec3f(.009,.0038,.0017)*mass;
  let field=mix(near+lanes,grey,open)+key*silver*(.535+.465*thin);
  return mix(horizon,field,smoothstep(.007,.10,h));
}
