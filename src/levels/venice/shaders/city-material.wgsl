// Local materials share the physical light and exposure used for the
// eagle. Only this material decoder knows about the two building kits.
fn thinStrip(v:f32,r:f32,foot:f32)->f32{
  let a=max(.0003,foot*.74);
  return (1.-smoothstep(r-a,r+a,abs(v)))*min(1.,r/a+.081);
}
// A shallow view into the occupied houses beside the Thames. A single
// eye ray in the window frame intersects floor, exposed ceiling joists,
// back and side walls. These are optical details behind closed windows.
// Open rooms retain their real geometry and independent contacts.
fn throughQuarries(uv:vec2f,look:vec3f,blur:f32)->vec3f{
  let key=floor(uv.x);
  let a=hash(vec2f(key,31.31));
  let b=hash(vec2f(key,91.47));
  let aspect=floor(uv.y)*.125;
  let st=(fract(uv)-.5)/.926;
  let front=vec2f(st.x*aspect,st.y);
  let w=.5*aspect+.465+.513*a;
  let depth=1.91+1.33*b;
  let top=.907+.171*a;
  let wall=vec2f(select(-w,w,look.x>0.),select(-1.18,top,look.y>0.));
  let times=abs(wall-front)/max(abs(look.xy),vec2f(.001));
  let dist=min(min(times.x,times.y),depth/look.z);
  let hit=vec3f(front,0.)+look*dist;
  let end=hit.z>=depth-.002;
  let horizontal=times.y<times.x&&!end;
  let ceiling=horizontal&&look.y>.0;
  let s=select(hit.z,hit.x,end);
  let plaster=vec3f(.151,.119,.073)*(.471+.524*b);
  let dark=vec3f(.021,.012,.006);
  let short=min(w-abs(hit.x),min(top-hit.y,hit.y+1.18));
  let rolloff=(1.-.627*smoothstep(.0,depth,hit.z))*(.58+.42*smoothstep(.0,.27,max(.0,short)));
  let beam=thinStrip(fract(s*.871+a)-.5,.042,blur);
  let rail=thinStrip(hit.y-.42,.057,blur);
  let paint=mix(plaster,dark,max(rail,beam));
  let board=thinStrip(fract(hit.x*4.71)-.5,.023,4.71*blur);
  let join=thinStrip(fract(hit.z*1.747+.14)-.5,.102,blur*1.75);
  let oak=mix(vec3f(.083,.043,.017),dark,max(.663*board,join));
  var room=mix(paint,oak,select(0.,1.,horizontal));
  let shelf=smoothstep(.39,.51,b)*(1.-smoothstep(-.186,-.144,hit.y));
  let books=hash(vec2f(floor(s*9.3),key));
  let stock=mix(dark,vec3f(.156,.083,.032),books);
  room=mix(room,stock,shelf*select(1.,0.,horizontal));
  if(ceiling){room*=.39;}
  let glow=vec2f(hit.x-.15*aspect,hit.y+.135);
  let hearth=smoothstep(.796,.934,b)*exp(-dot(glow,glow)*2.37);
  room=room*rolloff+.92*hearth*select(vec3f(.312,.091,.018),vec3f(.098,.037,.019),horizontal);
  // Folds of dyed or undyed cloth lie just behind a few casements.
  // The drape stays anchored to the rail as viewing direction changes.
  let fold=front+look.xy*(.126/look.z);
  let pleat=.5+.5*sin(34.36*fold.x+1.472*sin(fold.x*9.+3.*fold.y));
  let hem=fold.x*select(-1.,1.,b>.51)+.134*fold.y;
  let shift=aspect*(.671-a*.766);
  let drawn=smoothstep(shift-.03,shift+.029,hem+.033*pleat);
  let cloth=mix(vec3f(.212,.144,.079),vec3f(.179,.044,.019),step(.48,b));
  let border=min(.5-abs(st.x),.5-abs(st.y));
  let light=.28+.72*smoothstep(.0,.119,border);
  return mix(room,cloth*(.44+.46*pleat),drawn*step(.334,a))*light;
}
// Venetian plaster palette (17 Dec). The generated districts carry pale, nearly grey lime
// colours; real Venice is ochre, salmon, rose, terracotta and cream. Each building's baked
// colour is distinct, so its quantised value is a stable per-building key without seams.
// Hand-dressed facades (already saturated) are untouched. Luminance is kept per entry.
fn venetianPlaster(c:vec3f,key:vec3f)->vec3f{
  let lw=vec3f(.2126,.7152,.0722);
  let l=dot(c,lw);
  // How the wall actually renders on average: the photo layer's bluish gain cools pale bases.
  let seen=key*vec3f(.917,1.,1.226);
  let hi=max(seen.r,max(seen.g,seen.b));let lo=min(seen.r,min(seen.g,seen.b));
  let sat=(hi-lo)/max(hi,1e-4);
  let grey=1.-smoothstep(.16,.40,sat);
  let q=floor(key*113.+.5);
  let h=fract(sin(dot(q,vec3f(12.9898,78.233,37.719)))*43758.5453);
  var pal=array<vec4f,10>(
    vec4f(.62,.44,.20,.93),vec4f(.64,.40,.30,.90),vec4f(.66,.47,.42,.95),vec4f(.55,.24,.16,.66),
    vec4f(.70,.62,.47,1.),vec4f(.62,.36,.19,.80),vec4f(.60,.58,.54,1.),vec4f(.70,.60,.36,.97),
    vec4f(.63,.42,.34,.88),vec4f(.66,.52,.33,.95));
  let e=pal[min(9u,u32(h*10.))];
  let tint=e.rgb/dot(e.rgb,lw);
  let goal=mix(vec3f(1.),tint,.8)*l*e.w;
  return mix(c,goal,grey*.8);
}
fn cityFinish(v:VS,g:Differentials,n:vec3f,eye:vec3f,d:f32)->Coating{
  let id=v.flags.x;
  let p=v.p;
  let wall=abs(n.y)<.551;
  var t=select(vec3f(1.,0.,0.),unit(vec3f(n.z,.0,-n.x)),wall);
  var b=unit(cross(n,t));t=unit(cross(b,n));
  var xy=vec2f(dot(t,p),dot(b,p));
  var dx=vec2f(dot(t,g.dpX),dot(b,g.dpX));
  var dy=vec2f(dot(t,g.dpY),dot(b,g.dpY));
  let px=max(length(dx),length(dy));
  let small=1.-smoothstep(90.,310.,d);
  let grain=vec2f(.76,1.18);
  var layer=1;
  var physical=1;
  var gain=vec3f(3.44,3.781,4.623);
  var rate=vec2f(.372);
  var amount=.811;
  var normalScale=.57;
  var base=v.color;
  var ao=clamp(.38+.62*v.rim.x,.38,1.);
  var rough=.816;
  let wood=id==75u||id==100u||id==109u;
  let hewn=id==75u&&v.uv.x>47.;
  let slate=id==85u;
  let fired=id==74u&&v.uv.x>8100.;
  let roof=id==74u||id==111u||slate;
  let trim=id==115u||id==116u||id==73u||id==86u||id==104u||id==102u;
  let walk=id==93u||id==79u;
  let course=id==121u||id==122u;
  let glazing=id==107u||id==76u||id==110u;
  let dirt=id==94u||id==87u||id==124u;
  let lime=id==114u||id==71u||id==103u||id==96u||id==97u;
  if(fired){
    // Actual overlapping channels each carry a continuous piece of
    // rough fired clay. The relief atlas is a plaster-grain sample.
    // Ignore the roof photograph here, or every cap gets extra grooves.
    xy=v.uv-vec2f(8192.,0.)+p.xz*.13;dx=g.dx+g.dpX.xz*.13;dy=g.dy+g.dpY.xz*.13;
    rate=vec2f(1.263,1.186);
    amount=.478;normalScale=.449;rough=.825;
  }else if(roof){
    // The direction of increasing slope runs up a continuous plane in
    // survey coordinates. Tile courses meet the eaves of the real polygon.
    if(id==74u){xy=v.uv;dx=g.dx;dy=g.dy;}
    if(id!=74u&&abs(n.y)>.07&&abs(n.y)<.997){
      t=unit(vec3f(n.z,0.,-n.x));b=unit(cross(n,t));
      xy=vec2f(dot(p,t),dot(p,b));
      dx=vec2f(dot(g.dpX,t),dot(g.dpX,b));dy=vec2f(dot(g.dpY,t),dot(g.dpY,b));
    }
    let coppi=id==74u;
    layer=select(53,51,coppi);physical=select(45,43,coppi);
    gain=select(vec3f(2.75,3.09,5.3),vec3f(2.32,3.29,5.42),coppi);
    rate=select(vec2f(.365,-.546),vec2f(.239,-.331),coppi);
    normalScale=1.236;amount=.956;
    rough=.782;
  }else if(id==72u||id==98u||id==113u){
    layer=52;physical=44;gain=vec3f(4.19,7.15,10.36);rate=vec2f(.791,-.791);
    amount=.827;normalScale=.978;
    if(id==113u){amount=.51;normalScale=.58;}
  }else if(wood){
    layer=4;physical=4;gain=vec3f(6.59,7.51,9.31);
    rate=select(vec2f(.432,1.126),vec2f(1.081,.371),wall&&id==109u);
    normalScale=.79;rough=.717;
  }else if(id==95u||id==92u){
    layer=7;physical=7;gain=vec3f(3.03,4.13,8.63);rate=vec2f(.331);
    if(id==95u){base*=textureSampleLevel(districtUse,bilinear,p.xz/8192.+.5,0.).xyz;}
  }else if(course){
    // The field has individually laid and chamfered bricks, cut stones
    // and a shaped mortar bed. A second photograph of joints would
    // cross each real joint. Use only the mineral grain in this pass.
    rate=vec2f(1.211,-1.052);
    xy+=vec2f(.447,-.643)*v.uv.y;
    amount=.637;normalScale=.539;
    if(id==122u){
      layer=2;physical=2;gain=vec3f(3.73,4.99,7.67);
      rate=vec2f(.697,-.673);amount=.588;normalScale=.521;
    }
  }else if(walk){
    layer=3;physical=3;gain=vec3f(4.9,5.75,8.46);rate=vec2f(.38);
    normalScale=select(.76,1.041,id==93u);
  }else if(dirt){
    layer=6;physical=6;gain=vec3f(2.,3.46,7.12);rate=vec2f(.319);normalScale=.823;
  }else if(trim||id==99u){
    layer=2;physical=2;gain=vec3f(3.73,4.99,7.67);
    rate=vec2f(.294,-.294);
    amount=select(select(.31,.139,id==86u),.873,id==104u||id==99u);
    normalScale=amount;rough=select(.741,.589,id==86u);
  }else if(!lime){
    amount=.061;normalScale=.08;
    if(id==78u||id==101u||id==77u||id==84u){rough=.348;amount=.285;normalScale=.26;}
    if(id==84u){base*=1.61;}
    if(id==80u||id==90u||id==91u){
      rate=vec2f(2.761);amount=.431;normalScale=.453;rough=.91;
    }
  }
  // Pin weave and the epidermal grain to the articulated pattern pieces.
  // A surface projection would otherwise slide over every moving wrist.
  let tailored=(v.flags.y&65535u)==11u;
  if(tailored&&(id==80u||id==90u||id==91u||id==82u||id==89u)){
    xy=v.uv;dx=g.dx;dy=g.dy;
    amount=.247;normalScale=.232;
    if(id==80u){base*=vec3f(.925,.932,.917);}
    if(id==82u){
      rate=vec2f(1.67,6.72);amount=.17;normalScale=.193;
      rough=.521;base*=vec3f(.878,.716,.675);
    }
  }
  if(hewn){
    // The timber field occupies the last layer above the packed probes.
    // Reconstruct both tangent directions, preserving mirrored returns.
    let det=g.dx.x*g.dy.y-g.dy.x*g.dx.y;
    if(abs(det)>1e-13){
      t=unit((g.dpX*g.dy.y-g.dpY*g.dx.y)*sign(det));
      b=unit((g.dpY*g.dx.x-g.dpX*g.dy.x)*sign(det));
    }
    xy=v.uv;dx=g.dx;dy=g.dy;rate=vec2f(1.);
    layer=i32(textureNumLayers(atlas))-1;
    physical=i32(textureNumLayers(surface))-1;
    gain=vec3f(2.902,3.643,4.759);
    amount=.941;normalScale=.878;
  }
  let matcap=textureSampleGrad(atlas,repeatTex,xy*rate,layer,dx*rate*.84,dy*rate*.84).rgb;
  let relief=textureSampleGrad(surface,repeatTex,xy*rate,physical,dx*rate*.84,dy*rate*.84);
  var albedo=base*mix(vec3f(1.),clamp(matcap*gain,vec3f(.124),vec3f(2.363)),amount);
  let delta=(relief.xy-.5)*2.*normalScale;
  var fine=unit(n+delta.x*t+select(1.,-1.,rate.y<0.)*delta.y*b);
  ao*=mix(1.,relief.a,.726*amount);
  rough=mix(rough,relief.z,amount*.496);
  if(venetianGlass&&id==74u&&p.y>6.3){
    // Lichen and soot gather in several generations of repairs. The
    // broad patterns are continuous above and below the 3-D pantiles.
    let joints=noise(p.xz*.168+vec2f(.16*p.y,.973));
    let smoke=noise(p.xz*.476+vec2f(2.619,.427));
    let scuff=noise(p.xz*1.641);
    let salt=.287*joints+.294*smoke+.218*scuff+.096*noise(p.xz*4.731)+.105*noise(p.xz*.056);
    let foot=max(length(g.dpX),length(g.dpY));
    let proximity=1.-smoothstep(.151,.523,foot);
    let variation=.756+.261*joints+.121*smoke+.123*scuff;
    let mark=smoothstep(.472,.76,salt);
    let weather=mix(vec3f(1.018,.947,.877),vec3f(.703,.901,.963),mark);
    let grout=smoothstep(.661,.829,salt)*(.073+.129*proximity);
    let mud=vec3f(.296,.211,.131);
    albedo=mix(albedo*weather*variation,mud,grout);
    // Separate kiln batches, slipped courses and repairs. Desaturate
    // the older sun-facing terracotta before long-range scattering.
    let lichen=noise(p.xz*.079+.241*joints+.119*smoke);
    let ware=noise(vec2f(p.y*1.831,37.118));
    let wear=smoothstep(.19,.779,.67*lichen+.185*smoke+.145*ware);
    let umber=mix(vec3f(.913,.829,.743),vec3f(.681,.828,.899),wear);
    let powder=dot(albedo,vec3f(.321,.591,.088));
    let field=noise(.0613*p.xz+.429*joints);
    let autumn=mix(vec3f(.743,.694,.637),vec3f(.457,.601,.632),.627*field+.373*wear);
    albedo=mix(albedo,vec3f(powder),.025+.089*wear)*umber*(.88+.194*ware)*autumn;
    albedo*=mix(.862,1.18,mark);
    albedo=mix(albedo,vec3f(.174,.103,.064),.23*wear+.084*field);
    rough=clamp(rough+.061*smoke,.613,.963);
    if(fired){
      // Avoid high contrast ridges when individual curved shoulders
      // project to a single pixel. Relief remains on the wide courses.
      let cover=smoothstep(9.,47.,d);
      fine=unit(mix(fine,vec3f(.0,1.,.0),.221*cover*max(.0,n.y)));
      albedo*=.967+.345*cover*(1.-max(.0,n.y));
    }else{
      let texel=xy*vec2f(4.633,2.762);
      let age=hash(floor(texel));
      let wave=cos(6.283*texel.x+.286*scuff);
      let lip=thinStrip(fract(texel.y)-.472,.073,foot*2.762);
      let cap=1.-smoothstep(.036,.158,foot);
      // Tetti L: coppi read from cap/channel relief with dark slits where caps sit on the pans,
      // and per-tile colour (kiln batches), not a brightness checker.
      let across=fract(texel.x);
      let slit=thinStrip(abs(across-.5)-.25,.035,foot*4.633)*cap;
      let batch=hash(floor(texel)+vec2f(17.,3.));
      let kiln=mix(vec3f(1.05,.96,.9),vec3f(.93,.96,1.02),batch);
      albedo*=(1.-.144*lip*cap+.2*wave*cap+.2*(age-.5)*proximity-.4*slit)*mix(vec3f(1.),kiln,proximity);
      let bedding=unit(vec3f(n.z+.0001,0.,-n.x));
      fine=unit(fine+bedding*cap*.296*sin(6.283*texel.x));
    }
  }
  if(course){
    let press=clamp(v.uv.x,0.,1.);
    let dust=noise(p.xz*2.587);
    let coarse=noise(p.xz*1.761+vec2f(.817,-217.216));
    let traffic=noise(p.xz*.382+vec2f(dust*.238,-.215));
    let grit=noise(p.xz*16.7);
    let ragged=.054*(grit-.3)+.118*(coarse-.381);
    let slick=smoothstep(.607,.784,traffic*.553+.192*dust+.192*press+ragged);
    let dry=1.-slick;
    let damp=vec3f(.483,.539,.526);
    albedo*=mix(damp,vec3f(1.),dry)*(.733+.243*coarse+.231*dust+.136*grit);
    let scour=smoothstep(.713,.884,dust*.41+grit*.4+press*.24+.094*coarse);
    albedo+=scour*vec3f(.131,.106,.079);
    rough=mix(.129+.133*dust,clamp(.866+.176*(dust-.5)-.424*press,.361,.913),dry);
    fine=unit(mix(fine,n,slick*.812));
    if(d<14.8){
      let limit=1.-smoothstep(.006,.045,px);
      let pit=noise(p.xz*72.7+vec2f(v.uv.y*33.13));
      let hairline=abs(noise(p.xz*vec2f(5.935,2.133)+vec2f(grit*.271,v.uv.y*4.44))-.532);
      let crack=thinStrip(hairline,.017,px*3.7)*smoothstep(.831,.981,v.uv.y);
      albedo*=1.-(.366*smoothstep(.727,.905,pit)+.617*crack)*limit;
      rough+=.033*(pit-.5)*limit;
    }
  }
  if(fired){
    let damp=noise(p.xz*.514+p.y*.279);
    let lime=noise(xy*15.11+floor(p.xz*.217)*.881);
    let mottled=smoothstep(.647,.927,.54*damp+.46*lime);
    albedo*=mix(vec3f(1.02),vec3f(.435,.614,.492),mottled);
    albedo+=vec3f(.09,.083,.064)*smoothstep(.799,.968,lime)*.855;
    rough=clamp(rough+.19*(lime-.49),.52,.953);
  }
  let viewFall=clamp(dot(eye,n),0.,1.);
  if(lime||id==72u||trim||id==99u||wood){
    let stain=noise(p.xz*.55+vec2f(13.78,.121)*p.y*.03);
    let warp=noise(vec2f(xy.x*.33,xy.y*.273));
    let coast=1.-smoothstep(.21,.87,p.y-.13*stain);
    albedo*=.843+.154*stain+.128*warp;
    if(id==99u||p.y<1.31){
      let wet=1.-smoothstep(.09,.73,p.y-.178*warp);
      albedo*=mix(vec3f(1.),vec3f(.23,.341,.236),coast);
      rough=mix(rough,.31,wet);
    }
    if(lime&&wall){
      let fleck=textureSampleGrad(atlas,repeatTex,xy*.141,31,dx*.144,dy*.144).rgb;
      let pigment=clamp(dot(fleck,vec3f(1.088,.951,.63)),.258,1.623);
      albedo*=.78+.239*pigment;
    }
  }
  if(venetianGlass&&venetianPalette&&lime&&wall){albedo=venetianPlaster(albedo,base);}
  if(venetianGlass&&id==73u){
    // Tetti N: sunlit Istrian reads B-R -63 against -41 for washed Istrian (.60,.56,.48).
    let y=dot(albedo,vec3f(.2126,.7152,.0722));
    albedo=vec3f(y)+(albedo-vec3f(y))*.6;
  }
  if(venetianGlass&&course){
    // Luce K / Tetti N: campo cotto is 30-40% dark and magenta (B>=G) against
    // Cycles albedo (.23,.11,.06); sunlit masegni read 0.5 stop dark.
    albedo*=select(1.4*vec3f(1.,1.03,.9),vec3f(1.35),id==122u);
  }
  if(venetianGlass&&lime&&wall){
    // Tetti L/N: strongly coloured lime walls read as candy red at street level
    // (B-R -40..-57 vs lime render .248,.153,.115). Pull only high-chroma bases toward it.
    let hi=max(albedo.r,max(albedo.g,albedo.b));let lo=min(albedo.r,min(albedo.g,albedo.b));
    let chroma=(hi-lo)/max(hi,1e-4);
    let k=1.-.45*smoothstep(.45,.75,chroma);
    let y=dot(albedo,vec3f(.2126,.7152,.0722));
    albedo=vec3f(y)+(albedo-vec3f(y))*k;
  }
  if(venetianGlass&&wall&&d<114.&&(id==103u||id==71u)){
    // Venetian lime. One real, metre-scaled area of brick, lime and
    // mortar is selectively revealed under the original pigment. Keep
    // courses level from pier to pier even on the inset window returns.
    let seed=dot(n,p)*.071;
    let pitch=vec2f(.535,-.629);
    let shift=vec2f(seed,seed*.729);
    var at=xy*pitch+shift;
    let ddx=dx*pitch;
    let ddy=dy*pitch;
    let index=i32(textureNumLayers(atlas))-2;
    var finish=textureSampleGrad(atlas,repeatTex,at,index,ddx,ddy);
    let close=1.-smoothstep(2.45,8.72,d);
    if(close>.001){
      let ray=vec2f(dot(eye,t),dot(eye,b))/max(.285,viewFall);
      let step=clamp((finish.a-.826)*.096,-.021,.006);
      at+=pitch*ray*(step*close);
      finish=textureSampleGrad(atlas,repeatTex,at,index,ddx,ddy);
    }
    let surfaceIndex=i32(textureNumLayers(surface))-4;
    let stucco=textureSampleGrad(surface,repeatTex,at,surfaceIndex,ddx,ddy);
    let wet=1.-smoothstep(.46,3.416,p.y);
    let mottle=noise(xy*.414+shift*.837);
    let pull=noise(xy*vec2f(2.71,.294)+shift);
    let breakage=noise(xy*1.32+.327*mottle+shift*.431);
    let swell=.521*mottle+.174*pull+.305*breakage+.114*wet;
    let eroded=smoothstep(.476,.693,swell);
    let brickHue=(finish.r-finish.g)/(.043+finish.r+finish.g);
    let firedEdge=smoothstep(.145,.367,brickHue);
    let recessed=1.-smoothstep(.702,.816,finish.a);
    let flake=saturate(firedEdge+recessed*.896);
    let distinct=1.-smoothstep(.061,.228,px);
    let near=(1.-smoothstep(62.,114.,d))*distinct;
    let wear=eroded*near;
    let clay=finish.rgb*vec3f(1.207,1.029,.936);
    let mineral=clamp(finish.rgb*vec3f(3.195,3.808,4.66),vec3f(.19),vec3f(1.84));
    let chalk=smoothstep(.464,.63,swell)*(1.-flake*.63);
    let broad=albedo*(.968+.094*mottle+.092*(pull-.47));
    let plaster=mix(broad,vec3f(.681,.562,.406)*mineral,.164*chalk*near);
    let aged=plaster*mix(vec3f(1.),mineral,.262+.322*eroded);
    let crust=mix(aged,clay,flake*eroded);
    albedo=mix(albedo,crust,near);
    let slope=stucco.xy*2.-1.;
    let normal=unit(n+t*slope.x+b*slope.y);
    fine=unit(mix(fine,normal,near*(.271+.706*eroded)));
    rough=mix(rough,stucco.b*.867+.092,.736*wear);
    ao*=1.-wear*(1.-stucco.a)*.896-.098*wet*near;
  }else if(wall&&d<98.&&(id==103u||id==71u||id==97u)){
    // Flaked lime, traces of exposed brick and mineral bloom above the
    // tide line. The loftier London walls mainly get fine rain staining.
    let cheek=noise(xy*vec2f(2.73,.319)+vec2f(.153,.62));
    let chip=noise(xy*vec2f(8.51,6.37));
    let plaster=noise(xy*vec2f(1.249,1.61)+.273*cheek+.151*chip);
    let under=saturate(1.34-.387*p.y+.341*cheek);
    let fade=1.-smoothstep(.017,.12,px);
    let weather=smoothstep(.64,.79,.27*cheek+.438*plaster+.292*chip+.091*under);
    let runs=smoothstep(.61,.923,.665*cheek+.335*plaster);
    let limeWash=smoothstep(.662,.825,.36*chip+.64*plaster);
    let area=(1.-smoothstep(58.,98.,d))*(1.-smoothstep(.16,.38,px));
    albedo*=1.-.215*area*runs;
    albedo=mix(albedo,vec3f(.732,.566,.397),area*limeWash*(.085+.139*under));
    let q=xy*vec2f(3.98,13.24)+chip*.132;
    let offset=vec2f(q.x+floor(q.y)*.495,q.y);
    let brick=fract(offset);
    let crack=1.-max(thinStrip(brick.x-.5,.466,px*3.45)*thinStrip(brick.y-.5,.393,px*11.57),.0);
    let clay=mix(vec3f(.298,.103,.057)*(.74+.477*hash(floor(offset))),vec3f(.366,.272,.206),crack);
    let exposed=area*fade*weather*smoothstep(.518,.814,plaster+.061*cheek)*select(.20,.844,id==103u);
    albedo=mix(albedo,clay,exposed);
    fine=unit(fine+(t-b)*exposed*.163*(crack-.5));
    ao*=1.-.224*exposed-.178*area*under;
  }
  if(wood&&!hewn&&d<51.){
    // Abraded grain and thin dark seams on the face of the boards.
    let f=1.-smoothstep(.013,.066,px);
    let scale=select(vec2f(.861,16.75),vec2f(16.75,.861),id==109u);
    let vein=noise(xy*scale+relief.rr*.285);
    let course=select(xy.y,xy.x,id==109u);
    let seam=thinStrip(fract(course*5.51+.019*vein)-.5,.013,px*5.51);
    let scratch=smoothstep(.757,.993,vein);
    albedo*=1.+f*(.221*(vein-.5)-.373*seam+.157*scratch);
    rough=clamp(rough+.128*(vein-.5)*f,.29,.962);
    ao*=1.-.267*seam*f;
  }
  if((id==80u||id==90u||id==91u)&&d<45.){
    let thread=xy*vec2f(116.,131.);
    let fade=1.-smoothstep(.002,.021,px);
    let warp=.5+.25*cos(thread.x*6.28318)+.25*sin(thread.y*6.28318);
    let mottling=noise(xy*7.03);
    albedo*=.885+.161*mottling+.224*fade*warp;
    if(tailored){
      let salt=noise(xy*vec2f(42.,29.));
      let seam=pow(abs(sin(23.*xy.x+2.*sin(4.18*xy.y)+salt*.61)),6.);
      albedo*=vec3f(.873,.886,.906)+.129*salt+.094*seam;
      fine=unit(mix(n,fine,.79));
    }
    rough=.813+.115*mottling;
    if(id==90u){
      let q=fract(xy*vec2f(7.26,5.37))-.5;
      let axis=max(abs(q.x*.71+q.y),abs(q.x*.71-q.y));
      let damask=thinStrip(axis-.253,.026,px*5.37)*thinStrip(q.x,.422,px);
      albedo*=1.+select(.184,.746,tailored)*damask*(1.-smoothstep(.015,.042,px));
    }
  }
  if(id==95u||id==92u||dirt){
    let v0=noise(.319*xy)+.211*noise(xy*1.631);
    let weeds=smoothstep(.31,.863,v0);
    let local=textureSampleGrad(atlas,repeatTex,xy*.146,6,dx*.146,dy*.146).rgb;
    let stain=mix(vec3f(.62,.674,.451),vec3f(1.019,.873,.64),weeds);
    if(dirt){
      albedo*=mix(vec3f(.716),vec3f(1.177,.989,.892),weeds);
      fine=unit(fine+t*(local.x-.41)*.16);
    }else{
      let worn=smoothstep(.638,.923,v0);
      albedo*=stain;
      albedo=mix(albedo,local*vec3f(.684,.969,.491)*base.g*1.8,worn*.381);
    }
    rough=.942;
  }
  if(id==124u){
    // The soil and the grass occupy a single graded patch of ground.
    // Vary their mixture with wear, weeds, runoff and fine erosion.
    let grain=noise(xy*27.761);
    let weed=noise(xy*8.248);
    let meters=v.uv.x+.23*(weed-.5)+.207*(grain-.5);
    let path=1.-smoothstep(-.189,.117,meters);
    let wet=clamp(v.uv.y*1.41-.29+.228*(weed-.5),0.,1.);
    let grass=textureSampleGrad(atlas,repeatTex,xy*.413,7,dx*.413,dy*.413).rgb;
    let bump=textureSampleGrad(surface,repeatTex,xy*.413,7,dx*.413,dy*.413);
    albedo=mix(base*mix(vec3f(.819),grass*vec3f(2.861,3.717,8.363),.741),albedo,path);
    albedo*=vec3f(1.-.199*path*wet)*(.863+.276*grain);
    let turf=unit(n+1.711*(bump.x-.5)*t+1.711*(bump.y-.5)*b);
    fine=unit(mix(turf,fine,path));
    fine=unit(mix(fine,n,.621*path*wet));
    ao*=.854+.146*mix(bump.a,1.,path);
    rough=mix(.961,.218,path*wet*wet);
  }
  if((id==93u||id==94u)&&!wall&&d<97.){
    // The survey mesh stores signed distance from the street axis in
    // half-widths, then cumulative distance in metres. Derive the width
    // from the UV Jacobian to keep drainage narrow in a broad market.
    let det=abs(dx.x*dy.y-dx.y*dy.x);
    let uvDet=abs(g.dx.x*g.dy.y-g.dx.y*g.dy.x);
    let hw=clamp(det/max(.00000001,uvDet),.82,14.);
    let grain0=noise(p.xz*12.77);
    let drag=noise(vec2f(v.uv.x*hw*3.7,v.uv.y*.71));
    let bend=noise(p.xz*.427);
    let fleck=noise(p.xz*45.3);
    let erosion=grain0*.051+bend*.089+drag*.026-.08;
    let lane=abs(v.uv.x*hw+erosion);
    let edge=smoothstep(.817,.998,abs(v.uv.x)+erosion*.74);
    let detail=(1.-smoothstep(.037,.159,px))*(1.-smoothstep(64.,96.,d));
    let drain=1.-smoothstep(.041,.118+.153*bend,lane);
    let trail=1.-smoothstep(.023,.13+.097*drag,abs(lane-min(.738,hw*.446)+.085*(drag-.5)));
    let moisture=.359*drag+.263*bend+.119*grain0+.456*drain+.211*trail;
    let puddle=smoothstep(.602,.827,moisture);
    let path=mix(vec3f(.132,.097,.071),vec3f(.281,.217,.149),.31*grain0+.69*drag);
    let dry=select(.385,.138,id==93u);
    let dirt0=mix(albedo,path,dry);
    let wetColor=mix(dirt0,vec3f(.039,.032,.023),puddle*.745);
    let ruts=1.-.247*drain-.171*trail+.162*(drag-.5);
    let smallStone=smoothstep(.688,.846,grain0*.55+.45*fleck);
    let top=wetColor*ruts*(.863+.311*fleck+.55*smallStone);
    albedo=mix(albedo,top,(.503+.497*detail)*(1.-smoothstep(68.,96.,d)));
    albedo=mix(albedo,path*vec3f(.91,1.065,.934),edge*.651*detail);
    fine=unit(mix(fine+t*(fleck-.5)*.187*detail+b*(grain0-.5)*.174*detail,n,puddle*.73));
    ao*=1.-.181*detail*drain;
    rough=mix(rough,.182+.116*grain0,puddle*(.52+.48*detail));
  }
  if(id==95u&&p.y>10.&&d<77.){
    // Well-trodden verge of the northeastern lanes. No road geometry
    // extends into these yards.
    let ward=(1.-smoothstep(92.,174.,length(p.xz-vec2f(421.,-1054.))));
    let dust=noise(p.xz*1.39);
    let sand=noise(p.xz*11.23);
    let mud=vec3f(.152,.107,.073)*(.673+.53*dust+.217*sand);
    albedo=mix(albedo,mud,ward*(.52+.331*dust)*(1.-smoothstep(47.,76.,d)));
  }
  if((id==73u||id==104u||id==99u)&&wall){
    // Coarser footings, limestone bedding seams with staggered joints,
    // local lime loss and long fine rain runs below projections.
    let u=xy*vec2f(1.568,3.921);
    let row=floor(u.y);
    let q=vec2f(u.x*mix(.811,1.253,hash(vec2f(73.,row)))+row*.521,u.y);
    let deco=hash(floor(q));
    let e=fract(q);
    let marker=min(e,1.-e);
    let joint=max(thinStrip(marker.y,.013,px*3.7),thinStrip(marker.x,.006,px*1.7));
    let variance=select(.048,.114,id==104u||id==99u);
    let chip=noise(xy*5.533+deco);
    let drip=noise(xy*vec2f(2.91,.162));
    let trace=noise(xy*.157+.451*drip);
    let streak=smoothstep(.651,.907,.44*trace+.56*drip);
    let weather=1.-.23*streak+variance*(chip-.647);
    let tone=.931+variance*deco-joint*.156;
    albedo*=mix(vec3f(weather),vec3f(weather*tone)*mix(vec3f(.961,.964,1.025),vec3f(1.04,.998,.971),deco),1.-smoothstep(.047,.416,px));
    fine=unit(fine+joint*.149*(sign(e.x-.5)*t+sign(e.y-.5)*b));
  }
  if(id==115u||id==116u){
    // The underside uses the actual curve of the 28 m span. Project the
    // joints by arc length so the stones follow its radius at both feet.
    let intrados=id==116u;
    var panel=xy;
    if(intrados){panel=vec2f(16.81667*asin(clamp(v.uv.x/16.81667,-.998,.998)),v.uv.y);}
    // Barrel courses run along the span axis on the intrados: long
    // Istrian blocks, about 0.46 m high on the curve, staggered per course.
    let layer=panel*select(vec2f(1.191,2.576),vec2f(2.17,.86),intrados);
    let key=select(vec2f(layer.x+.469*floor(layer.y),layer.y),vec2f(layer.x,layer.y+.37*floor(layer.x)+.21*hash(vec2f(floor(layer.x),7.))),intrados);
    let tile=hash(floor(key));
    let uv=fract(key);
    let s=min(uv,1.-uv);
    let seam=max(thinStrip(s.x,select(.011,.008,intrados),px*1.4),thinStrip(s.y,select(.017,.006,intrados),px*2.3));
    let chipped=noise(panel*18.29);
    let chalk=noise(panel*vec2f(2.383,.59));
    let stain=noise(panel*vec2f(4.791,.284)+chipped*.104);
    let bloom=noise(panel*vec2f(.71,.23)+3.1);
    let damp=select((1.-smoothstep(.64,3.4,p.y)),.356+.451*stain,intrados);
    let seamWeight=select(.313,.11,intrados);
    let soot=.81+select(.22,.3,intrados)*tile-seamWeight*seam+.127*(chalk-.491)+.057*(chipped-.5)+select(0.,.12*(bloom-.5),intrados);
    albedo*=mix(vec3f(.91),mix(vec3f(.976,.992,1.023),vec3f(1.022,.957,.929),tile)*soot,1.-smoothstep(.089,.51,px));
    albedo*=1.-(.074+.166*stain)*damp;
    ao*=1.-.186*damp-select(.211,.07,intrados)*seam;
    let bevel=(vec2f(.5)-uv)*(vec2f(1.)-smoothstep(vec2f(.009),vec2f(.047),s));
    fine=unit(fine+(select(.65,.28,intrados)*(t*bevel.x+b*bevel.y)+.082*(t-b)*(chalk-.48))*(1.-smoothstep(.009,.081,px)));
    rough=.688-.147*damp;
  }
  if(id==114u){
    let erosion=noise(xy*4.173)*.69+.31*noise(xy*18.4);
    albedo=mix(albedo,vec3f(.579,.336,.181),.426*smoothstep(.527,.802,erosion));
    rough=.919;
  }
  if(id==102u){
    // Two intertwined chains of rose lozenges on the palace, separated
    // by finer flushed courses and pale, weather-stained field stones.
    let q=vec2f(xy.x+xy.y,xy.x-xy.y)*.394;
    let f2=abs(fract(q)-.5);
    let m=max(f2.x,f2.y);
    let inset=1.-smoothstep(.302-px*.37,.302+px*.37,m);
    let boss=1.-smoothstep(.102-px*.34,.102+px*.34,m);
    let ink=clamp(1.-inset+.69*boss,.0,1.);
    let stone=mix(vec3f(1.,.962,.931),vec3f(.874,.524,.501),ink);
    let block=abs(fract(q*5.)-.5);
    let joint=thinStrip(.5-max(block.x,block.y),.011,px*2.);
    let tone=.912+.099*hash(floor(q*5.))-.088*joint;
    albedo*=mix(stone*tone,vec3f(.898,.774,.723),smoothstep(.34,.813,px));
  }
  if(id==113u){
    let xy2=vec2f(.916*p.x-.402*p.z,.402*p.x+.916*p.z);
    let unit2=xy2*7.32;
    let key=floor(unit2);
    let offset=(key.x-key.y)*.25;
    let code=fract(offset)*4.;
    let a=select(unit2,unit2.yx,code<2.);
    let t1=select(code-2.,1.-code,code<2.);
    let uv=fract(a)+vec2f(t1,0.);
    let m=min(min(uv.x,2.-uv.x),min(uv.y,1.-uv.y));
    let patina=mix(.843,1.136,hash(floor(a)-vec2f(t1,0.)));
    let edge=thinStrip(m,.026,px*7.);
    let clean=1.-smoothstep(.042,.19,px);
    albedo*=mix(.96,patina*(1.-edge*.35),clean);
    albedo*=.779+.256*noise(xy2*.117)+.127*noise(xy2*1.44);
    rough=.841;
  }
  if(id==105u){
    let q=xy*31.;
    let m=fract(q);
    let mosaic=hash(floor(q));
    let border=min(min(m.x,1.-m.x),min(m.y,1.-m.y));
    let tile=1.-thinStrip(border,.037,31.*px);
    albedo*=mix(1.,(.734+.54*mosaic)*(.647+.453*tile),1.-smoothstep(.02,.111,px));
    rough=.377;
  }
  if(id==97u||id==96u||id==103u){
    let q=fract(v.uv)-.5;
    let edge=max(length(g.dx),length(g.dy));
    let cell=floor(v.uv);
    let character=hash(cell+floor(p.xz*.041));
    let vertical=id==103u;
    let jamb=select(.322,.211,vertical);
    let h=select(.212,.291,vertical);
    let aperture=thinStrip(q.x,jamb,edge)*thinStrip(q.y-.013,h,edge);
    let opened=select(.0,1.,v.uv.y>0.);
    let colour=mix(vec3f(.028,.032,.031),vec3f(.134,.131,.107),character*.413);
    let casement=thinStrip(q.x,.018,edge)+thinStrip(q.y-.105,.028,edge);
    let shine=vec3f(.064,.097,.124)*smoothstep(-.16,.93,reflect(-eye,n).y)*(.73+.67*character);
    let glazing=mix(colour+shine,vec3f(.191,.156,.108),saturate(casement)*.611);
    if(vertical){
      let fade=smoothstep(48.,105.,d);
      albedo=mix(albedo,glazing,opened*fade*aperture);
      let shutter=thinStrip(abs(q.x)-.297,.08,edge)*thinStrip(q.y,.279,edge);
      albedo=mix(albedo,vec3f(.049,.067,.048),opened*fade*shutter*step(.267,character));
    }else{
      let timber=vec3f(.062,.0367,.024)*(.7+.58*character);
      let hor=thinStrip(abs(q.y)-.493,.058,edge);
      let vert=thinStrip(abs(q.x)-.486,.041,edge);
      let stud=thinStrip(abs(q.x)-.284,.023,edge);
      let crosses=thinStrip(abs(q.x)-abs(q.y)*.838,.027,edge);
      let lines=max(max(hor,vert),max(stud,crosses*step(.527,character)));
      albedo=mix(albedo,timber,lines*select(.364,.937,id==97u));
      albedo=mix(albedo,glazing,aperture*opened);
    }
    ao*=1.-.12*thinStrip(abs(q.y)-.459,.08,edge);
  }
  if(glazing){
    rough=select(.229,.967,id==110u);
    if(!venetianGlass&&id==110u&&v.uv.x>=160.&&wall&&d<80.){
      let look=vec3f(-dot(eye,t),-dot(eye,b),max(.048,dot(eye,n)));
      let shade=throughQuarries(v.uv,look,px*1.48);
      albedo=mix(albedo,shade*.86,1.-smoothstep(48.,80.,d));
    }
    if(id!=110u&&wall){
      // Glints vary with view and slight pane-to-pane differences in the
      // angle of the glass. Carry neither seams nor sparkle above Nyquist.
      let grid=vec2f(xy.x+xy.y*.787,xy.x-xy.y*.787)*5.418;
      let lead=fract(grid)-.5;
      let line=max(thinStrip(lead.x,.028,px*5.87),thinStrip(lead.y,.028,px*5.87));
      let one=hash(floor(grid+.5)); let two=hash(floor(grid+.5)+17.122);
      let cut=1.-smoothstep(.021,.125,px);
      let bend=vec2f(one-.5,two-.5)*cut*.071+vec2f(noise(xy*1.91)-.5,noise(xy*1.33)-.5)*.041;
      fine=unit(n+t*bend.x+b*bend.y);
      let ray=reflect(-eye,fine);
      let horizon=smoothstep(-.108,.596,ray.y);
      let glint=vec3f(.064,.098,.16)*horizon*(.576+.718*two*cut);
      let fog=vec3f(.032,.024,.014)*smoothstep(.383,.72,one+.114*two)*cut;
      let transmitted=albedo*mix(.449,.818,one*cut+.52*(1.-cut));
      albedo=mix(transmitted+glint+fog,vec3f(.018,.021,.024),.851*line*cut);
      rough=.194+.071*two*cut+.532*line*cut;
      ao*=.91+.087*horizon;
      if(!venetianGlass&&id==76u&&v.uv.x>=32.&&d<78.){
        let strength=1.-smoothstep(46.,78.,d);
        let look=vec3f(-dot(eye,t),-dot(eye,b),max(.048,dot(eye,n)));
        let dirt=noise(xy*vec2f(5.14,1.78)+two*.073);
        let flux=throughQuarries(v.uv,look,px*1.63);
        let dye=mix(vec3f(.84,1.04,.927),vec3f(1.053,.943,.784),two);
        let scene=flux*dye*(1.027+.568*one)+vec3f(.01,.013,.013)*(.397+dirt);
        let leaded=mix(scene,vec3f(.017,.015,.011),line*cut);
        albedo=mix(albedo,leaded,strength);
        let solder=thinStrip(lead.x,.043,px*5.87)*thinStrip(lead.y,.043,px*5.87);
        let wisp=vec2f(noise(xy*11.47),noise(xy*12.94+vec2f(3.1,6.12)))-.5;
        fine=unit(fine+(t*wisp.x+b*wisp.y)*.039*strength*cut);
        rough=mix(rough,.231+.136*dirt+.434*line*cut-.246*solder*cut,strength);
      }
      if(venetianGlass&&id==107u&&d<32.){
        // Venetian rulli. Curvature reverses at the pontil, the bubbles
        // are fixed in the glass and the reflection moves with the eye.
        let disc=xy*5.398;
        let st=fract(disc)-.5;
        let cell=floor(disc);
        let seed=hash(cell);
        let wobble=noise(32.*xy);
        let radius=length(st)+.018*(wobble-.5);
        let rim=thinStrip(radius-.486,.017,px*5.4);
        let hole=smoothstep(.452,.495,radius);
        let knob=1.-smoothstep(.037,.109,radius);
        let swirl=cos(61.*radius+3.01*seed+1.8*wobble)*.017;
        let sweep=smoothstep(.33,.487,radius);
        let s=(t*st.x+b*st.y)*(.091+.19*sweep-.58*knob+swirl);
        let flat=unit(n+t*(seed-.5)*.091+b*(wobble-.5)*.052);
        let curved=unit(flat+s);
        let highlight=smoothstep(-.12,.482,reflect(-eye,curved).y);
        let blue=vec3f(.057,.093,.123)*(.42+seed*.69);
        let edge=1.-.442*sweep-.241*knob;
        let light=(base*.558+blue*(.31+.84*highlight))*(edge+swirl);
        let bright=thinStrip(radius-.423,.011,px*5.4)*saturate(3.4*(st.x-st.y));
        let c=mix(light+vec3f(.142,.134,.12)*bright,vec3f(.034,.039,.037),max(.57*hole,rim));
        let on=(1.-smoothstep(19.,31.,d))*(1.-smoothstep(.019,.089,px));
        albedo=mix(albedo,c,on);
        fine=unit(mix(fine,curved,on));
        rough=mix(rough,.212+.112*wobble+.351*rim,on);
      }

    }
  }
  if(id==120u){
    // Round blown panes and their lead beds, set behind the stone reveal.
    let grid=xy*5.98;
    let tone=hash(floor(grid));
    let uv=fract(grid)-.5;
    let r=length(uv);
    let stamp=1.-smoothstep(.039,.109,r);
    let lead=thinStrip(r-.447,.019,px*6.);
    let wave=sin(53.*r+tone*4.)*.025;
    let clear=1.-smoothstep(.017,.059,px);
    let dye=vec3f(.893+.23*tone,.95+.103*tone,1.074-.122*tone);
    albedo=v.color*mix(vec3f(.856),dye*(1.-.861*lead-.261*stamp+wave),clear);
    fine=unit(n+(uv.x*t+uv.y*b)*(.27*r-.113*stamp+wave)*clear);
    rough=.187+clear*(.098*tone+.364*lead);
    ao=1.;
  }
  if(id==117u){
    // Worn oil on the actual coloured ground of each panel. The derivative
    // limit holds the gutters at distance before the sign leaves the LOD.
    let ink=textureSampleGrad(atlas,repeatTex,v.uv,54,clamp(g.dx,vec2f(-.0038),vec2f(.0038)),clamp(g.dy,vec2f(-.0038),vec2f(.0038)));
    let grain=noise(xy*vec2f(11.,98.));
    let fleck=noise(xy*161.);
    let chip=smoothstep(.714,.859,grain*.64+fleck*.36);
    albedo=mix(albedo,ink.rgb*(.842+.26*fleck),ink.a*(1.-.697*chip));
    rough=.533+.244*grain;
    ao*=.956+.05*grain;
  }
  if(id==126u){
    // Small crown discs held together in a leaded lattice. A separate
    // ray per fragment sees into the room. Parallax survives the mirror
    // camera, even as the reflection below the sill slides up the wall.
    let look=vec3f(-dot(eye,t),-dot(eye,b),max(.043,dot(eye,n)));
    let age=hash(vec2f(floor(v.uv.x),.273));
    let coarse=max(.0001,px*5.257);
    let grid=xy*5.257;
    let cell=floor(grid);
    let st=fract(grid)-.5;
    let tint=hash(cell+.354);
    let warp=noise(xy*18.);
    let r=length(st)+.023*(warp-.47);
    let pontil=1.-smoothstep(.032,.124,r);
    let broad=smoothstep(.31,.497,r);
    let edge=thinStrip(r-.484,.021,coarse);
    let solder=thinStrip(st.x,.011,coarse)+thinStrip(st.y,.011,coarse);
    let lead=saturate(edge+.638*solder*smoothstep(.45,.54,r));
    let large=1.-smoothstep(.084,.812,coarse);
    let fleck=sin(64.8*r+warp*2.+age*31.);
    let rib=thinStrip(r-.432,.012,coarse)*smoothstep(-.33,.442,st.x+.418*st.y);
    let curve=.147+.272*broad-.71*pontil+.023*fleck;
    let tilt=st*curve*large+(vec2f(tint,warp)-.5)*(.062*large);
    fine=unit(n+t*tilt.x+b*tilt.y);
    let room=throughQuarries(v.uv,look,px*1.13);
    let transmission=mix(vec3f(.86,1.07,.971),vec3f(1.089,.956,.73),tint);
    let reflection=vec3f(.033,.052,.069)*smoothstep(-.193,.54,reflect(-eye,fine).y);
    let panes=room*transmission*(.915+.346*age-.368*broad*large)+reflection+vec3f(.21,.203,.154)*rib*large;
    let away=mix(vec3f(.028,.032,.046),vec3f(.118,.083,.042),age);
    let fade=1.-smoothstep(52.,107.,d);
    albedo=mix(away,mix(panes,vec3f(.018,.023,.023),lead*large),fade);
    rough=.184+.077*age+.056*warp*large+.461*large*lead;
    ao*=.906+.082*age;
  }
  if(id==125u){
    let print=floor(v.uv.x*.5);
    let st=v.uv-vec2f(print*2.,0.);
    let broad=max(length(g.dx),length(g.dy));
    let q=abs(st-.5);
    let hem=.5-max(q.x,q.y);
    let fillet=thinStrip(hem-.049,.013,broad)+thinStrip(hem-.117,.009,broad);
    let arabesque=.574+.411*cos(73.83*max(q.x,q.y)+3.14*sin(hem*23.));
    let braid=thinStrip(hem-.084,.023,broad)*arabesque;
    let z=st-.5;
    let fold=abs(atan2(z.x,z.y+.00001));
    let r=length(q)*(1.+.134*cos(8.*fold));
    let centre=thinStrip(r-.244,.022,broad)+.78*thinStrip(r-.187,.012,broad);
    let lily=(.031+.051*abs(cos(fold*4.)));
    let rosette=thinStrip(r-.084,lily,broad);
    let lines=abs(fract((st+.047)*5.)-.5);
    let bud=thinStrip(lines.x+lines.y-.271,.066,broad*5.);
    let allover=(1.-smoothstep(.021,.128,broad))*smoothstep(.127,.151,hem)*bud*.457;
    let cut=select(centre*.9+rosette,.537*allover+thinStrip(q.x+q.y-.296,.029,broad),print==1.);
    let gold=vec3f(.994,.534,.106)*(.74+.417*noise(st*19.));
    let dye=saturate(fillet+braid+select(allover+cut,allover,print>1.));
    let weave=.741+.392*noise(133.*st);
    albedo=mix(base*1.211,gold,.891*dye)*mix(1.,weave,1.-smoothstep(.0,.027,broad));
    rough=.731-.286*dye;
  }
  if(venetianGlass&&id==101u&&v.uv.x>=239.95){
    // Oxidised lead, lightly hammered into shape. The flow down the
    // seams is fixed to sheets in the radial frame of each dome.
    let st=v.uv-vec2f(240.,0.);
    let f0=max(length(g.dx),length(g.dy));
    let individual=hash(floor(st));
    let bloom=noise(p.xz*.527+p.y*.216);
    let wear=noise(st*vec2f(3.21,1.124));
    let thumb=noise(st*vec2f(13.11,5.531));
    let casting=.491*bloom+.281*wear+.123*individual+.105*thumb;
    let fineSheet=1.-smoothstep(.086,.324,f0);
    let chalk=mix(vec3f(.041,.066,.073),vec3f(.208,.24,.229),casting);
    let lap=thinStrip(fract(st.y)-.913,.049,f0);
    let fold=thinStrip(fract(st.x)-.036,.033,f0);
    albedo=mix(albedo,chalk,.878)*mix(1.,1.-.346*lap-.272*fold,fineSheet);
    // White carbonate collects along a turned seam. Successive strips
    // came from different casts. Let a few newer repairs stand proud
    // against lead that has been matte in the rain for years.
    let run=noise(st*vec2f(8.63,.641)+.248*wear);
    let longStain=noise(st*vec2f(1.759,.459)+p.y*.116);
    let bead=noise(st*vec2f(18.73,11.27)+.317*run);
    let edge=abs(fract(st.x+.054*thumb)-.5);
    let channel=smoothstep(.266,.487,edge)*(.51+.47*run);
    let chalking=smoothstep(.566,.811,.29*bloom+.157*longStain+.274*run+.193*bead+.117*channel);
    let soot=smoothstep(.389,.716,.458*longStain+.319*wear+.223*run);
    let past=smoothstep(.53,.884,individual+.044*bead);
    let stain=vec3f(.698,.769,.796)+.124*(1.-past);
    albedo*=mix(vec3f(1.),stain,.756*soot+.166*channel);
    albedo*=.766+.264*individual+.187*run+.061*bead;
    albedo=mix(albedo,vec3f(.397,.377,.319),.33*chalking*fineSheet);
    rough=clamp(.333+.226*wear+.073*chalking-.107*past+.052*bead,.239,.824);
    let crease=(wear-.5)*.138+.079*(run-.5);
    fine=unit(mix(fine,n,.36)+t*crease+b*(thumb-.5)*.079*fineSheet);
  }
  if(venetianGlass&&id==78u&&v.uv.x>=81.75&&p.y>71.){
    // Copper sheets. Runoff follows the folds, independently from
    // the colour of the successive smelts. Fade details at distance.
    let uv=v.uv-vec2f(82.,0.);
    let seed=hash(floor(uv));
    let st=fract(uv);
    let coarse=noise(p.xz*.624+p.y*.173);
    let streak=noise(vec2f(uv.x*7.47,uv.y*.696));
    let foot=max(length(g.dx),length(g.dy));
    let detail=1.-smoothstep(.06,.387,foot);
    let oxide=.327*coarse+.334*streak+.162*seed+.177*noise(uv*4.41);
    let run=mix(vec3f(.182,.351,.238),vec3f(.068,.156,.122),smoothstep(.249,.752,oxide));
    let edge=thinStrip(st.y-.938,.063,foot)+.698*thinStrip(abs(st.x-.5)-.486,.058,foot);
    let rim=thinStrip(st.y-.068,.021,foot)*.758;
    let broken=noise(uv*19.7);
    albedo=mix(run,albedo,.347)*(.985+.21*seed)*mix(1.,1.-.132*edge+.141*rim+.227*(broken-.5),detail);
    fine=unit(mix(fine,n,.662)+t*.143*(streak-.5)*detail);
    rough=clamp(.333+.238*oxide+.151*coarse,.3,.816);
    ao*=1.-.196*min(1.,detail*edge);
  }
  if(id==84u&&p.y>65.){
    // Leaf gold around the crown reflects a hotter strip of sky.
    let ray=reflect(-eye,fine);
    let reflectance=pow(1.-max(0.,dot(eye,fine)),3.);
    let glint=pow(max(dot(ray,f.sun.xyz),.0),29.);
    let skySide=smoothstep(-.231,.39,ray.y);
    albedo=mix(albedo*.868,vec3f(.978,.52,.097),.31)*(.592+.772*skySide+.37*reflectance)
            +vec3f(1.231,1.084,.591)*(.721*glint+.147*reflectance);
    rough=.231;
  }
  // The bare, twice-fired brick has its own colour. The wall colour is
  // the wash remaining on the fired faces, not the colour of the mortar.
  // Scale the original scan to the hand-laid coursing. Broad variations
  // in washing, lime repairs and staining are tied to the street, even on
  // the smaller offsets where a wall has been lengthened or patched.
  if(venetianGlass&&(id==72u||id==98u)){
    let wallUV=vec2f(dot(t,p),dot(b,p));
    let at=wallUV*vec2f(.372,-.433)+.0792*dot(n,p);
    let ddx=dx*vec2f(.372,-.433);
    let ddy=dy*vec2f(.372,-.433);
    let raw=textureSampleGrad(atlas,repeatTex,at,52,ddx,ddy);
    let physicalBrick=textureSampleGrad(surface,repeatTex,at,44,ddx,ddy);
    let chalk=smoothstep(.057,.219,raw.g-raw.r*.178);
    let kiln=clamp(vec3f(.145,.057,.027)+1.09*raw.rgb,vec3f(.023),vec3f(.817));
    let localClay=vec3f(2.047,2.826,3.384)*raw.rgb*sqrt(clamp(base,vec3f(.041),vec3f(.638)));
    let angleSeed=vec2f(.24,.35)*dot(n,p);
    let brickRegion=wallUV*.367+angleSeed;
    let broad=noise(brickRegion);
    let streaks=noise(wallUV*vec2f(5.28,.337)+angleSeed+broad*.226);
    let chips=noise(wallUV*vec2f(4.61,5.13)+angleSeed*1.37+.138*streaks);
    let ragged=noise(wallUV*16.3+.451*chips);
    let darken=.619+.377*smoothstep(.22,.68,.684*broad+.316*streaks)+.111*ragged;
    let value=mix(localClay,kiln,.489);
    let body=mix(value,raw.rgb*vec3f(1.624,1.478,1.213),chalk*.841);
    let coated=mix(body,vec3f(.467,.388,.293)*min(vec3f(1.75),raw.rgb*vec3f(4.87,7.37,10.056)),.337*smoothstep(.538,.74,chips*.371+.461*broad+.168*ragged));
    let rawClay=unit(n+t*(physicalBrick.x*2.-1.)-b*(physicalBrick.y*2.-1.));
    let wallWeight=(1.-smoothstep(76.,253.,d))*.81+.19;
    albedo=mix(albedo,coated*darken,wallWeight);
    fine=unit(mix(fine,rawClay,wallWeight));
    rough=mix(rough,.18+.689*physicalBrick.b,wallWeight);
    ao=mix(ao,ao*physicalBrick.a,wallWeight*.536);
    let coverage=1.-smoothstep(35.,115.,d);
    if(wall&&coverage>.01){
      let rate2=vec2f(.509,-.546);
      let coordinate=wallUV*rate2+angleSeed+.062*vec2f(smoothstep(.281,.727,noise(wallUV*.546)),broad);
      let bx=dx*rate2;
      let by=dy*rate2;
      let mark=i32(textureNumLayers(atlas))-2;
      let profile=i32(textureNumLayers(surface))-4;
      var joint=textureSampleGrad(atlas,repeatTex,coordinate,mark,bx,by);
      let viewStep=vec2f(dot(eye,t),dot(eye,b))/max(.318,viewFall);
      let ht=clamp((joint.a-.819)*.097,-.025,.008)*(1.-smoothstep(5.,17.,d));
      let uv=coordinate+ht*rate2*viewStep;
      joint=textureSampleGrad(atlas,repeatTex,uv,mark,bx,by);
      let surface2=textureSampleGrad(surface,repeatTex,uv,profile,bx,by);
      let burst=.437*broad+.192*chips+.22*streaks+.151*ragged;
      let crust=coverage*smoothstep(.449,.61,burst+.091*(joint.a-.47))*.979;
      let slip=joint.rgb*vec3f(1.109,.914,.801)*(.638+.397*broad+.211*streaks);
      let edge=unit(n+(t*(surface2.x-.5)+b*(surface2.y-.5))*2.082);
      albedo=mix(albedo,slip,crust);
      fine=unit(mix(fine,edge,crust));
      rough=mix(rough,.147+.727*surface2.b,crust);
      ao*=1.-.937*crust*(1.-surface2.a);
    }
  }
  if(venetianGlass&&(trim||id==99u||id==71u||id==103u||id==115u||id==116u||id==121u||id==122u)){
    let strength=1.-smoothstep(65.,155.,d);
    let soft=1.-smoothstep(.032,.134,px);
    if(strength>.002){
      let localUV=vec2f(dot(t,p),dot(b,p));
      let off=dot(n,p)*vec2f(-.377,.157);
      let field=localUV*.483+off;
      let curl=noise(field);
      let rapid=noise(localUV*vec2f(4.82,.427)+off+.39*curl);
      let lead=noise(localUV*vec2f(27.9,1.37)+off+.13*rapid);
      let wash=.24*curl+.58*rapid+.18*lead;
      let runoff=smoothstep(.597,.831,wash);
      let UV=localUV*vec2f(.89,-.773)+off;
      let sampleStone=textureSampleGrad(atlas,repeatTex,UV,8,dx*.874,dy*.874);
      let roughStone=textureSampleGrad(surface,repeatTex,UV,8,dx*.896,dy*.896);
      let grab=clamp(dot(sampleStone.rgb,vec3f(9.87,10.26,8.39)),.116,1.774);
      let grain=textureSampleGrad(surface,repeatTex,localUV*1.524,i32(textureNumLayers(surface))-2,dx*1.524,dy*1.524);
      let dust=.758+.313*grab+.081*grain.b;
      let nearSill=smoothstep(.71,.982,n.y);
      let damage=smoothstep(.604,.933,.527*grain.r+.306*rapid+.167*curl);
      let chips=damage*soft;
      let hint=vec3f(.927,.921,.883);
      let damp=smoothstep(.571,.771,.56*curl+.223*grab+.217*noise(field*2.4))*nearSill;
      let moisture=vec3f(.43,.462,.32)*damp;
      let stained=vec3f(.789,.811,.866)+.323*curl+.059*lead;
      let rain=mix(stained,vec3f(.339,.297,.228),.697*runoff);
      let fineStone=mix(vec3f(1.),hint*dust*rain-moisture,.85);
      let factor=select(1.,.796,id==103u||id==71u);
      albedo*=mix(vec3f(1.),max(vec3f(.22),fineStone),strength*factor);
      let bleach=vec3f(.411,.383,.327);
      albedo=mix(albedo,bleach,chips*(.089+.12*nearSill)*strength);
      let micro=t*(roughStone.x*2.-1.)-b*(roughStone.y*2.-1.);
      fine=unit(fine+micro*strength*(.382+.339*damage));
      ao*=1.-strength*(.109*runoff+.137*chips);
      rough=clamp(rough+strength*(.055+.075*rapid-.187*damp),.23,.949);
      if(id==116u&&p.y<4.1){
        // Soft mineral deposits and isolated damp pits in brick vaults.
        // Calculate broad weather across the joints in world space.
        let arc=p.xz+p.y*vec2f(.411,.683);
        let porous=noise(arc*vec2f(2.147,1.193));
        let lime=noise(arc*vec2f(5.45,8.31)+.391*porous);
        let rust=noise(arc*vec2f(25.3,21.17)+.612*lime);
        let crust=smoothstep(.539,.839,.38*porous+.326*lime+.174*rust+.12*lead);
        let damp=smoothstep(.364,.771,.711*porous+.164*rust+.125*(1.-lead));
        let k=strength*(1.-smoothstep(2.8,4.1,p.y));
        albedo*=mix(vec3f(1.),vec3f(.827,.883,.91)*(.786+.387*porous+.27*lime)-.411*damp,k);
        albedo=mix(albedo,vec3f(.471,.412,.349),.396*k*crust);
        rough=mix(rough,.342+.239*rust,k*damp);
        ao*=1.-k*(.131*damp+.159*crust);
      }
    }
  }
  if(venetianGlass&&id==86u&&v.uv.x>=295.){
    // Pale casts over water, broken white calcite in the sunlight.
    // Faint veins, salt marks at the wet line and a low green reflex.
    let u=p.xy*.922+p.z*vec2f(.467,.186);
    let strata=noise(u*.681);
    let chalk=noise(4.731*u+.513*strata);
    let grit=noise(u*18.41+.62*chalk);
    let vein=1.-smoothstep(.003,.023,abs(strata-.465+.031*chalk+.017*grit));
    let wet=1.-smoothstep(.039,.389,p.y-.217*grit);
    let splash=1.-smoothstep(.275,1.16,p.y-.213*chalk);
    let shine=pow(1.-max(0.,dot(eye,n)),3.);
    let cold=vec3f(.661,.728,.738);
    let warm=vec3f(.944,.908,.823);
    let dust=mix(cold,warm,.393+.36*strata+.161*chalk);
    let strata2=noise(u*.351+strata*.224);
    let speckle=noise(p.xz*.972+p.y*.216);
    let runoff=noise(1.97*p.xz+vec2f(.12,.09)*p.y+speckle*.271);
    let fines=smoothstep(.43,.776,.371*strata2+.446*runoff+.183*chalk);
    let mineral=.739+.152*strata2+.091*grit-.117*vein-.121*fines;
    let foot=mix(.44,1.,smoothstep(.25,7.534,p.y));
    let stock=mix(dust,albedo,.306)*mineral*foot*(.593+.427*smoothstep(-.47,.57,n.y));
    albedo=stock*mix(vec3f(1.),vec3f(.342,.397,.275),.38*splash+.43*wet);
    albedo+=vec3f(.106,.094,.073)*shine+.11*(1.-smoothstep(.2,2.97,p.y))*vec3f(.214,.578,.474);
    fine=unit(mix(n,fine,.089)+.032*(grit-.5)*b+.016*(chalk-.5)*t);
    ao=ao*mix(.548,1.,ao)*(1.-.18*fines)*(1.-.243*(1.-smoothstep(.23,1.49,p.y)));
    rough=.547+.102*grit-.286*wet;
  }
  if(id==81u){ao*=.879;rough=.899;}
  if(id==123u){
    let u=abs(v.uv.x);
    let q=v.uv.y;
    let footprint=max(length(g.dx),length(g.dy));
    let rib=thinStrip(u,.034*(1.-q*.827),footprint);
    let secondary=thinStrip(fract((q-u*.105-u*u*.047)*8.04+.5)-.5,.023,footprint*8.);
    let mottled=noise(xy*31.43)*.66+noise(xy*8.741)*.34;
    let tip=smoothstep(.629,1.,q+u*.161);
    let edge=1.-smoothstep(.032,.186,footprint);
    let vein=(rib+.49*secondary*max(.0,1.-u))*edge;
    let bloom=smoothstep(.606,.969,mottled+tip*.166)*.21;
    albedo*=vec3f(.796+.356*mottled)*mix(vec3f(1.),vec3f(1.59,1.01,.52),bloom);
    albedo=mix(albedo,albedo*vec3f(1.66,1.279,.738)+vec3f(.038,.044,.016),vein*.93);
    fine=unit(fine+t*(mottled-.5)*.291+b*vein*.25);
    rough=.515+.123*mottled;
    ao*=.903+.087*q;
  }
  if(venetianGlass&&id==75u){
    // Cycles (Luce G): lagoon timber weathers silver-grey-brown, albedo ~(.20,.16,.12), rough .8,
    // not lacquer red. Keep the grain contrast; a wet band runs 0.3-0.5 m above the water.
    let l=dot(albedo,vec3f(.2126,.7152,.0722));
    let silver=vec3f(1.18,.95,.74)*clamp(l*2.1,.07,.26);
    albedo=mix(albedo,silver,.72);
    let wetBand=1.-smoothstep(.3,.55,p.y);
    albedo*=mix(1.,.55,wetBand*step(-.5,p.y));
    rough=mix(max(rough,.8),.45,wetBand);
  }
  return Coating(clamp(albedo,vec3f(.001),vec3f(1.27)),clamp(rough,.114,.96),ao,n,fine,b,t,vec4f(0.));
}
