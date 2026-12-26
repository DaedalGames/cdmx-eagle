// Over the ridges, the reflected moon is usually a broken patch of
// luminous cloud. The low bright bank lights hundreds of differently
// pitched slates, each of which catches only a narrow part of it.
struct WeatherLobe{
  spread:f32,   // variance in half-vector space
  clear:f32,    // directional share of the upper sky
  cloud:vec3f,  // broad sky radiance
}
fn roofReturn(p:vec3f,N:vec3f,r:vec3f,dx:vec3f,dy:vec3f,wet:f32,rough:f32,
              aged:f32,lead:bool,sky:f32)->WeatherLobe{
  let wide=max(length(dx),length(dy));
  let high=smoothstep(10.,33.,p.y);
  let upward=smoothstep(.133,.78,N.y);
  let patchiness=rainField(p,dx,dy,vec3f(.022,.073,.023));
  // Oblique capillary lines along the bottom of a course break the
  // aureole across the pitch. Gradients prevent point flashes more
  // than a block away. A rubbed metal roll gathers a narrower return.
  let sidestep=vec3f(N.z,.00001,-N.x);
  let rim=select(unit(sidestep),vec3f(.963,.0,.270),N.y>.994);
  let fall=cross(N,rim);
  let metric=vec3f(dot(p,rim),dot(p,fall),dot(p,N));
  let ddx=vec3f(dot(dx,rim),dot(dx,fall),dot(dx,N));
  let ddy=vec3f(dot(dy,rim),dot(dy,fall),dot(dy,N));
  let rib=rainField(metric,ddx,ddy,vec3f(.081,.403,.022));
  let film=saturate((1.34*wet+.39*aged-.18)+1.06*(rib.b-.5)+1.14*(patchiness.g-.5));
  let grain=.336*(rib.g-.5)+.114*(patchiness.r-.5);
  let slope=.334+.15*(1.-film)+.106*smoothstep(.045,.342,wide)+grain;
  let cone=clamp(slope-.047*f32(lead),.229,.599);
  // The broken, blue south edge and the lighter cloud directly above
  // the river are lit from above. Tint a low return with the city.
  let over=unit(vec3f(-.211,.611,.752));
  let flank=unit(vec3f(-.673,.138,.699));
  let direction=unit(vec3f(.532,.836,-.165));
  let size=.48+.52*rough;
  let opening=exp2(-18.*(1.-min(1.,dot(over,r)))/size);
  let south=exp2(-6.9*(1.-min(1.,dot(flank,r))));
  let bank=exp2(-9.8*(1.-min(1.,dot(direction,r))));
  // The lattice only strays a tenth from its mean. Ramp over what it
  // really spans, so a pitch is wet in runs and dull between them.
  let breakup=.54*patchiness.r+.46*rib.g;
  let moving=.27+1.19*smoothstep(.405,.615,breakup);
  let reflected=moving*(vec3f(.041,.076,.131)*(.46+bank)
           +vec3f(.142,.221,.316)*opening+vec3f(.097,.134,.187)*south);
  let blue=reflected*(.424+.465*film)*smoothstep(-.23,.49,r.y);
  let low=vec3f(.047,.024,.016)*(.28+.49*film)*(1.-smoothstep(.0,.354,r.y));
  let width=f32(lead);
  let amount=upward*(.303+.697*high)*(.371+.629*sky);
  let clean=saturate(.47+.32*film+.36*grain-.11*width);
  return WeatherLobe(.25*square(cone),clean,(blue*(1.-.352*width)+low)*amount);
}
// The morning's snow is nearly gone. A heated garret cleared its slates by
// noon and an empty warehouse kept its cover, so the choice falls on whole
// roofs first. Rain then opens holes in it, and the edge of every slate.
// It lets go one slate at a time, so close to, the edge of a patch is made
// of whole slates, some bare and some still white, and a last line holds on
// above each lap. Returns the cover and the soot that lies in it.
fn roofSnow(p:vec3f,N:vec3f,dx:vec3f,dy:vec3f,course:f32)->vec2f{
  let lie=smoothstep(.52,.80,N.y);
  if(lie<=.0||textureNumLevels(streetFallMap)<2u){return vec2f(.0,.5);}
  // First level of the street volume. Adjacent weather quadrants
  // share a sample along each edge, including their common corner.
  let q=(p-thawOrigin)/thawStep;
  let span=thawSize.xz-1.;
  let extent=min(q.xz,2.*span-q.xz);
  let border=smoothstep(.0,11.,min(extent.x,extent.y));
  let district=border*(1.-smoothstep(thawSize.y-2.,thawSize.y,q.y));
  var house=.5;
  if(district>.0){
    let tile=step(span,q.xz);
    let uv=q.xz-tile*span;
    let address=(vec3f(uv.x,clamp(q.y,.0,thawSize.y-1.),uv.y)+.5)/thawSize;
    house=textureSampleLevel(streetFallMap,envFilter,streetAtlas(address,0.),1.)[u32(tile.x+2.*tile.y)];
  }
  if(district<1.){
    let low=rainField(p,dx,dy,vec3f(.005375,.001075,.005375)).r;
    house=mix(low,house,district);
  }
  // Two shorter spatial scales follow meltwater and granular ice.
  // Retain the average of the overlap when the laps become subpixel.
  let melt=rainField(p,dx,dy,vec3f(.0425,.023375,.0425)).g;
  let ice=rainField(p,dx,dy,vec3f(.4625)).r;
  let mass=1.25*house+.72*melt+.17*ice+.13*course;
  let foot=max(length(dx),length(dy));
  let blur=.047*smoothstep(.042,.21,foot)+.073*smoothstep(.46,2.7,foot);
  return vec2f(lie*smoothstep(1.075-blur,1.26+blur,mass),ice);
}
// The pane of a rooflight is a lid on a room. Follow the eye through it to a
// floor two metres down, where a few lamps stand, and lose some of it in the
// soot on the glass. Holds from any side; most garrets are dim, some are dark.
fn garret(p:vec3f,N:vec3f,v:vec3f,dx:vec3f,dy:vec3f)->f32{
  let along=unit(vec3f(N.z+.0001,0.,-N.x));
  let rise=cross(N,along);
  let q=vec2f(dot(p,along),dot(p,rise));
  let foot=max(length(dx),length(dy));
  let floorAt=q-vec2f(dot(v,along),dot(v,rise))*(2.3/max(.24,dot(v,N)));
  let g=floorAt/2.7-.5;let base=floor(g);
  let wide=.055+foot*foot;
  var lamp=0.;
  for(var i=0u;i<4u;i++){
    let k=base+vec2f(f32(i&1u),f32(i>>1u));
    let seed=vec2f(hash(k+vec2f(17.,3.)),hash(k.yx-vec2f(5.,41.)));
    if(seed.x>.62){continue;}
    let d=(g-k-.5*(seed-.4))*2.7;let d2=dot(d,d);
    lamp+=2.6*exp(-d2/wide)*(.055/wide)+.62/(1.+1.7*d2);
  }
  let things=.34+.66*smoothstep(.34,.60,noise(floorAt*1.35));
  let glass=rainField(vec3f(q.x,q.y,p.x*.13),vec3f(dot(dx,along),dot(dx,rise),0.),vec3f(dot(dy,along),dot(dy,rise),0.),vec3f(.27,.083,.2));
  let dirt=mix(.30,1.06,smoothstep(.40,.60,.7*glass.r+.3*glass.g));
  let house=mix(.36,1.15,smoothstep(.40,.60,noise(p.xz*.083+vec2f(3.7,9.1))));
  return (.17+lamp)*things*dirt*house;
}
// Among rows of chimney pots a roof window is often too small to show
// the joinery. Its transmittance still integrates the real rails at the
// glass, independently of the truss and fire below it.
fn glazingBars(panel:vec2f,size:vec2f,foot:f32)->f32{
  let count=max(vec2f(1.),round(2.*size/vec2f(.436,.788)));
  let step=2.*size/count;
  let d=step*abs(fract((panel+size)/step+.5)-.5);
  let edge=size-abs(panel);
  let iron=vec2f(.011,.018);
  let f=max(.001,foot*.614);
  let bar=saturate((min(d+f,iron)-max(d-f,-iron))/(2.*f));
  let barX=mix(bar,2.*iron/step,smoothstep(step*.29,step*.91,vec2f(f)));
  let rebate=saturate((.046+f-min(edge.x,edge.y))/(2.*f));
  return (1.-.79*max(barX.x,barX.y))*(1.-.868*rebate);
}
