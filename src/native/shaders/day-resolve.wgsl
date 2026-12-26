const isolateVanes=false;
fn historyCeiling()->f32{return 64.;}
@group(1) @binding(6) var medium:texture_3d<f32>;
@group(1) @binding(7) var nearbyPlane:texture_2d<f32>;
@group(1) @binding(8) var material:texture_2d<u32>;
@group(1) @binding(9) var waterHeight:texture_3d<f32>;
@group(1) @binding(10) var rising:texture_2d<f32>;
// Lift half-resolution incident light back onto the full-resolution
// surface. Compare depth and orientation before accepting a sample.
fn reconstruct(pixel:vec2i,z:f32,n:vec3f)->vec4f{
  let origin=pixel>>vec2u(1);
  let fraction=vec2f(pixel&vec2i(1))*.5;
  let stride=1./max(.014,.00671*z);
  var energy=vec4f(0.);
  var mass=.0001;
  for(var j=-1;j<=1;j++){
    for(var i=-1;i<=1;i++){
      let off=vec2i(i,j);
      let at=clamp(origin+off,vec2i(0),vec2i(textureDimensions(nearbyPlane))-1);
      let plane=textureLoad(nearbyPlane,at,0);
      let q=textureLoad(ambient,at,0);
      let delta=vec2f(off)-fraction;
      let w=.067+.933*square(saturate(dot(n,plane.xyz)));
      let weight=w/(1.+square((plane.w-z)*stride)+2.174*dot(delta,delta));
      mass+=weight;
      energy+=weight*q;
    }
  }
  return energy/max(.166,mass);
}
// Close the light leaks below the minimum penumbra of the first
// cascade. Integrate only the sun contribution, with a finite occluder
// thickness so the foreground cannot cast a long stripe into the view.
fn sunContact(pixel:vec2f,depth:f32,n:vec3f)->f32{
  let facing=dot(n,f.sun.xyz);
  if(facing<=.027||depth>=22.){return 0.;}
  let light=f.clip*vec4f(f.sun.xyz,0.);
  let step=light.xy*(.5*f.screen.xy*vec2f(1.,-1.))+(.5*f.screen.xy-pixel)*light.w;
  let footprint=depth/f.optic.x;
  let extent=.174+4.37*footprint;
  let thickness=.061+2.*footprint;
  let minGap=.00173+footprint*min(2.741,.68/max(.19,facing));
  let offset=.071+.906*ig(pixel+f.sun.w%16.);
  var best=0.;
  for(var i=0;i<8;i++){
    let t=(f32(i)+offset)/8.;
    let dist=(.369*t+.631*t*t)*extent;
    let z=depth+dist*light.w;
    let q=vec2i(pixel+step*(dist/z));
    let hit=viewDepth(textureLoad(mainDepth,q,0));
    let diff=z-hit;
    let contact=smoothstep(minGap,minGap*1.91,diff)*(1.-smoothstep(.58*thickness,thickness,diff));
    best=max(best,contact*(1.-.472*t*t));
  }
  return best*(1.-smoothstep(12.,22.,depth))*smoothstep(.027,.23,facing);
}
// Integrate short paths below skin in millimetres. Removing one
// factor of sqrt(albedo) on the way in and restoring it at exit
// retains high frequency pigment. Reject cloth and gaps in depth.
fn scatter(pixel:vec2i,z:f32,center:vec3f,albedo:vec3f)->vec3f{
  let turn=mat2x2f(-.7373689,.6754903,-.6754903,-.7373689);
  let phase=6.283185*fract(f.sun.w*.618034);
  var axis=vec2f(cos(phase),sin(phase));
  var energy=center*.683;
  var amount=vec3f(.683);
  let mm=.001*f.optic.x/z;
  for(var k=0u;k<14u;k++){
    let t=(f32(k)+.5)/14.;
    let r=.737+t*t*11.841;
    let q=pixel+vec2i(round(axis*r*mm));
    axis=turn*axis;
    let m=textureLoad(material,q,0);
    if(unpack4x8snorm(m.y).w>=0.){continue;}
    let dz=1000.*(viewDepth(textureLoad(mainDepth,q,0))-z);
    let dist=sqrt(r*r+.582*dz*dz);
    let weight=exp(-dist*vec3f(.384,.722,.936));
    let color=textureLoad(source,q,0).rgb;
    let a=unpack4x8unorm(m.x).rgb;
    energy+=weight*color*(albedo+.077)/(a+.077);
    amount+=weight;
  }
  return mix(center,energy/amount,vec3f(.671,.413,.319)*f.softness.y);
}
@fragment fn resolve(v:Screen)->@location(0) vec4f{
  let pos=vec2i(v.h.xy);
  let current=textureLoad(source,pos,0);
  let depth=viewDepth(textureLoad(mainDepth,pos,0));
  let vector=textureLoad(motion,pos,0);
  let feather=abs(vector.w-.0625)<.003;
  var ao=1.;
  var bounce=vec3f(0.);
  var surfaceLight=current.rgb;
  let response=select(.922,current.a,current.a>=.0);
  if(f.nearby.x<=.0){
    ao=mix(1.,contactVis(pos,depth),response);
  }else if(depth<196.){
    let data=textureLoad(material,pos,0);
    let water=abs(current.a-.61)<.002;
    let n=select(unpack4x8snorm(data.y).xyz,vec3f(0.,1.,0.),water);
    let coeff=select(unpack4x8unorm(data.x),vec4f(.121,.176,.163,.569),water);
    if(depth<6.5&&unpack4x8snorm(data.y).w<0.&&!water&&f.softness.y>0.){
      surfaceLight=scatter(pos,depth,current.rgb,coeff.rgb);
    }
    let light=reconstruct(pos,depth,n);
    let occlusion=saturate(light.w);
    let affect=f.nearby.x*response;
    let shade=exp(-1.316*occlusion*f.post.x);
    ao=mix(1.,shade,affect*(.161+.839*coeff.a));
    if(!water&&f.softness.x>0.&&coeff.a<.97&&depth<22.){
      let blocked=sunContact(v.h.xy,depth,n);
      ao*=1.-select(.792,.392,unpack4x8snorm(data.y).w<0.)*f.softness.x*(1.-coeff.a)*blocked;
    }
    bounce=light.rgb*(coeff.rgb*coeff.rgb)*(f.nearby.y*affect);
    if(!feather&&!water){
      // A blocked direction can be filled by a secondary reflection
      // on the blocker itself. Retain direct sunlight, integrate the
      // first reflection with the solid angle already in light.rgb and
      // sum higher bounces over the two diffuse surfaces. A warm wall
      // returns more red than blue. Contacts still approach full black
      // as a crevice closes and both escape probabilities disappear.
      let pigment=coeff.rgb*coeff.rgb;
      let sourceY=dot(light.rgb,luminance);
      let lining=light.rgb/(.044+occlusion+sourceY);
      let occluder=mix(vec3f(.312,.242,.182),lining,saturate(2.12*occlusion));
      let paths=vec3f(1.)/(1.-min(.77*occlusion*pigment*occluder,vec3f(.669)));
      let mask=saturate(affect*coeff.a);
      let aperture=pow(max(.0001,1.-occlusion),.539*f.post.x);
      let escaping=mix(1.,aperture,mask);
      let contact=ao/mix(1.,shade,affect*(.161+.839*coeff.a));
      ao=escaping*contact;
      bounce=paths*light.rgb*pigment*(1.31*f.nearby.y*affect);
      bounce+=(paths-1.)*surfaceLight*ao*coeff.a;
    }
    if(f.nearby.w==1.){return vec4f(vec3f(ao),depth);}
    if(f.nearby.w==2.){return vec4f(6.*bounce,depth);}
    if(f.nearby.w==3.){return vec4f(.5+.5*n,depth);}
  }
  let radial=length(vec3f((v.h.xy-.5*f.screen.xy)/f.optic.x,1.))*depth;
  // The clear sky includes the upper atmosphere. Stop at a visible
  // bank of cloud before reaching the end of the valley.
  var rayEnd=radial;
  if(depth>.9997*f.optic.z){
    let ray=unit(projectBack(v.uv,.00031)-f.eye.xyz);
    let cover=1.-angularSky(ray).a;
    let h=mix(1028.,STORM_BASE+68.,smoothstep(.06,.89,cover));
    rayEnd=clamp((h-f.eye.y)/max(.018,ray.y),22.,AIR_END);
  }
  let uvw=vec3f(v.uv,airSlice(rayEnd));
  // Reconstruct inscattering with a compact tent in angle. Each lookup
  // ends at this pixel's own distance, never its neighbour's surface.
  let fogRadius=.397-.174*smoothstep(89.,237.,radial)-.106*(1.-smoothstep(.219,.551,f.sun.y));
  let fogWidth=vec3f(fogRadius,fogRadius,0.)/vec3f(textureDimensions(medium));
  let crossWidth=fogWidth*vec3f(-1.,1.,0.);
  let skyPath=(textureSampleLevel(medium,linearSampler,uvw+fogWidth,0.)
              +textureSampleLevel(medium,linearSampler,uvw-fogWidth,0.)
              +textureSampleLevel(medium,linearSampler,uvw+crossWidth,0.)
              +textureSampleLevel(medium,linearSampler,uvw-crossWidth,0.))*.25;
  let air=mix(vec4f(0.,0.,0.,1.),skyline(skyPath,rayEnd,uvw),saturate(f.air.y));
  // Store green transmittance in the volume. Recover the weaker
  // long-wave extinction and stronger short-wave extinction from it.
  let path=smoothstep(116.,1618.,rayEnd);
  let transmission=pow(vec3f(max(.000004,air.a)),1.+path*vec3f(-.098,0.,.164));
  var scale=ao*transmission;
  var offsetLight=bounce*air.a+air.rgb;
  if(f.eye.y<.36){
    // The floor, submerged materials and interface already integrated
    // their actual water paths. Remove only the air column and secondary
    // screen-space response behind this layer.
    let ray=unit(projectBack(v.uv,.013)-f.eye.xyz);
    let lens=1.-smoothstep(-.017,.013,portDistance(waterHeight,linearSampler,ray));
    let water=abs(current.a-.61)<.002||abs(current.a-.928)<.002;
    // Apply the same correction to all taps for the jitter filter.
    // Otherwise the surrounding dry pixels project an aerial silhouette
    // onto the lake, even with the camera completely below the surface.
    // The occlusion and bounce belong to the solid at the end of the
    // ray, never to the column of light in front of it. The latter is
    // just about all we see at the range of a wall across the canal.
    let visibility=select(exp(-.241*radial)*(1.-smoothstep(10.,17.,radial)),.0,water);
    surfaceLight=mix(surfaceLight,current.rgb,lens*(1.-visibility));
    scale=mix(scale,vec3f(mix(1.,ao,.369*visibility)),lens);
    offsetLight=mix(offsetLight,.286*visibility*bounce,lens);
  }
  // Integrate the column in front of the opaque and reflected light.
  // Contact, crevice shadows and diffuse return belong to the receiver.
  // A dark leaf behind white steam must not paint black specks on it.
  return harbourFilm(pos,v.uv,depth,vector,surfaceLight,scale,offsetLight);
}
