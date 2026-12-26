// The street lanterns of the Christmas night flight are glazed on four
// sides. Their shadowed projectors look down and stop short of level, so
// this carries the same flame on up the wall, dimming with height as the
// sooted upper panes and the copper top close over it. The four corner
// bars of the frame throw their own soft shadows.
const lanternSet=array<u32,3>(/* LANTERNS */);
// A window already mirrors the lantern itself, so the light that climbs
// the wall leaves no second, blurred image of the flame on the glass.
var<private> glazed:bool;
fn lanternSpill(p:vec3f,n:vec3f,i:u32,u:vec3f)->vec3f{
  if(i>95u||((lanternSet[i>>5u]>>(i&31u))&1u)==0u){return vec3f(.0);}
  let d2=dot(u,u);
  let range=f.arc[i].pos.w;
  if(d2>=range){return vec3f(.0);}
  // Whatever the projector already delivered is taken off, so the two
  // meet without a seam wherever its hood begins to cut.
  let h=f.arc[i].clip*vec4f(p,1.);
  var held=.0;
  if(h.w>.297){
    let q=h.xy/h.w;
    held=(1.-smoothstep(.361,.972,dot(q,q)))*smoothstep(.297,.557,h.w);
  }
  if(held>.999){return vec3f(.0);}
  let r=inverseSqrt(max(d2,.0001));
  let rise=-u.y*r;
  // The copper hood sits low over the flame. Light leaves level and
  // downward. A little climbs the wall and is gone three metres up, so
  // the upper storeys keep the night.
  let over=saturate((3.1+u.y)*.42);
  let glass=(.88*(1.-smoothstep(-.42,.60,rise))+.03)*over*over;
  let turn=atan2(u.z,u.x)*.6366+.128;
  let bar=abs(fract(turn)-.5);
  let frame=1.-.52*(1.-smoothstep(.018,.086,bar))*smoothstep(-.86,-.35,rise);
  let fade=square(1.-square(d2/range));
  let power=f.fittings.w*glass*frame*(1.-held)*fade/(d2+.71);
  if(power*f.arc[i].energy.r<.0012){return vec3f(.0);}
  // A building between the flame and the wall shuts out the sky above
  // the path. Two points are enough across a street this narrow.
  let o=p+n*.27;
  return f.arc[i].energy.rgb*(power*min(headroom(o+.34*u),headroom(o+.69*u)));
}
// The flame of the lantern this pane belongs to, as an offset and its
// squared length. Every lantern hangs its glass centred on a known lamp.
fn ownFlame(p:vec3f)->vec4f{
  var best=vec4f(.0,.0,.0,.2);
  let span=arcSpan(p);
  for(var i=span.x;i<span.y;i++){
    let u=f.arc[i].pos.xyz-p;let d2=dot(u,u);
    if(d2<best.w){best=vec4f(u,d2);}
  }
  if(best.w<.2||gasCount()==0u){return best;}
  let side=u32(f.lightField.w);
  let tile=vec2i(floor((p.xz-f.lightField.xy)*f.lightField.z));
  if(any(tile<vec2i(0))||any(tile>=vec2i(i32(side)))){return best;}
  let bin=u32(tile.x)+side*u32(tile.y);
  for(var i=lightBins[bin];i<lightBins[bin+1u];i++){
    let u=gas[lightBins[i]].p.xyz-p;let d2=dot(u,u);
    if(d2<best.w){best=vec4f(u,d2);}
  }
  return best;
}
// Soot, dust and rain on a pane throw the flame's light mostly straight on.
// So the pane glows where the eye looks through it toward the flame, stays
// dim on the far side of the lantern and turns brown under the copper.
// Returns the light and how much the dirt hides of what lies behind.
fn lanternGlass(p:vec3f,N:vec3f,ray:vec3f,tint:vec3f)->vec4f{
  let own=ownFlame(p);
  if(own.w>=.2){return vec4f(tint,.11);}
  let d=sqrt(own.w);
  let toward=own.xyz/d;
  let ahead=saturate(1.-dot(toward,ray));
  let halo=1./square(1.+19.*ahead);
  let lit=.046*abs(dot(N,toward))/(own.w+.011);
  if(abs(N.y)>.6){
    // The enamelled plate over the flame, and the clear floor below it.
    return vec4f(tint*lit*select(.21,1.12,own.y<.0),.16);
  }
  // A lantern is square, so its depth at this height is also the half
  // width of the pane, and the flame marks the middle.
  let face=normalize(vec2f(N.x,N.z));
  let wide=abs(dot(own.xz,face));
  let x=dot(own.xz,vec2f(-face.y,face.x));
  let y=-own.y;
  let corner=exp2(-29.*max(.0,wide-abs(x)))+.62*exp2(-34.*max(.0,y+.235));
  let soot=smoothstep(.035,.235,y);
  let seed=floor(p.xz*.5)*7.3+face*3.1;
  let bloom=noise(vec2f(x*13.,y*8.)+seed);
  let grain=1.-smoothstep(.004,.017,distance(f.eye.xyz,p)/f.optic.x);
  let track=noise(vec2f(x*83.,y*4.7+.31*f.eye.w)+seed.yx);
  let runs=grain*smoothstep(.55,.86,track)*rainAmount(p);
  let dirt=.22+.36*bloom+.74*corner+.31*soot+.27*runs;
  let brown=mix(vec3f(1.),vec3f(.63,.41,.21),saturate(.72*soot+.31*corner));
  // Under the station roof the exposure is set for the brick, and a pane this close burns out to white.
  let along=dot(p.xz-cannonOrigin,stationAxis);
  let burn=1.+f.fittings.x*1.35*smoothstep(70.,113.,along)*(1.-smoothstep(309.,335.,along));
  // On the bridge road the film is set for the wet stone, so the glass burns out there too.
  let bright=burn+1.7*overApproach();
  return vec4f(tint*brown*(bright*lit*dirt*(.41+3.3*halo)),saturate(.045+.19*dirt+.29*soot));
}
