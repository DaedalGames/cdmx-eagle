// Fits the close work of the Christmas night flight into the finished
// surface programs. Day, the first London flight and the other cities ask
// for no parts and get back the very same strings.
import {lamplight,brickMask,lanternMask,displayBays,parapet} from './lamplight.js'
import {leanParts,photographicLens} from './night-parts.js'
import {christmasTide as tide} from './tide-glints.js'
import {nearLanterns,farLanterns,tableLamps,frontLamps} from './roof-lanterns.js'
import courses from './shaders/courses.wgsl?raw'
import cartway from './shaders/cartway.wgsl?raw'
import lampRow from './shaders/lamp-row.wgsl?raw'
import brickwork from './shaders/brickwork.wgsl?raw'
import renderWall from './shaders/render-wall.wgsl?raw'
import fronts from './shaders/fronts.wgsl?raw'
import lanterns from './shaders/lanterns.wgsl?raw'
import rooms from './shaders/rooms.wgsl?raw'
import streaks from './shaders/streaks.wgsl?raw'
import rainfall from './shaders/rainfall.wgsl?raw'
import shops from './shaders/shops.wgsl?raw'
import displays from './shaders/displays.wgsl?raw'
import halo from './shaders/halo.wgsl?raw'
import loftLight from './shaders/loft-light.wgsl?raw'
import farBank from './shaders/far-bank.wgsl?raw'
const roofs=[...nearLanterns,...farLanterns]
const loftSource=loftLight.replaceAll('/* LOFTS */',roofs.length).replaceAll('/* NEAR */',nearLanterns.length)
  .replace('/* LOFT */',roofs.map(q=>'vec4f('+q.slice(0,4)+')').join(','))
  .replace('/* WAYS */',roofs.map(q=>'vec2f('+q.slice(4)+')').join(','))
// A parapet lamp is held as its share of a street lantern, 59 in the red.
const acrossRiver=[...tableLamps,...frontLamps].map(([x,y,z,w])=>[x,y,z,+(w*1.51/(4*Math.PI)).toFixed(3)])
  .concat(parapet.filter((q,i)=>i%2===0||q[3]>.2).map(([x,y,z,w])=>[x,y,z,+(59*w).toFixed(3)]))
const farSource=farBank.replaceAll('/* LAMPS */',acrossRiver.length).replaceAll('/* TABLE */',tableLamps.length)
  .replace('/* LAMP */',acrossRiver.map(q=>'vec4f('+q+')').join(','))
const city='Radiance, keratin and tide',resolve='Optical history',print='Emulsion'
// Laid surfaces take relief, tone and water from the course they are laid
// in, so their old swatches are not read. 1 is a wall, 2 is paving.
const start='  // close work\n'
const shared=[
  {to:city,add:courses},
  {to:city,at:'  let mist=pecan(p*vec3f(.62,.176,.62));\n  if(id>=0){\n',
    put:'  let mist=pecan(p*vec3f(.62,.176,.62));\n  var laid=0;\n'+start+'  if(id>=0&&laid==0){\n'},
  {to:city,at:'  if(receiverSkin&&N.y> -.53){\n',put:'  if(receiverSkin&&N.y> -.53&&laid<2){\n'},
]
const parts={
  paving:[
    {to:city,add:cartway},
    // Every lamp down the street draws its own streak on the wet crowns.
    {to:city,add:lampRow.replaceAll('/* POSTS */',parapet.length)
      .replace('/* PARAPET */',parapet.map(q=>'vec4f('+q+')').join(','))},
    // A wet kerb carries the same film and reflections as its footway.
    {to:city,at:'  let paved=((materialSet&32u)!=0u&&mat.wear.w< -1.5)||landing;\n',
      put:'  let kerb=select(-1,kerbKind(m.mat),(materialSet&32u)!=0u&&dark()&&N.y>.72);\n'+
        '  let paved=((materialSet&32u)!=0u&&mat.wear.w< -1.5)||landing||kerb>0;\n'},
    {to:city,at:start,put:start+`  if(dark()&&paved&&!landing&&!channel&&!timber&&id>=0&&N.y>.72&&(dressed||kerb>0||mat.scale.w==.0)){
    // The bridge setts and the channel stones differ in the survey only
    // by the size of their swatch.
    let small=mat.period.x<1.3;
    let kind=select(select(select(1,select(2,3,small),blocks),0,dressed),kerb,kerb>0);
    let bed=wetGround(p,N,dx,dy,kind,mat.base.rgb,tyre);
    roadPolish=saturate(tyre.marks.y);
    n=bed.n;alb=bed.rgb;rough=bed.rough;
    surfaceFilm=bed.film;freeWater=bed.water;bedding=bed.joint;
    laid=2;
  }
`},
    {to:city,at:'  let late=front&&(materialSet&32u)==0u;\n',
      put:'  let late=front&&(materialSet&32u)==0u;\n  let extraRow=lampRow(p,n,v,f0,freeWater)+approachGlow(p,n,diff*select(1.,select(.8,17.,dressed||blocks),laid==2));\n'},
    {to:city,at:'  var local=factor*(',put:'  var local=extraRow+factor*('},
    // The film reflects only the sky that the street lets it see.
    {to:city,at:'  if(coatMask>.001&&(paved||articulated||roofing)){\n',
      put:'  if(laid==2){\n    // Dull stone returns little of a low sky. The water lines keep it.\n    let open=skyAlong(p,ray,rough);through=mix(.07,1.,open)*mix(.45,1.,freeWater);nearWall=mix(.717,1.,open);\n  }\n'+
        '  else if(coatMask>.001&&(paved||articulated||roofing)){\n'},
    // Worn stone stretches a lamp along the wheels. The first loop holds
    // the surveyed lamps, the second the shadowed ones in the street.
    {to:city,at:'    let spec=local*distribution(n,v,l,clamp(max(rough+g.p.w*.117,width),.142,1.),f0);\n',
      put:'    let spec=local*lampOnStone(n,v,l,clamp(max(rough+g.p.w*.117,width),.142,1.),.015625*disc/hv2,f0);\n'},
    {to:city,at:'    let spec=distribution(n,v,l,clamp(width,.147,1.),f0);\n',
      put:'    let spec=lampOnStone(n,v,l,clamp(width,.147,1.),.022*area/hv,f0);\n'},
  ],
  masonry:[
    {to:city,add:brickwork.replace('/* BRICKS */',brickMask())},
    {to:city,add:renderWall},
    {to:city,add:fronts},
    {to:city,at:start,put:start+`  if(dark()&&id>=0&&abs(N.y)<.26&&!articulated&&!districtWall&&!paved&&isBrick(m.mat)){
    let wall=wetBrick(p,N,dx,dy,mat.base.rgb);
    n=wall.n;alb=wall.rgb*shedBrick(m.mat,p);rough=wall.rough;
    bedding=.6*wall.joint;grainVariance=wall.spread;cascade=wall.damp;
    laid=1;
  }
  let coat=select(0,isRender(m.mat),dark()&&id>=0&&abs(N.y)<.26&&!articulated&&!districtWall&&!paved);
  if(coat>0){
    let wall=wetRender(p,N,dx,dy,mat.base.rgb,coat);
    n=wall.n;alb=wall.rgb;rough=wall.rough;
    bedding=.6*wall.joint;grainVariance=wall.spread;cascade=wall.damp;
    laid=1;
  }
`},
    // Plain wall on a house sheet takes the new relief. The two reads that
    // found the old one are skipped there.
    {to:city,at:`      let d=1./pitch;
      let sx=textureSampleGrad(surface,repeatTex,uv+vec2f(d.x,0.),id,du,dv).r-data.r;
      let sy=textureSampleGrad(surface,repeatTex,uv+vec2f(0.,d.y),id,du,dv).r-data.r;
      n=bump(n,dx,dy,du,dv,vec2f(-sx,sy)*.92);
`,
      put:`      var plain=.0;
      if(dark()&&abs(N.y)<.26){plain=plainWall(i32(mat.wear.z),uv*vec2f(6.,-5.),data.r,data.g,dx,dy);}
      if(plain<.995){
        let d=1./pitch;
        let sx=textureSampleGrad(surface,repeatTex,uv+vec2f(d.x,0.),id,du,dv).r-data.r;
        let sy=textureSampleGrad(surface,repeatTex,uv+vec2f(0.,d.y),id,du,dv).r-data.r;
        n=bump(n,dx,dy,du,dv,vec2f(-sx,sy)*.92);
      }
      if(plain>.005){
        let tone=textureSampleLevel(atlas,repeatTex,uv,id,log2(max(1.,f32(textureDimensions(atlas).x)/65.))).rgb*mat.scale.xyz;
        let wall=houseWall(p,N,dx,dy,tone,i32(mat.wear.z));
        alb=mix(alb,wall.rgb,plain);n=unit(mix(n,wall.n,plain));rough=mix(rough,wall.rough,plain);
        bedding=.6*wall.joint*plain;grainVariance=wall.spread*plain;cascade=wall.damp*plain;
      }
`},
  ],
  lanterns:[
    {to:city,add:loftSource},
    {to:city,at:'  if(m.measure.z== -1.3125){\n    glowing=stationJet(',
      put:'  if(m.mat==841u&&abs(N.y)<.3){glowing+=loftPane(p,max(length(dx),length(dy)));}\n  if(m.measure.z== -1.3125){\n    glowing=stationJet('},
    {to:city,at:'indoorReturn(p,N,ray,diff,spec*filmRough,rough)+streetReturn',
      put:'indoorReturn(p,N,ray,diff,spec*filmRough,rough)+loftSpill(p,n,v,diff,rough,f0)+streetReturn'},
    {to:city,add:lanterns.replace('/* LANTERNS */',lanternMask())},
    {to:city,at:'    let flux=arcPower(p,n,i,wardShadows,shadeSampler,smog);\n',
      put:'    let beam=arcPower(p,n,i,wardShadows,shadeSampler,smog);\n    let flux=beam+lanternSpill(p,n,i,u);\n'},
    {to:city,at:'    sum+=flux*((diff/PI)*saturate(dot(n,l))+spec);\n',
      put:'    sum+=flux*((diff/PI)*saturate(dot(n,l))+spec*mix(select(.55,.04,glazed),1.,saturate(beam.r/flux.r)));\n'},
    {to:city,at:start,put:start+'  glazed=dark()&&casement;\n'},
    // 257 is the clear crown glass of the street lanterns.
    {to:city,at:'  let alpha=saturate(reflected+(1.-reflected)*opacityLoss);\n',
      put:'  if(dark()&&m.mat==257u){\n    let own=lanternGlass(m.p,base,ray,emission);\n    emission=own.rgb;opacityLoss=own.a;\n  }\n'+
        '  let alpha=saturate(reflected+(1.-reflected)*opacityLoss);\n'},
  ],
  rooms:[
    {to:city,add:rooms},
    {to:city,at:'      room=behindSash(panel,m.measure.zw,m.uv,across,v,N,width);\n',
      put:'      if(dark()){room=christmasPane(panel,m.measure.zw,m.uv,across,v,N,width,max(mat.hearth.x,mat.hearth.y));}\n'+
        '      else{room=behindSash(panel,m.measure.zw,m.uv,across,v,N,width);}\n'},
    {to:city,at:'    glowing*=room.light*flame;\n',
      put:'    glowing*=room.light*flame;\n    if(dark()&&!lantern){glowing+=room.daylight;}\n'},
    {to:city,at:'    alb=select(room.daylight,alb*room.body,dark());\n',
      put:'    alb=select(room.daylight,select(room.body,alb*room.body,lantern),dark());\n'},
    {to:city,at:'  let room=behindSash(limit*metres,width*metres,vec2f(seed,2.+style),unitRight,v,n,footprintM);\n'+
        '  let roomPower=dot(room.light,vec3f(.631,.317,.052));\n',
      // One coarse read tells a lit window from a dark one, so only one of
      // the two is ever drawn.
      put:`  let own=lodger(vec2f(seed,2.+style)).mean;
  var room=.4*own;
  bayLit=textureSampleLevel(surface,repeatTex,(floor(bay)+.5)/pitch,bayLayer,4.).b;
  if(bayLit>.06){
    room=christmasRoom(limit*metres,width*metres,vec2f(seed,2.+style),unitRight,v,n,footprintM);
  }else{
    baySash=vec4f(darkSash(limit*metres,width*metres,vec2f(seed,2.+style),unitRight,v,n,footprintM),amount);
  }
  bayRoom=vec4f(mix(own,max(room,vec3f(.002)),amount),1.);
  let roomPower=dot(room,vec3f(.631,.317,.052));
`},
    {to:city,at:'  return Bay(shifted,occlusion,mix(1.,lamp*inner,amount));\n',
      put:'  return Bay(shifted,occlusion,mix((1.11+2.37*seed)*dot(own,vec3f(.631,.317,.052)),lamp*inner,amount));\n'},
    // Too far off to look in, a window still keeps the lamp of its room.
    {to:city,at:'  if(strength<.0001){return Bay(uv,1.,1.);}\n',
      put:`  if(strength<.0001){
    let kept=1.-smoothstep(.40,.95,edge);
    if(!dark()||kept<=.0){return Bay(uv,1.,1.);}
    let record=floor(uv*pitch)+vec2f(f32(id)*13.,round(dot(n,p)*.25));
    let seed=hash(record);
    let own=lodger(vec2f(seed,2.+hash(record+vec2f(19.7,31.17)))).mean;
    bayRoom=vec4f(own,kept);
    return Bay(uv,1.,mix(.78,(1.11+2.37*seed)*dot(own,vec3f(.631,.317,.052)),kept));
  }
`},
    {to:city,at:'      let paint=baySample(',put:'      bayLayer=id;\n      let paint=baySample('},
    {to:city,at:'      let gold=mix(lantern,vec3f(.914,.416,.192),remote*.731);\n',
      // A dim room is lit by the same gas as a bright one. It is not redder.
      put:'      let flame=mix(vec3f(1.,.42,.135),vec3f(1.,.50,.18),saturate(light*screened));\n'+
        '      let gold=bayHue(mix(flame,vec3f(.95,.44,.165),remote*.731));\n'+
        '      if(dark()){alb=mix(alb,baySash.rgb,g*baySash.a*(1.-smoothstep(.02,.2,data.b)));}\n'},
  ],
  shops:[
    {to:city,add:shops},
    {to:city,add:displays.replace('/* BAYS */',displayBays())},
    // The row of jets behind the glass lights the side of the goods that
    // faces away from the one shadowed lamp, so it goes in before that test.
    {to:city,at:'    if(dot(n,u)<=.0){continue;}\n',
      put:'    sum+=displayLight(p,n,v,diff,rough,f0,i,u);\n    if(dot(n,u)<=.0){continue;}\n'},
    {to:city,at:start,put:start+`  if(dark()&&abs(N.y)<.2&&isShopWall(m.mat)){
    let wall=shopWall(p,N,v,dx,dy,mat.base.rgb);
    n=wall.n;alb=wall.rgb;rough=wall.rough;
    laid=1;
  }
`},
  ],
  streaks:[
    {to:resolve,add:streaks},
    {to:resolve,at:'  if(key>-.125||d>77.){return vec3f(0.);}\n',
      put:'  if(key>-.125||d>select(77.,106.,f.hearth.x>.5&&f.bank.w>.0)){return vec3f(0.);}\n'},
    {to:resolve,at:'  if(!upright&&f.bank.w>.0&&d<68.){\n    street=streetReturn(p,v,n,r,d,wet,broadY,receiver);\n',
      put:'  if(!upright&&f.bank.w>.0&&d<select(68.,106.,f.hearth.x>.5)){\n'+
        '    if(f.hearth.x>.5){street=wetStreak(p,v,n,r,d,wet,broadY,receiver);}\n'+
        '    else{street=streetReturn(p,v,n,r,d,wet,broadY,receiver);}\n'},
    // A reflected ray that passes behind a wing or a walker goes on to the
    // wall beyond. It used to stop there and tore the picture in the glass.
    {to:resolve,at:'    if(h.w>hit){\n',put:'    let passed=f.hearth.x>.5&&h.w-hit>.6+.42*t;\n    if(h.w>hit&&!passed){\n'},
    {to:resolve,at:'        if(gap>.0){t1=mid;q=st;excess=gap;}else{t0=mid;}\n',
      put:'        if(gap>.0&&!(f.hearth.x>.5&&gap>.6+.42*mid)){t1=mid;q=st;excess=gap;}else{t0=mid;}\n'},
    {to:resolve,at:'      if(confidence<.002||textureLoad(source,vec2i(q*f.screen.xy),0).a<-.5){break;}\n',
      put:'      if(f.hearth.x>.5&&excess>.21+.088*t1){before=t;t=t*1.402+.094;continue;}\n'+
        '      if(confidence<.002||textureLoad(source,vec2i(q*f.screen.xy),0).a<-.5){break;}\n'},
  ],
  rain:[
    {to:city,add:rainfall.replace('/* LANTERNS */',lanternMask())},
    {to:city,at:'  let delta=p-f.eye.xyz;\n  let radius=length(delta);\n  var gain=smoothstep(select(1.86,8.1,outer),',
      put:'  var crowd=1.;\n  if(!shortShutter&&outer&&!impact&&dark()){let moved=lampRain(p,speed);p=moved.xyz;crowd=moved.w;}\n'+
        '  let delta=p-f.eye.xyz;\n  let radius=length(delta);\n  var gain=crowd*smoothstep(select(1.86,8.1,outer),'},
    {to:city,at:'  let track=.976+min(10.7*f.screen.y/1080.,.5*lengthPx);\n',
      put:'  let falling=dark()&&kind==0.;\n'+
        '  let track=select(.976+min(10.7*f.screen.y/1080.,.5*lengthPx),dropStreak(size,lengthPx),falling);\n'},
    {to:city,at:'  let power=mix(.43,1.,size*size)*mix(1.,1.39,outer);\n',
      put:'  let power=select(mix(.43,1.,size*size),dropWeight(size),falling)*mix(1.,1.39,outer);\n'},
    {to:city,at:'  let lamps=dropLamp(p,d)+arc/(1.+arc*.923);\n',
      put:'  var lamps=dropLamp(p,d);\n'+
        '  if(dark()&&!steamer){lamps=brightDrop(lamps,arc);}else{lamps+=arc/(1.+arc*.923);}\n'},
    // The shared drop is lit by a sky three times as bright as the one in
    // the picture, so rain showed as pale dashes against a black wall.
    {to:city,at:'  let diffuse=dusk(vec3f(.207,.271,.364),vec3f(.048,.071,.113));\n',
      put:'  let diffuse=dusk(vec3f(.207,.271,.364),vec3f(.048,.071,.113)*select(1.,.31,dark()&&!spray));\n'},
  ],
  // The shorter gravity waves catch a lamp over several crests. Preserve
  // the dark troughs and let the projected footprint broaden highlights
  // progressively towards the far pier. Keep the dock in the wind shadow.
  river:[
    {to:city,add:farSource},
    {to:city,at:'  if(tidal>.0){c+=tidal*(1.+1.7*overWharves()*hour())*tideLight(p,n,-ray,rough,moment*facing.w,wind);}\n',
      put:'  if(tidal>.0){c+=tidal*(1.+1.7*overWharves()*hour())*tideLight(p,n,-ray,rough,moment*facing.w,wind);}\n'+
        '  if(dark()&&!held){c+=farBank(p,n,-ray,rough,moment*facing.w,wind)*(1.-smoothstep(.16,.93,airContent));}\n'},
    {to:city,add:`fn overQuay(q:vec3f)->bool{
  return q.x>${tide.quay[0]}.&&q.x<${tide.quay[1]}.&&q.z> ${tide.quay[2]}.&&q.z< ${tide.quay[3]}.&&q.y<${tide.quay[4]}.;
}`},
    {to:city,at:'    let local=select(1.,1.-water,water>.0&&(g.tile.w<-.5||carriedLight(index)));\n',
      put:'    let local=select(1.,1.-water,water>.0&&(g.tile.w<-.5||carriedLight(index)||(dark()&&overQuay(g.p.xyz))));\n'},
    {to:city,at:'    let g=gas[index];\n    let incidence=max(.028,dot(h,l));\n',
      put:`    let g=gas[index];\n    if(!ship&&g.tile.w> -.5&&(p.x<${tide.water[0]}.||p.x>${tide.water[1]}.||p.z>${tide.water[2]}.)){continue;}\n    let incidence=max(.028,dot(h,l));\n`},
    {to:city,at:'const detailedTide=false;',put:'const detailedTide=true;'},
    // A lamp on the far bank used to end at 127 m, short of mid river.
    // Its surveyed shadow map still decides the first 126 m of the way.
    // The source solid angle, luminous power and wind set the streak.
    {to:city,at:'    let range=select(127.,59.,ship);\n',put:`    let range=select(${tide.range}.,59.,ship);\n`},
    {to:city,at:'    if(bisect.y<=.0||limit>=square(.72*bisect.y)){continue;}\n',
      put:`    if(bisect.y<=.0||limit>=square(${tide.steep}*bisect.y)){continue;}\n`},
    {to:city,at:'    let footprint=1.-smoothstep(.226,.5184,limit/square(bisect.y));\n',
      put:`    let footprint=1.-smoothstep(.51,1.,limit/square(${tide.steep}*bisect.y));\n`},
    {to:city,at:'      let extent=select(d,min(d,.962*sqrt(g.energy.w)),ship);\n',
      put:'      let extent=select(min(d,126.),min(d,.962*sqrt(g.energy.w)),ship);\n'},
    {to:city,at:'    let highlight=spec*light*beam/(d2+square(g.p.w));\n',
      put:'    let mantle=select(.341,.849,ship);\n'+
          '    let highlight=spec*light*beam*mantle/(d2+square(g.p.w));\n'},
  ],
  halo:[
    {to:print,add:halo},
    {to:print,at:'fn lensFlux(p:vec2f,c:vec3f)->vec3f{',
     put:'fn lensFlux(p:vec2f,c:vec3f)->vec3f{\n  if(f.hearth.x>.5){return scatteredPlate(p,c);}'},
  ],
}
// The same parts for a slower machine: &lean= names them. Each line trades
// one thing the eye is slow to miss, and only the numbers change.
const cheaper={
  paving:[
    // The sky in a wet stone: three looks along the street, not five.
    {to:city,at:'  if(open>.01){open=min(open,min(headroom(o+37.*r),min(headroom(o+79.*r),headroom(o+165.*r))));}\n',
      put:'  if(open>.01){open=min(open,headroom(o+57.*r));}\n'},
    // Grit in the film within two metres, not five.
    {to:city,at:'  if(close>.02){grit=',put:'  if(close>.55){grit='},
    // The lamps on the bridge draw no streaks on its approach.
    {to:city,at:'    }else if(p.z> -92.&&p.x>240.){\n',put:'    }else if(p.z>1e9){\n'},
  ],
  masonry:[
    // Brick on a painted front starts at half the distance.
    {to:city,at:'  let near=1.-smoothstep(.034,.07,max(length(dx),length(dy)));\n',
      put:'  let near=1.-smoothstep(.017,.035,max(length(dx),length(dy)));\n'},
  ],
  // No table, chairs, plants, people or trees. The lamp, walls and drapes stay.
  rooms:[
    {to:city,at:'  let near=span<.05;\n',put:'  let near=false;\n'},
    {to:city,at:'  if(d>.66){\n',put:'  if(d>9.){\n'},
    {to:city,at:'  if(c>.60&&c<.86){\n',put:'  if(c>9.){\n'},
  ],
  // The goods keep their shadowed lamp and lose the row of jets by the glass.
  shops:[
    {to:city,at:'    sum+=displayLight(p,n,v,diff,rough,f0,i,u);\n',put:''},
  ],
  // Reflections in the street stop at 77 m and take half the samples.
  streaks:[
    {to:resolve,at:'  let most=mix(4.,9.,still);\n',put:'  let most=mix(2.,4.,still);\n'},
    {to:resolve,at:'d>select(77.,106.,f.hearth.x>.5&&f.bank.w>.0)',put:'d>77.'},
    {to:resolve,at:'d<select(68.,106.,f.hearth.x>.5)',put:'d<68.'},
    {to:resolve,at:'*(1.-smoothstep(68.,106.,d));\n',put:'*(1.-smoothstep(46.,68.,d));\n'},
  ],
  // The drops do not gather round the lamps, and the heavy ones are shorter.
  rain:[
    {to:city,at:'const shortShutter=false;',put:'const shortShutter=true;'},
  ],
  // The table of lamps for each patch of water is shorter: tide-glints.js.
  river:[],
}
function fit(code,{add,at,put}){
  if(add)return code+'\n'+add
  if(code.split(at).length!==2)throw Error('Close work has lost its place: '+at.trim().slice(0,70))
  return code.replace(at,()=>put)
}
export function closeWork(programs,wanted=lamplight(),lean=leanParts()){
  if(!wanted.length)return programs
  const active=photographicLens(wanted,lean)?wanted:wanted.filter(name=>name!=='halo')
  const jobs=shared.concat(...active.map(name=>parts[name]),...wanted.filter(name=>lean.includes(name)).map(name=>cheaper[name]||[]))
  return programs.map(([name,code])=>[name,jobs.filter(job=>job.to===name).reduce(fit,code)])
}
