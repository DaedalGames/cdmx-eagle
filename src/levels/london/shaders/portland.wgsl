// St Paul's. All positions are in the survey, including when seen in
// a reflection or off the flight path. The stone returns light from
// real openings on both sides of the colonnade and under its eaves.
// Use the air occupied by the facing hemisphere of each carved point.
// The lookup lives on the vertex side. All sixteen fragment texture
// slots remain available for city water, relief, shadows and sky.
@group(1) @binding(10) var sanctuaryWall:texture_3d<f32>;
@group(1) @binding(11) var wallFilter:sampler;
fn glassReturn(p:vec3f,n:vec3f)->f32{
  let q=(p+.384*n-vesperMin)/vesperSize;
  if(any(abs(q-.5)>vec3f(.494))){return .0;}
  let t=textureSampleLevel(sanctuaryWall,wallFilter,q,0.);
  let incident=t.a*t.a*t.a*(1./.461);
  // The average direction already shortens when multiple openings
  // contribute. Lost length becomes a broad diffuse patch.
  let direction=2.*t.rgb-1.;
  let wrap=saturate(.21+1.43*(1.-length(direction)));
  let received=saturate((dot(direction,n)+wrap)/(1.+wrap));
  return sqrt(incident*(.167+.833*received));
}
const paulsCentre=vec2f(-25.05,-421.10);
fn opalRadius(p:vec3f)->f32{
  let a=p.xz-westOpal;
  let b=p.xz-southOpal;
  let c=p.xz-eastOpal;
  return sqrt(min(dot(a,a),min(dot(b,b),dot(c,c)))+square(p.y-dialY));
}
// An angular field follows the vertical cover rolls. Its narrow slope
// distribution sends a broken streak along the wet lead. The footprint
// at the crown tends continuously to the broad overcast.
// Two interfaces on beaten sheet. The sky and moving cloud break
// are the same optical field seen from the river and across the roofs.
// A dielectric water skin admits the remaining light twice through
// the surface to the rough lead underneath.
fn rolledLead(p:vec3f,n:vec3f,v:vec3f,f0:vec3f,rough:f32,film:f32)->vec3f{
  let r=reflect(-v,n);
  let nv=saturate(dot(n,v));
  let fresnel=pow5(1.-nv);
  let water=film*(.0204+.9796*fresnel);
  let lead=mix(f0,vec3f(1.-rough),fresnel);
  let seen=smoothstep(-.26,.23,r.y);
  let sky=wetSky(p,r,max(.085,rough*(1.-.62*film)));
  let underside=vec3f(.0048,.0041,.0043);
  return (water+square(1.-water)*lead)*mix(underside,sky,seen);
}
// A break in the cloud is a disc, rather than a point with an arbitrary
// minimum roughness. Project its solid angle into the tangent plane of
// microfacet normals (dA = nh dOmega / (4 hv)). Replace this little
// ellipse by the disc of equal area. The projected GGX density over the
// offset disc has a closed integral. Use the conjugate on the dim side
// to keep even a very small source well conditioned.
// At a low angle the footprint is elongated transverse to the plane of
// reflection. Parametrise the source by elevation in that plane (t) and
// sine of the angle out of it (q). The area measure is simply dt dq.
// Restrict t to the visible cap above the horizon. Sample about the
// mirror direction, not the centre of the source. This also keeps the
// bright, narrow signal of the water layer as the light grazes a fold.
fn leadDisc(n:vec3f,v:vec3f,l:vec3f,rough:f32,f0:vec3f,solid:f32)->vec3f{
  let nl=dot(n,l);
  let ca=1.-solid*(.5/PI);
  let s2=1.-ca*ca;
  if(nl<= -sqrt(s2)){return vec3f(.0);}
  let nv=clamp(dot(n,v),.011,1.);
  let toward=dot(l,2.*nv*n-v);
  let raking=smoothstep(.54,.78,toward)*(1.-smoothstep(.61,.91,nv));
  var circular=vec3f(.0);
  if(raking<1.){circular=roundDisc(n,v,l,rough,f0,solid);}
  if(raking<=.0){return circular;}
  let side=unit(v-n*nv);
  let w=dot(l,cross(side,n));
  let h=sqrt(max(1.e-6,1.-w*w));
  let centre=atan2(nl,-dot(l,side));
  let halfAngle=asin(min(1.,sqrt(s2)/h));
  let mirror=asin(nv);
  let alpha=max(.0064,rough*rough);
  let a=alpha*alpha;
  let b=1.-a;
  let near=atan((max(.0,centre-halfAngle)-mirror)/(2.*alpha));
  let far=atan((centre+halfAngle-mirror)/(2.*alpha));
  let node=array<f32,6>(-.9324695142,-.6612093865,-.2386191861,.2386191861,.6612093865,.9324695142);
  let weight=array<f32,6>(.1713244924,.3607615730,.4679139346,.4679139346,.3607615730,.1713244924);
  var sum=vec3f(.0);
  let nvSmith=sqrt(nv*nv*b+a);
  for(var j=0u;j<6u;j++){
    let u=tan(.5*(near+far+node[j]*(far-near)));
    let t=mirror+2.*alpha*u;
    let c=h*cos(centre-t);
    let d=c*c+w*w;
    let span=c*sqrt(max(.0,d-ca*ca));
    let edge=(vec2f(w*ca)+vec2f(-span,span))/d;
    // At fixed t the GGX denominator is approximately linear in q².
    // Take its tangent on the nearest ray in the chord and integrate
    // the resulting squared Lorentzian analytically to both edges.
    let q=clamp(.0,edge.x,edge.y);
    let axial=sqrt(max(.00001,1.-q*q));
    let join=cos(mirror+t);
    let len2=max(.00001,2.*(1.-join*axial));
    let st=sin(t);
    let nl0=st*axial;
    let angle=nv+nl0;
    let halfLength=.5*sqrt(len2);
    let slope=max(.0001,b*(angle/len2)*(st+join*angle/len2)/axial);
    let base=max(a,1.-b*angle*angle/len2-slope*q*q);
    let k=sqrt(slope/base);
    let end=edge*k;
    let arc=atan2(end.y-end.x,1.+end.x*end.y);
    let tail=end/(1.+end*end);
    let ggx=(arc+tail.y-tail.x)*(.5*a/PI)/(base*base*k);
    let mask=.5/(nl0*nvSmith+nv*sqrt(nl0*nl0*b+a)+1e-7);
    let F=mix(f0,vec3f(1.),pow5(1.-halfLength));
    sum+=F*(weight[j]*(1.+u*u)*ggx*mask*nl0);
  }
  return mix(circular,sum*(alpha*(far-near)/solid),raking);
}
fn roundDisc(n:vec3f,v:vec3f,l:vec3f,rough:f32,f0:vec3f,solid:f32)->vec3f{
  let nl=dot(n,l);
  if(nl<=.0){return vec3f(.0);}
  let nv=max(.011,dot(n,v));
  let h=unit(v+l);
  let nh=saturate(dot(h,n));
  let hv=max(.001,dot(h,v));
  let a=square(max(.0064,square(rough)));
  let b=1.-a;
  let r=b*solid*nh/(4.*PI*hv);
  let z=a+b*(1.-nh*nh)-r;
  let root=sqrt(z*z+4.*a*r);
  var D=.0;
  if(z<.0){D=.5*(1.-z/root)/(PI*r);}
  else{D=2.*a/(PI*root*(root+z));}
  let mask=.5/(nl*sqrt(nv*nv*b+a)+nv*sqrt(nl*nl*b+a)+1e-7);
  return mix(f0,vec3f(1.),pow5(1.-hv))*(D*mask*nl);
}
// Angle of each rain-washed ashlar joint, in metres on the current
// face. The cylindrical runs divide evenly around the crossing. Flat
// faces share the cathedral axes, so seams turn with the cornice.
fn pointing(p:vec3f,N:vec3f,dx:vec3f,dy:vec3f,key:u32,grit:vec3f)->vec4f{
  let delta=p.xz-paulsCentre;
  let r=length(delta);
  let horizontal=unit(vec3f(N.z,.00001,-N.x));
  let axis=vec2f(.996474,-.083901);
  let forward=vec2f(-axis.y,axis.x);
  let u=select(axis,forward,abs(dot(N.xz,axis))>.71);
  let roundTower=r<23.6&&p.y>50.4;
  let winding=atan2(delta.y,delta.x)*(128./TAU);
  let run=select(dot(p.xz,u)*.941,winding,roundTower);
  let step=select(.492,.354,key==815u);
  let course=(p.y-14.8)/step;
  let v=course+.022*(grit.y-.5);
  let row=floor(v);
  let s=run+.51*(row-2.*floor(.5*row))+.187*hash(vec2f(-9.,row));
  let h=s+.027*(grit.x-.5);
  let number=floor(h);
  let blockTone=hash(vec2f(number,row));
  let offset=fract(vec2f(h,v))-.5;
  let joints=.5-abs(offset);
  let frequency=select(.941,128./(TAU*max(.1,r)),roundTower);
  let width=max(vec2f(.002),.66*vec2f(frequency*(abs(dot(dx,horizontal))+abs(dot(dy,horizontal))),
                         (abs(dx.y)+abs(dy.y))/step));
  let thickness=vec2f(.0093*frequency,.0081/step)*(.83+.411*grit.z);
  // Integrate, including a fractional footprint of a sub-pixel seam.
  let shade=saturate((min(joints+width,thickness)-max(joints-width,-thickness))/(2.*width));
  let ridge=1.-smoothstep(.0*width,.014+thickness+width,joints);
  let fade=1.-smoothstep(.08,.45,max(width.x,width.y));
  let edge=sign(offset)*ridge*fade;
  let joint=max(shade.x,shade.y);
  return vec4f(edge,joint*fade,(blockTone-.5)*fade);
}
// Coordinates behind the glass in the basis (right, up, inward).
// In the built walk the pendant and its light are one fitting. Use the
// wrapped bay number on both sides of the azimuth seam.
fn pendant(number:u32)->vec3f{
  let j=f32(number);
  let seed=hash(vec2f(j,.743));
  return vec3f(1.781*(seed-.5),.091+.653*hash(vec2f(75.,j)),.516+.342*seed);
}
// Nusselt's analogue. Project each edge of the bright pane onto the
// hemisphere of the receiving stone. The boundary of the clipped
// polygon sometimes contains a fifth arc along the horizon.
fn revealArc(a:vec3f,b:vec3f,n:vec3f)->f32{
  let v=cross(a,b);
  let e=length(v);
  return dot(n,v)*atan2(e,dot(a,b))/max(1.e-9,e);
}
fn revealFactor(q:vec3f,n:vec3f)->f32{
  let a=vec3f(atticHalf.x,.0,.0);
  let b=vec3f(.0,atticHalf.y,.0);
  let corners=array<vec3f,4>(q-a-b,q+a-b,q+a+b,q-a+b);
  var start=q;var end=q;
  var integral=.0;
  var last=corners[3];
  var h=dot(last,n);
  for(var j=0u;j<4u;j++){
    let next=corners[j];
    let d=dot(next,n);
    if(h>.0&&d>.0){
      integral+=revealArc(last,next,n);
    }else if(h>.0||d>.0){
      let edge=mix(last,next,h/(h-d));
      if(d>.0){
        start=edge;
        integral+=revealArc(edge,next,n);
      }else{
        end=edge;
        integral+=revealArc(last,edge,n);
      }
    }
    last=next;h=d;
  }
  return saturate((integral+revealArc(end,start,n))/(2.*PI));
}
// Within a hand's breadth of the glass, interpolating a value between
// the two lintel corners misses nearly all of its light in the middle.
// Resolve the near field of the area emitter on the actual wet normal.
fn revealLight(p:vec3f,n:vec3f,az:f32,incident:f32)->f32{
  let q=p.xz-paulsCentre;
  let r2=dot(q,q);
  if(abs(p.y-atticAxis.y)>1.29||r2<264.54||r2>289.4){return incident;}
  let bay=floor((az+.084)*(32./TAU)+.5);
  let a=bay*(TAU/32.)-.084;
  let axis=vec2f(cos(a),sin(a));
  let tangent=vec2f(axis.y,-axis.x);
  let local=vec2f(dot(q,tangent),p.y-atticAxis.y);
  let z=dot(q,axis)-atticAxis.x-.016;
  let beyond=abs(local)-atticHalf;
  let rim=max(beyond.x,beyond.y);
  if(z<.004||z>.62||rim>.21){return incident;}
  let normal=vec3f(dot(tangent,n.xz),n.y,-dot(axis,n.xz));
  let coverage=revealFactor(vec3f(-local,z),normal);
  let flux=atticLight[u32(i32(bay)+32)&31u];
  let L=flux*(12.4*1.32)/(PI*4.*atticHalf.x*atticHalf.y);
  let w=smoothstep(.004,.055,z)*(1.-smoothstep(.424,.62,z))*(1.-smoothstep(.11,.21,rim));
  // Retain the diffuse return from the interior stone and the other
  // openings. The glazing bars remove part of the projected area.
  return mix(incident,.17*incident+L*.83*coverage,w);
}
// A source of radius 113 mm behind two faces of crown glass. Trace
// through the opening first, then the two upright and three horizontal
// glazing bars. The iron throws a penumbra on the stone and on the
// brass of the rebate. The area term for the luminous glass is separate.
fn pendantStone(p:vec3f,n:vec3f,v:vec3f,diff:vec3f,f0:vec3f,rough:f32,az:f32,px:f32)->vec3f{
  let q=p.xz-paulsCentre;
  let r2=dot(q,q);
  if(abs(p.y-atticAxis.y)>1.49||r2<264.5||r2>321.){return vec3f(.0);}
  let bay=floor((az+.084)*(32./TAU)+.5);
  let a=bay*(TAU/32.)-.084;
  let axis=vec2f(cos(a),sin(a));
  let tangent=vec2f(axis.y,-axis.x);
  let number=u32(i32(bay)+32)&31u;
  let source=pendant(number);
  let local=vec2f(dot(q,tangent),p.y-atticAxis.y);
  let z=dot(q,axis)-atticAxis.x;
  if(z<=.009){return vec3f(.0);}
  let dz=z+source.z;
  let step=(source.xy-local)/dz;
  let towards=(source.x-local.x)*tangent-dz*axis;
  let beam=vec3f(towards.x,source.y-local.y,towards.y);
  let span=dot(beam,beam);
  let l=beam*inverseSqrt(span);
  let side=dot(l,n);
  if(side<=.0){return vec3f(.0);}
  let hit=local+step*z;
  let penumbra=.0013+(.113*z+.385*min(.08,px)*source.z)/dz;
  let corner=atticHalf-abs(hit);
  let open=smoothstep(-penumbra,penumbra,min(corner.x,corner.y));
  if(open<=.0){return vec3f(.0);}
  let lip=atticHalf+vec2f(.108,.087)-abs(local+step*max(.0,z-.409));
  let exterior=mix(1.,smoothstep(-penumbra,penumbra,min(lip.x,lip.y)),smoothstep(.408,.47,z));
  let uv=abs(local+step*max(.0,z-.035));
  let width=vec2f(.019,.017);
  let bar=abs(vec2f(uv.x-atticHalf.x/3.,min(uv.y,abs(uv.y-.5*atticHalf.y))));
  let iron=saturate(.5+(width-bar)*(.5/penumbra))-saturate(.5-(width+bar)*(.5/penumbra));
  let gate=open*exterior*(1.-iron.x)*(1.-iron.y);
  let fresnel=.0702+.9298*pow5(1.-saturate(dz*inverseSqrt(span)));
  let sheet=vec3f(.926,.877,.803)*max(.0,.863-fresnel);
  let incoming=vec3f(1.,.483,.126)*sheet*sheet*(gate*atticLight[number]*(142./(4.*PI))/span);
  let blur=sqrt(sqrt(min(1.,square(square(rough))+.25*square(.113)/span)));
  return incoming*(diff*(side/PI)+distribution(n,v,l,blur,f0));
}
// The sash is at the outer face of the drum. Carry an actual ray through
// the crown glass, past the handrail and braces into the light well.
// All the panes in a bay see the same globe and the same stretch of walk.
fn upperWindow(p:vec3f,v:vec3f,bay:f32,px:f32,wash:vec4f,grit:vec4f,cloud:f32)->vec3f{
  let a=bay*(TAU/32.)-.084;
  let outward=vec2f(cos(a),sin(a));
  let right=vec2f(outward.y,-outward.x);
  let local=vec2f(dot(p.xz-paulsCentre,right),p.y-atticAxis.y);
  let number=u32(i32(bay)+32)&31u;
  let flux=atticLight[number];
  let facing=saturate(dot(v.xz,outward));
  let cell=local/(2.*atticHalf)*vec2f(3.,4.)+vec2f(1.5,2.);
  let pane=hash(floor(cell)+vec2f(f32(number)*4.,.07));
  let ripple=(grit.ab-.5)*.073+(wash.rg-.5)*.041+.013*(pane-.5);
  let d=ripple-vec2f(dot(v.xz,right),v.y)/max(.12,facing);
  let soft=clamp(.011+.508*px+.0027*dot(d,d),.011,.29);
  let q=local+.263*d;
  let rail=abs(q.y+.442)-.042;
  let post=max(q.y+.417,min(abs(q.x+1.21),abs(q.x-.134))-.035);
  let bars=smoothstep(-soft,soft,min(rail,post));
  let behind=local+1.645*d;
  let wall=local+1.426*d;
  let x=abs(fract(wall.x/2.89+.5)-.5)*2.89;
  let rib=abs(x-1.398)-.105;
  let joist=abs(wall.y-1.217)-.108;
  let brace=max(abs(x+.544*wall.y-1.202)-.072,abs(wall.y-.426)-.79);
  let framing=smoothstep(-soft,soft,min(rib,min(joist,brace)));
  let jet=pendant(number);
  let bulb=local+d*jet.z-jet.xy;
  let stem=max(.118-bulb.y,abs(bulb.x)-.017);
  let hood=max(abs(bulb.y-.113)-.045,abs(bulb.x)+.74*(bulb.y-.113)-.151);
  let shade=smoothstep(-soft,soft,min(stem,hood));
  let dist=length((bulb+vec2f(0.,.016))*vec2f(1.,.767));
  let orb=(1.-smoothstep(.099-soft,.099+soft,dist))/(1.+26.*soft*soft);
  let roomColour=vec3f(1.,.483,.126);
  let flame=.988+.012*sin(f.eye.w*9.73+bay*4.104);
  let angle=.0702+.9298*pow5(1.-facing);
  let opacity=min(1.,.137+angle);
  let tint=vec3f(.926,.877,.803)*(1.-opacity);
  // The pendant illuminates the supporting iron and plaster behind
  // the glass. Also include room return after the first reflection.
  let offsetToWall=vec3f(behind-jet.xy,1.645-jet.z);
  let distance2=dot(offsetToWall,offsetToWall);
  let incident=(142./(4.*PI*PI))*offsetToWall.z*inverseSqrt(distance2)/distance2;
  let wallLight=(.188+.31*incident)*(.14+.86*framing)*(.18+.82*shade);
  let well=roomColour*wallLight+vec3f(1.,.592,.213)*(23.7*orb*shade*flame);
  let through=tint*tint*well*(.11+.89*bars);
  // Clouded spots emit from both surfaces. The rear interface is
  // viewed through the front one. Keep this separate from the lining.
  let localLight=vec3f(local-jet.xy,jet.z);
  let reach=dot(localLight,localLight);
  let pool=.042*(142./(4.*PI*PI))*jet.z*inverseSqrt(reach)/reach;
  let glass=vec3f(1.,.453,.16)*opacity*(1.+tint)*cloud*(3.21+pool);
  return (through+glass)*flux*smoothstep(.0,.117,facing);
}
// Approximate the integral of the reflection cone over a glowing
// rectangular aperture. Clipping at the edges of the window is done
// separately along its width and height. Real shadows on the receiver
// (including the carved surrounds and the rail) supply the mask.
fn galleryShine(p:vec3f,n:vec3f,v:vec3f,f0:vec3f,rough:f32,lit:f32)->vec3f{
  let q=p.xz-paulsCentre;
  let r2=dot(q,q);
  if(p.y<69.4||p.y>79.3||r2<264.54||r2>490.||lit<.000013){return vec3f(.0);}
  let ray=reflect(-v,n);
  let along=dot(q,ray.xz);
  let aa=max(.012,dot(ray.xz,ray.xz));
  let hit=(-along-sqrt(max(.0,square(along)-aa*(r2-square(atticAxis.x)))))/aa;
  let projected=q+ray.xz*clamp(hit,.0,7.);
  let bay=floor((atan2(projected.y,projected.x)+.084)*(32./TAU)+.5);
  let a=bay*(TAU/32.)-.084;
  let axis=vec2f(cos(a),sin(a));
  let face=-dot(axis,ray.xz);
  let reach=(dot(axis,q)-atticAxis.x)/max(.041,face);
  if(reach<.001||reach>10.||face<.006){return vec3f(.0);}
  let b=vec2f(dot(q+ray.xz*reach,vec2f(axis.y,-axis.x)),p.y+ray.y*reach-atticAxis.y);
  let w=(.037+1.23*square(rough))*reach+.021;
  let spread=w*(1.+abs(vec2f(dot(ray.xz,vec2f(axis.y,-axis.x)),ray.y))*(1.-face)/max(.1,face));
  let x=(b+atticHalf)/spread;
  let y=(b-atticHalf)/spread;
  let coverage=.5*(x*inverseSqrt(1.+x*x)-y*inverseSqrt(1.+y*y));
  let energy=atticLight[u32(i32(bay)+32)&31u];
  let admitted=saturate(19.*sqrt(lit/(.028+energy)));
  let cone=smoothstep(.006,.169,face)*coverage.x*coverage.y;
  let spec=mix(f0,vec3f(1.),pow5(1.-saturate(dot(n,v)))*(.986-.62*rough));
  return spec*vec3f(1.,.469,.143)*energy*cone*admitted;
}
fn ringersStone(p:vec3f,n:vec3f,N:vec3f,v:vec3f,diff:vec3f,f0:vec3f,rough:f32)->vec3f{
  let first=bellStart(p);
  let point=p+.011*N;
  var sum=vec3f(.0);
  for(var i=first;i<first+12u;i++){
    let u=ringer[i].xyz-point;
    let d2=dot(u,u);
    if(d2>=324.){continue;}
    let r=sqrt(d2);
    let ray=u/max(.0001,r);
    let cosine=dot(ray,N);
    if(cosine< -.03){continue;}
    let power=bellPower(i,-u,r,true);
    if(power<=.0){continue;}
    let flux=power/max(ringerRadius*ringerRadius,d2);
    let broad=sqrt(sqrt(min(1.,square(square(rough))+.25*square(ringerRadius/max(.11,r)))));
    let gloss=distribution(n,v,ray,broad,f0);
    sum+=flux*(diff*(max(.0,dot(n,ray))/PI)+gloss)*smoothstep(-.03,.053,cosine);
  }
  let bounce=bellBounce(p+.172*N,n.y);
  return (sum+diff*(bounce/PI))*ringerGas;
}
// Partial shadows of the two 30 metre sources come from the world
// volume. Project each incident disk on the rain-disturbed normal.
// The wider lobe approximates the apparent size reflected on a wet film.
fn yardStone(m:Stone,n:vec3f,v:vec3f,diff:vec3f,f0:vec3f,rough:f32)->vec3f{
  var result=diff*(m.measure.w/PI);
  if(m.measure.z!= -1.25){
    for(var i=0u;i<2u;i++){
      if(m.uv[i]<=.0001){continue;}
      let beam=yardBeam(m.p,i,m.uv[i]);
      if(beam.energy<=0.){continue;}
      let blur=sqrt(sqrt(min(1.,square(square(rough))+.21*square(beam.sine))));
      let gloss=distribution(n,v,beam.axis,blur,f0);
      result+=beam.energy*(diff*(diskCosine(beam,n)/PI)+gloss);
    }
  }
  return result*yardColour;
}
fn cathedralLight(m:Stone,film:ptr<function,f32>)->vec3f{
  let p=m.p;
  let v=unit(f.eye.xyz-p);
  let N=unit(m.n)*select(-1.,1.,dot(m.n,v)>=0.);
  let dx=dpdx(p);
  let dy=dpdy(p);
  let px=max(length(dx),length(dy));
  let key=m.mat;
  let mat=matter[key];
  let darkMetal=key==795u||key==816u||key==922u||key==910u;
  let engraving=key==119u||key==120u||key==125u;
  let lead=(key>=797u&&key<=802u)||key==814u||key==807u;
  let mosaic=key>=911u&&key<=921u;
  let gilding=key==805u;
  let limestone=mat.period.w>=0.&&!lead;
  // The angular weather and interreflection terms were traced on the
  // standing fabric. These are sky aperture, near aperture blended with
  // oblique rain access, and the square root of the warm incident flux.
  let access=saturate(m.color.x);
  let reach=saturate(m.color.y);
  let service=square(m.color.z)/3.65;
  let scale=mat.period.xyz;
  let uv=uvLocal(p/scale,N);
  let du=dpdx(uv);
  let dv=dpdy(uv);
  let span=abs(dpdx(m.measure.xy))+abs(dpdy(m.measure.xy));
  let under=rainField(p,dx,dy,vec3f(.049,.023,.048));
  let wash=rainField(p+vec3f(.098,.0,-.064)*(under.r-.5),dx,dy,vec3f(.36,.028,.368));
  let grit=rainField(p.yzx,dx.yzx,dy.yzx,vec3f(.51,1.77,1.67));
  let plumb=uvLocal(p/select(1.795,1.103,lead||darkMetal),N);
  let pu=dpdx(plumb);
  let pv=dpdy(plumb);
  if(m.measure.z== -1.875){return burnerSurface(m,N,v,grit,film);}
  let high=smoothstep(20.,61.,p.y);
  let sky=smoothstep(-.84,.79,N.y);
  let exposed=saturate(.68*reach+.45*access);
  let sheet=saturate(.17+.887*reach+.28*N.y+.526*(wash.g-.49)+.32*(under.g-.5));
  let streak=.62*wash.r+.38*under.r;
  // At fifty metres the rain streaks and the joints cross at the width of a pixel and the wall looks woven. Let both settle there.
  let afar=smoothstep(.016,.046,px)*(1.-smoothstep(76.,82.,p.y));
  let soil=mix(smoothstep(.324,.693,.75*streak+.25*grit.r),.36+.36*smoothstep(.30,.72,under.r),.62*afar);
  var albedo=mat.base.rgb;
  var metal=mat.hearth.w;
  var rough=mix(mat.base.w,mat.day.w,sheet);
  var n=N;
  if(m.measure.z< -1.5){
    let plate=matter[u32(m.measure.y)];
    albedo=mix(plate.base.rgb,albedo,m.measure.x);
    metal=mix(plate.hearth.w,metal,m.measure.x);
    rough=mix(mix(plate.base.w,plate.day.w,sheet),rough,m.measure.x);
  }
  if(limestone){
    let s=i32(mat.period.w);
    let face=textureSampleGrad(atlas,repeatTex,uv,s,du,dv);
    let tooth=textureSampleGrad(surface,repeatTex,uv,s,du,dv);
    let raw=face.rgb*mat.scale.rgb;
    let weather=mix(vec3f(.44,.417,.384),vec3f(1.25,1.246,1.215),soil);
    let glaze=select(.64,.88,key==812u||key==815u);
    albedo=mix(albedo,raw,glaze);
    let accretion=saturate(.91*(1.-reach)+.2*(1.-access));
    let burn=mix(vec3f(1.),vec3f(.592,.566,.538),accretion);
    albedo*=weather*burn*(1.-.117*sheet);
    // A thick drip escaping the soot can preserve a nearly white arris.
    albedo*=1.+.46*smoothstep(.49,.72,wash.g)*exposed;
    albedo*=vec3f(.977,.989,1.059);
    let slope=(tooth.rg-.5)*mix(.361,.664,saturate(mat.wear.y*300.));
    n=bump(N,dx,dy,du,dv,slope+.066*(grit.ba-.5));
    rough=clamp(rough-.187*sheet+.224*(tooth.b-.5)+.164*(wash.g-.5),.231,.789);
    if(abs(N.y)<.741&&px<.27){
      let t=unit(vec3f(N.z,.0,-N.x));
      let j=pointing(p,N,dx,dy,key,grit.rgb);
      let strength=select(.284,1.,key==812u||key==815u)*(1.-.55*afar);
      let lime=strength*j.z;
      let slope=.169*strength*(t*j.x+cross(t,N)*j.y);
      n=unit(n+slope);
      albedo*=(1.-.58*lime)*(1.+.32*j.w*strength);
      rough=mix(rough,.718,lime);
    }
  }
  if(lead){
    let run=rainField(p+vec3f(0.,.186*f.eye.w,.0),dx,dy,vec3f(1.19,.096,1.19));
    let blue=mix(vec3f(.731,.721,.676),vec3f(.789,.956,1.16),soil);
    albedo*=blue*(.84+.49*wash.g);
    let crown=smoothstep(79.8,87.,p.y);
    let tangent=unit(vec3f(N.z,.0001,-N.x));
    let up=cross(tangent,N);
    let folds=atan2(p.z-paulsCentre.y,p.x-paulsCentre.x);
    let flute=sin(192.*(folds+.084)+.53*wash.g);
    let beat=.115*(wash.b-.5)+.128*(grit.b-.5)+.057*(run.g-.5)+.041*flute*crown;
    let bend=.061*(wash.a-.5)+.084*(grit.a-.5);
    n=unit(N+(tangent*beat+up*bend)*(.6+.4*crown));
    rough=clamp(rough+.053-.137*sheet+.109*(run.r-.5)+.181*(wash.r-.5)+.049*smoothstep(.016,.21,px),.187,.604);
    metal=max(metal,.46);
  }
  if(gilding){
    albedo*=vec3f(1.226,1.072,.876)*(.72+.67*wash.g);
    rough=.218+.123*(grit.g-.5);
  }
  let close=highWalk(p);
  var shellRough=.317;
  var crownWash=1.;
  if(close&&(limestone||lead||darkMetal||key==806u)){
    let runoff=textureSampleGrad(surface,repeatTex,plumb,i32(textureNumLayers(surface))-1,pu,pv);
    let slope=(runoff.rg-.5)*vec2f(-.5814,.5814);
    n=bump(n,dx,dy,pu,pv,slope);
    let filmWidth=clamp(.0087+.871*runoff.b,.088,.421);
    shellRough=select(filmWidth,.464*runoff.b+.0462,lead||darkMetal);
    rough=mix(rough,select(.134+.923*runoff.b,.072+.686*runoff.b,lead||darkMetal),.817);
    // A second period carries the finer streaks that persist after
    // filtering the pigment onto the pitched and cylindrical faces.
    let down=vec2f(2.677,.464);
    let pore=textureSampleGrad(surface,repeatTex,plumb*down,i32(textureNumLayers(surface))-1,pu*down,pv*down);
    let rainLine=clamp((pore.a-.507)*.865+(runoff.a-.548)*1.221,-.442,.578);
    let exposed=1.-smoothstep(.024,.143,px);
    albedo*=max(.27,.907+mix(.831*(runoff.a-.553),rainLine,exposed));
    if(key==806u){crownWash=runoff.a;}
  }
  var lit=mat.hearth.rgb;
  let ring=p.xz-paulsCentre;
  let az=atan2(ring.y,ring.x);
  if(mosaic){
    let bay=floor(az*(32./TAU)+.43);
    let w=hash(vec2f(bay,floor(p.y*.0361)));
    let wave=wash.g*.48+grit.r*.52;
    lit*=mix(vec3f(.944,.698,.493),vec3f(1.,1.027,1.18),w)*(.31+.69*wave);
    lit*=.64+.31*pow(saturate(dot(N,v)),.42);
  }
  if(key==121u){
    // Three opal dials recessed behind the separate brass hands,
    // radial muntins, pierced numeral ring and stone archivolts.
    let d=opalRadius(p);
    let centre=.88+.243*exp(-square((d-.84)*1.39));
    let edge=1.-.51*smoothstep(1.21,1.79,d);
    // Use the actual opal source of the projected light field. The
    // brass hands are distinct geometry and intercept its light.
    lit=mat.hearth.rgb*edge*centre*(.863+.162*wash.g+.101*grit.g);
  }
  if(key==806u&&p.y>73.){
    let bay=floor((az+.084)*(32./TAU)+.5);
    if(p.y<80.){
      lit=upperWindow(p,v,bay,px,wash,grit,crownWash);
      rough=.137+.104*grit.y;
      n=unit(n+.121*(grit.rgb-.5)+.043*(wash.rgb-.5));
    }else{
      let panes=.32+.593*wash.g+.237*grit.r;
      lit=vec3f(.031,.016,.007)*(.12+.88*hash(vec2f(bay,64.)))*panes;
    }
  }
  if(m.measure.z== -1.25){
    lit*=aisleWindow(p,unit(m.n),v,m.measure.xy,m.uv,span);
    metal=.194;
    rough=.147+.15*rough;
  }
  let diff=albedo*(1.-metal);
  let f0=mix(vec3f(mix(.041,.0204,sheet)),albedo,metal);
  let d=f.sun.xyz;
  let ndl=max(.0,dot(n,d));
  let w=unit(vec3f(-.295,.65,.704));
  let oblique=max(.0,dot(n,w));
  // Blue overhead, narrower light through the southern break, warm
  // ground return from the gas below. The two skies can be seen above
  // the brow even as a high balustrade blocks the direct moon.
  let ambient=vec3f(.014,.023,.039)*(.326+.674*sky);
  let opening=vec3f(.045,.071,.111)*oblique*(.54+.49*soil);
  // Gas streets below a cold cloud deck. The ground and fog light the
  // undersides of the projections. Falloff is continuous with height.
  let wall=1.-saturate(abs(n.y));
  let warmWest=unit(vec3f(-.665,-.546,.445));
  let facing=saturate(dot(n,warmWest)*.86+.14);
  let bounce=vec3f(.047,.0224,.009)*(.116+.41*wall+.721*facing)*(1.-.68*smoothstep(38.,96.,p.y));
  let skylight=(ambient+opening+.407*nightScatter(n))*(.085+.915*access)*(.722+.278*high);
  let moon=select(.0,visibility(p,N)*solarDimmer(p),ndl>.0);
  let dim=moon*(.137+.22*access);
  let light=f.beam.rgb*f.params.y;
  // The oxidised substrate under smooth metal receives less diffuse
  // light. Bare copper has no diffuse component.
  let base=select(1.,1.-metal,lead||darkMetal||gilding);
  let radiance=(skylight+bounce*sqrt(.013+reach*access)+dim*ndl*light/PI)*diff*base;
  let cap=select(.324,.443,N.y>.834);
  let gloss=distribution(n,v,d,max(cap,rough),f0);
  let edge=distribution(n,v,w,max(.474,rough),f0);
  var highlight=light*(dim*gloss+vec3f(.099,.132,.196)*edge*access*base);
  if(lead){
    // The broad .4 radian skylight in the west-front cast. The folded
    // ribs and the flatter adjoining sheets reflect the same opening.
    // Project the same breach as the sky and river onto the ribs.
    // The south-east opening in the gallery study was on the camera
    // side of the dome, placing a white reflection opposite the key.
    let overcastSky=stormSeason();
    let axis=select(westRift,d,overcastSky);
    let incident=select(ludgateLight,light*(.073+.67*moon),overcastSky);
    let roughLead=clamp(mat.day.w+.414*(grit.g-.52),.184,.59);
    let slope=unit(mix(N,n,.381));
    let patina=leadDisc(slope,v,axis,roughLead,mix(vec3f(.04),mat.base.rgb,metal),
        select(.12524539,.0212,overcastSky));
    highlight=incident*patina*smoothstep(.0,.66,access);
  }
  let scatter=rolledLead(p,n,v,f0,rough,sheet);
  let cover=smoothstep(.0,.73,access)*(.47+.53*reach);
  let skyReturn=scatter*cover;
  // Use the measured second bounce together with the analytic
  // projected area of the adjacent nave lights for glossy highlights.
  let reflection=surfaceLamps(p,n,v,diff*.54,rough,f0,.0,false);
  let upper=smoothstep(69.,71.4,p.y)*(1.-smoothstep(77.,81.,p.y));
  let split=service*(.87+.103*upper)+square(m.radius)*(.581+.381*upper);
  let gold=galleryShine(p,n,v,f0,rough,split);
  let returned=(1.033*diff+.111*f0)*split*vec3f(1.,.439,.158);
  var stone=radiance+highlight+skyReturn+reflection+returned+gold;
  // Visibility from each measured opening is already in its flux.
  // Camera contact only attenuates unresolved ambient and returns
  // whose paths lack that geometric information.
  var unresolved=skyReturn+highlight;
  var galleryReturn=vec3f(.0);
  if(close){
    let band=1.-smoothstep(7.3,13.47,abs(p.y-walkCentre.y));
    let fade=band*(1.-smoothstep(8.,13.4,abs(length(ring)-22.179)));
    // In the sheltered gallery the sky is visible through the
    // columns. Use the same opening as the droplets. The warm return
    // arrives from the measured windows and the street disks below.
    let shone=distribution(n,v,highKey,max(.176,shellRough),f0)*highLight;
    let open=keyOpening(p+.04*N);
    let cold=(diff*highLight*(max(.0,dot(n,highKey))/PI)+shone)*open;
    let canopy=highFieldPower(p)*overcastDiffuse(n)*(.085+.915*access);
    let main=canopy*diff*base+.453*skyReturn+reflection;
    // Secondary return from the high windows and the sheltered drum.
    // It carries through the capitals below the lip of the gallery.
    let openingFlux=revealLight(p,n,az,1.48*split);
    let room=(1.033*diff+.111*f0)*openingFlux*vec3f(1.,.439,.158)+gold*.901;
    galleryReturn=cloisterStone(p,n,N,v,diff,f0,rough,shellRough,px);
    let pendantReturn=pendantStone(p,n,v,diff,f0,rough,az,px);
    stone=mix(stone,main+room+.89*cold+galleryReturn+pendantReturn,fade);
    unresolved=mix(unresolved,main-reflection+room,fade);
  }
  if(abs(p.y-61.484)<12.46&&dot(ring,ring)<1089.&&textureDimensions(lampDepth).y>=6784u){
    let fill=colonnade(p,n,N,v,diff,f0,rough);
    stone+=fill*(1.-smoothstep(9.,12.46,abs(p.y-61.484)));
  }
  stone+=yardStone(m,n,v,diff,f0,rough);
  if(nearBelfry(p)){
    let bells=ringersStone(p,n,N,v,diff,f0,rough);
    stone+=bells;
  }
  if(byClock(p)){
    for(var i=0u;i<2u;i++){
      let beam=clockBeam(p+N*.012,i);
      if(beam.energy<=0.){continue;}
      let blur=sqrt(sqrt(min(1.,square(square(rough))+.21*square(beam.sine))));
      let lobe=distribution(n,v,beam.axis,blur,f0);
      let diffuse=diskCosine(beam,n);
      stone+=opalLight*beam.energy*(diff*(diffuse/PI)+lobe);
    }
  }
  if(engraving||gilding){
    let inner=exp(-square((opalRadius(p)-1.7)*1.143));
    stone+=inner*(diff+.134*f0)*vec3f(.218,.146,.078);
  }
  let c=lit+stone;
  *film=2.-saturate(dot(unresolved,luminance)/max(.0001,dot(c,luminance)));
  switch(i32(f.nearby.w)){
    case 1:{return albedo;}
    case 3:{return highlight;}
    case 4:{return skyReturn;}
    case 5:{return reflection+returned+gold;}
    case 6:{return vec3f(access);}
    case 7:{return .5+.5*N;}
    case 8:{return radiance;}
    case 9:{return .5+.5*n;}
    case 10:{return vec3f(moon);}
    case 12:{return m.color;}
    default:{}
  }
  return max(vec3f(.00001),air(c,p));
}
