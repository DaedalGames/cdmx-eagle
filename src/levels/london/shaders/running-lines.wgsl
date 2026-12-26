// night-steam. The lit sash of the signal cabin over the lines at Cannon Street, seen in the wet timber and rails below it and
// in the smoke that drifts under its floor. The sash is one strip 32 m long. Its image is worked out in closed form.
const sash=vec4f(19.55,-16.1,16.6,21.1); // along the lines, both ends across them, height
fn lineAddress(p:vec3f)->vec2f{
  let d=p.xz-vec2f(426.304,179.737);
  return vec2f(.30517*d.x-.95230*d.y,-.95230*d.x-.30517*d.y);
}
// The bird over the running lines, before it passes under the cabin and into the shed.
fn beforeCabin()->f32{return 1.-smoothstep(4.,27.,lineAddress(f.focus.xyz).x);}
fn overLines()->f32{
  return riverBank(f.focus.xyz)*smoothstep(12.5,19.,f.focus.y)*beforeCabin()*(1.-smoothstep(62.,96.,abs(lineAddress(f.focus.xyz).y)));
}
// The projected strip can lie hundreds of lobe widths off the reflected
// ray. Metal can return NaN for tanh there, erasing even the other lamps.
// At ten widths the tail is already less than half a binary32 ulp at 1.
fn between(x:f32,a:f32,b:f32,soft:f32)->f32{
  let far=tanh(clamp((b-x)/soft,-10.,10.));
  let near=tanh(clamp((a-x)/soft,-10.,10.));
  return .5*(far-near);
}
fn cabinReturn(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f)->vec3f{
  if(f.hearth.x<=.5||p.y<11.8||p.y>17.8){return vec3f(0.);}
  let at=lineAddress(p);
  let gap=sash.x-at.x;
  if(gap<=.05||gap>116.||abs(at.y)>40.){return vec3f(0.);}
  let edge=(1.-.97*smoothstep(12.,46.,gap))*(1.-smoothstep(84.,116.,gap))*(1.-smoothstep(29.,40.,abs(at.y)))*smoothstep(.05,1.4,gap);
  let up=sash.w-p.y;
  let pane=vec3f(1.,.655,.365);
  // Broad light from the whole strip.
  let d2=gap*gap+up*up;
  let toward=unit(vec3f(.30517*gap,up,-.95230*gap));
  let ends=(sash.z-at.y)/sqrt(d2+square(sash.z-at.y))+(at.y-sash.y)/sqrt(d2+square(at.y-sash.y));
  var sum=vec3f(1.,.62,.32)*diff*(.95*saturate(dot(n,toward))*(gap/sqrt(d2))*max(0.,ends)/(PI*sqrt(d2)));
  // Its image. Rough timber smears the strip towards the eye far more than it does sideways.
  let r=reflect(-v,n);
  let along=.30517*r.x-.95230*r.z;
  if(along>.03){
    let far=gap/along;
    let hit=vec2f(at.y+(-.95230*r.x-.30517*r.z)*far,p.y+r.y*far);
    let a=max(.014,rough*rough);
    let nv=saturate(dot(n,v));
    let tall=.35+1.9*a*far;
    let wide=.35+1.9*a*far*max(.16,nv);
    let image=between(hit.y,sash.w-.95,sash.w+.95,tall)*between(hit.x,sash.y,sash.z,wide);
    let fresnel=f0+(max(vec3f(1.-rough),f0)-f0)*pow5(1.-nv);
    sum+=pane*fresnel*image*3.7;
  }
  return sum*edge;
}
// Smoke under the cabin and before the mouth of the shed is lit by the same strip.
fn cabinOnSmoke(p:vec3f)->vec3f{
  let at=lineAddress(p);
  let d=vec3f(at.x-22.5,at.y-clamp(at.y,sash.y,sash.z),p.y-sash.w);
  let d2=dot(d,d);
  return vec3f(.315,.216,.126)*(1.-smoothstep(500.,1400.,d2))/(1.+.021*d2);
}
