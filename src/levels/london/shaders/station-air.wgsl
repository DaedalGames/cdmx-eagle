// Beams in the train shed. The coarse air columns keep the weather, the
// gas lanterns and the river. The ten carbon arcs are resolved here, one
// eye ray for every other pixel, against the same fixed and moving depth
// squares that light the platforms. Glazing bars, lattice, coaches, the
// eagle and the exhaust all cut the light in the air exactly as they do
// on the ground. Nothing in this file knows where the camera is on a rail.
@group(1) @binding(0) var opaque:texture_depth_2d;
@group(1) @binding(1) var lampView:texture_depth_2d_array;
@group(1) @binding(2) var lampTap:sampler_comparison;
@group(1) @binding(3) var smog:texture_2d_array<f32>;
@group(1) @binding(4) var eddies:texture_3d<f32>;
@group(1) @binding(5) var eddyTap:sampler;
@group(1) @binding(6) var<storage,read> boilers:array<Envelope>;
@group(1) @binding(7) var smoothTap:sampler;
@group(1) @binding(8) var beams:texture_2d<f32>;
struct Wick {p:vec4f,e:vec4f}
@group(1) @binding(9) var<storage,read> wicks:array<Wick>;

override stride:i32=2;
override taps:u32=6u;
const SHED=110.43;
const FAR_AIR=460.;
const CLOSE=32.;
const LUMA=vec3f(.2126,.7152,.0722);
// Gas and oil flames, at unit luminance. The beams' target holds the arcs' light, the flames' light, where on the ray the
// arcs' light lies, and where the ray ends (negative: it had met all the light there is by then).
const FLAME=vec3f(1.886,.817,.209);

struct Lens {@builtin(position) h:vec4f}
@vertex fn wide(@builtin(vertex_index) i:u32)->Lens{
  return Lens(vec4f(f32(i&1u)*4.-1.,f32(i>>1u)*4.-1.,.5,1.));
}
fn sceneDistance(pixel:vec2i)->f32{
  let z=textureLoad(opaque,clamp(pixel,vec2i(0),vec2i(f.screen.xy)-1),0);
  let c=(vec2f(pixel)+.5-.5*f.screen.xy)/f.optic.x;
  return min(FAR_AIR,viewDepth(z)*length(vec3f(c,1.)));
}
// Nearest and farthest surface under one ray's block of pixels.
fn blockEnds(q:vec2i)->vec2f{
  let a=q*stride;let b=a+vec2i(stride-1);
  let d=vec4f(sceneDistance(a),sceneDistance(vec2i(b.x,a.y)),sceneDistance(vec2i(a.x,b.y)),sceneDistance(b));
  return vec2f(min(min(d.x,d.y),min(d.z,d.w)),max(max(d.x,d.y),max(d.z,d.w)));
}
// Close to the eye the two alternate, so both sides of a wing or a stanchion have rays of exactly their own length. Farther off
// every ray goes on past the ironwork. A glazing bar and the gap beside it then use the same samples and cannot flicker apart.
fn rayEnd(q:vec2i,ends:vec2f)->f32{
  return select(ends.y,ends.x,ends.x<CLOSE&&((q.x+q.y)&1)==0);
}
// Mean distance and spread of a ray's light in one half float: six bits of the mean's fraction, four for the spread beside it.
fn packSpan(mean:f32,spread:f32)->f32{
  let part=u32(clamp(24.*spread/max(mean,.01),0.,15.));
  return unpack2x16float((pack2x16float(vec2f(mean,0.))&0xfff0u)|part).x;
}
fn spanOf(v:f32)->vec2f{
  return vec2f(v,v*(f32(pack2x16float(vec2f(v,0.))&15u)+.5)/24.);
}
fn swirl(q:vec3f)->vec4f{
  let r=fract(q);
  return textureSampleLevel(eddies,eddyTap,(floor(q)+r*r*(3.-2.*r)+.5)/64.,0.);
}
// Spent steam a running engine leaves along its train. It thins, spreads and lifts towards the
// crown behind the last visible billow, and the arcs show their full length where it hangs.
// The bird comes in through the mouth of the shed, under its brightest lamps. The bank that hangs there parts for it, and
// the air within a few metres of the lens stays clear, so the hall behind keeps its blacks.
fn openMouth()->f32{
  let s=dot(f.eye.xz-cannonOrigin,stationAxis);
  return 1.-.80*smoothstep(SHED-78.,SHED-36.,s);
}
fn trainSteam(p:vec3f)->f32{
  var sum=0.;
  for(var k=0u;k<u32(f.fittings.z);k++){
    let q=stackLocal(boilers[k].axis.xy,p-boilers[k].mouth.xyz);
    if(q.x<3.||q.x>128.){continue;}
    let wide=2.3+.075*q.x;let top=1.2+.105*q.x;
    sum+=smoothstep(3.,15.,q.x)*exp(-q.x*.019)*(1.-smoothstep(96.,128.,q.x))*exp(-square(q.y/wide))*
      smoothstep(-3.9,-.4,q.z)*(1.-smoothstep(top,top+3.+.04*q.x,q.z))*smoothstep(4.,22.,boilers[k].axis.z);
  }
  return sum;
}
// Damp smoke per metre. Warm exhaust collects under the crown and spills
// out below the river screen. Cold, wet air lies along the platforms.
// Two scales drift through one another, so a beam is torn, never flat.
fn stationHaze(p:vec3f)->f32{
  let d=p.xz-cannonOrigin;
  let s=dot(d,stationAxis);
  let t=dot(d,vec2f(stationAxis.y,-stationAxis.x))+4.364;
  let time=f.eye.w;
  let a=swirl(vec3f(s*.043+.023*time,t*.055-.006*time,p.y*.094-.017*time));
  let b=swirl(vec3f(s*.127+.061*time,t*.151+.011*time,p.y*.247-.052*time)+a.yzw*1.61);
  let torn=smoothstep(.27,.74,.57*a.x+.43*b.x);
  let fine=smoothstep(.22,.81,b.y);
  // The ribs are arcs of a 32.1 m circle struck at rail level. Smoke stays below them, and the glass lets no haze follow the light out.
  let vault=1.-smoothstep(30.7,32.4,length(vec2f(t,max(0.,p.y-12.56))));
  let shed=smoothstep(SHED-13.,SHED+4.,s)*(1.-smoothstep(306.,338.,s))*vault;
  let crown=exp(-square((p.y-30.5-3.7*(a.z-.5))/6.4));
  let floorAir=exp(-max(0.,p.y-12.7)*.36);
  let mouth=exp(-square((s-SHED+7.)/21.))*smoothstep(12.2,16.,p.y)*(1.-smoothstep(27.,34.,p.y));
  let inside=.0019+.0025*crown+.0021*floorAir;
  let outside=.0013+.0009*floorAir;
  let sides=1.-smoothstep(33.,45.,abs(t));
  // The roof holds in what the engines leave, so the hall is several times as thick as the open line.
  return (mix(outside,inside,shed)+.0041*mouth*sides*openMouth()+.03*trainSteam(p))*(1.+3.2*shed)*(.23+1.72*torn)*(.72+.56*fine)*(.16+.84*smoothstep(3.,34.,distance(p,f.eye.xyz)));
}
// The part of an eye ray inside the cone of light leaving one shade.
fn shadeInterval(o:vec3f,d:vec3f,axis:vec3f,c2:f32,reach2:f32,limit:f32)->vec2f{
  let along=dot(o,d);
  let r=along*along-dot(o,o)+reach2;
  if(r<=0.){return vec2f(0.);}
  let half=sqrt(r);
  var lo=max(0.,-along-half);
  var hi=min(limit,-along+half);
  let dv=dot(d,axis);let ov=dot(o,axis);
  let A=dv*dv-c2;
  let B=dv*ov-c2*along;
  let C=ov*ov-c2*dot(o,o);
  let disc=B*B-A*C;
  if(disc<=0.){return select(vec2f(0.),vec2f(lo,hi),C>0.&&ov>0.);}
  let root=sqrt(disc);
  let q=select(-B+root,-B-root,B>0.);
  let r0=q/select(A,1.e-6,abs(A)<1.e-6);
  let r1=C/select(q,1.e-6,abs(q)<1.e-6);
  let near=min(r0,r1);let far=max(r0,r1);
  if(A<0.){
    if(ov+.5*(near+far)*dv<=0.){return vec2f(0.);}
    lo=max(lo,near);hi=min(hi,far);
  }else if(dv>0.){lo=max(lo,far);}
  else{hi=min(hi,near);}
  return vec2f(lo,max(lo,hi));
}
// The bare crater is close to a point. The opal of the two screen lamps
// spreads a third of the light, which softens the shadow of each bar as
// it leaves the glass without closing the gaps between them.
fn lattice(uv:vec2f,z:f32)->f32{
  let t=uv*f.fittings.y-.5;
  let k=vec2i(floor(t));
  let a=fract(t);
  let ab=mix(screenProbe(lampView,k,z),screenProbe(lampView,k+vec2i(1,0),z),a.x);
  let cd=mix(screenProbe(lampView,k+vec2i(0,1),z),screenProbe(lampView,k+vec2i(1,1),z),a.x);
  let pair=mix(ab,cd,a.y);
  return mix(pair.x,pair.y,.31);
}
fn beamLight(p:vec3f,i:u32,dist:f32)->f32{
  let h=f.arc[i].clip*vec4f(p,1.);
  if(h.w<=.55){return 0.;}
  let q=h.xyz/h.w;
  let r2=dot(q.xy,q.xy);
  if(r2>.972){return 0.;}
  // The crater is a few millimetres wide, so the lip of the shade cuts the cone cleanly.
  let hood=(1.-smoothstep(.80,.955,r2))*smoothstep(.55,.81,h.w);
  let cell=ndcToUv(q.xy);
  let live=smokeCoord(i,cell);
  var seen=0.;
  if(i>=yardStart){
    seen=yardTransmission*smallShadow(i,cell,q.z,h.w,lampView,lampTap);
    seen*=1.-smoothstep(.361,.972,r2);
  }else{
    let uv=(cell+vec2f(vec2u(i&1u,(i>>1u)&1u)))*.5;
    let delta=.61/(f.fittings.y*h.w);
    seen=textureSampleCompareLevel(lampView,lampTap,uv,5+i32(i>>2u),q.z-delta);
    if(seen<=0.){return 0.;}
    seen*=textureSampleCompareLevel(lampView,lampTap,live,8,q.z-delta*3.3);
    if(f.booking.y>0.&&(i==2u||i==3u)&&seen>0.){seen*=lattice(uv,q.z-delta);}
  }
  if(f.fittings.z+f.booking.z>.5&&seen>.002){
    let mass=textureSampleLevel(smog,smoothTap,live,2,0.).xyz;
    if(mass.x>.001){
      let mean=mass.y/mass.x;
      let radius=1.928*sqrt(.047+max(0.,mass.z/mass.x-mean*mean));
      seen*=.02+.98*exp(-.94/smokeShare*mass.x*smoothstep(mean-radius,mean+radius,dist));
    }
  }
  return seen*hood*arcCrater(i,(f.arc[i].pos.y-p.y)/dist);
}
// Large droplets throw most of the light forwards. Facing a lamp through
// the gable the beams blaze. With the lamp behind us they nearly vanish.
fn mistPhase(mu:f32)->f32{
  let a=1.6084-1.56*mu;
  let b=1.1156-.68*mu;
  return .0795775*(.43*.3916*inverseSqrt(a*a*a)+.49*.8844*inverseSqrt(b*b*b)+.08);
}
// Exhaust between the eye and a lit parcel, as depth, mean range and spread, from the map drawn once a frame in exhaust.wgsl. Smooth
// between its points, so nothing can show as a grid. Light turned forward by the billows still arrives, hence the depth's share.
const veilShare=.8;
fn exhaustAhead(uv:vec2f)->vec4f{
  if(f.fittings.z<.5){return vec4f(0.,0.,1.,0.);}
  let side=.25*f32(textureDimensions(smog).x);
  let grid=veilGrid(side);
  let at=clamp(uv*grid,vec2f(.5),grid-.5)+side*vec2f(f32(veilSlot&3u),f32(veilSlot>>2u));
  let m=textureSampleLevel(smog,smoothTap,at/(4.*side),2,0.).xyz;
  if(m.x<.002){return vec4f(0.,0.,1.,0.);}
  return vec4f(veilShare*m.x,m.yz/m.x,0.);
}
// The oil lamp on the smokebox lights the wet air close about it. A marker lamp, not a searchlight: its light in the air is spent
// within three metres, so the smokebox, the wall behind and the people on the platform stay clear of it. Exact along the ray, as for
// the lanterns below, so there is nothing to flicker. Returns luminance and how far along the ray it reaches.
fn nearFlame(D:f32,a:f32,b:f32,R:f32)->f32{
  return (atan(b/D)-atan(a/D))/D-(2./R)*(asinh(b/D)-asinh(a/D))+(b-a)/(R*R);
}
// A flame has a size. A plain floor under the distance showed as a flat disc with an edge.
fn softly(miss:vec3f,size:f32)->f32{return sqrt(dot(miss,miss)+size*size);}
fn headlampGlow(o:vec3f,d:vec3f,limit:f32,screen:vec4f)->vec2f{
  var sum=0.;var reach=0.;
  for(var k=0u;k<u32(f.fittings.z);k++){
    let back=boilers[k].axis;
    if(back.w<11.5){continue;}
    let lamp=boilers[k].mouth.xyz-vec3f(back.x*.63,.914,back.y*.63);
    let u=lamp-o;
    let middle=dot(u,d);
    let D=softly(u-d*middle,.16);
    if(D>=3.2){continue;}
    let half=sqrt(10.24-D*D);
    reach=max(reach,middle+half);
    let a=max(-half,-middle);let b=min(half,limit-middle);
    if(b<=a){continue;}
    let along=dot(lamp.xz-cannonOrigin,stationAxis);
    let veil=exp(-screen.x*smoothstep(screen.y-screen.z,screen.y+screen.z,middle));
    sum+=nearFlame(D,a,b,3.2)*veil*smoothstep(24.,52.,along)*smoothstep(4.,22.,back.z);
  }
  return vec2f(.0094*sum,reach);
}
// Where a ray leaves the low air that the platform lanterns can light.
fn lanternReach(o:vec3f,d:vec3f)->f32{
  let across=vec2f(stationAxis.y,-stationAxis.x);
  let at=o.xz-cannonOrigin;
  let q=vec3f(dot(at,stationAxis)-205.,o.y-15.5,dot(at,across)+4.364);
  let r=vec3f(dot(d.xz,stationAxis),d.y,dot(d.xz,across));
  let inv=select(vec3f(-1.),vec3f(1.),r>=vec3f(0.))/max(abs(r),vec3f(.00001));
  let far=min(min(inv.x*(select(-118.,118.,r.x>=0.)-q.x),inv.y*(select(-7.,7.,r.y>=0.)-q.y)),inv.z*(select(-35.,35.,r.z>=0.)-q.z));
  return max(0.,far);
}
@fragment fn traceBeams(v:Lens)->@location(0) vec4f{
  let q=vec2i(v.h.xy);
  let ends=blockEnds(q);
  let limit=rayEnd(q,ends);
  let uv=(vec2f(q)+.5)*f32(stride)/f.screen.xy;
  let eye=f.eye.xyz;
  let ray=unit(projectBack(uv,.00025)-eye);
  // Sixteen strata over a four by four block. The gather reads all of them. Where near and far rays alternate, each half of the
  // checkerboard gets every other stratum: when the near half held the lower eight, bars flashed lighter and darker than the gaps.
  let cell=vec2u(q)&vec2u(3u);
  let odd=(cell.x^cell.y)&1u;let high=((cell.x^cell.y)>>1u)&1u;
  let order=select(odd*8u+(cell.y&1u)*4u+high*2u+(cell.y>>1u),odd+(cell.y&1u)*8u+high*4u+(cell.y>>1u)*2u,
    ends.x<CLOSE&&ends.y>1.1*ends.x);
  let turn=fract((f32(order)+.5)/16.+.61803399*(f.sun.w%64.));
  let screen=exhaustAhead(uv);
  let glow=headlampGlow(eye,ray,limit,screen);
  var cold=vec3f(0.);var reach=max(.01,max(glow.y,lanternReach(eye,ray)));
  for(var j=0u;j<10u+yardCount;j++){
    let i=select(j,yardStart+j-10u,j>=10u);
    let lamp=f.arc[i].pos;
    let o=eye-lamp.xyz;
    let rows=transpose(f.arc[i].clip);
    let axis=rows[3].xyz;
    let spread=.972/dot(rows[0].xyz,rows[0].xyz);
    var span=shadeInterval(o,ray,axis,1./(1.+spread),lamp.w,FAR_AIR);
    if(span.y-span.x<.02){continue;}
    reach=max(reach,span.y);span.y=min(span.y,limit);
    if(span.y-span.x<.02){continue;}
    let middle=-dot(o,ray);
    let D=max(.16,length(o+ray*middle));
    let a=atan((span.x-middle)/D);
    let b=atan((span.y-middle)/D);
    let jitter=fract(turn+.38196601*f32(i));
    // Samples go where there is light to resolve. A ray that only brushes the edge of a cone takes two, one past the crater all.
    let power=dot(f.arc[i].energy.rgb,LUMA);
    let due=1.2*power*mistPhase(-sin(mix(a,b,.3)))*(b-a)/D;
    // The number need not be whole. The gather wants sixteen neighbours with one spacing between them, and where a whole number
    // went from four to five round the lamp their shares no longer added up: rings of light, eight pixels wide.
    // Close by, the loose smoke at a lamp fills the picture and asks for finer steps.
    let most=f32(taps)*mix(2.4,1.,smoothstep(26.,44.,length(o)));
    let points=clamp(most*sqrt(due),2.,select(f32(taps),most,D<smokeReach));
    let part=(b-a)/points;
    var sum=vec3f(0.);
    for(var k=jitter;k<points;k+=1.){
      let t=middle+D*tan(mix(a,b,k/points));
      let p=eye+ray*t;
      let u=lamp.xyz-p;
      let d2=dot(u,u);
      let dist=sqrt(d2+.000001);
      let seen=beamLight(p,i,dist);
      if(seen<=.0004){continue;}
      let edge=square(1.-square(d2*f.arc[i].energy.w));
      let veil=exp(-screen.x*smoothstep(screen.y-screen.z,screen.y+screen.z,t)-.0021*t);
      var damp=stationHaze(p);
      // Soot absorbs far more than it returns, so it is seen mostly as the dark between two shafts.
      if(dist<smokeReach){damp+=.0042*lampSmoke(p,lamp.xyz,eddies,eddyTap);}
      // The lamp dries the air beside it. Fog begins a few metres out, which leaves a shaft its length and no halo.
      let wide=(D+square(t-middle)/D)*part;
      sum+=vec3f(1.,t,t*t+.083*wide*wide)*(seen*edge*veil*mistPhase(dot(u,ray)/dist)*damp*d2/(d2+6.-5.4*smoothstep(1.,3.4,dist)));
    }
    cold+=sum*(power*part/D);
  }
  let mean=cold.y/max(cold.x,1.e-9);
  let spread=sqrt(max(0.,cold.z/max(cold.x,1.e-9)-mean*mean));
  let level=f.fittings.x*f.weather.x;
  return vec4f(cold.x*(1.7*f.booking.z*level),glow.x*(min(1.,f.booking.z)*level),packSpan(mean,spread),
    select(limit,-limit,limit>=reach));
}
// Gaslight in the same air. Each platform lantern holds a small amber pool a few metres across, so warm and cold meet
// where a shaft comes down beside it. One quad a lamp, in the beams' own half-resolution target.
struct Pool {@builtin(position) h:vec4f,@location(0) @interpolate(flat) id:u32}
@vertex fn poolQuad(@builtin(vertex_index) k:u32,@builtin(instance_index) id:u32)->Pool{
  let c=wicks[id].p;
  let to=c.xyz-f.eye.xyz;
  let d2=dot(to,to);let r2=c.w*c.w;
  let corner=vec2f(f32((k==1u)||(k==2u)||(k==4u)),f32((k==2u)||(k==4u)||(k==5u)))*2.-1.;
  if(d2<r2*1.2){return Pool(vec4f(corner,.5,1.),id);}
  let z=to*inverseSqrt(d2);
  let x=unit(cross(z,vec3f(0.,1.,0.)));let y=cross(x,z);
  let half=c.w*sqrt(d2/(d2-r2));
  let h=f.clip*vec4f(c.xyz+(x*corner.x+y*corner.y)*half,1.);
  return Pool(vec4f(h.xy,.5*h.w,h.w),id);
}
// The light of a point source that fades to nothing at R, summed along the ray without a single sample:
// the integral of (1-r/R)^2/r^2. No noise can enter, so the pools cannot crawl.
@fragment fn poolLight(v:Pool)->@location(0) vec4f{
  let q=vec2i(v.h.xy);
  let eye=f.eye.xyz;
  let uv=(vec2f(q)+.5)*f32(stride)/f.screen.xy;
  let ray=unit(projectBack(uv,.00025)-eye);
  let c=wicks[v.id].p;
  let u=c.xyz-eye;
  let middle=dot(u,ray);
  let D=softly(u-ray*middle,.12);
  if(D>=c.w){discard;}
  let half=sqrt(c.w*c.w-D*D);
  let a=max(-half,-middle);let b=min(half,rayEnd(q,blockEnds(q))-middle);
  if(b<=a){discard;}
  let near=nearFlame(D,a,b,c.w);
  let p=eye+ray*max(0.,middle);
  let screen=exhaustAhead(uv);
  let veil=exp(-screen.x*smoothstep(screen.y-screen.z,screen.y+screen.z,middle));
  return vec4f(0.,dot(wicks[v.id].e.rgb,LUMA)*(near*veil*stationHaze(p)*min(1.,f.booking.z)),0.,0.);
}
// What the rays about a surface tell of the light in front of it, in two averages that stay apart: the rays that end on the surface, and
// all the rest. Close to the eye only the first count, so a lit gap cannot spill over a dark feather. From 26 to 36 m the second take
// over. A pixel mixes the two by its distance and never by how many of each it met: when it did, the posts of the river screen were
// dashed and the girders had teeth.
fn slack(here:f32)->f32{return 1./(.31+.043*here);}
fn within(x:f32)->f32{return 1./(1.+9.*square(square(max(0.,x))));}
fn ownShare(here:f32)->f32{return 1.-smoothstep(26.,36.,here);}
// Share of a ray's arc light that lies in front of a distance.
fn ahead(span:vec2f,at:f32)->f32{return smoothstep(span.x-1.8*span.y-.5,span.x+1.8*span.y+.5,at);}
// First the sixteen strata, once for every ray and not once for every pixel. Equal shares of exactly four by four rays: only the
// full set cancels, and any slope in the weights let the pattern through as dots or columns. The block's middle is the ray's lower
// right corner. A ray cut short is not left out: the longer ones say what share of the light it has missed. Left out, the rays under
// the roof, no two of one length, stood alone with three samples each.
@fragment fn settleBeams(v:Lens)->@location(0) vec4f{
  let q=vec2i(v.h.xy);
  let mine=textureLoad(beams,q,0);
  let here=abs(mine.a);
  let scale=slack(here);
  let top=vec2i(textureDimensions(beams))-1;
  var rays:array<vec4f,16>;
  var sum=vec3f(1.e-9,0.,0.);
  for(var k=0;k<16;k++){
    let c=textureLoad(beams,clamp(q+vec2i(k&3,k>>2)-1,vec2i(0),top),0);
    let end=abs(c.a);let span=spanOf(c.b);
    let own=within((end-here)*scale);
    let light=c.r*mix(ahead(span,here),1.,own);
    let long=select(within((here-end)*scale),1.,c.a<0.);
    sum+=vec3f(1.,span.x,dot(span,span))*(light*long);
    rays[k]=vec4f(light,select(end,here,c.a<0.),own*long,long);
  }
  let mean=sum.y/sum.x;
  let span=vec2f(mean,sqrt(max(0.,sum.z/sum.x-mean*mean)));
  let whole=max(.05,ahead(span,here));
  var all=vec2f(0.,1.e-9);var own=vec2f(0.,1.e-9);
  for(var k=0;k<16;k++){
    let r=rays[k];
    let met=max(r.w,min(1.,ahead(span,min(r.y,here))/whole));
    all+=vec2f(r.x,met)*met;own+=vec2f(r.x,1.)*r.z;
  }
  return vec4f(mix(all.x/all.y,own.x/own.y,ownShare(here)),mine.g,packSpan(span.x,span.y),mine.a);
}
struct Laid {all:vec3f,own:vec3f}
fn lay(sum:Laid,at:vec2i,tent:f32,here:f32,scale:f32)->Laid{
  let c=textureLoad(beams,clamp(at,vec2i(0),vec2i(textureDimensions(beams))-1),0);
  let end=abs(c.a);
  let own=within((end-here)*scale);
  let ray=vec3f(c.r*mix(ahead(spanOf(c.b),here),1.,own),c.g,1.)*(tent*select(within((here-end)*scale),1.,c.a<0.));
  return Laid(sum.all+ray,sum.own+ray*own);
}
// Then the four settled rays about a pixel. On a thin outline none of them may end near its surface: such a pixel looks one ring wider.
@fragment fn layBeams(v:Lens)->@location(0) vec4f{
  let here=sceneDistance(vec2i(v.h.xy));
  let scale=slack(here);let near=ownShare(here);
  let at=v.h.xy/f32(stride)-1.;
  let base=vec2i(floor(at));
  let part=fract(at);
  var s=Laid(vec3f(0.,0.,.00001),vec3f(0.,0.,.00001));
  for(var k=0;k<4;k++){
    let o=vec2i(k&1,k>>1);
    let tent=mix(1.-part,part,vec2f(o));
    s=lay(s,base+o,tent.x*tent.y+.02,here,scale);
  }
  if(s.all.z<.1||(near>.02&&s.own.z<.1)){
    for(var k=0;k<16;k++){
      let o=vec2i(k&3,k>>2)-1;
      if(any(o<vec2i(0))||any(o>vec2i(1))){s=lay(s,base+o,.05,here,scale);}
    }
  }
  let light=mix(s.all.xy/s.all.z,s.own.xy/s.own.z,near*min(1.,20.*s.own.z));
  let crater=f.arc[0].energy.rgb;
  return vec4f(crater*(light.x/max(dot(crater,LUMA),1.e-6))+FLAME*light.y,0.);
}
