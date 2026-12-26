// Gas lamps on the Stone Gallery. The measurements are made on the
// Blender cast before packing. Octahedra 0..15 describe the stone each
// lamp sees. Page 16 holds the solid angle of the emitting disc visible
// through the sill, uprights, bracket, burner and shade. Page 17 is the
// first return from the stone in a lattice of 25 cm cubes.
fn highWalk(p:vec3f)->bool{
  let q=p-walkCentre;
  let h2=dot(q.xz,q.xz);
  return abs(q.y)<13.5&&h2>76.&&h2<1308.&&textureDimensions(lampDepth).y>=6784u;
}
fn onBracket(delta:vec3f,i:u32)->vec3f{
  let side=(jetPosition(i).xz-walkCentre.xz)*(1./22.179);
  return vec3f(dot(delta.xz,vec2f(side.y,-side.x)),delta.y,dot(delta.xz,side));
}
fn galleryPage(page:u32,xy:vec2f)->vec2f{
  let shape=vec2f(textureDimensions(lampDepth));
  let corner=vec2f(f32(page%18u)*320.,shape.y-select(320.,640.,page>=18u));
  return (corner+clamp(xy,vec2f(.504),vec2f(319.496)))/shape;
}
fn seenFrom(page:u32,pixel:vec2f,depth:f32,blur:f32)->f32{
  let tests=textureGather(0,lampDepth,envFilter,galleryPage(page,pixel));
  let a=smoothstep(vec4f(depth-blur),vec4f(depth),tests);
  let xy=fract(clamp(pixel,vec2f(.504),vec2f(319.496))-.5);
  return mix(mix(a.w,a.z,xy.x),mix(a.x,a.y,xy.x),xy.y);
}
fn windowShade(i:u32,pixel:vec2f,depth:f32,blur:f32)->f32{
  return seenFrom(i&15u,pixel,depth,blur);
}
fn keyTest(at:vec2f,depth:f32)->f32{
  let tile=vec2u(at/320.);
  let page=27u+tile.x+3u*tile.y;
  return seenFrom(page,at-320.*vec2f(tile),depth,.084);
}
// Project along the moon shaft to the level of the stone walk. The
// break in the higher deck opens on the far lip of the dome. Both
// the long and short dimensions of this footprint are in metres.
fn galleryBreak(p:vec3f)->f32{
  let v=p-walkCentre;
  let at=v.xz-v.y*highKey.xz/highKey.y;
  let axis=normalize(highKey.xz);
  let a=(dot(at,axis)-22.)/50.;
  let b=dot(at,vec2f(-axis.y,axis.x))/40.;
  return 1.-smoothstep(.29125724,1.,a*a+b*b);
}
// Orthographic depth of the Cycles key, looking back at the stone.
fn keyOpening(p:vec3f)->f32{
  let v=p-vec3f(-25.05,69.5,-421.1);
  let side=unit(vec3f(highKey.z,.0,-highKey.x));
  let pole=cross(highKey,side);
  let at=vec2f(dot(side,v),dot(pole,v))*(1./.06)+480.;
  let e=max(abs(at.x-480.),abs(at.y-480.));
  if(e>477.){return 1.;}
  let depth=59.-dot(highKey,v)-.046;
  let a=vec2f(.83,.423);
  let b=vec2f(-a.y,a.x);
  let open=.25*(keyTest(at+a,depth)+keyTest(at-a,depth)+keyTest(at+b,depth)+keyTest(at-b,depth));
  return mix(open,1.,smoothstep(451.,477.,e));
}
fn triforiumAddress(p:vec3f)->f32{return .5*walkAddress(p)+.375;}
fn triforiumRay(i:u32,q:vec3f,d:f32,wall:bool)->f32{
  let b=q.xz/max(.00001,dot(abs(q),vec3f(1.)));
  let uv=select(b,(1.-abs(b.yx))*select(vec2f(-1.),vec2f(1.),b>=vec2f(.0)),q.y<.0);
  let px=160.*(uv+1.);
  let page=18u+(i&7u);
  let depth=d-.023-.00521*d;
  let r=.048+.0191*d;
  var a=seenFrom(page,px,depth,r);
  if(wall){
    let e=(1.16+.54*smoothstep(2.,6.,d))*vec2f(.888,.42);
    let b=vec2f(-e.y,e.x);
    let outer=seenFrom(page,px+e,depth,r)+seenFrom(page,px-e,depth,r)
        +seenFrom(page,px+b,depth,r)+seenFrom(page,px-b,depth,r);
    a=.311*a+.17225*outer;
  }
  return a*(1.-smoothstep(8.4,14.2,d))/(triforiumSize*triforiumSize+d*d);
}
fn burnerPower(i:u32,fromJet:vec3f,r:f32,wall:bool)->f32{
  if(r>=13.5){return .0;}
  let a=onBracket(fromJet,i);
  let b=a.xz/max(.0001,dot(abs(a),vec3f(1.)));
  let uv=select(b,(1.-abs(b.yx))*select(vec2f(-1.),vec2f(1.),b>=vec2f(.0)),a.y<.0);
  let px=160.*uv+160.;
  let gate=textureSampleLevel(lampDepth,envFilter,galleryPage(16u,px),0.).r;
  let bias=.012+.00386*r;
  let spread=.012+.00921*r;
  var open=windowShade(i,px,r-bias,spread);
  if(wall&&r>1.063&&r<8.5){
    // Finite source penumbra. Take the same quadrature in lamp space
    // throughout the flight. Keep the contact at the foot of the shoe.
    let extent=.81+.716*smoothstep(1.4,4.8,r);
    let s=vec2f(.934,.359)*extent;
    let t=vec2f(-s.y,s.x);
    let f=r-bias-.004;
    let taps=windowShade(i,px+s,f,spread)+windowShade(i,px-s,f,spread)
         +windowShade(i,px+t,f,spread)+windowShade(i,px-t,f,spread);
    open=mix(open,.25*taps,.664*smoothstep(1.063,2.17,r)*(1.-smoothstep(6.8,8.5,r)));
  }
  let p=jetPosition(i);
  let breath=1.+.012*sin(11.07*f.eye.w+p.x)+.015*sin(5.52*f.eye.w+p.z);
  return (.938*gate+.015)*open*breath*p.w*(1.-smoothstep(7.,13.5,r))/(.0064+r*r);
}
fn cloisterSlice(page:u32,p:vec2f,z:f32)->f32{
  let k=u32(z);
  let h=p+40.*vec2f(f32(k&7u),f32(k>>3u));
  return textureSampleLevel(lampDepth,envFilter,galleryPage(page,h),0.).r;
}
fn warmGallery(p:vec3f,t:f32)->f32{
  let i=u32(t+.5);
  let jet=jetPosition(i);
  let v=onBracket(p-jet.xyz,i);
  let q=(v+vec3f(5.,6.75,8.))*4.;
  return jet.w*softReturn(17u,q);
}
fn belowGallery(p:vec3f,t:f32)->f32{
  let seat=triforium[u32(t+.5)&7u];
  let axis=(seat.xz-walkCentre.xz)*(1./18.731);
  let v=p-seat.xyz;
  let q=vec3f(20.+2.*dot(v.xz,vec2f(axis.y,-axis.x)),20.+v.y/.45,26.+4.*dot(v.xz,axis));
  return seat.w*softReturn(26u,q);
}
fn softReturn(page:u32,q:vec3f)->f32{
  let border=min(q,vec3f(40.,40.,64.)-q);
  let w=smoothstep(.0,5.2,min(border.x,min(border.y,border.z)));
  if(w<=.0){return .0;}
  let xy=clamp(q.xy,vec2f(.51),vec2f(39.49));
  let z=clamp(q.z-.5,.0,62.999);
  return w*mix(cloisterSlice(page,xy,floor(z)),cloisterSlice(page,xy,floor(z)+1.),fract(z));
}
