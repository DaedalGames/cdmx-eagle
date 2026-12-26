// Gas burns in the lofts of the warehouses on Christmas night. The ridge of
// each roof carries a long glazed lantern. From the river its lit sashes
// showed, but from over the roofs the other sheet of glass was a black board
// and the wet slates under it had nothing to reflect.
const lofts=array<vec4f,/* LOFTS */>(/* LOFT */);
const loftWays=array<vec2f,/* LOFTS */>(/* WAYS */);
const loftGas=vec3f(.150,.064,.0205);
// What hangs behind the glass: a few jets along the ridge, stacked bales
// between them, soot low on the panes.
fn loftFlame(i:u32,t:f32,h:f32)->f32{
  let seed=hash(vec2f(f32(i)*3.7+1.3,8.1));
  let near=(t+11.*seed)/3.4;
  let cell=floor(near);let at=(near-cell-.5-.44*(hash(vec2f(cell,f32(i)))-.5))*3.4;
  let alight=step(.17,hash(vec2f(cell+31.,f32(i)*1.7)));
  // Tea chests and bales are stacked to the sill in some bays.
  let stack=smoothstep(.35,.6,noise(vec2f(t*.71+19.*seed,3.1+f32(i))));
  return ((.10+.17*seed)+alight*(.40*exp(-at*at*.55)+1.25*exp(-(at*at*1.6+square(h-.04)*21.)*4.5)))*mix(.34,1.,stack);
}
fn loftPane(p:vec3f,foot:f32)->vec3f{
  if(!dark()||p.y<19.8||p.y>30.1){return vec3f(.0);}
  for(var i=0u;i</* LOFTS */u;i++){
    let q=p-lofts[i].xyz;let way=loftWays[i];
    let t=dot(q.xz,way);
    if(abs(q.y)>.25||abs(t)>lofts[i].w+.05||abs(dot(q.xz,vec2f(way.y,-way.x)))>.12){continue;}
    // Five sashes to a lantern, each with three glazing bars.
    let bay=2.*lofts[i].w/5.;
    let f=max(.004,.6*foot);
    let post=abs(fract((t+lofts[i].w)/bay+.5)-.5)*bay;
    let bar=abs(fract((t+lofts[i].w)/bay*4.+.5)-.5)*bay*.25;
    let frame=saturate((post-.045+f)/(2.*f))*mix(1.,saturate((bar-.014+f)/(2.*f)),.8)*smoothstep(.0,.03+f,.21-abs(q.y));
    let grime=.55+.6*smoothstep(-.21,.06,q.y+.12*(noise(vec2f(t*2.3,q.y*5.+f32(i)))-.5));
    return loftGas*(1.7*frame*grime*loftFlame(i,t,q.y));
  }
  return vec3f(.0);
}
// The glass lights the slates below it and stands reflected in the rain on
// them. The reflection is the brighter of the two and runs toward the eye.
fn loftSpill(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f)->vec3f{
  if(!dark()||n.y<.22||p.y<16.||p.y>31.){return vec3f(.0);}
  let south=p.z>60.;
  if(select(p.x<66.||p.x>276.||p.z<-126.||p.z>2.,p.z<168.||p.z>262.||p.x>216.,south)){return vec3f(.0);}
  var sum=vec3f(.0);
  let first=select(0u,/* NEAR */u,south);let end=select(/* NEAR */u,/* LOFTS */u,south);
  for(var i=first;i<end;i++){
    let q=lofts[i].xyz-p;
    if(dot(q.xz,q.xz)>square(lofts[i].w+7.)||q.y<-.4||q.y>6.5){continue;}
    let way=loftWays[i];let out=vec2f(way.y,-way.x);
    let t=-dot(q.xz,way);let s=-dot(q.xz,out);
    // Which of the two sheets of glass this slope can see.
    let lit=s>.8;
    let side=select(-1.,1.,lit);
    let gap=max(.03,select(-s,s-1.57,lit));
    let a=lofts[i].w;
    let r2=gap*gap+q.y*q.y;let r=sqrt(r2);
    // A long low source: the line integral of its lambertian strip.
    let ends=.5*((a-t)/sqrt(r2+square(a-t))+(a+t)/sqrt(r2+square(a+t)));
    if(ends<=.02||r>6.5){continue;}
    let toward=(vec3f(out.x,.0,out.y)*(-side*gap)+vec3f(.0,q.y,.0))/r;
    let facing=gap/r;
    let nl=saturate((dot(n,toward)+.10)/1.10);
    let flame=.30+.75*loftFlame(i,t,.0);
    var c=diff*(.21*2.6*facing*nl*ends/(r+.11));
    // The point of the glass that a mirror of this slope would show.
    let ray=reflect(-v,n);
    let across=-dot(ray.xz,out)*side;
    let slide=clamp(dot(ray.xz,way)/max(.12,across),-3.,3.)*gap;
    let at=clamp(t+slide,-a,a);
    let to=vec3f(out.x,.0,out.y)*(-side*gap)+vec3f(way.x,.0,way.y)*(at-t)+vec3f(.0,q.y,.0);
    let d2=dot(to,to);let l=to*inverseSqrt(d2+.0001);
    let solid=.42*gap/(d2+.09)*min(2.,2.*a/(r+.3));
    c+=distribution(n,v,l,clamp(.72*rough+.10,.17,.42),f0+vec3f(.018))*(solid*1.5);
    sum+=loftGas*(c*flame*(1.-smoothstep(4.,6.5,r)));
  }
  return sum;
}
