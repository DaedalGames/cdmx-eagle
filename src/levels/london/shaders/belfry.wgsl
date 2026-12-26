// All twelve lanterns in each tower see a distinct part of the
// louvres, walk, ledges and upper stage. The lamp atlas has one strip
// of octahedral maps followed by a volume of first-bounce irradiance.
// Positions and watts are the same list that generated these distances.
fn nearBelfry(p:vec3f)->bool{
  if(p.y<46.||p.y>83.||p.x> -82.||p.z> -377.||p.z< -452.){return false;}
  let a=p.xz-select(ringersNorth,ringersSouth,p.z> -414.6);
  return dot(a,a)<324.&&textureDimensions(lampDepth).x>5760u;
}
fn bellStart(p:vec3f)->u32{return select(12u,0u,p.z> -414.6);}
fn lampBeam(site:vec2f,i:u32,r:f32,spread:f32)->f32{
  let pixel=clamp(site,vec2f(.508),vec2f(255.492));
  let origin=vec2f(5760.,f32(i)*256.);
  let test=textureGather(0,lampDepth,envFilter,(origin+pixel)/vec2f(textureDimensions(lampDepth)));
  let v=smoothstep(vec4f(r-spread),vec4f(r),test);
  let xy=fract(pixel-.5);
  return mix(mix(v.w,v.z,xy.x),mix(v.x,v.y,xy.x),xy.y);
}
fn bellPower(i:u32,q:vec3f,r:f32,wall:bool)->f32{
  let a=q.xz/max(.00001,dot(abs(q),vec3f(1.)));
  let oct=select(a,(1.-abs(a.yx))*select(vec2f(-1.),vec2f(1.),a>=vec2f(.0)),q.y<.0);
  let pixel=128.*(1.+oct);
  let at=r-select(.0,.006+.004*r,wall);
  let width=.003+.0142*r;
  var v=lampBeam(pixel,i,at,width);
  if(wall&&r>1.){
    let span=vec2f(.91,.397)*min(2.15,.81+.372*(r-1.));
    let along=vec2f(span.y,-span.x);
    let soft=lampBeam(pixel+span,i,at,width)+lampBeam(pixel-span,i,at,width)
            +lampBeam(pixel+along,i,at,width)+lampBeam(pixel-along,i,at,width);
    v=mix(v,.25*soft,.652*smoothstep(1.,2.35,r));
  }
  return v*ringer[i].w*exp(-ringerHaze*r)*(1.-smoothstep(13.,18.,r));
}
// The isotropic and vertical linear terms of Lambert-reflected light
// live in successive blocks, eight rows of five height slices apiece.
fn bellSlice(q:vec2f,z:f32,base:f32)->f32{
  let k=u32(z);
  let tile=vec2f(f32(k%5u),f32(k/5u));
  let uv=(vec2f(5760.,base)+48.*tile+q)/vec2f(textureDimensions(lampDepth));
  return textureSampleLevel(lampDepth,envFilter,uv,0.).r;
}
fn bellBounce(p:vec3f,up:f32)->f32{
  let south=p.z> -414.6;
  let offset=p.xz-select(ringersNorth,ringersSouth,south);
  let q=vec3f(offset,p.y-ringHeight)*2.5+vec3f(24.,24.,20.);
  let edge=min(q,vec3f(48.,48.,40.)-q);
  let margin=min(min(edge.x,edge.y),edge.z);
  if(margin<=.51){return .0;}
  let base=select(6912.,6144.,south);
  let z=min(38.999,q.z-.5);
  let lo=floor(z);
  let fz=fract(z);
  let e=mix(bellSlice(q.xy,lo,base),bellSlice(q.xy,lo+1.,base),fz);
  var b=.0;
  if(abs(up)>.0001){
    b=mix(bellSlice(q.xy,lo,base+384.),bellSlice(q.xy,lo+1.,base+384.),fz);
  }
  return max(.0,e+up*b)*smoothstep(.51,3.25,margin);
}

// Integrate a circular Lambert emitter over the projected solid angle
// seen at p. Radius and source-to-receiver distance are in metres.
// In the emitter's frame the angular integral has one axial and one
// radial component. The factored radial form is finite on the axis.
struct DiskBeam{axis:vec3f,energy:f32,sine:f32,delta:vec3f,pole:vec3f,radius:f32,scale:f32}
fn diskBeam(delta:vec3f,normal:vec3f,r:f32,watts:f32)->DiskBeam{
  let z=-dot(delta,normal);
  if(z<=0.){return DiskBeam(vec3f(0.,1.,0.),0.,0.,delta,-normal,r,0.);}
  let across=delta+z*normal;
  let r2=r*r;
  let rho2=dot(across,across);
  let d2=rho2+z*z;
  let a=d2+r2;
  let edge=d2-r2;
  let root=sqrt(max(1.e-11,edge*edge+4.*r2*z*z));
  let axial=.5*(1.-edge/root);
  let radial=2.*z*r2/(root*(a+root));
  let flux=radial*across-axial*normal;
  let weight=max(1.e-9,length(flux));
  let scale=watts/(PI*r2);
  return DiskBeam(flux/weight,weight*scale,min(1.,r*inverseSqrt(d2)),delta,-normal,r,scale);
}
// Clip the luminous disk against the receiver's tangent plane. With
// the horizon across the source the boundary consists of the visible
// circular arc and a great-circle chord. Their projected area is half
// the integral of ray x d(ray) around that boundary. No point taps.
fn diskCosine(b:DiskBeam,n:vec3f)->f32{
  if(b.energy<=0.){return 0.;}
  let c=dot(b.delta,n);
  let h=dot(n,b.pole);
  let tangent=n-b.pole*h;
  let lengthT=length(tangent);
  let reach=lengthT*b.radius;
  if(c<=-reach){return 0.;}
  if(c>=reach){return max(0.,dot(n,b.axis));}
  let x=tangent/lengthT;
  let y=cross(b.pole,x);
  let cosA=clamp(-c/reach,-1.,1.);
  let sinA=sqrt(max(0.,1.-cosA*cosA));
  let halfArc=atan2(sinA,cosA);
  let r=b.radius;
  let base=b.delta+r*cosA*x;
  let e=r*sinA*y;
  let chord=atan2(dot(n,cross(base+e,base-e)),dot(base+e,base-e));
  // D = a + u cos(t) + v sin(t) is the squared distance to an arc
  // element. J and C integrate 1/D and cos(t)/D by the half-angle
  // substitution. Near the axis the series avoids cancellation.
  let z=dot(b.delta,b.pole);
  let d2=dot(b.delta,b.delta);
  let a=d2+r*r;
  let u=2.*r*dot(b.delta,x);
  let v=2.*r*dot(b.delta,y);
  let delta=d2-r*r;
  let root=sqrt(max(1.e-11,delta*delta+4.*r*r*z*z));
  let area=u*u+v*v;
  let m=(a-u)*sqrt(.5-.5*cosA);
  let halfCos=sqrt(.5+.5*cosA);
  let k=root*halfCos;
  let j=2.*atan2(2.*m*k,k*k+square(v*halfCos)-m*m)/root;
  var moment=(2.*sinA-u*(halfArc+sinA*cosA)/a)/a;
  if(area>1.e-5*a*a){
    let mid=a+u*cosA;
    let ratio=max(1.e-9,mid+v*sinA)/max(1.e-9,mid-v*sinA);
    moment=(u*(2.*halfArc-a*j)+v*log(ratio))/area;
  }
  let arc=h*(halfArc-.5*delta*j)-z*reach*moment;
  return clamp((arc+chord)*(.5/PI)*b.scale/b.energy,.0,1.);
}
// The Ringers print places two 3.1 metre diffusers in front of the
// opal. The recessed luminous glass itself remains in the pane field.
const dialY=52.795;
const westOpal=vec2f(-107.08695,-394.85147);
const southOpal=vec2f(-99.58924,-388.51782);
const eastOpal=vec2f(-93.25599,-396.01578);
const opalLight=vec3f(1.,.69,.36);
fn byClock(p:vec3f)->bool{
  let q=p-vec3f(ringersSouth.x,dialY,ringersSouth.y);
  return dot(q,q)<729.;
}
fn clockBeam(p:vec3f,i:u32)->DiskBeam{
  let at=select(westOpal,southOpal,i==1u);
  let axis=normalize(at-ringersSouth);
  let centre=at+.42*axis;
  let d=vec3f(centre.x,dialY,centre.y)-p;
  let d2=dot(d,d);
  let reach=square(clamp(1.-square(d2/361.),0.,1.));
  return diskBeam(d,vec3f(axis.x,0.,axis.y),1.55,190.*reach);
}
// The two broad returns from the district. xy is the fraction of each
// disk that reaches the sample through the actual masonry and air.
// zw carries one bounce, weighted by (1 +/- cos(zenith)) / 2.
fn yardField(p:vec3f,volume:texture_3d<f32>,linearTap:sampler)->vec4f{
  let coord=(p-yardMin)/yardSize;
  let edge=.5-abs(coord-.5);
  if(any(edge<=vec3f(.0))||textureNumLevels(volume)<2u){return vec4f(.0);}
  let raw=textureSampleLevel(volume,linearTap,coord,1.);
  let mask=smoothstep(.0,.068,min(edge.x,min(edge.y,edge.z)));
  return vec4f(raw.xy,raw.zw*raw.zw*raw.zw*yardScale)*mask;
}
fn yardBeam(p:vec3f,i:u32,open:f32)->DiskBeam{
  let l=yardSource[i];
  let axis=yardAxis[i];
  return diskBeam(l.xyz-p,axis.xyz,axis.w,l.w*open);
}
