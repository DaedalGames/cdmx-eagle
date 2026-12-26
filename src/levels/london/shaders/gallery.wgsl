// These are the same placed meshes used in the transport calculation.
// Their local coordinates and normals come from the saved Cycles scene.
fn burnerSurface(m:Stone,n:vec3f,v:vec3f,grit:vec4f,film:ptr<function,f32>)->vec3f{
  let p=m.p;
  let a=m.color;
  let which=i32(m.measure.w);
  let i=u32(walkAddress(p)+.5);
  let lamp=jetPosition(i);
  let reach=length(a-vec3f(.0,.048,.0));
  let brass=which==2||which==8;
  let enamel=which==4;
  let bronze=select(vec3f(.018,.024,.021),vec3f(.077,.081,.074),which==1);
  let tint=select(vec3f(.317,.168,.049),vec3f(.774,.712,.639),enamel);
  let base=select(bronze,tint,brass||enamel)*(.658+.663*grit.g);
  let rough=clamp(.214+.217*(grit.g-.5)+select(.047,.0,brass),.112,.389);
  let N=unit(n+(grit.rba-.5)*.093);
  let fres=mix(vec3f(.033),base,select(.774,.067,enamel));
  let diff=select(.226,.933,enamel)*base;
  let r=reflect(-v,N);
  let sky=wetSky(p,r,rough);
  let edge=pow5(1.-saturate(dot(v,N)));
  let reflection=sky*mix(fres,vec3f(.81),edge)*(.54+.46*smoothstep(-.21,.66,r.y));
  let moon=distribution(N,v,highKey,max(.198,rough),fres)*highLight;
  var c=reflection+moon+.082*diff;
  let lit=lamp.w/15.;
  let action=.994+.011*sin(f.eye.w*8.72+lamp.x)+.027*sin(f.eye.w*15.83+lamp.z);
  let jet=unit(lamp.xyz-p);
  let stop=1.-smoothstep(.295,.411,-a.y);
  let shield=(1.-smoothstep(.184,.257,a.y))*stop;
  let q=max(.0,dot(jet,N));
  let shine=distribution(N,v,jet,clamp(rough+.044/max(.1,reach),.22,.718),fres);
  let flux=cloisterGas*(action*lamp.w/(.017+reach*reach));
  let direct=flux*(diff*(q/PI)+shine);
  c+=direct*(.005+.871*shield);
  let ground=vec3f(.66,.241,.061)*lit;
  c+=ground*(diff+fres*(.194+1.22*edge))*(.43+.57*max(.0,-N.y));
  if(enamel){c+=cloisterGas*(3.7+8.*max(.0,-N.y))*lit;}
  if(which==5){c+=vec3f(.236,.397,1.)*6.1;}
  if(which==6){c+=vec3f(1.,.858,.677)*376.*lit*action;}
  if(which==7){c+=vec3f(1.,.513,.208)*24.87*lit*action;}
  if(which==8){c+=vec3f(1.,.337,.063)*1.012;}
  *film=1.+saturate(dot(c,luminance)*.741);
  return air(max(c,vec3f(.00001)),p);
}
// Solid surface receiving direct gaslight plus the return off the rail.
// A broadened highlight is resolved independently of the stone's diffuse
// response. The water, exposed verticals and dressed faces need different lobes.
fn cloisterStone(p:vec3f,n:vec3f,N:vec3f,v:vec3f,diff:vec3f,f0:vec3f,rough:f32,coat:f32,px:f32)->vec3f{
  let addr=walkAddress(p);
  let first=u32(addr+.5)-1u;
  let reach=p+N*.012;
  var red=vec3f(.0);
  for(var k=0u;k<3u;k++){
    let i=first+k;
    let vector=jetPosition(i).xyz-reach;
    let r2=dot(vector,vector);
    if(r2>182.25){continue;}
    let r=sqrt(r2);
    let l=vector/max(.0001,r);
    let face=dot(N,l);
    if(face<-.087){continue;}
    let emitter=burnerPower(i,-vector,r,true);
    let width=sqrt(rough*rough+.041/max(.67,r)+.136*min(.28,px));
    let film=max(.13,sqrt(coat*coat+.052/max(.67,r)+.084*min(.26,px)));
    let soft=.79*distribution(n,v,l,width,f0);
    let wet=.873*distribution(n,v,l,film,vec3f(.0204));
    let tangent=.057+.943*max(.0,dot(n,l));
    let reflected=(soft+.743*wet)*smoothstep(-.087,.093,face);
    red+=emitter*(diff*(tangent/PI)+reflected);
  }
  let spill=warmGallery(p+N*.218,addr);
  // The first bounce lacks most of the cosine-weighted hemisphere
  // near a surface. Account for the next diffuse return in this well.
  let broad=(1.58+1.98*smoothstep(71.8,73.7,p.y))*spill;
  return red*cloisterGas+broad*(diff+.118*f0)*vec3f(1.,.404,.145)/PI;
}
// A much larger light behind the peristyle. Evaluate the open fraction
// at each receiver, including the daylit sides of the capitals.
fn colonnade(p:vec3f,n:vec3f,N:vec3f,v:vec3f,diff:vec3f,f0:vec3f,rough:f32)->vec3f{
  let t=triforiumAddress(p);
  let first=u32(t+.5)-1u;
  let point=p+N*.027;
  var lamp=vec3f(.0);
  for(var k=0u;k<3u;k++){
    let i=(first+k)&7u;
    let seat=triforium[i];
    let q=seat.xyz-point;
    let d=length(q);
    if(d>14.2){continue;}
    let l=q/max(.001,d);
    let incident=dot(N,l);
    if(incident<-.129){continue;}
    let flux=seat.w*triforiumRay(i,-q,d,true);
    let direct=distribution(n,v,l,sqrt(.289*rough*rough+.394/max(.61,d)),f0);
    let receive=.048+.952*max(.0,dot(n,l));
    lamp+=flux*(diff*(receive/PI)+direct*smoothstep(-.118,.193,incident));
  }
  let bounce=belowGallery(p+.242*N,t);
  return triforiumGas*(lamp+1.23*bounce*(diff+.142*f0)/PI);
}
// Four tapered sheets of glass, from the actual coordinates of the cast.
// Resolve both front and back path intersections against live geometry.
struct GalleryGlass{
  @builtin(position) h:vec4f,
  @location(0) p:vec3f,
  @location(1) n:vec3f,
  @location(2) pane:vec2f,
}
@vertex fn glazedLamp(@builtin(vertex_index) vertex:u32,@builtin(instance_index) instance:u32)->GalleryGlass{
  let b=vertex/6u;
  let corner=array<vec2f,6>(vec2f(-1.,.0),vec2f(1.,.0),vec2f(-1.,1.),
               vec2f(-1.,1.),vec2f(1.,.0),vec2f(1.,1.))[vertex%6u];
  let plane=array<vec2f,4>(vec2f(.0,1.),vec2f(1.,.0),vec2f(.0,-1.),vec2f(-1.,.0))[b];
  let jet=jetPosition(instance).xyz;
  let out=(jet.xz-walkCentre.xz)*(1./22.179);
  let face=vec3f(out.x*plane.y+out.y*plane.x,.0,out.y*plane.y-out.x*plane.x);
  let edge=vec3f(face.z,.0,-face.x);
  let height=mix(blownPane.xy,blownPane.zw,corner.y);
  let slope=(blownPane.w-blownPane.y)/(blownPane.z-blownPane.x);
  let n=unit(face-vec3f(0.,slope,0.));
  let p=jet+vec3f(.0,height.x-.048,.0)+(face+corner.x*edge)*height.y;
  return GalleryGlass(f.clip*vec4f(p,1.),p,n,corner);
}
@fragment fn wetLamp(plate:GalleryGlass)->@location(0) vec4f{
  let p=plate.p;
  let v=unit(f.eye.xyz-p);
  let N=plate.n*select(-1.,1.,dot(plate.n,v)>.0);
  let n=unit(N+.084*(vec3f(noise(plate.pane*vec2f(28.,52.)),noise(p.xy*165.),noise(p.zy*149.))-.5));
  let r=reflect(-v,n);
  let fresnel=.041+.919*pow5(1.-saturate(dot(n,v)));
  let sky=wetSky(p,r,.11);
  let dist=length(f.eye.xyz-p);
  let path=plate.pane*vec2f(27.4,.857);
  let line=smoothstep(.51,.884,noise(path+noise(path*1.96)*.23));
  let flame=(1.-smoothstep(.04,1.25,length(plate.pane-vec2f(.0,.664))));
  let fog=(.034+.121*line+.139*flame)*vec3f(1.,.615,.334);
  let streak=distribution(n,v,highKey,.138,vec3f(.052))*highLight;
  let fill=vec3f(.054,.026,.007)*(1.-smoothstep(.0,.56,plate.pane.y));
  let spec=sky*fresnel+streak+fog+fill;
  let weight=1.-smoothstep(59.,88.,dist);
  return vec4f(spec*weight,weight*min(.91,.031+fresnel+.026*line));
}
