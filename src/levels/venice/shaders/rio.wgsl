
@group(1) @binding(0) var rioPage:texture_2d_array<f32>;
@group(1) @binding(1) var rioFilter:sampler;
struct RioPose { lean:vec4f, gaze:vec4f, facing:vec4f }
struct RioActor { feet:vec4f, neck:vec4f, poses:array<RioPose,2> }
struct RioPile { stock:vec4f, turn:vec4f, prior:vec4f }
struct RioRemnant { x:vec4f,y:vec4f,z:vec4f,px:vec4f,py:vec4f,pz:vec4f }
struct RioStage { market:array<RioActor,rioPeople>, piles:array<RioPile,rioMaxPiles>, ties:array<vec4f,rioMaxPiles>, linen:array<vec4f,8>, hull:array<RioRemnant,rioMaxPieces> }
@group(1) @binding(2) var<uniform> rioStage:RioStage;
struct RioPoint{
  @builtin(position) h:vec4f,
  @location(0) prior:vec4f,
  @location(1) p:vec3f,
  @location(2) n:vec3f,
  @location(3) uv:vec2f,
  @location(4) @interpolate(flat) bits:u32,
  @location(5) metres:vec2f,
  @location(6) @interpolate(flat) tile:u32,
}
struct RioFilm{
  @location(0) color:vec4f,
  @location(1) motion:vec4f,
  @location(2) material:vec2u,
  @location(3) interfaceBits:vec2u,
}
fn rioAxis(p:vec3f)->vec3f{
  return vec3f(dot(rioAcross,p.xy),p.z,dot(vec2f(rioAcross.y,-rioAcross.x),p.xy));
}
fn rioGesture(p:vec3f,index:u32,frameIndex:u32)->vec3f{
  let feet=rioStage.market[index].feet;
  let neck=rioStage.market[index].neck;
  let pose=rioStage.market[index].poses[frameIndex];
  let h=(p.z-feet.z)*feet.w;
  let shoulders=smoothstep(.461,1.41,h);
  let head=smoothstep(1.357,1.529,h);
  let breast=smoothstep(1.028,1.372,h)*(1.-smoothstep(1.429,1.634,h));
  let k=p-neck.xyz;
  let a=pose.gaze.xy;
  let yaw=vec2f(a.x*k.x-a.y*k.y,a.x*k.y+a.y*k.x);
  let view=pose.facing.xy;
  let along=dot(view,yaw);
  let tilted=vec3f(yaw+view*((pose.gaze.z-1.)*along-pose.gaze.w*k.z),pose.gaze.z*k.z+pose.gaze.w*along);
  let radius=p.xy-feet.xy;
  let turn=pose.lean.w*vec2f(-radius.y,radius.x);
  let shift=pose.lean.xyz*vec3f(smoothstep(.06,1.536,h),smoothstep(.06,1.536,h),shoulders);
  return (tilted-k)*head+shift+vec3f(turn*shoulders+radius*(breast*pose.facing.z),0.);
}
// Side wind gathers the sail on the struck side and flexes the loose
// pole about its foot. Both frames use their own fold phase and impulse.
fn rioCloth(p:vec3f,id:u32,frameIndex:u32,t:f32)->vec3f{
  let r=rioStage.linen[frameIndex*4u+select(0u,2u,id>=194u)+(id&1u)];
  if(id<194u){
    if(r.x==0.){return p;}
    let foot=max(0.,p.z-1.141);
    let second=id==193u;
    let base=select(vec2f(8.913,-2.036),vec2f(9.602,-1.87),second);
    let axis=select(vec2f(-.992,-.126),vec2f(.853,-.522),second);
    let k=dot(p.xy-base,axis);
    let shift=r.x*foot+(r.y-1.)*k+r.z;
    let height=max(.12*foot,r.y*foot-r.x*k);
    return vec3f(p.xy+shift*axis,1.141+height);
  }
  let campo=(id&1u)!=0;
  let root=select(vec2f(8.906,.274),vec2f(-6.47,34.827),campo);
  let across=select(vec2f(.99811561,.06136143),vec2f(.991819,-.127651),campo);
  let span=select(2.773,2.0685,campo);
  let u=dot(p.xy-root,across)/span;
  let d=dot(p.xy-root,vec2f(across.y,-across.x))/select(3.081,2.33,campo);
  let left=smoothstep(-.22,1.,-u)*r.x;
  let right=smoothstep(-.22,1.,u)*r.y;
  let weight=left+right;
  let shaft=saturate((p.z-1.141)/select(2.43,2.126,campo));
  let wind=(left-right)*shaft*span*(.247+.325*saturate(d*1.47));
  var tip=vec3f(across*wind,-.23*weight*saturate(d)*shaft);
  if(id<196u){
    let w=sin(p.z*3.337+t*2.12+p.y*1.681)*sin(1.819*p.x+t*.677);
    let fold=weight*sin(33.*u+6.*d+17.*r.z)*sin(3.141593*saturate(d));
    tip.y+=.012*w;
    tip.z+=.014*w+.156*fold;
  }
  return p+tip;
}
fn rioMove(p:vec3f,id:u32,t:f32,frameIndex:u32)->vec3f{
  if(!rioGrand&&id>=192u&&id<198u){return rioAnchor+rioAxis(rioCloth(p,id,frameIndex,t));}
  var delta=vec3f(0.);
  var boat=id;
  if(id>=rioFirstActor&&id<rioFirstActor+rioPeople){
    let index=id-rioFirstActor;
    delta=rioGesture(p,index,frameIndex);
    boat=u32(rioStage.market[index].poses[frameIndex].facing.w);
  }
  if(boat>0u&&boat<=rioBoatCount){
    let phase=t*1.813+f32(boat)*2.456;
    let hub=rioHubs[boat-1u];
    delta+=vec3f(.021*sin(.718*phase),.031*sin(.781*phase+.44),
      .018*sin(phase)+.011*sin(phase*1.788)+.019*(p.x-hub)*sin(phase*.812));
  }
  if((!rioGrand&&id==14u)||id==15u){
    let w=sin(p.z*3.337+t*2.12+p.y*1.681)*sin(1.819*p.x+t*.677);
    delta.y=.012*w;
    delta.z=.014*w;
  }
  return rioAnchor+rioAxis(p+delta);
}
// Rotate around the footing in the direction of the transmitted
// impulse. The same point and normal go to eye, mirror and velocity.
fn rioLean(v:vec3f,dir:vec2f,turn:vec4f)->vec3f{
  let along=dot(v.xz,dir);
  let drift=dir*((turn.x-1.)*along+turn.y*v.y);
  return vec3f(v.x+drift.x,turn.x*v.y-turn.y*along,v.z+drift.y);
}
fn rioFall(v:vec3f,stock:vec4f,turn:vec4f)->vec3f{
  let base=vec3f(stock.x,.031,stock.y);
  let shift=vec3f(stock.z*turn.z,turn.w,stock.w*turn.z);
  return base+rioLean(v-base,stock.zw,turn)+shift;
}
// Keep one end at the stem moving with the hull. Under load the
// knot travels with the post, slips off the deeply leaning wood
// and pulls the loose end down to the surface on the same tide.
fn castOff(q:vec3f,at:vec4f,turn:vec4f,knot:vec4f,t:f32)->vec3f{
  let p=rioMove(q,u32(knot.w),t,0u);
  let v=rioMove(q,0u,t,0u);
  let u=saturate(length(v.xz-knot.xy)/max(.061,knot.z));
  let start=mix(p,v,u);
  if(dot(at.zw,at.zw)<.5){return start;}
  let along=at.xy-knot.xy;
  let loose=1.-smoothstep(.327,.824,turn.x);
  let lift=loose*(1.-loose);
  let tug=turn.y*(1.-loose);
  let slack=vec2f(-at.w,at.z)*.309*lift;
  let drift=at.zw*(.368*tug+turn.z*.185)+slack-.471*loose*along;
  let drop=(.981-.045*turn.y)*(1.-.814*lift);
  let dip=.062*(1.-u)*turn.y+.22*turn.y*(1.-loose)+drop*loose+turn.w*.298;
  return start+vec3f(drift.x,-dip,drift.y)*u;
}
fn panelPoint(q:vec4f,x:vec4f,y:vec4f,z:vec4f)->vec3f{
  return vec3f(dot(x,q),dot(y,q),dot(z,q));
}
@vertex fn rioVertex(@location(0) v:vec4i,@location(1) uv:vec2f,@location(2) n:vec4f,@location(3) m:vec2i)->RioPoint{
  let q=vec3f(v.xyz)/vec3f(512.,rioUpriver.x,512.)+vec3f(rioLateral,rioUpriver.y,0.);
  let bits=u32(v.w)&65535u;let id=bits>>7u;
  if(id>=rioFirstPiece&&id<rioFirstPiece+rioMaxPieces){
    let b=rioStage.hull[id-rioFirstPiece];
    let pos=vec4f(vec3f(v.xyz)/4096.,1.);
    let now=panelPoint(pos,b.x,b.y,b.z);
    let past=panelPoint(pos,b.px,b.py,b.pz);
    let normal=panelPoint(vec4f(n.xyz,0.),b.x,b.y,b.z);
    return RioPoint(f.clip*vec4f(now,1.),f.previous*vec4f(past,1.),now,normal,uv,bits,vec2f(m)/2048.,u32(round(n.w*127.)));
  }
  var p=rioMove(q,id,f.eye.w,0u);
  var prior=rioMove(q,id,f.eye.w-f.screen.w,1u);
  var norm=rioAxis(n.xyz);
  if(!rioGrand&&(id==192u||id==193u)){
    let r=rioStage.linen[id-192u];
    let axis=select(vec2f(-.992,-.126),vec2f(.853,-.522),id==193u);
    let k=dot(n.xy,axis);
    norm=rioAxis(vec3f(n.xy+axis*(r.x*n.z+(r.y-1.)*k),r.y*n.z-r.x*k));
  }
  if(id>=rioFirstTie&&id<rioFirstTie+rioMaxPiles){
    let pile=rioStage.piles[id-rioFirstTie];
    let knot=rioStage.ties[id-rioFirstTie];
    p=castOff(q,pile.stock,pile.turn,knot,f.eye.w);
    prior=castOff(q,pile.stock,pile.prior,knot,f.eye.w-f.screen.w);
  }
  if(id>=rioFirstPile&&id<rioFirstPile+rioMaxPiles){
    let pile=rioStage.piles[id-rioFirstPile];
    if(dot(pile.stock.zw,pile.stock.zw)>.5){
      prior=rioFall(prior,pile.stock,pile.prior);
      p=rioFall(p,pile.stock,pile.turn);
      norm=rioLean(norm,pile.stock.zw,pile.turn);
    }
  }
  return RioPoint(f.clip*vec4f(p,1.),f.previous*vec4f(prior,1.),p,norm,uv,bits,vec2f(m)/2048.,u32(round(n.w*127.)));
}
// Only the changing cast enters this map. A baked shadowed surface
// already contains diffuse energy from the whole hemisphere.
@group(1) @binding(5) var rioMoving:texture_depth_2d;
@group(1) @binding(6) var rioShadow:sampler_comparison;
@group(1) @binding(7) var<uniform> rioProjection:mat4x4f;
fn rioPaintShadow(p:vec3f,n:vec3f,light:f32)->f32{
  if(light<.006||distance(f.focus.xz,rioAnchor.xz)>220.){return 0.;}
  let incidence=saturate(dot(n,rioKey));
  if(incidence<.014){return 0.;}
  let k=(rioProjection*vec4f(p+n*.004,1.)).xyz;
  let fringe=max(abs(k.x),abs(k.y));
  if(fringe>=1.||k.z>=1.||k.z<=0.){return 0.;}
  let uv=ndcToUv(k.xy);
  let d=k.z-.00002;
  let px=vec2f(.357,.843)/1536.;
  let q=vec2f(px.y,-px.x);
  let core=textureSampleCompareLevel(rioMoving,rioShadow,uv,d);
  let around=textureSampleCompareLevel(rioMoving,rioShadow,uv+px,d)+textureSampleCompareLevel(rioMoving,rioShadow,uv-px,d)
      +textureSampleCompareLevel(rioMoving,rioShadow,uv+q,d)+textureSampleCompareLevel(rioMoving,rioShadow,uv-q,d);
  let coverage=1.-(.277*core+.18075*around);
  return coverage*(1.-smoothstep(.77,.999,fringe))*smoothstep(.014,.25,incidence)*(.17+.587*sqrt(light));
}
fn rioRadiance(v:RioPoint)->vec3f{
  let paper=textureSampleLevel(rioPage,rioFilter,v.uv,i32(v.bits&7u),0.).rgb;
  let energy=(exp2(paper*rioCurve.x)-1.)*rioCurve.y;
  let style=(v.bits>>3u)&15u;
  let toward=f.eye.xyz-v.p;
  let d=max(.0001,length(toward));
  let eye=toward/d;
  var n=normalize(v.n+vec3f(0.,.00001,0.));
  n=select(n,-n,dot(n,eye)<0.);
  // Match open shade and the near-neutral mineral whites of the
  // packed Cycles study before the global print curve.
  let bounced=dot(energy,vec3f(.23,.69,.08));
  let shade=1.-smoothstep(.06,.55,bounced);
  let darkness=1.-smoothstep(.002,.052,bounced);
  var c=mix(energy,vec3f(bounced)*vec3f(1.118,.973,.876),.087*shade+.198*darkness)*(.908+.193*shade);
  if(rioLow){
    // The shaded Istrian limestone catches blue skylight. Preserve
    // the directional warmth already present in the radiance pages.
    let mid=1.-smoothstep(.023,.252,bounced);
    let fill=vec3f(.0038,.0089,.0146)*shade*(1.-.78*darkness);
    c=mix(energy,vec3f(bounced)*vec3f(.936,.992,1.072),.039+.117*mid);
    c=c*vec3f(1.152,1.127,1.101)*(1.+.14*mid)+fill;
  }else if(rioCourt){
    // Sunlit lime in the open court is cooler than the warm indirect
    // light of the Ramo. Keep the measured red bounce under the arcade.
    let mid=1.-smoothstep(.029,.399,bounced);
    let blue=vec3f(.0042,.008,.012)*shade*(1.-.86*darkness);
    c=mix(energy,vec3f(bounced)*vec3f(1.048,.996,.962),.119+.113*mid);
    c=c*vec3f(1.266,1.216,1.197)*(1.+mid*.184)+blue;
  }else if(rioGrand){
    let open=smoothstep(.023,.224,bounced);
    let sheltered=1.-smoothstep(.017,.094,bounced);
    c*=mix(vec3f(.97,.858,.779),vec3f(.941,.897,.848),open);
    c+=vec3f(.015,.0093,.0054)*shade*(1.-.94*darkness);
    c*=1.-.159*sheltered;
  }
  let light=smoothstep(.044,.489,dot(c,vec3f(.23,.69,.08)));
  let layer=rioFinish(v,n,c,light,d);
  n=layer.normal;
  let cover=rioPaintShadow(v.p,n,light);
  c=layer.color*(1.-cover*vec3f(1.,.952,.861));
  c+=vec3f(.0051,.0046,.0051)*shade;
  let facing=clamp(dot(n,eye),0.,1.);
  let edge=pow(1.-facing,5.);
  let refl=reflect(-eye,n);
  let hemi=smoothstep(-.041,.834,refl.y);
  let sunGlass=pow(max(.0,dot(refl,rioKey)),168.);
  if(style==1u){
    c+=mix(vec3f(.017,.022,.02),vec3f(.137,.172,.207),hemi)*(.539+edge*2.64)+vec3f(1.,.861,.714)*sunGlass*2.18;
  }else if(style==2u){
    // The transport charts contain incident diffuse light. A burnished
    // handle reflects its surroundings, it is not a matte white patch.
    let span=v.p.xz-rioAnchor.xz;
    let sheet=rioGrand&&v.p.y>8.23&&abs(dot(rioAcross,span))<24.2&&abs(dot(vec2f(rioAcross.y,-rioAcross.x),span))<8.94;
    if(sheet){
      // The barrel is rolled lead, grey in the round, with a broad
      // lobe from the sky. Preserve unevenness along the sheet.
      let sky=skyColor(refl);
      let alloy=mix(vec3f(.39,.418,.47),clamp(sky,vec3f(.06),vec3f(1.09)),.33);
      let salt=.902+.146*noise(v.metres*3.67);
      c=c*vec3f(.536,.563,.626)+alloy*(.087+.393*hemi)*(.441+.559*light)*salt;
      c+=vec3f(.849,.769,.638)*sunGlass*.38;
    }else{
      c*=vec3f(.346,.256,.188);
      c+=vec3f(.162,.103,.054)*(.026+hemi*.27+sunGlass*5.11)*(.13+.87*light);
    }
  }else if(style==3u){
    c+=vec3f(3.91,1.057,.145);
  }else if(style==4u||style==8u){
    c*=1.148;
    c+=vec3f(.018,.016,.011)*max(0.,dot(eye,-rioKey));
  }else if(style==5u||style==6u||style==9u){
    c+=vec3f(.145,.193,.242)*(hemi*.24+.021)*edge;
    c+=vec3f(.235,.19,.138)*sunGlass*light;
  }
  // The indoor lens opens by about one stop in MapRoom. Adapt to
  // the actual eye and section of the two upper chambers, preserving
  // the exterior glare on the far side of the sill.
  if(!rioGrand&&v.p.y>5.12&&v.p.y<10.16&&v.p.x< -914.1){
    let delta=v.p.xz-vec2f(-914.927,254.785);
    let xy=vec2f(-.93041757*delta.x-.36650123*delta.y,-.36650123*delta.x+.93041757*delta.y);
    let port=xy-vec2f(8.94815,.31536);
    let m=vec2f(.994596*port.x+.103828*port.y,-.103828*port.x+.994596*port.y);
    let loft=xy-vec2f(.2116,26.8434);
    let l=vec2f(.990468*loft.x+.137742*loft.y,-.137742*loft.x+.990468*loft.y);
    let hall=1.-smoothstep(0.,.48,max(abs(m.x)-2.421,abs(m.y-5.782)-5.399));
    let workshop=1.-smoothstep(0.,.41,max(abs(l.x-4.228)-3.897,abs(l.y-5.216)-4.883));
    let indoors=max(hall,workshop)*smoothstep(5.12,5.481,v.p.y)*(1.-smoothstep(9.461,9.875,v.p.y));
    let adaptation=1.-smoothstep(3.81,17.26,d);
    let shadow=1.-smoothstep(.0,.094,bounced);
    // Occlude the blue outdoor fill at the reveals. Preserve the warm
    // bounced light that the lamp and walnut throw back onto the lime.
    let occluded=indoors*shadow;
    let interior=max(vec3f(.00059),c-vec3f(.00411,.00383,.00439)*occluded);
    c=interior*mix(vec3f(1.),vec3f(1.143,.941,.753),occluded);
    c*=1.+indoors*(.217+adaptation*.486+workshop*.227-.298*shadow);
    let r=vec2f(-.93041757*refl.x-.36650123*refl.z,-.36650123*refl.x+.93041757*refl.z);
    let fwd=vec2f(.994596*r.x+.103828*r.y,-.103828*r.x+.994596*r.y);
    let t=select(m.y,11.56-m.y,fwd.y>0.)/max(.001,abs(fwd.y));
    let spot=vec2f(m.x+t*fwd.x,v.p.y+t*refl.y-7.44);
    if(style==2u){
      let source=exp(-dot(spot*vec2f(.653,.514),spot*vec2f(.653,.514)));
      let glitter=source*(.249+.274*edge)*hall;
      c=mix(c,c*.37+vec3f(1.,.708,.319)*glitter,indoors);
    }
    if(style==12u || style==14u){
      // Broad highlights in the hand-burnished pastellone. Break up
      // the reflected openings with patches of worn lime and wax.
      let wax=noise(m*4.787)*.66+noise(m*19.43)*.34;
      let image=spot+(wax-.5)*vec2f(1.83,.986);
      let sky=exp(-dot(image*vec2f(.511,.532),image*vec2f(.511,.532)));
      let spec=sky*hall*smoothstep(.432,.938,n.y)*(.087+.417*edge)*(.186+1.38*wax);
      c+=vec3f(.852,.914,1.)*spec*(.177+.823*smoothstep(.002,.049,bounced));
    }else if(style==13u){c+=vec3f(.061,.041,.022)*edge;}
  }
  if(rioGrand&&v.p.y<7.41&&style==6u){
    // Light reflected off the canal travels up to the suspended
    // vault in broken bands. Limit it to the submerged piers and
    // curved underside. The upward-facing quay receives no wash.
    let d0=v.p.xz-rioAnchor.xz;
    let arc=vec2f(dot(rioAcross,d0),dot(vec2f(rioAcross.y,-rioAcross.x),d0));
    let vault=(1.-smoothstep(13.89,15.24,abs(arc.x)))*(1.-smoothstep(10.3,12.04,abs(arc.y)));
    let flex=arc*vec2f(.846,1.31)+v.p.y*vec2f(.321,-.266);
    let drift=f.eye.w*vec2f(.431,-.263);
    let edgelet=noise(flex*.91+drift)+noise(flex*1.14-drift*.91)-.991;
    let caustic=exp(-edgelet*edgelet*91.);
    let wrap=vault*smoothstep(-.267,.735,-n.y)*(.63+.37*smoothstep(3.,11.,abs(arc.y)));
    c+=vec3f(.0014,.0062,.0049)*wrap*caustic;
  }
  if(rioCourt&&v.p.y<8.96){
    // Get the viewer's distance to a shaded volume, separately from
    // the part of the architecture being lit. Keep the view out bright.
    let a=vec2f(-.22368036,.97466257);
    let relative=f.eye.xz-vec2f(41.72930,-41.20448);
    let point=vec2f(dot(relative,a),dot(relative,vec2f(a.y,-a.x)));
    let lane=1.-smoothstep(.66,3.51,abs(point.y-25.41));
    let passage=lane*smoothstep(4.2,11.76,point.x)*(1.-smoothstep(50.,62.,point.x));
    let shop=lane*smoothstep(6.6,14.,-point.x)*(1.-smoothstep(22.7,28.7,-point.x));
    let lowEye=1.-smoothstep(4.13,8.11,abs(f.eye.y-2.71));
    let adjust=lowEye*(passage*.667+shop*1.69)*(1.-smoothstep(9.,28.,d));
    c*=1.+adjust*(1.-smoothstep(.039,.281,bounced));
    // Moving bands of light reflected on the stone, strongest at
    // the datum and fading under the first storey.
    let rel=v.p.xz-vec2f(41.72930,-41.20448);
    let xy=vec2f(dot(rel,a),dot(rel,vec2f(a.y,-a.x)));
    let bank=(1.-smoothstep(1.72,4.51,xy.y))*(1.-smoothstep(19.66,24.,abs(xy.x)));
    let wetEdge=bank*(1.-smoothstep(.78,3.91,v.p.y))*(1.-abs(n.y));
    let knots=vec2f(xy.x*.747,v.p.y*1.54)+vec2f(xy.y*.211,-xy.x*.263);
    let phase=f.eye.w*vec2f(.432,.179);
    let filament=noise(knots+phase)+noise(knots.yx*1.329-phase)-1.;
    c+=vec3f(.017,.052,.042)*wetEdge*exp(-88.*filament*filament);
  }else if(!rioCourt&&f.sun.y>.6){
    c*=1.352;
  }
  let wet=1.-smoothstep(.03,.37,v.p.y);
  c+=vec3f(.067,.109,.138)*wet*(hemi*edge+.035);
  return aerial(c,-eye,d,.5*(v.p.y+f.eye.y));
}
// A light chart is already shaded. Keep the coating identifier
// clear, but pass the material family and octahedral face normal
// through the unused word for physical contact. No actor, leaf,
// glass pane or detached plank can inherit a scrape on the bank.
fn rioFace(v:RioPoint)->u32{
  if((v.bits>>7u)!=0u){return 0u;}
  let typeCode=(v.bits>>3u)&15u;
  let wood=typeCode==5u||typeCode==9u||typeCode==14u;
  let hard=typeCode==6u||typeCode==7u||typeCode==10u||typeCode==12u;
  if(!wood&&!hard){return 0u;}
  let eye=f.eye.xyz-v.p;
  let n=select(v.n,-v.n,dot(eye,v.n)<0.);
  let p=n.xy/max(.001,dot(abs(n),vec3f(1.)));
  let t=(1.-abs(p.yx))*select(vec2f(-1.),vec2f(1.),p>=vec2f(0.));
  let oct=vec2u(round(saturate(.5*select(t,p,n.z>=0.)+.5)*255.));
  return 0xa7500000u|(select(0u,1u,wood)<<16u)|oct.x|(oct.y<<8u);
}
@fragment fn rioEye(v:RioPoint)->RioFilm{
  let c=rioRadiance(v);
  let velocity=ndcToUv(v.prior.xy/max(.0001,v.prior.w))-v.h.xy/f.screen.xy;
  let person=(v.bits>>7u)>=rioFirstActor&&(v.bits>>7u)<rioFirstActor+rioPeople;
  let surfaceRecord=vec2u(pack4x8unorm(vec4f(sqrt(max(vec3f(0.),c*.743)),.784)),pack4x8snorm(vec4f(v.n,select(.416,.185,person))));
  return RioFilm(vec4f(c,.671),vec4f(velocity,v.prior.w,select(.0,.125,person)),surfaceRecord,vec2u(0u,rioFace(v)));
}
@fragment fn rioMirror(v:RioPoint)->@location(0) vec4f{
  let lit=rioRadiance(v);
  if((v.p.y+.022)*select(1.,-1.,f.focus.y<-.014)<0.){discard;}
  return vec4f(lit,1.);
}
