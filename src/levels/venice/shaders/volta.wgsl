// A second angular band receives the light that has first struck
// the rippled water. Follow the reflected sun to its footprint on the
// canal, softer and less focused the further it travels from the tide.
fn canalLight(arc:vec2f,h:f32,foot:f32,t:f32)->vec3f{
  let hit=arc-vec2f(.6664,4.069)*max(0.,h);
  let q=vec2f(.931*hit.x-.166*hit.y,.182*hit.x+.521*hit.y);
  let pulse=noise(.297*q+vec2f(.152,-.037)*t);
  let first=noise(.623*q+vec2f(.097,-.268)*t);
  let bend=noise(q*.914+vec2f(.531,.162)*t+vec2f(.879*first,.664*pulse));
  let xy=q+vec2f(.674*first+.197*bend,.71*pulse-.637*first);
  let a=dot(xy,vec2f(4.226,1.846))+t*2.041+1.74*bend;
  let b=dot(xy,vec2f(-1.811,4.883))-t*2.419+.668*cos(a*.723)+1.491*first;
  let c=dot(xy,vec2f(2.69,-2.639))+t*1.47+.639*sin(b*.622);
  // Where the paths of nearby rays converge a thin, scalloped crescent
  // collects light. The complementary gaps throw less onto the vault.
  let u=.581*sin(a)+.367*cos(b)+.334*cos(c)+.181*cos(a*2.11-.72*t);
  let v=.347*cos(a)+.481*sin(b)-.57*sin(c)+.26*sin(b*1.27+1.124*t);
  let rays=abs(u*v+.083*sin(c+a));
  let focus=1./(1.+foot*6.6+max(h-2.,0.)*.063);
  let pools=exp(-6.33*rays);
  let fine=exp(-41.4*rays*focus);
  let green=smoothstep(.179,.887,.69*first+.31*pulse);
  let open=(1.-smoothstep(10.24,20.29,abs(hit.x+.341)))*(1.-smoothstep(-13.,-4.,hit.y));
  // Cycles (Luce v1): bounce under the arch is warm-neutral, soft pools rather than a fine net,
  // strongest low on the springing and toward the sunlit portal.
  let low=1.-smoothstep(1.2,6.5,h);
  let beam=open*(.74+.45*green)*(.30+.36*pools+.48*fine*focus)*(.55+.75*low);
  let sun=vec3f(.104,.070,.032)*beam;
  let sky=vec3f(.0092,.0112,.0108)*(.526+pulse*.5+.2*first);
  return sky+sun;
}
// At a grazing angle a seam may be only a fraction of a pixel wide.
// Track its footprint independently along both stone edges. The broad
// stain and edge wear live outside the smaller, recessed lime joint.
fn volta(v:RioPoint,n:vec3f,c:vec3f,du:vec2f,dv:vec2f,a:vec3f,b:vec3f)->RioLayer{
  let seed=floor(v.metres);
  let uv=(fract(v.metres)-vec2f(.25))*2.;
  let joint=min(uv,1.-uv);
  let det=du.x*dv.y-du.y*dv.x;
  let inv=.5*sign(det)/max(1.e-13,abs(det));
  let dx=(a*dv.y-b*du.y)*inv;
  let dy=(b*du.x-a*dv.x)*inv;
  let size=clamp(vec2f(length(dx),length(dy)),vec2f(.011),vec2f(8.));
  let resolution=max(vec2f(.0025),size*(abs(du)+abs(dv))*1.277);
  let p=uv*size+seed*1.737;
  let grain=textureSampleGrad(rioScan,rioMips,p*1.249,2,du*size*2.498,dv*size*2.498).rgb;
  let flake=clamp((grain.g-.50196)*3.,-.573,.497);
  let spot=noise(p*5.682);
  let cloud=noise(p*1.91);
  let damp=noise(p*15.41);
  let s=hash(seed+33.);
  let hue=hash(seed+6.73);
  let vault=v.tile==112u;
  let deposit=select(.0071,.0091,vault)*(.591+.627*spot+.461*damp);
  let m=joint*size;
  let irregular=vec2f(deposit)+.0031*flake;
  let cracks=(1.-smoothstep(irregular-resolution,irregular+resolution,m))*min(vec2f(1.),irregular*1.49/resolution);
  let seam=max(cracks.x,cracks.y);
  let lip=exp(-abs(m-irregular-.004)*85.)*min(vec2f(1.),.015/resolution);
  let catchlight=max(lip.x*select(.55,1.,uv.x<.5),lip.y*select(.8,.44,uv.y<.5));
  let occlusion=1.-smoothstep(.003,.074,min(m.x,m.y)+.013*flake);
  let rel=v.p.xz-rioAnchor.xz;
  let arc=vec2f(dot(rioAcross,rel),dot(vec2f(rioAcross.y,-rioAcross.x),rel));
  let speckle=clamp(1.+.664*flake-.116*(.5-spot)-.127*(.5-cloud),.64,1.488);
  let seamDirt=(1.-(.431+.193*damp)*seam*select(1.,.46,v.tile==112u))*(1.-.19*select(1.,.5,v.tile==112u)*occlusion*(1.49-cloud));
  let ivory=mix(vec3f(1.02,1.01,.983),vec3f(.947,.957,.946),s)*mix(vec3f(1.,.95,.888),vec3f(.948,.985,1.02),hue);
  var stone=c;
  if(vault||v.tile==113u){
    let arch=smoothstep(.28,.8,-n.y);
    let pos=arc+v.p.y*vec2f(.17,.47);
    let run=noise(pos*vec2f(.62,.351))+.516*noise(pos*vec2f(1.13,2.1));
    let seep=noise(pos*vec2f(2.639,.557)+vec2f(.131*spot,.52*run));
    let scale=noise(pos*vec2f(17.1,11.)+3.98*seep);
    let vein=noise(pos*vec2f(.481,3.326)+vec2f(.19*scale,1.336*seep));
    let residue=smoothstep(.589,.972,.52*seep+.21*scale+.394*vein);
    let salt=.847+.178*smoothstep(.427,1.06,run)+.117*residue;
    let streak=smoothstep(.69,.79,.849*seep+.198*scale);
    let clay=smoothstep(.334,.821,.631*cloud+.409*scale);
    stone=mix(stone,stone*vec3f(1.196,1.076,.992),.59+clay*.29);
    stone*=1.-.137*streak;
    let portal=smoothstep(4.,11.65,abs(arc.y));
    let bounced=canalLight(arc,v.p.y,max(length(a),length(b)),f.eye.w);
    let spring=1.-smoothstep(.8,4.7,v.p.y);
    let falloff=saturate(.291+portal*.37+.496*spring+arch*.357);
    // Reduce clipped, baked caustic contrast under the arch itself.
    // Retain the stronger indirect colour from the two quay walls.
    let neutral=dot(stone,vec3f(.224,.681,.095));
    stone=mix(stone,neutral*vec3f(1.073,.989,.897),.427*arch);
    stone=stone*mix(vec3f(1.008),vec3f(1.62,1.0,.48),arch);
    // Crown stays dark; the springing carries the warm water bounce (Cycles Luce v1).
    stone+=bounced*falloff*mix(.139,.978,arch)*mix(.62,1.25,spring);
    stone+=vec3f(.016,.012,.012)*arch*(.229+.83*portal);
    stone*=mix(1.,salt*(1.+.223*(clay-.54)-.083*streak),arch);
    stone+=vec3f(.007,.005,.003)*residue*arch;
    // The exposed arrises face either the water or the open air at
    // the near and far ends. Keep the glancing bands directional.
    let course=vec3f(arc.x,0.,v.p.y+9.72);
    let normalDown=dot(n,rioAxis(-normalize(course.xzy)));
    let lean=dot(vec3f(rioAcross.y,0.,-rioAcross.x),n);
    let facet=1.-smoothstep(.73,.991,normalDown);
    let softness=1.-smoothstep(.016,.092,max(length(a),length(b)));
    stone*=1.+select(.0,softness*(.217*facet*lean-.109*facet+.011*spot),vault);
    let springLine=1.-smoothstep(1.08,5.94,v.p.y);
    let deposit=sin(dot(pos,vec2f(.27,1.131))+2.143*seep);
    let mark=smoothstep(.66,.866,.44*scale+.343*vein+.273*run);
    stone=mix(stone,stone*vec3f(.786,.854,.833),mark*springLine*(.782+.214*deposit));
  }
  // Broad weathering across many stones: seepage bands and soot, so the
  // individual blocks do not read as a uniform lattice.
  let broad=select(1.,.8+.32*noise(v.p.xz*.21+v.p.y*.13)+.12*(noise(v.p.xz*.047)-.5),vault);
  stone*=ivory*speckle*seamDirt*(.881+s*select(.238,.12,vault))*broad;
  stone+=catchlight*vec3f(.026,.025,.02)*(.71+.537*spot);
  let slope=dx*((grain.r-grain.g)/size.x)-dy*((grain.b-grain.g)/size.y);
  return RioLayer(stone,normalize(n+1.73*slope));
}
