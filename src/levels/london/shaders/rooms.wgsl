// Rooms behind the lit sashes on Christmas night. Every room picks its own
// burner, paper, drapes and company from the two numbers the survey gave
// its window. All of it lies at a real depth behind the glass, so it slides
// against the bars as the eagle passes. The result scales the light that
// the survey assigned to the pane, so no room brightens the street.
var<private> bayRoom:vec4f;
var<private> baySash:vec4f;
var<private> bayLit:f32;
var<private> bayLayer:i32;

fn within(d:f32,w:f32)->f32{return 1.-smoothstep(-w,w,d);}
fn limb(q:vec2f,a:vec2f,b:vec2f)->f32{
  let u=q-a;let v=b-a;
  return length(u-v*saturate(dot(u,v)/dot(v,v)));
}
fn joined(a:f32,b:f32)->f32{let h=max(.0,.05-abs(a-b));return min(a,b)-5.*h*h;}
// A person seen against the light, in metres above the floor. Women wear
// the full sleeves, small waist and topknot of 1895, men a loose jacket.
// Some hold the curtain back.
fn onlooker(p:vec2f,tall:f32,skirt:f32,lift:f32)->f32{
  let q=vec2f(p.x-.05*(lift-.5)*smoothstep(.8,tall,p.y),p.y);
  let m=vec2f(abs(q.x),q.y);
  let sh=tall-.325;let half=mix(.158,.126,skirt);
  let face=length((q-vec2f(.012,tall-.118))*vec2f(1.17,.93))-.096;
  let knot=length(q-vec2f(-.022,tall-.012))-.052+.08*(1.-skirt);
  let neck=limb(q,vec2f(.0,tall-.16),vec2f(.0,sh))-mix(.056,.043,skirt);
  let yoke=limb(m,vec2f(.0,sh+.028),vec2f(half,sh-.026))-.05;
  let waist=tall-.63;let girth=mix(.150,.104,skirt);
  let up=smoothstep(waist,sh,q.y);let down=saturate((waist-q.y)/max(.2,waist-.05));
  let side=select(mix(girth,mix(.176,.150,skirt),up),mix(girth,mix(.176,.36,skirt),sqrt(down)),q.y<waist);
  let trunk=joined(joined(max(m.x-side,q.y-sh),yoke),joined(neck,min(face,knot)));
  let arm=mix(.050,.036,skirt);
  let top=vec2f(half+.012,sh-.05);
  let left=vec2f(-half-.085,sh-.31);
  let raised=lift>.6;
  let right=select(vec2f(half+.085,sh-.31),vec2f(half+.20,sh-.09),raised);
  let hand=select(vec2f(half-.02,sh-.51),vec2f(half+.225,sh+.18),raised);
  let arms=min(min(limb(q,vec2f(-top.x,top.y),left),limb(q,left,vec2f(-half+.04,sh-.51))),
    min(limb(q,top,right),limb(q,right,hand)))-arm;
  let sleeve=length(m-vec2f(half+mix(.004,.05,skirt),sh-mix(.055,.09,skirt)))-mix(.055,.098,skirt);
  return joined(trunk,joined(arms,sleeve));
}
// What a window gives on average: the colour of its lamp and its strength.
// All that is left of a room once it is too small to look into.
struct Lodger{a:f32,b:f32,c:f32,d:f32,e:f32,fire:bool,oil:bool,mantle:bool,drawn:bool,tint:vec3f,power:f32,mean:vec3f}
fn lodger(mark:vec2f)->Lodger{
  var o:Lodger;
  let s=fract(mark.y);
  o.a=fract(mark.x*17.81+s*3.28);o.b=fract(s*43.318+mark.x*.872);
  o.c=fract(o.a*91.7+o.b*37.3);o.d=fract(o.b*57.1+o.a*11.9);o.e=fract(o.c*73.3+o.d*29.9);
  // Gas over the table, an oil lamp, an incandescent mantle or the fire.
  o.fire=o.e<.17;o.oil=!o.fire&&o.e<.42;o.mantle=o.e>.86;o.drawn=o.b<.24;
  o.tint=select(select(select(vec3f(.97,1.10,1.20),vec3f(.80,1.18,1.76),o.mantle),vec3f(1.,.97,.86),o.oil),vec3f(1.,.74,.50),o.fire);
  o.power=(.62+.86*o.d)*select(select(select(1.,1.36,o.mantle),.66,o.oil),.37,o.fire);
  o.mean=o.tint*(o.power*select(.40,.31,o.drawn));
  return o;
}
fn christmasRoom(panel:vec2f,radius:vec2f,mark:vec2f,along:vec3f,eye:vec3f,face:vec3f,span:f32)->vec3f{
  let own=lodger(mark);
  let away=smoothstep(.12,.46,span);
  if(away>=1.){return own.mean;}
  let s=fract(mark.y);let a=own.a;let b=own.b;let c=own.c;let d=own.d;let e=own.e;
  let fire=own.fire;let oil=own.oil;let mantle=own.mantle;let drawn=own.drawn;
  let w=clamp(.003+.62*span,.004,.24);
  // Blown glass is never flat: straight lines in the room swim a little.
  let swim=.0032*vec2f(sin(panel.y*8.3+31.*a)+.6*sin(panel.x*13.+19.*b),sin(panel.x*9.1+27.*c)+.6*sin(panel.y*12.+7.*d));
  let t=-vec2f(dot(eye,along),eye.y)/max(.1,dot(eye,face))+swim;
  let floorY=-radius.y-.74;
  let lo=vec2f(-radius.x-.42-.95*a,floorY);
  let hi=vec2f(radius.x+.42+1.1*c,radius.y+.39+.34*d);
  let deep=2.5+1.9*s;
  let hit=(select(lo,hi,t>vec2f(.0))-panel)/select(t,select(vec2f(-.0001),vec2f(.0001),t>vec2f(.0)),abs(t)<vec2f(.0001));
  var stop=min(deep,min(hit.x,hit.y));
  var normal=vec3f(.0,.0,-1.);
  if(stop<deep){normal=select(vec3f(.0,-sign(t.y),.0),vec3f(-sign(t.x),.0,.0),hit.x<hit.y);}
  let lamp=vec3f((a-.5)*radius.x*1.7,select(mix(.12,.66,b)*radius.y,floorY+.98,oil||fire),select(1.05+.9*c,.75+1.1*c,oil));
  // The table stands under the lamp. From above the eye meets its cloth.
  let near=span<.05;
  let board=vec3f(lamp.x*.7,floorY+.75,max(lamp.z,.95));
  var laid=false;
  if(near&&!fire){
    let top=(board.y-panel.y)/min(t.y,-.0001);
    let front=board.z-.52;
    let ax=abs(panel.x+t.x*top-board.x);let fx=abs(panel.x+t.x*front-board.x);let fy=panel.y+t.y*front-board.y;
    if(t.y<-.0001&&top<stop&&abs(top-board.z)<.52&&ax<.80){stop=top;normal=vec3f(.0,1.,.0);laid=true;}
    else if(front<stop&&fx<.80&&fy<.0&&fy>-.27){stop=front;normal=vec3f(.0,.0,-1.);laid=true;}
  }
  let at=vec3f(panel+t*stop,stop);
  let r=lamp-at;let r2=dot(r,r);
  let facing=max(.0,dot(normal,r)*inverseSqrt(r2+.0001));
  let above=at.y-floorY;
  // Papers of the nineties: oxblood, bottle green, ochre and smoke blue.
  let paper=select(select(select(vec3f(.47,.17,.12),vec3f(.29,.27,.17),c>.31),vec3f(.56,.41,.22),c>.55),vec3f(.29,.31,.31),c>.83);
  let run=at.x+at.z;
  let figure=1.+(.07*cos(run*41.)+.10*cos(run*82.+1.5*sin(at.y*37.))*cos(at.y*37.))*exp2(-2600.*w*w);
  var stuff=mix(.80*paper*figure,vec3f(.10,.052,.028),within(above-.93,w*1.6));
  stuff=mix(stuff,vec3f(.17,.09,.05),within(abs(above-2.42)-.022,w*1.6));
  stuff=mix(stuff,vec3f(.60,.55,.46),step(.5,-normal.y));
  stuff=mix(stuff,vec3f(.095,.045,.028)*(1.+.5*step(.4,fract(at.x*1.3+a))),step(.5,normal.y));
  var glint=vec3f(.0);
  if(laid){
    // White linen, pressed into squares, and dark folds down the side.
    let crease=within(abs(fract(at.x*2.2)-.5)-.012,w*2.2);
    stuff=vec3f(.70,.66,.57)*(1.-.16*crease)*select(1.,.62+.22*cos(at.x*47.+5.*b),normal.y<.5);
  }else if(normal.z<-.5){
    // Gilt frames on the far wall. The chimney glass gives the lamp back.
    let k=floor(at.x/1.17+a);let j=hash(vec2f(k,7.*b));
    let f=abs(vec2f((fract(at.x/1.17+a)-.5)*1.17,above-1.70))-vec2f(.20+.22*j,.17+.25*fract(j*7.3));
    let g=max(f.x,f.y);
    stuff=mix(stuff,vec3f(.30,.17,.055),within(g,w*1.6));
    let glass=j>.55;
    stuff=mix(stuff,select(mix(vec3f(.24,.19,.12),vec3f(.055,.065,.05),fract(j*13.1)),vec3f(.035,.031,.026),glass),within(g+.045,w*1.6));
    // The image of the lamp lies as far behind the wall as the lamp is in front.
    let echo=panel+t*(2.*deep-lamp.z)-lamp.xy;
    if(glass){glint=vec3f(.9,.8,.62)*within(g+.045,w*1.6)*(.06/(.012+dot(echo,echo)));}
    // The hearth under it, low and red.
    let mouth=max(abs((fract(at.x/1.17+a)-.5)*1.17)-.34,above-.72);
    if(glass){
      stuff=mix(stuff,vec3f(.33,.30,.26),within(max(abs((fract(at.x/1.17+a)-.5)*1.17)-.56,above-1.14),w*1.6));
      stuff=mix(stuff,vec3f(.012),within(mouth,w*1.6));
      glint+=within(mouth,w)*vec3f(.62,.17,.03)*exp2(-6.*above);
    }
  }
  let flicker=1.+select(.02,.13,fire)*sin(f.eye.w*(7.1+3.*a)+20.*b)*sin(f.eye.w*4.3+9.*c);
  // Light bounced round the room dies in the corners.
  let gap=min(at-vec3f(lo,-.6),vec3f(hi,deep)-at)+abs(normal);
  let nook=gap.x/(gap.x+.21)*(gap.y/(gap.y+.21))*(gap.z/(gap.z+.21));
  var seen=stuff*(.085*nook+2.75*facing/(r2+.16))*flicker+glint*flicker;
  if(near){
    // Glasses, a bottle and a candlestick stand along the middle of the cloth.
    let u=panel+t*board.z-board.xy;let n=floor(u.x/.17);let h1=hash(vec2f(n,31.*c));
    let v=vec2f(u.x-(n+.5)*.17,u.y);let tall=.05+.25*h1*h1;
    let ware=max(abs(v.x)-(.022+.034*fract(h1*9.1))*(1.-.6*smoothstep(.55,.72,v.y/tall)),max(v.y-tall,-v.y));
    let flank=.5+.5*clamp(v.x*sign(lamp.x-board.x-u.x)*30.,-1.,1.);
    let shown=select(.0,1.,!fire&&abs(u.x)<.72)*smoothstep(board.z-.6,board.z-.5,stop);
    seen=mix(seen,vec3f(.026,.022,.015)+vec3f(.36,.25,.12)*flank*flank,shown*within(ware,w));
    // A chair drawn up on the window side.
    let z2=max(.3,board.z-.66);let q=panel+t*z2-vec2f(board.x+(b-.5)*.9,floorY+.66);
    let o=max(abs(q.x)-.20+.02*cos(q.y*9.),abs(q.y)-.30);
    let rail=min(abs(o+.018)-.018,max(o,abs(abs(q.y-.02)-.095)-.02));
    seen=mix(seen,vec3f(.020,.011,.007),within(rail,w)*select(.0,.96,q.y>-.2)*smoothstep(z2-.05,z2+.05,stop));
  }
  // The lamp itself: an opal globe on its pipe, or a dome of milk glass on a
  // brass stand. It keeps its light as it shrinks to a point.
  let q=panel+t*lamp.z-lamp.xy;let q2=dot(q,q);
  let front=smoothstep(lamp.z-.1,lamp.z+.1,stop);
  if(!fire){
    let dome=max(length(q*vec2f(1.,1.3))-.135,-q.y-.045);
    let shape=select(length(q)-select(.082,.050,mantle),dome,oil);
    let size=select(.0067,.0025,mantle);
    let globe=within(shape,.006+w)*min(1.,size/(w*w)*.9);
    let core=exp(-q2*select(260.,900.,mantle));
    let metal=within(abs(q.x)-select(.008,.018,oil),w)*select(step(.07,q.y),step(-.21,q.y)*step(q.y,-.045),oil)*min(1.,.016/(.008+w));
    seen=mix(seen,vec3f(.03,.021,.010),front*metal*.9);
    seen=mix(seen,vec3f(select(2.3,4.6,mantle))*(.55+1.5*core),front*globe)+front*.034/(.03+q2);
  }
  // Someone at the window, or crossing the room behind it.
  if(d>.66){
    let z=.46+.85*a;let u=panel+t*z;
    let sway=.13*sin(.21*f.eye.w+31.*b)+.02*sin(1.3*f.eye.w+7.*c);
    let sd=onlooker(vec2f(u.x-(c-.5)*radius.x*1.1-sway,u.y-floorY),1.52+.24*b,step(.5,a),fract(a*7.13+c));
    let clear=smoothstep(z-.05,z+.05,stop);
    let glow=select(.0,1.,z>lamp.z)*.5+.06;
    // Lamplight wraps a little way round the nearer shoulder.
    let turn=smoothstep(-.085,.0,sd)*smoothstep(-.05,.2,(u.x-(c-.5)*radius.x*1.1-sway)*sign(lamp.x-u.x)+.1);
    seen=mix(seen,(vec3f(.095,.066,.048)*glow+vec3f(.17,.105,.06)*turn/(.5+q2)),clear*within(sd,w+.006));
  }
  // A small tree on a table in the bay, with wax tapers clipped to it.
  if(c>.60&&c<.86){
    let z=.33+.24*b;let u=panel+t*z-vec2f((a-.5)*radius.x*.9,-radius.y*1.04);
    let tall=1.02+.35*d;let v=u.y/tall;
    if(v>-.12&&v<1.1){
      let tier=fract(v*5.3);
      let half=(1.-v)*(.40-.13*tier)+.012+.016*sin(u.y*71.+u.x*43.);
      let body=within(max(abs(u.x)-half,-u.y),w)*within(v-1.02,.02+w);
      seen=mix(seen,vec3f(.021,.043,.017)*(1.+1.6*tier),body*.96);
      for(var i=0;i<6;i++){
        let h=(f32(i)+.6)/6.8;let side=select(-1.,1.,(i&1)==1);
        let g=u-vec2f(side*(1.-h)*(.13+.19*fract(f32(i)*.618+a)),h*tall+.03);
        let k=dot(g*vec2f(1.35,1.),g*vec2f(1.35,1.));
        let area=.00016/(.00016+w*w);
        let pulse=1.+.16*sin(f.eye.w*(8.+f32(i))+f32(i)*2.4);
        seen+=vec3f(1.,.86,.62)*pulse*(13.*area*exp(-k/(.00016+w*w))+.0041/(.0062+k));
      }
    }
  }else if(near&&fract(a*13.7+e*5.1)<.45){
    // A parlour palm on the sill.
    let u=panel+t*.13-vec2f((fract(c*17.3)-.5)*1.1*radius.x,-radius.y);
    let pot=max(abs(u.x)-.075-.12*(u.y-.05),max(u.y-.15,-u.y));
    let v=u-vec2f(.0,.13);let lean=atan2(v.x,max(v.y,-.02));let ray=length(v);
    let leaf=(.26+.17*sin(lean*5.+40.*a))*(.35+.65*abs(cos(lean*4.5+9.*b)));
    let frond=max(ray-leaf,abs(lean)-1.55);
    seen=mix(seen,vec3f(.016,.021,.010)+vec3f(.05,.045,.018)*ray*ray*9.,.97*max(within(pot,w),within(frond,w+.012)));
  }
  // Evergreen along the head of the sash, with berries.
  if(e>.44&&e<.76){
    let z=.05;let u=panel+t*z;
    let sag=.075+.055*cos(u.x*PI/radius.x)+.021*sin(u.x*57.+3.*sin(u.x*23.));
    let bough=within(radius.y-sag-u.y-.02,w+.006);
    let cell=floor(u*vec2f(23.,27.));
    let dot1=length(fract(u*vec2f(23.,27.))-.5-.3*(vec2f(hash(cell),hash(cell+7.))-.5));
    let berry=step(.71,hash(cell+a))*within(dot1-.26,.09+w*22.);
    seen=mix(seen,mix(vec3f(.018,.031,.012),vec3f(.24,.018,.010),berry),bough);
  }
  let cloth=panel+t*.13;
  let far=lamp.xy-cloth;let patchLight=1./(.55+1.5*dot(far,far)/(lamp.z*.62+.2));
  let hang=cos(cloth.x*39.+3.1*a+.9*sin(cloth.y*1.7+5.*b));
  let fold=hang*exp2(-420.*w*w);
  // Muslin across the lower light, bunched on its rod.
  if(!drawn&&fract(b*7.7+d*3.1)<.42){
    let rod=(-.03+.10*a)*radius.y;let u=panel+t*.05;
    let gather=.86+.14*cos(u.x*47.+3.*sin(u.x*11.+u.y*2.+c*9.))*exp2(-900.*w*w);
    let below=1.-smoothstep(rod-w,rod+w,u.y);
    seen=mix(seen,vec3f(.60,.53,.41)*(.10+.62*patchLight)*gather,below*(.42+.16*gather));
    seen*=1.-.6*within(abs(u.y-rod)-.007,w)*min(1.,.014/w);
  }
  // Drapes are lined and heavy. They stay dark, but the hem that faces the
  // room is lit. A drawn holland blind shows only the patch behind which the
  // lamp stands.
  let damask=select(select(vec3f(.50,.13,.075),vec3f(.17,.23,.10),d>.42),vec3f(.58,.46,.27),d>.72);
  let tie=.5+.5*cos(clamp(cloth.y/radius.y+.35,-1.,1.)*PI);
  let reach=radius.x*(.90-.44*c+.24*tie);
  let inset=abs(cloth.x+.05*(a-.5))-reach;
  let side=smoothstep(-w,w+.02,inset);
  if(drawn){
    let end=mix(-1.1,-.2,d*d)*radius.y;
    let sheet=smoothstep(end-w,end+w,cloth.y);
    // The lamp shows as one warm patch that dies away well inside the
    // frame. Whoever stands between throws a soft shadow on the cloth.
    let spot=1./(.50+3.6*dot(far,far)/(lamp.z*.62+.2));
    var linen=vec3f(.56,.40,.205)*(.075+.74*spot)*(1.-.35*within(abs(cloth.y-end-.03)-.012,w))*(1.+.07*fold);
    let sd=onlooker(vec2f((cloth.x-(e-.5)*radius.x*1.2-.09*sin(.17*f.eye.w+27.*c))/1.13,(cloth.y-floorY)/1.09),1.50+.22*b,step(.45,a),fract(a*5.3));
    linen*=1.-.66*step(.44,c)*(1.-smoothstep(-.045-w,.055+w,sd));
    seen=mix(seen,linen,sheet*.97);
  }
  let hem=exp2(-inset*inset*420.);
  seen=mix(seen,damask*(.045+.34*patchLight*(.55+.45*fold)+.75*patchLight*hem),side*select(.96,.0,b>.90));
  // Breath and rain on cold glass. The mist is thickest low on the pane.
  let low=smoothstep(-.1,-1.05,panel.y/radius.y+.16*sin(panel.x*9.+a*7.));
  let fog=(.04+.27*low)*(.4+.6*c);
  seen=mix(seen,vec3f(.33,.28,.20)*(.20+.70*patchLight),fog);
  // The reveal hides the edge of the room and shades its margin.
  let edge=max(.0,min(radius.x-abs(panel.x),radius.y-abs(panel.y)));
  seen*=(.55+.45*smoothstep(.0,.16+w,edge))*(1.-.9*pow5(1.-saturate(dot(eye,face))));
  return mix(1.25*seen*own.power*own.tint,own.mean,away);
}
// What an unlit sash shows in the light of the street: a holland blind at
// its own height, net across the lower light, a shutter, or drapes with
// the dark room between them. These are reflectances, not lights.
fn darkSash(panel:vec2f,radius:vec2f,mark:vec2f,along:vec3f,eye:vec3f,face:vec3f,span:f32)->vec3f{
  let s=fract(mark.y);
  let a=fract(mark.x*31.77+s*5.13);let b=fract(s*61.71+mark.x*2.31);let c=fract(a*83.1+b*29.7);
  let w=clamp(.003+.62*span,.004,.24);
  let t=-vec2f(dot(eye,along),eye.y)/max(.16,dot(eye,face));
  let q=panel+t*.075;
  let near=exp2(-420.*w*w);
  let fold=cos(q.x*43.+7.*a+.8*sin(q.y*2.3+5.*c))*near;
  let reach=radius.x*(.86-.30*c);
  let stuff=select(vec3f(.16,.045,.03),vec3f(.055,.075,.04),b>.5)*(.78+.3*fold);
  // Most rooms are empty and black. Some show the edge of a curtain.
  let hung=smoothstep(reach-w,reach+w,abs(q.x+.04*(b-.5)))*step(.58,c);
  var body=mix(vec3f(.011,.0095,.0085),.62*stuff,hung);
  if(a<.165){
    // One blind in three hangs a little out of true.
    let end=mix(-1.02,.62,b*b)*radius.y+(c-.5)*.034*q.x;
    // Old linen seen through a sooty pane, no paler than the brick beside it.
    let linen=mix(vec3f(.150,.117,.074),vec3f(.172,.156,.125),c)*(1.+.05*fold)*(.74+.26*smoothstep(-1.,.4,q.y/radius.y));
    let batten=1.-.42*within(abs(q.y-end-.028)-.010,w);
    body=mix(body,linen*batten,.97*smoothstep(end-w,end+w,q.y));
  }else if(a<.29){
    let rod=(.02+.16*b)*radius.y;
    let weave=.5+.5*cos(q.x*88.)*cos(q.y*71.)*exp2(-2600.*w*w);
    let gather=.86+.14*cos(q.x*31.+2.*sin(q.y*2.1+c*9.))*near;
    body=mix(body,vec3f(.128,.121,.106)*gather,(1.-smoothstep(rod-w,rod+w,q.y))*(.46+.28*weave));
  }else if(a>.945){
    let leaf=vec2f(abs(q.x)/radius.x,fract(q.y/radius.y*1.5+.5));
    let inset=min(min(leaf.x,1.-leaf.x)*radius.x-.045,(.5-abs(leaf.y-.5))*radius.y*.667-.05);
    body=vec3f(.092,.066,.043)*(.82+.18*smoothstep(-w,w,inset))*(1.-.5*within(abs(inset)-.006,w));
  }
  return body;
}
// power is the light the survey gives this pane. About one dark room in
// eight keeps a low fire that never reaches the street.
fn christmasPane(panel:vec2f,radius:vec2f,mark:vec2f,along:vec3f,eye:vec3f,face:vec3f,span:f32,power:f32)->Parlour{
  if(power>=.025){
    return Parlour(vec3f(.05),christmasRoom(panel,radius,mark,along,eye,face,span),vec3f(.0),vec3f(.0));
  }
  if(fract(mark.x*57.31+mark.y*13.17)<.12){
    // A banked fire near the floor of an empty room. The glow dies away
    // up the sash and slides against the bars. The rest stays black.
    let t=-vec2f(dot(eye,along),eye.y)/max(.16,dot(eye,face));
    let k=fract(mark.x*91.3+mark.y*7.7);
    let q=panel+1.7*t-vec2f((k-.5)*1.3*radius.x,-radius.y-.22);
    let breath=1.+.12*sin(f.eye.w*6.3+40.*k)*sin(f.eye.w*3.9+23.*k);
    let ember=vec3f(.0136,.0041,.0009)*breath/(.18+1.6*dot(q,q));
    return Parlour(vec3f(.011,.0095,.0085),vec3f(.0),ember,vec3f(.0));
  }
  return Parlour(darkSash(panel,radius,mark,along,eye,face,span),vec3f(.0),vec3f(.0),vec3f(.0));
}
// The painted frontages already hold a mask of their lit panes. Give each
// one the colour of its own room, as far as the eye can tell them apart.
fn bayHue(gold:vec3f)->vec3f{
  let tone=max(.02,dot(bayRoom.rgb,vec3f(.631,.317,.052)));
  return gold*mix(vec3f(1.),bayRoom.rgb/tone,bayRoom.w);
}
