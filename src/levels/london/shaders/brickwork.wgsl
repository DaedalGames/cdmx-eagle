// Brick walls of the Christmas night flight, in Flemish bond at the true
// gauge. Courses keep one level round a corner and along a frontage.
// Coal smoke lies where rain cannot wash it and gathers under the damp.
struct Walling{
  n:vec3f, rgb:vec3f, rough:f32,
  joint:f32, spread:f32, damp:f32,
}
const brickSet=array<u32,31>(/* BRICKS */);
fn isBrick(id:u32)->bool{return id<992u&&((brickSet[id>>5u]>>(id&31u))&1u)!=0u;}
fn flemish(at:vec2f)->Piece{
  let y=at.y/.0765;let row=floor(y);
  let x=at.x/.3375+select(.0,.5,fract(row*.5)>.25)+.031*(hash(vec2f(row,5.))-.5);
  let pair=floor(x);let f=x-pair;
  let header=f>.6667;
  let share=select(.6667,.3333,header);
  let col=2.*pair+select(.0,1.,header);
  let key=vec3f(hash(vec2f(col,row)),hash(vec2f(row+31.,col)),hash(vec2f(col+11.,row+67.)));
  return Piece(vec2f((f-select(.0,.6667,header))/share,y-row)*2.-1.,vec2f(share*.3375,.0765),key);
}
fn wetBrick(p:vec3f,N:vec3f,dx:vec3f,dy:vec3f,pigment:vec3f)->Walling{
  let T=normalize(vec3f(-N.z,.0,N.x));
  let U=unit(vec3f(.0,1.,.0)-N*N.y);
  let fp=vec2f(length(vec2f(dot(dx,T),dot(dy,T))),length(vec2f(dx.y,dy.y)));
  // Old walls settle. The courses ride up and down by half a joint.
  let cloud=rainField(p,dx,dy,vec3f(.083,.061,.083));
  let wash=rainField(p,dx,dy,vec3f(.71,.019,.71));
  let mottle=rainField(p,dx,dy,vec3f(1.13,.71,1.13));
  let at=vec2f(dot(p.xz-vec2f(256.,-100.),T.xz),p.y)+vec2f(.012,.0035)*(mottle.rg-.5)+vec2f(.0,.016)*(cloud.b-.5);
  let bond=Bond(vec2f(.225,.0765),vec2f(.0),.0045,vec2f(.0085,.74),vec2f(.055,.075),vec2f(.062,.071),vec2f(.0052,.0034));
  let q=flemish(at);
  let b=worked(q,fp,bond);
  // Kiln colour: plum, straw and red in one load, with a few headers
  // burnt nearly black by the flame.
  let hold=b.hold;let key=b.key;
  let burnt=hold*smoothstep(.83,.91,key.z)*select(.42,1.,q.size.x<.15);
  var body=pigment*mix(1.,.54+.92*key.x,hold)*mix(vec3f(1.),mix(vec3f(.87,.95,1.17),vec3f(1.17,1.05,.77),key.y),hold);
  body*=(1.-.62*burnt)*(1.+1.3*(mottle.b-.5));
  // Repointed patches keep a paler lime. The rest is black with smoke.
  let fresh=smoothstep(.56,.66,cloud.g);
  let lime=mix(vec3f(.043,.038,.034),vec3f(.142,.126,.101),fresh)*(1.+1.1*(mottle.a-.5));
  var rgb=mix(body,lime,b.joint);
  // Rain cleans long stripes and leaves the crust between them.
  let crust=saturate(.40+3.1*(cloud.r-.5)+2.3*(wash.r-.5)+.7*(mottle.r-.5));
  rgb=mix(rgb*1.14,vec3f(.0165,.0152,.0148),.80*crust);
  // Water splashes off the pavement and climbs through the footings.
  let rise=p.y-(f.bank.x+dot(p.xz-f.focus.xz,f.bank.yz));
  let foot=f.bank.w*(1.-smoothstep(.12,1.15+3.2*(cloud.a-.42),rise))*smoothstep(-.6,.0,rise);
  let streak=smoothstep(.53,.68,wash.g+.21*(mottle.g-.5));
  let damp=saturate(.86*foot+.72*streak);
  rgb*=1.-.38*damp;
  var o:Walling;
  o.n=unit(N+T*b.lean.x+U*b.lean.y+(mottle.a-.5)*.11*T+(mottle.b-.5)*.09*U);
  o.rgb=rgb;
  o.rough=clamp(.80-.13*crust-.10*burnt+.09*b.joint,.4,.95);
  o.joint=b.joint;o.spread=b.spread.x+b.spread.y;o.damp=damp;
  return o;
}
