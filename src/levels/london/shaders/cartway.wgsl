// Wet stone underfoot on the Christmas night flight. close-work.js adds
// this file to that one session.
// Granite is laid course by course, square to the kerb of the street it
// paves. Lengths are metres and stay with the stone. Water stands at a
// height, so it fills the joints first, then the low corners, and leaves
// the high crowns to a thin film.

// Direction of travel on the ground and the two squared GGX widths of
// the wet face, across and along the wheels. The lamp loop reads these.
// Zero leaves the shared round lobe alone.
var<private> glint:vec4f;

struct Lay{
  at:vec2f,     // across the wheels, then along the street
  along:vec2f,  // direction of travel
  half:f32,     // crown to channel, zero in a yard or a lane
}
fn layFrom(p:vec2f,centre:vec2f,along:vec2f,half:f32)->Lay{
  let r=p-centre;
  return Lay(vec2f(dot(r,vec2f(along.y,-along.x)),dot(r,along)),along,half);
}
fn streetLay(p:vec2f,bridge:bool)->Lay{
  if(bridge){
    // The 1819 approach bends at its toe before it meets the arches.
    if(p.y< -27.){return layFrom(p,vec2f(332.2,-58.6),vec2f(-.187,.98236),6.1);}
    return layFrom(p,vec2f(311.4,13.),vec2f(-.33916,.94073),6.1);
  }
  // Upper Thames Street, fitted between its two frontages.
  let thames=layFrom(p,vec2f(256.,-108.85),vec2f(.98179,.18995),4.62);
  if(abs(thames.at.x)<6.75&&abs(thames.at.y-13.)<219.){return thames;}
  // Queenhithe and the lanes run down to the wharves.
  return layFrom(p,vec2f(206.,-70.),vec2f(-.2377,.97134),.0);
}
struct Ground{
  n:vec3f, rgb:vec3f, rough:f32,
  film:f32, water:f32, joint:f32,
}
// The kerbs, the approach slabs and the side flags of the bridge share
// the survey's ordinary stone. After rain they belong with the paving.
fn kerbKind(id:u32)->i32{
  if(id==714u){return 4;}
  if(id>=430u&&id<=438u){return 5;}
  return select(-1,6,id==9u);
}
// Each drop throws up a small bright crown for a few frames. It keeps the
// place and the instant of the ring that puddleWind sends out from it.
fn spatter(p:vec3f,extent:f32,fresh:f32)->f32{
  let near=fresh*(1.-smoothstep(.009,.027,extent));
  if(near<.01){return .0;}
  let descent=p.y/(-fallSpeed.y);
  let site=(p.xz+descent*fallSpeed.xz)*6.;
  let key=vec2i(floor(site));
  let instant=(f.eye.w+descent)/.843+showerSeed(vec3i(key,931)).w;
  let age=fract(instant)*.843;
  if(age>.09){return .0;}
  let event=showerSeed(vec3i(key,i32(floor(instant))));
  let r=length(site-vec2f(key)-event.xy)/6.;
  let open=.004+.105*age;
  let w=max(.0042,extent*.7);
  let crown=exp(-square((r-.6*open)/(w+.4*open)));
  return near*crown*(1.-age/.09)*(.2+.8*event.w*event.w)*(.0042/w);
}
// What the film on a stone sees. In a street the ray leaves low, and a
// frontage or the next bend stands in the way long before it clears the
// roofs. The rough lobe looks a little higher than its mirror ray.
fn skyAlong(p:vec3f,ray:vec3f,rough:f32)->f32{
  let r=normalize(vec3f(ray.x,max(.012,ray.y+.13*rough),ray.z));
  let o=p+vec3f(.0,.27,.0);
  var open=min(headroom(o+7.3*r),headroom(o+17.*r));
  if(open>.01){open=min(open,min(headroom(o+37.*r),min(headroom(o+79.*r),headroom(o+165.*r))));}
  return open;
}
// kind: 0 street setts, 1 flags, 2 the channel by the kerb, 3 the bridge,
// 4 kerbs, 5 slabs whose joints are modelled, 6 flags of the bridge.
fn wetGround(p:vec3f,N:vec3f,dx:vec3f,dy:vec3f,kind:i32,pigment:vec3f,tyre:WheelCut)->Ground{
  var lay=streetLay(p.xz,kind==3||kind>4);
  let axis=tyre.course.xy;
  if(dot(axis,axis)>.25){
    // The upper wards follow their own curved kerbs and gutters.
    // A zero half-width bypasses the fixed four bands on the bridge.
    lay=Lay(tyre.course.zw,normalize(axis),.0);
  }
  let along=lay.along;
  let across=vec2f(along.y,-along.x);
  let q=lay.at;
  // Differentiate the survey position, not the course number. The
  // laying changes at a street corner without a seam of bad gradients.
  let cx=vec2f(dot(dx.xz,across),dot(dx.xz,along));
  let cy=vec2f(dot(dy.xz,across),dot(dy.xz,along));
  let fp=sqrt(cx*cx+cy*cy);
  let extent=max(length(dx),length(dy));
  let q3=vec3f(q.x,.0,q.y);
  let qx=vec3f(cx.x,.0,cx.y);let qy=vec3f(cy.x,.0,cy.y);
  // Long hollows follow the traffic. Shorter ones cover a few stones.
  let basin=rainField(q3,qx,qy,vec3f(.127,.0,.038));
  let mottle=rainField(q3+vec3f(3.1,.0,7.7),qx,qy,vec3f(.43,.0,.29));
  let setts=kind==0||kind==3;
  var bond=Bond(vec2f(.232,.118),vec2f(.47,.20),.0057,vec2f(.027,.86),
                vec2f(.052,.112),vec2f(.086,.102),vec2f(.0132,.0068));
  let flags=kind==1||kind==6;
  if(flags){
    bond=Bond(vec2f(.83,.67),vec2f(.44,.33),.0036,vec2f(.012,.34),
              vec2f(-.013,-.012),vec2f(.019,.023),vec2f(.0062,.0046));
  }
  if(kind==4){
    // Long stones end to end. Hooves and wheels have dulled every joint.
    bond=Bond(vec2f(.96,60.),vec2f(.34,.0),.0037,vec2f(.017,.44),
              vec2f(-.006,.0),vec2f(.013,.019),vec2f(.0066,.0044));
  }
  if(kind==5){bond=Bond(vec2f(400.),vec2f(.0),.0,vec2f(.01,.0),vec2f(.0),vec2f(.0),vec2f(.0));}
  // Two or three courses turn to run beside the kerb and carry the water.
  let turned=kind==2||kind==4;
  let wander=(mottle.rg-.5)*vec2f(.052,.031);
  let at=select(q,q.yx,turned)+wander*select(1.,.2,kind==4)+vec2f(.0,select(.0,30.,kind==4));
  let stone=worked(setPiece(at,bond),select(fp,fp.yx,turned),bond);
  let lean=select(stone.lean,stone.lean.yx,turned);
  let spread=select(stone.spread,stone.spread.yx,turned);
  let key=stone.key;
  // Iron tyres run in four bands and polish what they sink. Inside each
  // band the tyre has cut a narrow line, and the line holds water. A line
  // thinner than the pixel keeps its share of it.
  var wheel=.0;var camber=.0;var channel=.0;var cut=.0;
  if(lay.half>.0&&setts){
    let side=abs(q.x+.55*(basin.a-.5)+.07*(mottle.b-.5));
    let off=vec2f(side-1.22,side-2.72);
    let band=off/vec2f(.30,.32);
    wheel=exp2(-band.x*band.x)+exp2(-band.y*band.y);
    let w=.085+.5*fp.x;
    let line=exp2(-off*off/(w*w));
    cut=(line.x+.8*line.y)*.115/w;
    camber=clamp(q.x/lay.half,-1.2,1.2);
    channel=smoothstep(.73,1.02,abs(camber));
  }
  let tracks=tyre.marks;
  wheel=max(wheel,saturate(tracks.y));
  let open=headroom(p+N*.193);
  let fresh=rainAmount(p)*rainReach(p+N*.109);
  let damp=mix(.41,1.,open);
  let level=select(-.0076,-.0132+.004*abs(camber),setts)+select(.066,.070,setts)*(basin.r-.5)
    +.018*(mottle.r-.5)+cut*(.0085+.12*(basin.b-.5))+.0088*channel*channel+.0184*tracks.x
    +select(.0,.0045,flags)+select(.0,.0118,kind==2)-select(.0,.0035,kind==4)-.0061*(1.-open);
  // The bridge road drains badly. Its ruts stand full from post to post.
  let water=smoothstep(-stone.ragged,stone.ragged,level+select(.0,.0085,kind==3)*overApproach()-stone.rise);
  // Grit under the film breaks a highlight into sparks close by.
  var grit=vec4f(.5);
  let close=exp2(-square(extent/.0105));
  if(close>.02){grit=rainField(p,dx,dy,vec3f(7.3,.0,7.3));}
  var slope=lean+(grit.rg-.5)*(.37*close*(1.-.6*stone.joint));
  let rings=puddleWind(p,extent,fresh);
  slope+=.32*vec2f(dot(rings,across),dot(rings,along));
  // The bed has settled in low waves a stride or so apart. They cut the
  // image of a lamp into bars that carry down the whole street.
  slope+=(mottle.ba-.5)*vec2f(.10,select(.12,.30,setts))+(basin.ba-.5)*vec2f(.05,.09);
  slope.x+=.036*camber;
  let crown=unit(N+vec3f(tracks.z,.0,tracks.w)+vec3f(slope.x*across.x+slope.y*along.x,.0,slope.x*across.y+slope.y*along.y));
  var skin=vec2f(.0);
  if(water>.01&&extent<.33){
    let beat=rainField(p+vec3f(.0,.361*f.eye.w,.0),dx,dy,vec3f(.361,.387,.361));
    skin=(beat.ba-.5)*.043*(1.-smoothstep(.083,.33,extent))+1.8*rings;
  }
  let pool=unit(vec3f(skin.x,1.,skin.y));
  var out:Ground;
  out.n=unit(mix(crown,pool,water*.985));
  // Width of the film on the crown. Polished stone holds a tighter lobe.
  let hold=select(stone.hold,.0,kind==5);
  let polish=saturate(.31+.50*wheel+.55*(key.x-.5)*hold+1.3*(mottle.g-.5));
  // Mud, straw and dung lie where no wheel runs. They are dull when wet.
  let mud=select(.0,smoothstep(.40,.66,.55*mottle.g+.45*basin.g+select(.0,.16-.26*wheel,lay.half>.0))*(1.-water),setts);
  var coat=select(.336,.408,!setts)-.105*polish+.045*(grit.b-.5)-.01*fresh+.11*stone.joint+.17*mud;
  let far=smoothstep(.07,.45,extent);
  let dry=square(square(coat));
  let lake=square(square(.083+.075*far))+.0006;
  let gloss=clamp(mix(vec2f(dry)+2.*spread+.002*far,vec2f(lake),water),vec2f(.00035),vec2f(.6));
  glint=vec4f(along,gloss);
  out.rough=sqrt(sqrt(sqrt(gloss.x*gloss.y)));
  // Two quarries and forty years of soot. Rain darkens the open pores.
  // Dung, straw and coal dust pack the joints and the slack water.
  let tone=mix(1.,.47+1.06*key.y,hold)*(1.+1.5*(mottle.r-.5));
  let vein=mix(vec3f(.82,.96,1.16),vec3f(1.21,.99,.79),mix(.5,key.x,hold));
  // The paler the stone is dry, the more the rain takes out of it.
  // Between the glints a soaked and sooty carriageway is nearly black.
  let soaked=select(select(select(.2,select(.33,.2,kind==6),flags),.68,kind==4),.2,kind==5);
  var body=pigment*(tone*soaked)*mix(vec3f(1.),vein,select(.33,.56,setts));
  // The footways of the bridge road are as wet as its setts, and as brown under the gas.
  if(flags||kind==4){
    let here=overApproach();
    // Some flags are open and drink the rain, their neighbours shed it. Wet spreads over both in patches.
    let drunk=smoothstep(.45,.60,.56*basin.r+.30*mottle.r+.14*key.x);
    body*=mix(vec3f(1.),vec3f(.62,.55,.45)*(1.-.62*drunk)*mix(1.,.62+.76*key.x,hold),here);
  }
  body*=1.+(grit.a-.5)*1.1*close;
  let slack=.74*smoothstep(.55,.70,basin.g)+.3*smoothstep(.54,.68,mottle.g);
  let dirt=saturate(.89*stone.joint+select(slack,.8*mud,setts));
  body=mix(body,vec3f(.0172,.0122,.0077),dirt*(1.-.3*water));
  out.rgb=body*(1.-.42*water)*(1.-.29*saturate(tracks.y))+.36*spatter(p,extent,fresh);
  out.water=water*damp;
  out.film=mix((.60+.37*polish)*(1.-.72*stone.joint)*(1.-.72*mud)*damp,1.,water);
  out.joint=stone.joint*(1.-water);
  return out;
}
// The same lamp, seen in a face that is worn one way more than the
// other. Along the wheels the lobe is long, so a lamp at the end of the
// street draws out toward the eye and stays narrow from side to side.
// The slopes of a laid face are bounded, so this lobe falls away faster
// than the shared one and leaves the stone dark beside the streak.
fn lampOnStone(n:vec3f,v:vec3f,l:vec3f,rough:f32,extra:f32,f0:vec3f)->vec3f{
  if(glint.z<=.0){return distribution(n,v,l,rough,f0);}
  let nv=max(.018,dot(n,v));let nl=max(.0,dot(n,l));
  let h=unit(v+l);let nh=saturate(dot(h,n));let hv=saturate(dot(h,v));
  let F=mix(f0,vec3f(1.),pow5(1.-hv));
  let a=clamp(glint.zw+extra,vec2f(.0004),vec2f(1.));
  let axis=vec3f(glint.x,.0,glint.y);
  let t=unit(axis-n*dot(axis,n));
  let b=cross(n,t);
  let hb=dot(h,b);let ht=dot(h,t);
  let e=hb*hb/a.x+ht*ht/a.y+nh*nh;
  let m=sqrt(a.x*a.y);
  let D=2.*nh*nh/(PI*m*e*e*e);
  let V=.5/(nl*sqrt(nv*nv*(1.-m)+m)+nv*sqrt(nl*nl*(1.-m)+m)+1e-7);
  return min(vec3f(16.),F*D*V*nl);
}
