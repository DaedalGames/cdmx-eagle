// Transform from each survey object's authored frame. All five forms run
// in the same vertex path for the shadow, flood light, mirror and camera.
fn districtWind(p:vec3f,o:Instance,mode:u32,phase:f32,t:f32)->vec3f{
  if(mode==28u){
    let y=clamp((p.y-o.motion.z)*.099,.0,1.3);
    let pulse=.812*sin(o.motion.y*.225+o.motion.w*.147+t*1.2)+.386*cos(.217*p.z+t*1.883);
    let spray=.07*sin(p.x*3.122+p.y*.887+t*2.735);
    return (y*y*pulse+y*spray)*vec3f(.106,-.017,.07);
  }
  if(mode==29u){
    let weight=smoothstep(.741,1.688,p.y-o.motion.z);
    return weight*vec3f(.021*sin(t*1.201+phase),.008*cos(t*1.866+phase),.014*cos(t*1.028+phase));
  }
  if(mode==31u){
    let edge=1.-smoothstep(1.94,2.63,p.y-o.motion.z);
    let pulse=sin(t*1.139+phase+p.z*.828)+.36*sin(3.743*t+p.x*6.3);
    return edge*vec3f(.026,.057,.081)*pulse;
  }
  if(mode==30u){
    let heave=.052*sin(t*1.645+phase)+.031*cos(t*2.248-.78*phase);
    return vec3f(.026*sin(.87*t+phase),heave,.014*cos(t*1.41+phase));
  }
  return vec3f(0.);
}
// A leaf is fixed at its petiole. The free end follows the same gust in
// the shadow, mirror, history sample and main pass.
fn petiole(p:vec3f,uv:vec2f,t:f32)->vec3f{
  let phase=dot(p,vec3f(.737,2.321,.441));
  let fan=sin(t*2.186+phase)+.457*sin(t*4.012+3.71*phase);
  let flex=uv.y*(.32+.68*uv.y);
  let ripple=uv.x*cos(p.z*12.58+2.386*p.x+t*5.11);
  return (flex*fan)*vec3f(.008,.0021+.0031*ripple,.0053);
}
// The fold geometry holds the short stiff pleats. Only the free hem
// moves, shared by the sun map, mirror, primary and previous poses.
fn linenAir(p:vec3f,t:f32,w:f32)->vec3f{
  let gust=t*1.668+dot(p,vec3f(.527,.419,-.794));
  let rise=sin(2.48*gust+p.y*6.317+p.z*1.784);
  let fall=.86*sin(gust)+.49*rise+.213*sin(3.027*gust-3.86*p.x);
  return w*vec3f(.041*sin(1.721*gust)+.039*fall,.043*rise+.021*fall,-.108*fall);
}
fn historical(m:Mesh,o:Instance,mode:u32,original:u32,color:vec3f)->Placed{
  let p=movePoint(o,m.p);
  let a=vec3f(o.x.x,o.y.x,o.z.x);
  let b=vec3f(o.x.y,o.y.y,o.z.y);
  let c=vec3f(o.x.z,o.y.z,o.z.z);
  let n=unit(m.n.x*cross(b,c)+m.n.y*cross(c,a)+m.n.z*cross(a,b));
  var mat=select(original,u32(o.motion.x),original==0u);
  var uv=m.uv;
  var cloth=color*o.tint.rgb;
  // London window boxes have their origin on the sill. Keep one room
  // coordinate through the whole pane, including its rear-facing twin.
  // Separate the seed and shape into whole UV units so interpolated
  // boundaries never change the room. The glass in actual breakable
  // openings is a separate mesh with its own coordinates.
  if(mode==26u&&mat==76u&&original==0u&&abs(m.n.z)>.91&&length(b)>.48&&length(a)>.43&&length(c)<.23){
    let sill=vec2f(o.x.w+o.y.w*4.87,o.z.w-o.y.w*2.75);
    let seed=fract(dot(fract(sill*.491),vec2f(47.134,31.73)));
    let ratio=round(clamp(length(a)/length(b),.25,5.)*8.);
    uv=vec2f(32.+floor(seed*101.),ratio)+.5+vec2f(m.p.x*sign(m.n.z),m.p.y-.5)*.926;
  }
  // Projecting rows encode the exact aspect and casement address
  // on the four corners. A second range denotes timber shutters.
  if(mode==26u&&(original==76u||original==88u)&&m.uv.y>=128.){
    let address=floor(m.uv.x*.5);
    let ratio=floor((m.uv.y-128.)*.5);
    let st=m.uv-vec2f(2.*address,128.+2.*ratio);
    let corner=vec2f(o.x.w,o.z.w)+vec2f(2.837,.031)*address;
    let seed=fract(dot(fract(corner*.491),vec2f(47.134,31.73)));
    let scale=length(a)/max(.01,length(b));
    uv=vec2f(select(32.,160.,original==88u)+floor(seed*101.),round(ratio*scale))+.5+(st-.5)*.926;
    if(original==88u){mat=110u;}
  }
  // One 9 × 9 page. Reduce the logical plate IDs before writing the G-buffer.
  if(mat>=117u&&mat<190u){
    let plate=mat-117u;
    let tile=vec2f(vec2u(plate%9u,plate/9u));
    uv=(tile+.03125+vec2f(m.uv.x,1.-m.uv.y)*.9375)/9.;
    mat=117u;
  }
  // Keep clear clerestory glass below the G-buffer's seven-bit limit.
  if(mat>=190u&&mat<=194u){mat-=70u;}
  if(mode==27u&&original==0u){
    let style=u32(o.motion.z);
    let across=abs(m.n.x)>abs(m.n.z);
    let bays=select(u32(o.motion.x)&255u,u32(o.motion.x)>>8u,across);
    let floors=o.motion.y;
    let jetty=(style&32u)!=0u;
    if(abs(m.n.y)<.413){
      mat=select(96u,97u,jetty);
      uv=vec2f(m.uv.x*f32(bays),m.uv.y*select(floors,1.,jetty&&(style&8u)==0u));
    }else{mat=75u;}
  }
  // A single cut follows each instanced beam, including rotated
  // London jetties and Venetian oar posts. Leave end grain on the
  // original atlas and assign a repeatable offset per piece.
  if(mode==26u&&mat==75u){
    let seed=fract(vec2f(o.x.w,o.z.w)*vec2f(1.383,1.741)+o.y.w*.417);
    if(original==0u){
      let span=vec3f(length(a),length(b),length(c));
      let side=abs(m.n.xyz);
      let face=select(select(2u,1u,side.y>.739),0u,side.x>.739);
      let long=max(span.x,max(span.y,span.z));
      if(dot(side,span)<.887*long&&long>.156&&long<31.){
        uv=splitTimber(m.p*span,span,face,seed);
      }
    }else if(uv.x>=48.){uv+=seed;}
  }
  // An iron strap and its leaf share the same pintle. Preserve both
  // transforms for the shadow, reflections and the motion samples.
  if(mode==26u&&abs(m.joint.w)==24973){
    let right=m.joint.w>0;
    let turn=select(o.motion.xz,o.motion.yw,right);
    if(any(turn!=vec2f(0.))){
      let cs=cos(turn);
      let sn=sin(turn);
      let pin=vec2f(select(-.524,.524,right),.128);
      let v=m.p.xz-pin;
      let x=pin.x+v.x*cs+v.y*sn;
      let z=pin.y+v.y*cs-v.x*sn;
      let axis=vec3f(cs.x*m.n.x+sn.x*m.n.z,m.n.y,cs.x*m.n.z-sn.x*m.n.x);
      let norm=unit(axis.x*cross(b,c)+axis.y*cross(c,a)+axis.z*cross(a,b));
      return Placed(movePoint(o,vec3f(x.x,m.p.y,z.x)),norm,uv,cloth,mat,mode,
                    movePoint(o,vec3f(x.y,m.p.y,z.y)));
    }
  }
  if(mat==195u||mat==196u){mat-=70u;}
  if(mat==197u||mat==198u){mat-=79u;}
  if(m.joint.x==24990){
    let flex=m.rim.y;
    let now=linenAir(p,f.eye.w,flex);
    let prev=linenAir(p,f.eye.w-f.screen.w,flex);
    let side=unit(vec3f(.618,.0,.78));
    let slope=(linenAir(p+side*.067,f.eye.w,flex)-now)/.067;
    let normal=unit(n-side*dot(slope,n)*.83);
    return Placed(p+now,normal,uv,cloth,mat,mode,p+prev);
  }
  if(mat==123u){
    return Placed(p+petiole(p,uv,f.eye.w),n,uv,cloth,mat,mode,
                  p+petiole(p,uv,f.eye.w-f.screen.w));
  }
  let phase=o.motion.y*3.411-o.motion.w*7.89;
  let offset=districtWind(p,o,mode,phase,f.eye.w);
  let prior=districtWind(p,o,mode,phase,f.eye.w-f.screen.w);
  return Placed(p+offset,n,uv,cloth,mat,mode,p+prior);
}
