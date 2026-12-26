// Light transport from the burners of Upper Thames Street. The aperture
// and depth fields are attached to each lamp in world space. A change of
// direction reveals another highlight on the same stone, pane or wing.
fn streetCluster(p:vec3f)->u32{
  let c=vec3u(clamp(.25*courtSTH(p),vec3f(.0),vec3f(127.,15.,7.)));
  return 1152u+c.x+128u*(c.y+16u*c.z);
}
fn streetJet(i:u32,row:Matter)->u32{
  var slot=row.base;
  if(i>=4u){slot=row.hearth;}
  if(i>=8u){slot=row.day;}
  return u32(slot[i&3u]);
}
fn emitterSeal(i:u32,q:vec3f,d:f32,nl:f32)->f32{
  let t=q.xz/max(.00003,dot(abs(q),vec3f(1.)));
  let uv=.5+.5*select(t,(1.-abs(t.yx))*select(vec2f(-1.),vec2f(1.),t>=vec2f(.0)),q.y<.0);
  let size=vec2f(textureDimensions(lampDepth));
  let origin=vec2f(.0,size.y-1840.);
  let corner=origin+vec2f(f32(i%24u),f32(i/24u))*240.;
  let pixel=clamp(uv*240.,vec2f(.504),vec2f(239.496));
  let tests=textureGather(0,lampDepth,envFilter,(corner+pixel)/size);
  let clip=d-.021-.0068*d;
  let blur=.025+.018*d/max(.237,nl);
  let a=smoothstep(vec4f(clip-blur),vec4f(clip),tests);
  let xy=fract(pixel-.5);
  let far=mix(mix(a.w,a.z,xy.x),mix(a.x,a.y,xy.x),xy.y);
  if(far<.001){return .0;}
  let plate=origin+vec2f(f32(streetIris.x),960.)+vec2f(f32(i%streetIris.y),f32(i/streetIris.y))*64.;
  let lit=textureSampleLevel(lampDepth,envFilter,(plate+clamp(64.*uv,vec2f(.51),vec2f(63.49)))/size,.0).x;
  return far*mix(1.,lit,smoothstep(.091,.312,d));
}
fn liveBurner(id:u32)->f32{
  if(arcBurner(id)){return 1.+.0047*sin(f.eye.w*33.41);}
  let k=f32(id);
  return 1.+.018*sin(7.43*f.eye.w+k)+.023*sin(f.eye.w*(3.67+.57*fract(k*.182))+k*32.41);
}
struct GroundLight{
  n:vec3f,body:vec3f,rough:f32,metal:f32,coat:f32,spread:f32,
}
fn slateFlux(n:vec3f,v:vec3f,l:vec3f,rough:f32,projected:f32,F:vec3f)->vec3f{
  let nv=max(.014,dot(n,v));let nl=saturate(dot(n,l));
  let h=unit(l+v);
  let nh=saturate(dot(n,h));let hv=saturate(dot(h,v));
  let a=square(rough);
  let alpha2=max(.000041,a*a+.0641*projected/max(.017,hv*hv));
  let fresnel=mix(F,vec3f(1.),pow5(1.-hv));
  let den=1.+nh*nh*(alpha2-1.);
  let dist=alpha2/(PI*max(1e-9,den*den));
  let mask=.5/(nl*sqrt(nv*nv*(1.-alpha2)+alpha2)+nv*sqrt(nl*nl*(1.-alpha2)+alpha2)+1.e-7);
  return min(vec3f(234.),fresnel*(nl*mask*dist));
}
fn streetSource(p:vec3f,v:vec3f,s:GroundLight,colour:vec3f,F:vec3f,road:bool)->vec3f{
  let row=matter[streetCluster(p)];
  let n=s.n;
  var rgb=vec3f(.0);
  for(var j=0u;j<12u;j++){
    let i=streetJet(j,row);
    let source=matter[1024u+i].base;
    let u=source.xyz-p;
    let dd=dot(u,u);
    let nl=dot(n,u);
    if(nl<=.0||dd>1444.){continue;}
    let d=sqrt(max(.00004,dd));
    let cosine=nl/d;
    let clear=emitterSeal(i,-u,d,cosine);
    if(clear<.001){continue;}
    let disk=source.w*source.w;
    let radiance=matter[1024u+i].hearth.rgb;
    let L=radiance*(clear*liveBurner(i)/(dd+disk));
    let l=u/d;
    let angle=disk/(dd+disk);
    var spec=slateFlux(n,v,l,s.rough,angle,F);
    if(s.coat>.012){
      let coat=slateFlux(n,v,l,s.spread,angle,vec3f(.0217));
      spec+=s.coat*coat;
    }
    let reach=1.-smoothstep(844.,1444.,dd);
    rgb+=L*((cosine/PI)*colour+spec)*reach;
  }
  return rgb;
}
// Interreflection from the reconstructed street and moving sources. A
// pass under the hanging opal sends a small blue edge down the vanes.
fn litQuill(p:vec3f,v:vec3f,q:Quill,facet:vec3f,ao:f32)->vec3f{
  let row=matter[streetCluster(p)];
  let full=winterCell(p,false);
  let bounce=winterCell(p,true);
  let diffuse=bounce.rgb*(q.pigment*1.29+.053);
  var c=diffuse+.684*full.a*vintryKey*quillLight(vintrySun,v,q);
  // The wet tops of the barbs see a strip of open sky, even while
  // the off-side wing is over a dark parapet. The reflected angle
  // changes sign as each primary rolls.
  let grazing=1.-saturate(dot(v,facet));
  let side=.138+.862*smoothstep(-.137,.424,reflect(-v,facet).y);
  let edge=pow5(grazing)*(.124+.876*ao)*(.68+.32*q.coat);
  let facing=saturate(facet.y);
  let cloud=side*(.17+.83*bounce.a);
  c+=vec3f(.0215,.0262,.0330)*cloud*edge;
  let polish=slateFlux(facet,v,vintrySun,.371,vintryCone,vec3f(.0273));
  let open=mix(.217,1.,full.a)*(.33+.67*ao);
  c+=vintryKey*open*(polish*.40+.0134*facing);
  for(var j=0u;j<9u;j++){
    let i=streetJet(j,row);
    let source=matter[1024u+i].base;
    let u=source.xyz-p;
    let d=sqrt(max(.003,dot(u,u)));
    let l=u/d;
    let clear=emitterSeal(i,-u,d,.938);
    if(clear<.001){continue;}
    let radiance=matter[1024u+i].hearth.rgb;
    let L=radiance*(liveBurner(i)*clear/(d*d+source.w*source.w));
    let crest=slateFlux(facet,v,l,.267,square(source.w/d),vec3f(.023));
    let bounceBack=quillLight(l,v,q);
    let arc=i==52u;
    let key=select(1.,1.97,arc);
    let thread=edge*litSide(dot(facet,l))*square(saturate(-dot(v,l)))*key;
    var forward=vec3f(.31)*thread+crest*(.206+.554*ao)*select(.711,1.81,arc);
    if(arc){
      // The individual barbs have a wider distribution than the
      // whole vane. A cooled, wet shoulder sees the arc across them.
      let tipped=unit(mix(q.ng,q.n,.262));
      let coat=slateFlux(tipped,v,l,.41,.00791,vec3f(.036));
      let sweep=pow(saturate(-dot(l,v)),7.)*saturate(.37+.93*tipped.y);
      forward+=vec3f(.574,.827,1.129)*(.671*q.coat*coat+sweep*(.036+.171*edge))*(.19+.81*ao);
    }
    c+=L*(select(.181,.913,arc)*bounceBack+forward);
  }
  // In the study the back is a dark warm brown with amber along the coverts. A cold print here had made it a blue cut-out.
  let field=gasfall(p,streetFallMap,envFilter);
  let edges=quillLimit(gasColour*(2.4*field.gas/(1.+field.gas*field.ward*8.)))*(q.fringe*(1.5*(.4+.6*litSide(-q.ng.y)))+.18*q.web);
  return quillLimit(c*vec3f(.29,.258,.235)+edges);
}
// Apply exactly the course pitch, crossfall, colour and wet width of
// the Cycles setts. The moving ripples live in the water above them.
fn streetBed(p:vec3f,N:vec3f,dx:vec3f,dy:vec3f)->GroundLight{
  let axis=normalize(vec2f(1.,.202));
  let rail=mat2x2f(axis,vec2f(-axis.y,axis.x));
  let scale=1./9.6;
  let at=(p.xz-vec2f(233.,-113.2))*rail;
  let a=at*scale+vec2f(.0,.5);
  let du=(dx.xz*rail)*scale;
  let dv=(dy.xz*rail)*scale;
  let dim=i32(textureNumLayers(surface));
  let cut=textureSampleGrad(surface,repeatTex,a,dim-2,du,dv);
  let slope=rail*((cut.rg-.5)*(.892/.675));
  let footprint=max(length(dx),length(dy));
  let width=max(.06,cut.a*(.5*.773));
  let tone=cut.b/.55;
  let cloud=1.-smoothstep(.094,.284,width);
  var perturbed=slope;
  if(footprint<.204){
    let grain=rainField(p+vec3f(.0,.341*f.eye.w,.0),dx,dy,vec3f(.326,.457,.326));
    perturbed+=(grain.ba-.5)*(.0187+.025*cloud)*(1.-smoothstep(.016,.204,footprint));
  }
  let n=unit(N-vec3f(perturbed.x,.0,perturbed.y));
  let face=vec3f(.878,.886,.906)*(.031*tone);
  let rough=pow(square(square(width))+.000396+.00098*smoothstep(.021,.35,footprint),.25);
  return GroundLight(n,face,rough,.0,.0,width);
}
// Project the linear roughness map and its matching albedo before
// adding the long broken coat of rain also used on the Stone Gallery.
fn rainCoat(m:Stone,N:vec3f,dx:vec3f,dy:vec3f,modern:bool,flags:bool)->GroundLight{
  let mat=matter[m.mat];let k=m.mat;let p=m.p;
  var base=select(mat.base.rgb,m.color,m.radius<0.);
  var rough=mix(mat.base.w,mat.day.w,.61);
  let metal=mat.hearth.a;
  var n=N;
  var coat=.0;var spread=.247;
  let brick=(k>=87u&&k<=98u)||k==370u||k==374u||k==377u||k==833u||k==885u;
  let window=(k>=839u&&k<=845u)||(k>=874u&&k<=879u)||k==403u;
  let paint=modern&&m.measure.y>.5;
  let tile=i32(mat.period.w);
  if(tile>=0){
    let q=uvLocal(p/mat.period.xyz,N);
    let du=uvLocal(dx/mat.period.xyz,N);
    let dv=uvLocal(dy/mat.period.xyz,N);
    let tex=textureSampleGrad(atlas,repeatTex,q,tile,du,dv).rgb;
    let data=textureSampleGrad(surface,repeatTex,q,tile,du,dv);
    let albedo=tex*mat.scale.xyz;
    let h=1./f32(textureDimensions(surface).x);
    let sx=textureSampleGrad(surface,repeatTex,q+vec2f(h,.0),tile,du,dv).r-data.r;
    let sy=textureSampleGrad(surface,repeatTex,q+vec2f(.0,h),tile,du,dv).r-data.r;
    let strength=select(1.04,1.52,brick);
    n=bump(n,dx,dy,du,dv,vec2f(-sx,sy)*strength);
    base=select(albedo,vec3f(.192,.137,.071)+vec3f(.416,.339,.214)*(.08+.85*data.r),paint);
    rough=clamp(rough+(data.b-.5)*.327,.139,.87);
  }
  if(brick||window||(k>=389u&&k<=395u)){
    let weight=select(vec3f(.979,.888,.979),vec3f(.563,.543,.563),brick);
    let q=uvLocal(p*weight,N);
    let du=uvLocal(dx*weight,N);let dv=uvLocal(dy*weight,N);
    let page=i32(textureNumLayers(surface))-1;
    let runoff=textureSampleGrad(surface,repeatTex,q,page,du,dv);
    let h=1./f32(textureDimensions(surface).x);
    let u=textureSampleGrad(surface,repeatTex,q+vec2f(h,.0),page,du,dv).b-runoff.b;
    let w=textureSampleGrad(surface,repeatTex,q+vec2f(.0,h),page,du,dv).b-runoff.b;
    n=bump(n,dx,dy,du,dv,vec2f(-u,w)*select(.483,.771,brick));
    if(brick){
      base*=.523+.48*runoff.r;
      coat=saturate(.707-.931*runoff.g);
      spread=.157+.293*runoff.g;
    }else{
      coat=.711;spread=.122+.133*runoff.g;
      if(window){rough=.203+.132*runoff.g;coat=.242;}
      if(k==403u){
        base*=vec3f(.461,.451,.477)*(.791+.383*runoff.r);
        coat=.647;
      }
    }
  }
  if(flags){
    base*=vec3f(.394,.391,.359);
    let clumps=pecan(p*1.37);
    rough=.132+.215*clumps;
  }
  return GroundLight(n,base,rough,metal,coat,spread);
}

// Save the slant of the crown for the moving reflection pass. That pass
// sees everything that can cross the street after the masonry is drawn.
fn streetCoating(n:vec3f,amount:f32,energy:f32,film:ptr<function,f32>,returnY:ptr<function,f32>){
  if(f.screen.z>=1.5||f.nearby.w>.5){return;}
  let wet=u32(round(7.*saturate(amount)));
  if(wet==0u){return;}
  let slope=n.xz/max(.39,n.y);
  let pitch=max(abs(slope.x),abs(slope.y))>.143;
  let scale=select(.304,2.54,pitch);
  let bits=select(3u,4u,pitch);
  let span=(32u<<bits)-2u;
  let grid=vec2u(round(saturate(slope/scale+.5)*f32(span)));
  let code=(grid.x>>bits)+32u*(grid.y>>bits)+1024u*u32(pitch)+2048u*wet;
  *film=-unpack2x16float(0x3800u+code).x;
  let mask=(1u<<bits)-1u;
  let lo=(grid.x&mask)|((grid.y&mask)<<bits);
  let stops=log2(1.+65536.*max(.0,energy));
  let y=u32(min(select(479.,119.,pitch),round(stops*select(24.,6.,pitch))));
  *returnY=-unpack2x16float(0x0400u+(lo|(y<<(bits*2u)))).x;
}
fn vintryLight(m:Stone,N:vec3f,dx:vec3f,dy:vec3f,modern:bool,film:ptr<function,f32>,returnY:ptr<function,f32>)->vec3f{
  let mat=matter[m.mat];
  let i=m.mat;
  let p=m.p;
  let road=(i==739u||i==271u)&&N.y>.73;
  let flags=(i==381u||i==382u||i==714u||i==739u)&&N.y>.73;
  var s:GroundLight;
  if(road){s=streetBed(p,N,dx,dy);}
  else{s=rainCoat(m,N,dx,dy,modern,flags);}
  var jet=mat.hearth.rgb;
  if(i==255u||i==261u||i==258u){
    jet*=2.35;
    if(modern&&m.measure.x>.5){jet=vec3f(.654,.847,1.)*41.16;}
  }
  if(modern&&m.measure.y>.5){jet=vec3f(.0);}
  return roomFlux(m,N,s,jet,modern,road,flags,film,returnY);
}
fn roomFlux(m:Stone,N:vec3f,s:GroundLight,jet:vec3f,modern:bool,road:bool,flags:bool,film:ptr<function,f32>,returnY:ptr<function,f32>)->vec3f{
  let p=m.p;
  let v=unit(f.eye.xyz-p);
  let n=s.n;
  let moving=m.radius<.0;
  let light=select(.0,1.,min(jet.x,jet.y)>.148);
  var access=1.;
  let footway=road||flags;
  if(f.paving.w>.5&&(footway||moving)){
    let at=roadUv(p);let wt=roadInside(at);
    if(wt>.002){
      if(footway){access=1.-.867*wt*trafficSky(at,p.y);}
      else{access=1.-.479*shelterAt(p,N)*wt;}
    }
  }
  let kd=s.body*(1.-s.metal);
  let f0=mix(vec3f(select(.039,.024,footway)),s.body,s.metal);
  let incidence=max(.002,dot(n,v));
  let face=reflect(-v,n);
  let edge=pow5(1.-incidence);
  var diffuse=vec3f(.0);var sunshine=.0;var open=.0;
  if(modern){
    diffuse=m.color;sunshine=m.measure.w;
    open=saturate(71.*diffuse.z);
  }else{
    let probe=p+N*select(.441,.276,moving);
    let L=winterCell(probe,true);
    diffuse=L.rgb;
    open=L.a;
    sunshine=winterCell(probe,false).a;
  }
  let street=streetSource(p,v,s,kd,f0,footway)*select(vec3f(1.51,1.433,1.267),vec3f(1.219,1.225,1.356),road||flags);
  let specular=slateFlux(n,v,vintrySun,s.rough,vintryCone,f0);
  let sky=sunshine*vintryKey*(kd*saturate(dot(vintrySun,n))/PI+specular);
  let wide=mix(f0,vec3f(1.),edge*(1.-.75*s.rough));
  let rainy=.0217+.9783*edge;
  // In a threshold the reflected rays see warm interior light. Out
  // in the lane only a sliver of the real cloud bank can be seen.
  // Probe access is a spherical fraction. A clear upper hemisphere
  // therefore reads one half, not one. The perspective pass replaces
  // this broad return where it resolves a face, window or wheel.
  let visibility=saturate(2.*open);
  let ambient=vec3f(.0079,.0152,.0291);
  var seen=mix(diffuse,ambient,saturate(visibility*(.25+1.13*face.y)));
  if(footway){
    let reflected=wetSky(p,face,s.rough);
    let opening=smoothstep(.014,.165,face.y)*(.184+.816*visibility);
    let low=mix(vec3f(.0024,.00196,.00221),diffuse,.47);
    seen=mix(low,mix(ambient,reflected,.77),opening);
  }
  let image=seen*(wide+rainy*s.coat);
  let incoming=kd*diffuse*vec3f(1.937,1.763,1.569);
  let exitance=street+sky+incoming+image;
  let result=jet+access*exitance;
  if(light>.5){*film=1.+saturate(dot(jet,luminance)/max(.0001,dot(result,luminance)));}
  if(footway){
    let strength=select(.72,.92,road)*(1.-smoothstep(.104,.418,s.rough));
    streetCoating(n,strength,dot(image,luminance)*access,film,returnY);
  }
  return max(vec3f(.00001),air(result,p));
}
