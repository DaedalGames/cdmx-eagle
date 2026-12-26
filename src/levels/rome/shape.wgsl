// A single material-independent depth path and a colour path. All geometric
// animation, including the bill and secondary feathers, is shared between them.
struct Affine { a:vec4f, b:vec4f, c:vec4f, lighting:vec4u, origin:vec4f, step:vec4f }
@group(0) @binding(1) var<storage,read> object:array<Affine>;
@group(0) @binding(2) var<storage,read> bones:array<mat4x4f>;
@group(0) @binding(3) var feather:texture_2d_array<f32>;
@group(0) @binding(4) var surface:texture_2d_array<f32>;
@group(0) @binding(5) var fabric:sampler;
@group(0) @binding(6) var<storage,read> incident:array<u32>;
@group(0) @binding(9) var diffuseMap:texture_2d<f32>;
// Every connected surface uses one representation. Small details have
// RGB and seven bits of local visibility. A flat wall interpolates a pair
// of subtexel coordinates instead, so dark corners cannot shade its centre.
fn receiver(v:u32)->vec4f {
  if((v&0x80000000u)!=0u){
    let px=vec2f(f32(v&65535u)/16.,f32((v>>16u)&32767u)/8.);
    return vec4f(px+.5,0.,-1.);
  }
  return vec4f(unpack4x8unorm(v).xyz,f32(v>>24u)/127.);
}
struct Stone {
 @location(0) p:vec4u,
 @location(1) normal:vec4f,
 @location(2) color:vec4f,

}
struct Vane {
 @location(0) p:vec3f,
 @location(1) normal:vec4f,
 @location(2) uv:vec2f,
 @location(3) color:vec4f,
 @location(4) joint:vec4i,
 @location(5) rim:vec4f,
}
struct Point {
 @builtin(position) at:vec4f,
 @location(0) world:vec3f,
 @location(1) normal:vec3f,
 @location(2) color:vec3f,
 @location(3) finish:vec3f,
 @location(4) @interpolate(flat) kind:u32,
 @location(5) last:vec4f,
 @location(6) uv:vec2f,
 @location(7) diffuse:vec4f,
}
fn xform(v:Affine,p:vec4u)->vec3f {
  let h=vec4f(v.origin.xyz+v.step.xyz*vec3f(p.xyz),1.);
  return vec3f(dot(v.a,h),dot(v.b,h),dot(v.c,h));
}
fn cofactor(a:vec3f,b:vec3f,c:vec3f)->mat3x3f {
  return mat3x3f(cross(b,c),cross(c,a),cross(a,b));
}
fn gust(p:vec3f,w:f32,t:f32)->vec3f {
  let phase=dot(p,vec3f(.83,.5,-1.33))-1.65*t;
  let eddy=dot(p,vec3f(4.59,2.,1.2))-4.57*t;
  return w*vec3f(.054*cos(phase)+.022*sin(eddy),.036*sin(phase)+.012*cos(eddy),-.112*sin(phase+.7)+.021*sin(eddy+1.1));
}
@vertex fn city(m:Stone,@builtin(instance_index) id:u32,@builtin(vertex_index) vid:u32)->Point {
  let v=object[id];
  let p=xform(v,m.p);
  let q=p+gust(p,m.normal.w,f.eye.w);
  let old=p+gust(p,m.normal.w,f.clock.x);
  let light=receiver(incident[v.lighting.x+vid]);
  let n=unit(m.normal.xyz*cofactor(v.a.xyz,v.b.xyz,v.c.xyz));
  return Point(f.clip*vec4f(q,1.),q,n,m.color.rgb*m.color.rgb,vec3f(f32(m.p.w&255u)/255.,f32(m.p.w>>8u)/255.,1.),u32(round(m.color.a*255.)),f.previous*vec4f(old,1.),vec2f(0.),light);
}
fn bind(m:Vane,i:u32)->mat4x4f {
  let t=f32(m.joint.z)/16384.;
  return bones[u32(m.joint.x)+i]*(1.-t)+bones[u32(m.joint.y)+i]*t;
}
fn rest(m:Vane,k:u32)->vec3f {
  if(k==64u){
    let core=vec3f(m.uv,f32(-1-m.joint.w)*(.001/29.)-.32);
    let radius=f.optic.x*.0035*m.normal.w/max(.5,f.optic.y);
    return mix(core,m.p,smoothstep(.46,1.475,radius));
  }
  return m.p;
}
@vertex fn eagle(m:Vane)->Point {
  let a=bind(m,0u);
  let k=u32(round(m.color.a*255.));
  let p=vec4f(rest(m,k),1.);
  let q=a*p;
  let n=cofactor(a[0].xyz,a[1].xyz,a[2].xyz)*m.normal.xyz;
  return Point(f.clip*q,q.xyz,n,m.color.rgb*m.color.rgb*4.,m.rim.xyz,k,f.previous*(bind(m,86u)*p),m.uv,vec4f(0.,0.,0.,1.));
}
override plane:u32=0u;
@vertex fn cityDepth(m:Stone,@builtin(instance_index) id:u32)->@builtin(position) vec4f {
  let p=xform(object[id],m.p);
  return f.sunView[plane]*vec4f(p+gust(p,m.normal.w,f.eye.w),1.);
}
struct Quill { @builtin(position) at:vec4f, @location(0) uv:vec2f, @location(1) @interpolate(flat) k:u32 }
@vertex fn eagleDepth(m:Vane)->Quill {
  let k=u32(round(m.color.a*255.));
  return Quill(f.sunView[plane]*(bind(m,0u)*vec4f(rest(m,k),1.)),m.uv,k);
}
@fragment fn quill(q:Quill) {
  let a=textureSampleLevel(feather,fabric,q.uv,select(0,1,q.k==26u),0.).a;
  if((q.k==9u||q.k==26u)&&a<.352){discard;}
}
struct Layer {
 @location(0) pigment:vec4f,
 @location(1) normal:vec4f,
 @location(2) motion:vec4f,
 @location(3) bounce:vec4f,
}
fn layers(p:Point,albedo:vec3f,n:vec3f,r:f32,metal:f32,ambient:f32,kind:u32)->Layer {
   let uv=p.at.xy*f.screen.zw;
   var light=p.diffuse;
   if(light.w<0.){
     let st=light.xy/vec2f(textureDimensions(diffuseMap));
     light=textureSampleLevel(diffuseMap,fabric,st,0.);
   }
   // Both terms modulate the same indirect light. Store the product
   // once and free a full-precision channel for last frame's depth.
   light.a*=(.29*ambient);
   light.a+=.71*ambient;
   // Negative tags retain continuous metalness. Positive values mark
   // geometry with a distinct reconstruction footprint.
   let vane=kind==26u||kind==27u;
   let coverage=select(select(-metal,.15625,metal==0.&&(kind==14u||kind==10u)),.0625,vane);
   return Layer(vec4f(sqrt(max(vec3f(0),albedo)),f32(kind)/255.),
      vec4f(n*.5+.5,r),vec4f(toUV(p.last)-uv,p.last.w,coverage),light);
}
@fragment fn plumage(p:Point,@builtin(front_facing) front:bool)->Layer {
   let down=p.kind==26u;
   let vane=p.kind==9u||down;
   let layer=select(0,1,down);
   let t=textureSample(feather,fabric,p.uv,layer);
   let tr=textureSample(feather,fabric,p.uv,layer+2);
   let du=dpdx(p.uv);let dv=dpdy(p.uv);
   let dx=dpdx(p.world);let dy=dpdy(p.world);
   if(vane&&t.a<.352){discard;}
   let normal=unit(p.normal);
   var n=normal;
   var c=p.color;
   var rough=.59;
   if(vane){
      let tangent=unit(dx*dv.y-dy*du.y);
      let bitangent=unit(dy*du.x-dx*dv.x);
      let sg=sign(du.x*dv.y-dv.x*du.y);
      let slope=tr.rg*2.-1.;
      n=unit(n+.67*sg*(tangent*slope.x-bitangent*slope.y));
      let dye=pow((t.rgb+vec3f(.055))/1.055,vec3f(2.4));
      c*=select(dye,(.3+.7*dye)*vec3f(1.35,1.29,1.19),down);
      rough=.55+.12*tr.b;
   }else if(p.kind==36u){
      let r=length(p.uv);
      c=mix(vec3f(.012,.008,.005),vec3f(.37,.125,.021),smoothstep(.32,.39,r)*(1.-smoothstep(.53,.91,r)));
      rough=.085;
   }else if(p.kind==37u||p.kind==58u||p.kind==64u){rough=.28;}
   return layers(p,c,select(-n,n,dot(n,f.eye.xyz-p.world)>.0),rough,0.,1.,select(27u,26u,vane));
}
// Group and phase speeds follow the deep-water gravity wave dispersion
// relation. Point sources in the basin give short, radial splash waves.
fn wave(p:vec2f,k:vec2f,t:f32,steep:f32)->vec2f {
  let v=length(k);
  return (k/v)*(steep*cos(dot(p,k)-sqrt(9.81*v)*t));
}
fn waterSlope(a:vec3f,t:f32)->vec3f {
  let p=a.xz-vec2f(191.8,-13.2);
  var s=wave(p,vec2f(16.43,28.21),t,.026)+wave(p,vec2f(4.9,-57.1),t,.021)
       +wave(p,vec2f(76.2,14.1),t,.017)+wave(p,vec2f(14.4,6.44),t,.039);
  let theta=round((atan2(p.x,p.y)-.16703)*1.27323954)*.78539816+.16703;
  let delta=p-5.39*vec2f(sin(theta),cos(theta));
  let r=length(delta)+.001;
  let splash=(.129*cos(r*35.-t*18.53)+.071*cos(r*78.-t*27.66));
  s+=delta*(splash*exp(-.887*r)/r);
  return unit(vec3f(-s.x,1.,-s.y));
}
@fragment fn masonry(p:Point,@builtin(front_facing) front:bool)->Layer {
   let k=p.kind;
   let n=select(-unit(p.normal),unit(p.normal),front);
   let dominant=abs(n);
   let top=dominant.y>=max(dominant.x,dominant.z);
   let side=!top&&dominant.x>dominant.z;
   var axis=select(vec3f(1.,0.,0.),vec3f(0.,0.,1.),side);
   axis=unit(axis-n*dot(axis,n));
   let vertical=unit(cross(n,axis));
   let a=p.world;
   let chart=select(select(a.xy,a.zy,side),a.xz,top);
   let wood=k==7u;let cloth=k==10u;let ma=k==1u;
   let rind=select(select(0,3,wood),5,k==8u);
   let m=textureSample(surface,fabric,chart*select(.34,.91,wood),rind);
   let pores=textureSample(surface,fabric,chart*1.85,0);
   let fine=textureSample(surface,fabric,chart*.119,0);
   let grain=(m.b-.5)*.98+(pores.b-.5)*.31+(fine.b-.5)*.76;
   let l=select(select(.6,1.41,k==19u||k==13u||wood),.31,ma||cloth);
   var tint=p.color*max(.19,1.+grain*l);
   var slope=((m.rg-.5)*1.26+(pores.rg-.5)*.75)*l;
   if(ma){
      let s=sin((chart.x*.78+chart.y)*4.6+fine.b*28.+m.b*3.5);
      tint*=1.-.119*smoothstep(.72,1.,s);
   }
   if(k==20u){
      if(p.finish.y<.023){
         let w=waterSlope(a,f.eye.w);
         return layers(p,p.color,w,p.finish.x,0.,1.,k);
      }
      // Optical distortion advected along the falling arcs.
      let speed=3.2+2.62*clamp(-a.y-2.5,0.,1.);
      let A=dot(a,vec3f(16.1,13.5,-11.4))+speed*12.3*f.eye.w;
      let B=dot(a,vec3f(41.6,-18.5,21.4))-speed*15.82*f.eye.w;
      let stream=unit(n+.114*axis*cos(A)+.097*vertical*sin(B));
      return layers(p,p.color,stream,p.finish.x,0.,1.,k);
   }
   if(k==14u){slope*=.27;}
   let normal=unit(n+axis*slope.x+vertical*slope.y);
   let rough=clamp(p.finish.x+(m.a-.68)*.137+grain*.08,.09,.96);
   return layers(p,tint,normal,rough,p.finish.y,p.finish.z,k);
}

// The same two clock samples drive visible geometry, cast shadows and motion.
struct Citizen {
  root:vec4f,
  last:vec4f,
  dye:vec4f,
  address:vec4u,
  clock:vec4f,
  ankle:mat3x4f,
  shoulder:mat3x4f,
}
@group(0) @binding(7) var<storage,read> gestures:array<vec2u>;
@group(0) @binding(8) var<storage,read> persons:array<Citizen>;
struct Coat { @location(0) color:vec4f, @location(1) finish:vec4f }
fn act(r:Citizen,id:u32,cycle:f32)->vec3u {
   let k=fract(cycle)*f32(r.address.w);
   let i=u32(k)%r.address.w;
   let j=(i+1u)%r.address.w;
   let base=r.address.z+(id-r.address.x);
   return vec3u(base+i*r.address.y,base+j*r.address.y,bitcast<u32>(fract(k)));
}
fn gesturePosition(v:vec2u)->vec3f {
   return vec3f(unpack2x16snorm(v.x),unpack2x16snorm(v.y).x)*1.6+vec3f(0.,.94,0.);
}
fn gestureNormal(v:vec2u)->vec3f {
   let s=unpack4x8snorm(v.y).zw;
   let y=1.-abs(s.x)-abs(s.y);
   let flip=(1.-abs(s.yx))*select(vec2f(-1.),vec2f(1.),s>=vec2f(0.));
   return unit(vec3f(select(flip,s,y>=0.),y));
}
fn swivel(v:vec3f,heading:f32)->vec3f {
   let a=cos(heading);let b=sin(heading);
   return vec3f(a*v.x+b*v.z,v.y,a*v.z-b*v.x);
}
fn bodyVertex(t:vec3u,root:vec4f,h:f32)->vec3f {
   let a=gesturePosition(gestures[t.x]);
   let b=gesturePosition(gestures[t.y]);
   return root.xyz+swivel(mix(a,b,bitcast<f32>(t.z))*h,root.w);
}
@vertex fn players(m:Coat,@builtin(instance_index) i:u32,@builtin(vertex_index) id:u32)->Point {
  let r=persons[i];
  let at=act(r,id,r.clock.x);
  let prior=act(r,id,r.clock.y);
  let p=bodyVertex(at,r.root,r.dye.w);
  let old=bodyVertex(prior,r.last,r.dye.w);
  let n=swivel(unit(mix(gestureNormal(gestures[at.x]),gestureNormal(gestures[at.y]),bitcast<f32>(at.z))),r.root.w);
  let c=m.color.rgb*m.color.rgb*mix(vec3f(1.),r.dye.rgb,m.color.a);
  // The direct sun is shadowed at draw time. Interpolate only the indirect
  // light from the sky, paving, open stalls, canopy and surrounding masonry.
  let height=clamp((p.y-r.root.y-.27)/1.21,0.,1.);
  let band=vec4f(1.,n);
  let light=mix(band*r.ankle,band*r.shoulder,height);
  let average=mix(vec4f(1.,0.,0.,0.)*r.ankle,vec4f(1.,0.,0.,0.)*r.shoulder,height);
  let bounce=sqrt(max(.06*average,light)*.625);
  return Point(f.clip*vec4f(p,1.),p,n,c,m.finish.yzw,u32(round(m.finish.x*255.)),f.previous*vec4f(old,1.),vec2f(0.),vec4f(bounce,.94));
}
@vertex fn playerDepth(@builtin(instance_index) i:u32,@builtin(vertex_index) id:u32)->@builtin(position) vec4f{
  let r=persons[i];
  let pos=bodyVertex(act(r,id,r.clock.x),r.root,r.dye.w);
  return f.sunView[plane]*vec4f(pos,1.);
}
@fragment fn dyed(p:Point,@builtin(front_facing) front:bool)->Layer {
   let n=unit(p.normal);
   let cloth=p.kind==32u;
   let skin=p.kind==33u;
   let facing=select(-n,n,dot(n,f.eye.xyz-p.world)>.0);
   let falloff=1.-max(.0,dot(facing,unit(f.eye.xyz-p.world)));
   let color=p.color*(1.+select(.0,.1*falloff,cloth));
   return layers(p,color,facing,p.finish.x,p.finish.y,p.finish.z,p.kind);
}
