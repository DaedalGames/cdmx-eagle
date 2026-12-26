// The back walls of the shops on the Christmas night flight. Billpress has
// them as plain distemper and paper, which the gas turns into bright cards.
// Here most bays hold a shelf unit a hand's reach deep, stocked with
// bottles, canisters, parcels or books. The rest are matchboard with a
// framed notice. The eye looks into the unit, so the goods slide against
// its uprights. Only the lamps in the shop light them.
struct Stock{n:vec3f,rgb:vec3f,rough:f32}
fn inShape(d:f32,w:f32)->f32{return 1.-smoothstep(-w,w,d);}
fn isShopWall(id:u32)->bool{return id==694u||id==364u||id==365u;}
fn shopWall(p:vec3f,N:vec3f,v:vec3f,dx:vec3f,dy:vec3f,pigment:vec3f)->Stock{
  let T=normalize(vec3f(-N.z,.0,N.x));
  let w=clamp(.55*(length(dx)+length(dy)),.0012,.12);
  let at=vec2f(dot(p.xz,T.xz),p.y);
  let wall=floor(dot(p.xz,N.xz)*1.7+13.*N.x);
  let bay=vec2f(1.12,.335);
  let cell=vec2f(floor(at.x/bay.x),floor(at.y/bay.y));
  let q=vec2f(at.x-(cell.x+.5)*bay.x,at.y-cell.y*bay.y);
  let pick=hash(vec2f(cell.x,wall));
  var o:Stock;
  if(pick<.30){
    // Tongued boards with a bead at each joint, smoked toward the ceiling.
    let k=at.x/.108;let board=floor(k);let x=fract(k)-.5;
    let groove=inShape(.5-abs(x)-.045,w/.108);
    let fine=1.-smoothstep(.02,.07,w);
    o.n=unit(N+T*(.34*sign(x)*smoothstep(.36,.47,abs(x))*fine));
    o.rgb=pigment*(.52+.25*hash(vec2f(board,wall)))*(1.-.62*groove*fine)*(1.-.22*noise(at*vec2f(2.1,.7)));
    o.rough=.66;
    let m=vec2f(q.x+.21*(hash(vec2f(wall,cell.x))-.5),at.y-(floor(at.y/1.9)+.5)*1.9);
    let d=max(abs(m.x)-.21-.09*pick/.3,abs(m.y)-.27);
    let paper=mix(vec3f(.46,.38,.25),vec3f(.17,.19,.13),step(.17,pick));
    let lines=step(.4,fract(m.y*17.))*step(abs(m.x),.15)*step(-.17,m.y)*exp2(-5000.*w*w);
    o.rgb=mix(o.rgb,vec3f(.05,.024,.012),inShape(d,w));
    o.rgb=mix(o.rgb,paper*(1.-.55*lines),inShape(d+.026,w));
    return o;
  }
  // Where the line of sight meets the unit: board, side, back or stock.
  let into=max(.09,dot(N,v));
  let s=-vec2f(dot(v,T),v.y)/into;
  let half=bay.x*.5-.019;
  let sideAt=(select(-half,half,s.x>.0)-q.x)/select(s.x,.0001,abs(s.x)<.0001);
  let flatAt=(select(.026,bay.y,s.y>.0)-q.y)/select(s.y,.0001,abs(s.y)<.0001);
  let t=max(.0,min(.25,min(sideAt,flatAt)));
  let wood=vec3f(.118,.045,.021)*(.8+.4*noise(vec2f(at.x*3.,at.y*41.)));
  let back=t>=.2499;
  var tone=wood*mix(1.,.34,smoothstep(.0,.25,t));
  if(!back&&flatAt<sideAt){tone*=select(1.5,.35,s.y>.0);}
  o.n=select(select(vec3f(.0,-sign(s.y),.0),-T*sign(s.x),sideAt<flatAt),N,back);
  o.n=unit(o.n+.6*N);
  o.rough=.45;
  // One kind of goods to a shelf.
  let kind=hash(vec2f(cell.x*1.7+wall,cell.y*3.1));
  let book=kind<.24;let bottle=kind>=.24&&kind<.52;let tin=kind>=.52&&kind<.78;
  let pitch=select(select(select(.23,.128,tin),.094,bottle),.041,book);
  let z=select(.055,.035,book)+.05*hash(vec2f(cell.y,wall));
  let g=q+s*z;
  let i=floor(g.x/pitch);
  let key=hash(vec2f(i+cell.x*31.,cell.y*7.+wall));let two=hash(vec2f(i-9.,cell.x+cell.y*13.));
  let gone=step(two,select(.10,.05,book));
  let x=g.x-(i+.5)*pitch;let y=g.y-.026;
  let tall=select(select(select(.12+.13*key,.15+.075*key,tin),.215+.05*key,bottle),.185+.06*key,book);
  let wide=pitch*select(select(select(.46,.40,tin),.35,bottle),.47,book);
  let neck=select(1.,mix(1.,.31,smoothstep(tall*.62,tall*.76,y)),bottle);
  let shape=max(abs(x)-wide*neck,y-tall);
  let on=inShape(shape,w*.8)*step(z,t+.02)*(1.-gone)*step(-.012,y)*step(abs(g.x),half);
  if(on>.01){
    let bend=clamp(x/max(.004,wide*neck),-1.,1.);
    let round=select(.0,.92,bottle||tin);
    let label=step(.24,y/tall)*step(y/tall,.56);
    // Stout, gin and castor oil. Tea, mustard and biscuit tins. Brown
    // paper and string. Cloth bindings.
    let glass=select(select(vec3f(.017,.030,.013),vec3f(.055,.021,.006),key>.4),vec3f(.10,.12,.10),key>.8);
    let paint=select(select(select(vec3f(.30,.035,.022),vec3f(.045,.105,.062),key>.27),vec3f(.40,.245,.052),key>.52),vec3f(.052,.075,.135),key>.8);
    let parcel=mix(vec3f(.285,.182,.088),vec3f(.44,.36,.24),two);
    let cloth=select(select(vec3f(.145,.035,.024),vec3f(.036,.062,.040),key>.36),vec3f(.13,.085,.042),key>.68);
    let cream=vec3f(.52,.44,.30);
    var skin=select(select(select(parcel,paint,tin),glass,bottle),cloth,book);
    let fine=exp2(-2400.*w*w);
    skin=mix(skin,cream,label*select(select(.0,.72,tin),.88,bottle)*fine*step(abs(bend),.93));
    skin=mix(skin,vec3f(.42,.27,.075),select(.0,1.,book)*step(.78,fract(y*13.+key))*.7*fine);
    let string=inShape(min(abs(x-.01),abs(y-tall*.55))-.0022,w)*select(1.,.0,book||bottle||tin);
    skin=mix(skin,vec3f(.52,.45,.33),string*fine);
    // The board above keeps the light off the tops and the gaps between.
    let shade=(.42+.58*smoothstep(.0,.13,bay.y-g.y))*(1.-.55*pow(abs(bend),6.));
    tone=mix(tone,skin*shade,on);
    o.n=unit(mix(o.n,unit(N*sqrt(max(.05,1.-square(round*bend)))+T*(round*bend)),on));
    o.rough=mix(o.rough,select(select(select(.78,.33,tin),.14,bottle),.62,book),on);
  }
  // The front edges of the uprights and shelves stand proud of all of it.
  let frame=max(inShape(bay.x*.5-abs(q.x)-.019,w),inShape(q.y-.026,w));
  o.rgb=mix(tone,wood*1.35,frame);
  o.n=unit(mix(o.n,N,frame));o.rough=mix(o.rough,.38,frame);
  // Far away a shelf of goods is a warm brown with a little sparkle.
  let away=smoothstep(.035,.11,w);
  o.rgb=mix(o.rgb,vec3f(.085,.055,.032),away);
  o.n=unit(mix(o.n,N,away));o.rough=mix(o.rough,.55,away);
  return o;
}
