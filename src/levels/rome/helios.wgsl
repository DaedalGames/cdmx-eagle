@group(0) @binding(1) var base:texture_2d<f32>;
@group(0) @binding(2) var slope:texture_2d<f32>;
@group(0) @binding(3) var flow:texture_2d<f32>;
@group(0) @binding(4) var depth:texture_depth_2d;
@group(0) @binding(5) var nearMap:texture_depth_2d;
@group(0) @binding(6) var farMap:texture_depth_2d;
@group(0) @binding(7) var wingMap:texture_depth_2d;
@group(0) @binding(8) var smp:sampler_comparison;
@group(0) @binding(9) var dome:texture_2d<f32>;
@group(0) @binding(10) var skySampler:sampler;
@group(0) @binding(11) var crossedLight:texture_2d<f32>;
@group(0) @binding(12) var<storage,read> oil:array<vec4f>;

// Integrate the stratified Cycles air in world metres. Transmission to the
// angled sun and transmission into the lens have different path lengths.
fn density(y:f32)->f32 {return .00158*exp(-y/72.);}
fn thickness(d:f32,y:f32,alt:f32)->f32 {
  let s=d*alt/72.;
  if(abs(s)<.01){return d*density(y)*(1.-.5*s);}
  return (density(y)-density(y+d*alt))*(72./alt);
}
fn above(y:f32)->f32 {
  return exp(-max(0.,(density(y)-density(269.))*(72./f.light.y)));
}
fn sky(d:vec3f)->vec3f {
  let uv=vec2f(.5-atan2(-d.z,d.x)*.5*INV_PI,.5-asin(clamp(d.y,-1.,1.))*INV_PI);
  let bg=textureSampleLevel(dome,skySampler,uv,0.).rgb*f.clock.w;
  let ca=max(0.,dot(d,f.light.xyz));
  let disc=smoothstep(.999977,.999995,ca);
  let corona=vec3f(1.,.734,.387)*(.37*pow(ca,69.)+.68*pow(ca,347.)+2.1*pow(ca,2436.)+disc*62.);
  return bg+corona;
}
fn uvz(p:vec3f,idx:u32)->vec3f {
  let h=f.sunView[idx]*vec4f(p,1.);
  return vec3f(h.xy*vec2f(.5,-.5)+.5,h.z);
}
fn border(uv:vec2f)->f32{return max(abs(uv.x-.5),abs(uv.y-.5));}
fn pcf(t:texture_depth_2d,h:vec3f,r:f32)->f32 {
  let a=textureSampleCompareLevel(t,smp,h.xy+vec2f(.37,-.92)*r,h.z);
  let b=textureSampleCompareLevel(t,smp,h.xy+vec2f(-.88,.26)*r,h.z);
  let c=textureSampleCompareLevel(t,smp,h.xy+vec2f(.71,.68)*r,h.z);
  let d=textureSampleCompareLevel(t,smp,h.xy+vec2f(-.14,-.12)*r,h.z);
  return .25*(a+b+c+d);
}
fn sunlight(p:vec3f,n:vec3f,d:f32)->f32 {
  let orientation=select(-n,n,dot(n,f.light.xyz)>0.);
  let q=uvz(p+orientation*.027+f.light.xyz*.013,0u);
  let edge=max(border(q.xy),d/113.);
  var v=1.;
  if(edge<.5){v=pcf(nearMap,q,.00051);}
  if(edge>.437){
    let w=uvz(p+orientation*.124+f.light.xyz*.072,1u);
    var farLight=.78;
    if(border(w.xy)<.5){farLight=pcf(farMap,w,.00044);}
    v=mix(v,farLight,smoothstep(.437,.5,edge));
  }
  let e=uvz(p+orientation*.00374+f.light.xyz*.00173,2u);
  if(border(e.xy)<.499&&e.z>0.&&e.z<1.){v*=pcf(wingMap,e,.00082);}
  return v;
}
fn airSun(p:vec3f)->f32 {
  let a=uvz(p,0u);
  if(border(a.xy)<.495){return textureSampleCompareLevel(nearMap,smp,a.xy,a.z);}
  let b=uvz(p,1u);
  if(border(b.xy)<.495){return textureSampleCompareLevel(farMap,smp,b.xy,b.z);}
  return .78;
}
fn visibility(p:vec3f,n:vec3f,uv:vec2f,depthM:f32,seed:f32)->f32 {
  var axis=vec2f(cos(seed*6.283),sin(seed*6.283));
  let spin=mat2x2f(-.73737,.67549,-.67549,-.73737);
  var occ=0.;
  let step=clamp(.98*f.optic.x/max(depthM,.3),6.,74.);
  for(var j=0;j<10;j++){
     let span=(f32(j)+.95)/10.;
     let st=uv+axis*(2.+step*span*span)*f.screen.zw;
     axis=spin*axis;
     let ij=vec2i(st*f.screen.xy);let z=textureLoad(depth,ij,0);
     let q=unproject((vec2f(ij)+.5)*f.screen.zw,z);
     let delta=q-p;let r2=dot(delta,delta);
     let w=max(0.,dot(n,delta)*inverseSqrt(max(.000001,r2))-.083);
     occ+=w*max(0.,1.-r2*.47);
  }
  return clamp(1.-.168*occ,.18,1.);
}
// Trace a reflected ray through the actual current depth buffer. Use a
// fresh diffuse estimate at a hit so a bright wall stays visibly warm in the
// basin. Missing geometry outside the camera falls back to the same sky.
fn poolLight(p:vec3f,ray:vec3f,environment:vec3f)->vec3f {
   var dist=.072;
   var prev=.042;
   for(var i=0;i<30;i++){
      let pt=p+ray*dist;
      let clip=f.clip*vec4f(pt,1.);
      let uv=toUV(clip);
      let borderFade=1.-smoothstep(.43,.498,border(uv));
      if(clip.w<.014||borderFade==0.){break;}
      let ij=vec2i(uv*f.screen.xy);
      let z=textureLoad(depth,ij,0);
      let hitPoint=unproject(uv,z);
      let delta=length(pt-f.eye.xyz)-length(hitPoint-f.eye.xyz);
      if(delta>=0.&&delta<.14+(dist-prev)*1.54){
         let B=textureLoad(base,ij,0);
         let kind=u32(round(255.*B.a));
         if(kind!=20u){
             let L=textureLoad(crossedLight,ij,0);
             let n=unit(textureLoad(slope,ij,0).xyz*2.-1.);
             let irradiance=L.rgb*L.rgb*1.6+f.sunlight.rgb*(INV_PI*f.light.w*above(hitPoint.y)*max(0.,dot(n,f.light.xyz))*sunlight(hitPoint,n,dist));
             return mix(environment,irradiance*B.rgb*B.rgb,borderFade);
         }
      }
      prev=dist;
      dist=dist*1.183+.043;
   }
   return environment;
}
fn material(p:vec3f,d:f32,view:vec3f,uv:vec2f,ij:vec2i,seed:f32)->vec3f {
  let ink=textureLoad(base,ij,0);let albedo=ink.rgb*ink.rgb;
  let kind=u32(round(ink.w*255.));
  let info=textureLoad(slope,ij,0);
  let n=unit(info.xyz*2.-1.);
  let props=textureLoad(flow,ij,0);
  let metal=props.z;
  let sun=f.light.xyz;
  let NoL=dot(n,sun);let NoV=max(.017,dot(n,view));
  let h=unit(sun+view);
  let NoH=max(.0,dot(n,h));let VoH=max(.0,dot(view,h));
  let trans=kind==10u||kind==14u||kind==26u;
  let incident=select(max(NoL,0.),.75*max(NoL,0.)+.31*max(-NoL,0.),trans);
  let ray=sunlight(p,n,d);
  let ao=visibility(p,n,uv,d,seed)*props.w;
  let F0=select(mix(vec3f(.037),albedo,metal),vec3f(.02037),kind==20u);
  let gloss=info.w*info.w;
  let a2=max(.0006,gloss*gloss);
  let dist=ggxDensity(NoH,a2,1e-9);
  let fresnel=F0+(1.-F0)*pow(max(0.,1.-VoH),5.);
  let spec=dist*fresnel*(.5/max(.01,smithDenominator(NoV,max(.001,NoL),a2)))*max(0.,NoL);
  let diffuse=albedo*(1.-metal)*INV_PI;
  let direct=(diffuse*incident+spec)*f.sunlight.rgb*f.light.w*ray*above(p.y);
  let upper=.5+.5*n.y;
  let light=textureLoad(crossedLight,ij,0);
  let mobile=kind==26u||kind==27u;
  let skyFill=select(1.6*light.rgb*light.rgb,mix(vec3f(.134,.093,.054),vec3f(.219,.241,.324),upper),mobile);
  let contact=.71+.29*light.a;
  let reflection=reflect(-view,n);
  let skySpec=mix(skyFill,sky(reflection),pow(1.-info.w,3.)*smoothstep(-.18,.22,reflection.y));
  // The weight of a single mirror ray is unsuitable for broad reflections
  // along the street. Integrate over the visible GGX normals at this angle.
  let coat=F0+(max(F0,vec3f(1.-gloss))-F0)*pow(1.-NoV,5.);
  let response=lightResponse(NoV,info.w);
  let single=interfaceReflection(F0,response);
  let lost=max(.0,1.-response.x-response.y);
  let average=F0+(1.-F0)/21.;
  let extra=single*lost*average/max(vec3f(.01),1.-lost*average);
  let flexible=mobile||kind==20u;
  let film=select(single,coat,flexible);
  let multiple=select(extra,vec3f(0.),flexible);
  let illum=albedo*skyFill*(1.-metal)+skySpec*film+skyFill*multiple;
  var rgb=direct+illum*contact*ao;
  if(kind==20u){
     let env=mix(skyFill,sky(reflection),smoothstep(-.08,.12,reflection.y));
     let pool=albedo.r<.16;
     var specLight=env;
     if(d<74.&&pool&&reflection.y>.0){
        specLight=poolLight(p+n*.023,reflection,env);
     }
     let absorbed=select(albedo,mix(albedo,vec3f(.035,.163,.122),1.-NoV),pool);
     let illumination=skyFill+vec3f(.047)+f.sunlight.rgb*(ray*max(.0,NoL)*f.light.w*INV_PI*above(p.y));
     rgb=absorbed*illumination*(1.-film)*ao+specLight*film+spec*f.sunlight.rgb*ray*f.light.w*above(p.y);
  }
  if(kind==26u||kind==27u){
     let sheen=pow(1.-NoV,3.)*vec3f(.17,.114,.059);
     rgb+=sheen*(.4+ray)+albedo*.047*ao;
  }
  return rgb;
}
fn haze(c:vec3f,d:f32,view:vec3f,seed:f32)->vec3f {
  let ca=dot(f.light.xyz,view);
  let g=.56;
  let phase=(1.-g*g)*.25*INV_PI*pow(max(.001,1.+g*g-2.*g*ca),-1.5);
  // Stop at the edge of the air volume. Avoid an artificial dark band when
  // the sight line crosses the horizon or an object runs out of depth.
  let va=(vec3f(-2140.,-35.,-1900.)-f.eye.xyz)/(view+vec3f(1e-10));
  let vb=(vec3f(2060.,269.,1900.)-f.eye.xyz)/(view+vec3f(1e-10));
  let span=max(va,vb);
  let dist=min(d,max(.0,min(span.x,min(span.y,span.z))));
  let tau=thickness(dist,f.eye.y,view.y);
  let light=exp(-tau);
  let lengthM=min(dist,164.);
  let step=lengthM/16.;
  var beam=0.;
  for(var j=0;j<16;j++){
    let s=(f32(j)+seed)*step;
    let p=f.eye.xyz+view*s;
    beam+=airSun(p);
  }
  let near=beam*.0625;
  let open=select(.74,1.,view.y>.09);
  let local=1.-exp(-thickness(lengthM,f.eye.y,view.y));
  let lit=local*near+open*max(0.,1.-light-local);
  let hue=vec3f(.89,.91,.94);
  let sun=f.light.w*f.sunlight.rgb*(phase*lit*above(f.eye.y+.37*min(dist,770.)*view.y));
  let scatter=vec3f(.285,.319,.375)*(1.-light);
  return c*light+hue*(scatter+sun);
}
@fragment fn expose(i:FS)->@location(0) vec4f {
  let ij=vec2i(i.pixel.xy);
  let z=textureLoad(depth,ij,0);
  let p=unproject(i.uv,z);
  let delta=p-f.eye.xyz;
  let d=length(delta);let direction=unit(delta);
  let seed=noise12(i.pixel.xy+f.clock.y*5.31);
  if(z<.000001){return vec4f(haze(sky(direction),6000.,direction,seed),5999.);}
  let c=material(p,d,-direction,i.uv,ij,seed);
  return vec4f(haze(c,d,direction,seed),d);
}
