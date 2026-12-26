// Stagger three pieces of the same registered mineral or grass texture.
// Sharing the weights between channels keeps grit, relief and gloss fixed to
// the stone. The projected period of dressed courses is left untouched.
struct Litter {
  first:vec2f, second:vec2f, third:vec2f,
  weights:vec3f,
}
fn displacePatch(key:vec2f)->vec2f{
  return vec2f(hash(key+vec2f(217.4,31.7)),hash(key.yx+vec2f(13.62,557.19)));
}
fn patchAt(uv:vec2f)->Litter{
  let triangle=vec2f(uv.x-.57735027*uv.y,1.15470054*uv.y)*.846;
  let cell=floor(triangle);
  let uvw=fract(triangle);
  let reverse=uvw.x+uvw.y>1.;
  let direction=select(1.,-1.,reverse);
  let nearest=cell+select(0.,1.,reverse);
  let rest=select(uvw,1.-uvw,reverse);
  let a=vec3f(1.-rest.x-rest.y,rest);
  let w=a*a;
  return Litter(
    uv+displacePatch(nearest),
    uv+displacePatch(nearest+vec2f(direction,0.)),
    uv+displacePatch(nearest+vec2f(0.,direction)),
    w/dot(w,vec3f(1.)));
}
fn patchValue(field:texture_2d_array<f32>,q:Litter,id:i32,du:vec2f,dv:vec2f)->vec4f{
  return q.weights.x*textureSampleGrad(field,repeatTex,q.first,id,du,dv)+
         q.weights.y*textureSampleGrad(field,repeatTex,q.second,id,du,dv)+
         q.weights.z*textureSampleGrad(field,repeatTex,q.third,id,du,dv);
}

// Estimate the receiver-to-blocker distance in the same orthographic
// projection that contains the sunlit buildings, the bird and moving cast.
// Projecting the tangent plane removes false blockers from sloped masonry.
// Canelo's rotating blocker and filter spirals from light.wgsl, calibrated
// for London's 76 metre local cascade and the broader winter light source.
// The origin sample catches narrow iron members such as a tug's funnel.
fn penumbra(p:vec3f,N:vec3f,base:f32,pixel:vec2f)->f32{
  let facing=dot(N,f.sun.xyz);
  if(facing<.054||N.y<.56||f.screen.z>1.5){return base;}
  let ndc=f.shadow[1]*vec4f(p+N*.033,1.);
  let edge=max(abs(ndc.x),abs(ndc.y));
  if(edge>.987){return base;}
  let uv=ndcToUv(ndc.xy);
  let pixels=f32(textureDimensions(closeShadows).x);
  let at=uv*pixels;
  let spacing=76./pixels;
  let orientation=(f.shadow[1]*vec4f(N,0.)).xy*vec2f(38.,-38.);
  let planeSlope=orientation*(spacing/458.)*facing/max(.0081,facing*facing);
  let z=ndc.z-.000107;
  let angular=mix(.014,.0855,hour())/spacing;
  let reach=clamp(angular*27.,1.214,19.4);
  let phase=TAU*fract(ig(floor(pixel))+.618034*(f.sun.w%32.));
  var axis=vec2f(cos(phase),sin(phase));
  let turn=mat2x2f(-.7373689,.6754903,-.6754903,-.7373689);
  var span=.0;
  var weight=.0001;
  let count=select(4u,7u,f.focus.w>.5);
  for(var i=0u;i<count;i++){
    let point=floor(at+axis*reach*sqrt(f32(i)/f32(count-1u)));
    let block=textureLoad(closeShadows,vec2i(point),0);
    let gap=(z+dot(planeSlope,point+.5-at)-block)*458.;
    let close=smoothstep(.032,.412,gap);
    span+=close*max(.0,gap);
    weight+=close;
    axis=turn*axis;
  }
  let radius=clamp(angular*span/weight,.761,27.8);
  if(radius<.812){return base;}
  var filtered=.0;
  let taps=select(5u,9u,f.focus.w>.5);
  for(var i=0u;i<taps;i++){
    let offset=axis*radius*sqrt((f32(i)+.5)/f32(taps));
    let depth=z+dot(planeSlope,offset);
    filtered+=textureSampleCompareLevel(closeShadows,shadeSampler,uv+offset/pixels,depth);
    axis=turn*axis;
  }
  let fade=(1.-smoothstep(.827,.983,edge))*smoothstep(.79,2.1,radius);
  return mix(base,filtered/f32(taps),fade);
}
