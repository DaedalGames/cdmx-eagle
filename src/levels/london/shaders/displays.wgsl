// The lit shop windows of the Christmas night flight. Billpress gives each
// shop one jet, hung behind the goods and pointed at the street, so the
// side you look at was black. Shopkeepers of 1895 ran a row of burners
// along the top of the window, inside the glass, with reflectors turned on
// the stock. This is that row, with the light the pale walls throw back.
// The same window also spreads a soft pool over the wet flags outside.
// No shadows are drawn for it: the row is as long as the window.
const bayWidth=array<u32,24>(/* BAYS */);
fn displayLight(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,rough:f32,f0:vec3f,i:u32,u:vec3f)->vec3f{
  if(i<10u||i>95u){return vec3f(.0);}
  let left=.02*f32((bayWidth[i>>2u]>>(8u*(i&3u)))&255u);
  if(left<.1||dot(u,u)>98.){return vec3f(.0);}
  // Metres in the frame of the shop: along the window, up from its lamp,
  // and out from the glass. The clip row for depth points out of the door.
  let o=normalize(vec2f(f.arc[i].clip[0].w,f.arc[i].clip[2].w));
  let r=vec2f(o.y,-o.x);
  let at=vec3f(-dot(u.xz,r),-u.y,-dot(u.xz,o)-1.09);
  let right=.437*left;
  let hue=f.arc[i].energy.rgb/max(.01,f.arc[i].energy.r);
  let face=vec3f(dot(n.xz,r),n.y,dot(n.xz,o));
  // The nearest burner counts most, and the rest of the row draws the
  // light in from the side wall toward the middle.
  let across=mix(clamp(at.x,.17-left,right-.17),.5*(right-left),.33)-at.x;
  if(at.z<.03){
    if(at.z< -2.7||at.x< -left-.05||at.x>right+.05||at.y< -2.6||at.y>.62){return vec3f(.0);}
    // Straight down on the stock by the glass, slanting on what stands
    // further in. The reflectors keep the light off the street side.
    let a=vec3f(across,.19-at.y,-.23-at.z);
    let d=length(a)+.001;let l=a/d;
    let shade=smoothstep(-.35,.55,l.y+.62*l.z);
    let fall=16.3/((d+.13)*(d+.72*left));
    let white=mix(hue,vec3f(1.,.665,.37),.56);
    let nl=saturate(dot(face,l));
    let back=.115*(1.+.35*face.y)*smoothstep(-2.7,-1.9,at.z+.3*at.y);
    let world=vec3f(r.x*l.x+o.x*l.z,l.y,r.y*l.x+o.y*l.z);
    let gloss=distribution(n,v,world,clamp(rough+.09,.25,1.),f0);
    return white*(f.fittings.w*fall*shade)*((diff/PI)*nl+gloss)+white*(f.fittings.w*16.3*back)*(diff/PI);
  }
  // Outside, the whole window is the lamp. It lights what faces it, below
  // its own head, and has faded before the far side of the street.
  let reach=(1.-smoothstep(3.7,7.7,at.z))*(1.-smoothstep(.15,1.35,at.y));
  if(reach<=.0){return vec3f(.0);}
  let a=vec3f(across,-.37-at.y,-.31-at.z);
  let d2=dot(a,a);let l=a*inverseSqrt(d2);
  let nl=saturate(dot(face,l));
  let e=51.*reach*nl*sqrt(saturate(-l.z))/(d2+1.3);
  return mix(hue,vec3f(1.,.61,.31),.35)*(f.fittings.w*e)*(diff/PI);
}
