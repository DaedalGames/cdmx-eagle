// Thin glass over a real view. The outer roundels stay on the hinges.
// Inner ones tear across the softer lead. Four facets share an off-centre
// fracture node, avoiding gaps until the instant of impact. Every position
// is reconstructed at two exposures for correctly moving glass and replay.
struct PaneFrame {
 @location(0) anchor:vec4f,  // sill centre, azimuth
 @location(1) frame:vec4f,   // half-span, height, side, seed
 @location(2) pulse:vec4f,   // floor, age, normal velocity, direction
 @location(3) hit:vec4f,     // coordinates, shear velocity
 @location(4) trim:vec4f,
}
struct GlassPoint {
 @builtin(position) clip:vec4f,
 @location(0) p:vec3f,
 @location(1) st:vec2f,
 @location(2) prior:vec4f,
 @location(3) @interpolate(flat) nx:vec3f,
 @location(4) @interpolate(flat) ny:vec3f,
 @location(5) @interpolate(flat) tint:vec3f,
 @location(6) fracture:vec3f,
}
struct Splinter {
 base:vec3f,
 u:vec3f,
 v:vec3f,
 torn:f32,
}
fn breakPane(in:PaneFrame,id:f32,uv:vec2f,hinge:f32,piece:f32,t:f32)->Splinter{
 let s=in.frame.x-.039;
 let ax=in.anchor.w;
 let e=vec3f(cos(ax),0.,-sin(ax));
 let n=vec3f(sin(ax),0.,cos(ax));
 let up=vec3f(0.,1.,0.);
 let dir=in.pulse.w;
 let power=min(1.44,.52+.021*in.pulse.z);
 let aperture=vec2f(in.frame.x*.924-.056,in.frame.y-.069);
 let u=hinge*(s-uv.x*aperture.x-.027);
 let b=uv.y*aperture.y+.0345;
 let age=max(0.,t);
 let off=vec2f(u,b)-in.hit.xy;
 let k=hash(vec2f(id,in.frame.w));
 let h=hash(vec2f(id+.17,in.frame.w+piece));
 let delta=age-length(off)*.011;
 let lose=length(off*vec2f(.836,1.))<.826+.349*k;
 if(lose&&delta>0.&&in.pulse.z>=7.25){
   let energy=power*(1.234+.345*k)/(.71+length(off));
   let t1=delta;
   let gain=(1.-exp(-2.78*t1))*.35971;
   let su=sign(u-in.hit.x+.17*(h-.5));
   let vx=su*(1.49+2.5*k+.485*h)+in.hit.z*.22;
   let vy=.19*in.hit.w+(2.47*off.y+2.32*h-1.17)*energy;
   let vz=(1.73*energy+1.733+h*2.55)*dir;
   let a=su*(9.4+18.*h)*gain;
   let ca=cos(a);let sa=sin(a);
   let tilt=(12.*k-17.6*h)*gain;
   let xx=ca*e-sa*n;
   let yy=cos(tilt)*up+sin(tilt)*(ca*n+sa*e);
   let bottom=in.pulse.x-in.anchor.y+.016;
   let y=b+vy*t1-4.905*t1*t1;
   let bounce=max(0.,bottom-y);
   let t2=min(.31,bounce*.139);
   let settle=smoothstep(.015,1.54,bounce);
   let dx=unit(mix(xx,e,settle));
   let dy=unit(mix(yy,n,settle));
   // Let pieces land flat on the boards beyond the reveal.
   let level=select(max(y,bottom)+t2*(.31-t2)*4.9,y,dir*in.frame.z>0.);
   let centre=in.anchor.xyz+(u+gain*vx)*e+up*level+gain*vz*n;
   return Splinter(centre,dx,dy,min(1.,delta*64.));
 }
 // The moving inner end of a folding casement follows the timber.
 let swing=1.491-1.491*exp(-18.*power*age)*cos(17.5*age)+.118*sin(27.*age)*exp(-3.7*age);
 let limited=select(swing,1.51-.34*(swing-1.51),in.trim.x!=0.&&swing>1.51);
 let a=hinge*dir*limited;
 let slide=select(0.,2.*s*hinge*(cos(a)-1.),in.trim.x==-hinge);
 let right=cos(a)*e-sin(a)*n;
 let origin=in.anchor.xyz+e*(hinge*s+slide)+up*b+right*(u-hinge*s);
 return Splinter(origin,right,up,0.);
}
@vertex fn paneVertex(in:PaneFrame,@builtin(vertex_index)i:u32)->GlassPoint{
 let idx=i/12u;
 let col=idx%7u;
 let row=(idx/7u)%12u;
 let hinge=select(-1.,1.,idx>=84u);
 let id=f32(idx);
 let piece=i%12u/3u;
 let k=i%3u;
 let coord=vec2f(f32(col),f32(row));
 let centre=(coord+.5)/vec2f(7.,12.);
 let root=vec2f(hash(coord+in.frame.w),hash(coord-62.69))*.52-.26;
 let corner=(piece+select(0u,1u,k==2u))%4u;
 let elbow=vec2f(select(-.5,.5,corner==1u||corner==2u),select(-.5,.5,corner>1u));
 let key=select(root,elbow,k!=0u);
 let dims=vec2f((in.frame.x*.924-.056)/7.,(in.frame.y-.069)/12.);
 let v=key*dims;
 let current=breakPane(in,id,centre,hinge,f32(piece),in.pulse.y);
 let old=breakPane(in,id,centre,hinge,f32(piece),in.pulse.y-f.screen.w);
 let p=current.base+current.u*v.x+current.v*v.y;
 let prior=old.base+old.u*v.x+old.v*v.y;
 let rgb=vec3f(hash(coord+4.),hash(coord-37.),current.torn);
 let edge=vec3f(select(0.,1.,k==0u),select(0.,1.,k==1u),select(0.,1.,k==2u));
 return GlassPoint(f.clip*vec4f(p,1.),p,key,f.previous*vec4f(prior,1.),current.u,current.v,rgb,edge);
}
struct GlassOutput{
 @location(0) radiance:vec4f,
 @location(1) velocity:vec4f,
}
@fragment fn leadCame(v:GlassPoint)->GlassOutput{
 let q=v.st;
 let p=length(q);
 let pixel=clamp(fwidth(p),.001,.11);
 let lead=1.-smoothstep(.016-pixel,.018+pixel,abs(p-.481));
 let thick=1.-smoothstep(.062,.119,p);
 let edge=smoothstep(.34,.485,p);
 let glass=1.-smoothstep(.483,.5,p);
 let band=sin(p*70.+v.tint.x*8.+q.x+q.y*3.46);
 let lens=(.092+.236*edge-.62*thick+.027*band)*glass;
 let spark=min(v.fracture.y,v.fracture.z);
 let cut=v.tint.z*(1.-smoothstep(.005,.016+fwidth(spark),spark));
 let view=unit(f.eye.xyz-v.p);
 let normal=unit(cross(v.nx,v.ny)+v.nx*(lens*q.x+.079*(v.tint.x-.5))+v.ny*(lens*q.y+.069*(v.tint.y-.5)));
 let ray=reflect(-view,normal);
 let fresnel=.072+.672*pow5(1.-abs(dot(view,normal)));
 let facing=smoothstep(-.17,.64,ray.y);
 let flash=pow5(saturate(dot(ray,f.sun.xyz)));
 let sky=vec3f(.369,.517,.672)*(.27+.77*facing)+angularSky(ray).rgb*1.76;
 let sun=vec3f(.82,.654,.37)*flash*flash*flash;
 let tint=vec3f(.058,.113,.118)*(.48+.52*v.tint.y)+vec3f(.13,.071,.013)*(1.-glass);
 let body=tint*(1.+.16*band)+sky*(.434+fresnel)+sun*(.42+3.72*cut)*facing;
 let seam=vec3f(.023,.026,.022)+vec3f(.081,.083,.07)*facing*edge;
 let reflectance=mix(body,seam,lead)+cut*(vec3f(.37,.431,.427)+sky*2.);
 let alpha=clamp(.214+fresnel*.61+.151*edge+.159*thick+.24*cut+.751*lead,.1,.968);
 let speed=ndcToUv(v.prior.xy/max(.0001,v.prior.w))-v.clip.xy/f.screen.xy;
 return GlassOutput(vec4f(reflectance,alpha),vec4f(speed,v.prior.w,alpha));
}
