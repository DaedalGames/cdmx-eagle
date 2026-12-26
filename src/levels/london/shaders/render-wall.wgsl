// Lime render and dressed stone on the corner houses of the Christmas
// night flight. Rain runs down from the string courses in long stripes,
// coal smoke stays wherever it does not reach, and here and there the
// render has dropped off and shows the stock brick under it.
fn isRender(id:u32)->i32{
  if(id==373u||id==882u||id==932u||id==943u){return 1;}
  return select(0,2,id==836u||id==313u||id==833u);
}
fn wetRender(p:vec3f,N:vec3f,dx:vec3f,dy:vec3f,pigment:vec3f,kind:i32)->Walling{
  let T=normalize(vec3f(-N.z,.0,N.x));
  let U=unit(vec3f(.0,1.,.0)-N*N.y);
  let extent=max(length(dx),length(dy));
  let cloud=rainField(p,dx,dy,vec3f(.117,.083,.117));
  let wash=rainField(p,dx,dy,vec3f(1.21,.027,1.21));
  let mottle=rainField(p,dx,dy,vec3f(1.37,.97,1.37));
  let grit=rainField(p,dx,dy,vec3f(9.1,6.7,9.1));
  let close=exp2(-square(extent/.017));
  var o:Walling;
  let rise=p.y-(f.bank.x+dot(p.xz-f.focus.xz,f.bank.yz));
  let foot=f.bank.w*(1.-smoothstep(.15,1.7+3.9*(cloud.a-.42),rise))*smoothstep(-.6,.0,rise);
  // The wash was laid on by hand and has worn thin in patches.
  let worn=saturate(.5+2.3*(cloud.g-.5)+1.3*(mottle.g-.5));
  var rgb=pigment*vec3f(.74,.79,.86)*mix(.70,1.10,worn)*(1.+.7*(mottle.b-.5)+.8*close*(grit.r-.5));
  // Long soft runs. On dressed stone they are fainter, or a thin ledge
  // breaks up into blocks.
  let even=select(1.,.45,kind==2);
  let runs=even*smoothstep(.51,.70,wash.r+.30*(mottle.r-.5)+.5*(cloud.a-.5));
  let crust=saturate(.33+3.1*(cloud.r-.5)+1.5*even*(wash.g-.5)+.8*(mottle.r-.5));
  rgb=mix(rgb,vec3f(.0235,.0212,.0198),.66*crust);
  let damp=saturate(.93*foot+.66*runs);
  rgb*=1.-.50*damp;
  o.n=unit(N+T*((mottle.a-.5)*.19+close*.52*(grit.g-.5))+U*((mottle.b-.5)*.15+close*.47*(grit.b-.5)));
  o.rough=clamp(.72-.24*damp+.10*crust,.36,.95);
  o.joint=.0;o.spread=.004+.011*(1.-close);o.damp=damp;
  if(kind==1){
    // A few long cracks from settlement.
    let line=abs(mottle.a+.12*(grit.a-.5)*close-.5);
    let hair=.0007+.21*extent;
    let crack=(1.-smoothstep(.4*hair,hair,line))*smoothstep(.55,.62,cloud.b)*(.0007/hair+.12)*exp2(-square(extent/.031));
    rgb*=1.-.85*saturate(crack);
    // It comes away in a few large pieces, about three parts in a hundred.
    let mask=.17*(mottle.g-.5)+.90*(cloud.b-.5)+.045*(grit.a-.5)*close+.055*foot-.165;
    if(mask>-.02){
      let under=wetBrick(p,N,dx,dy,vec3f(.176,.121,.071));
      let gone=smoothstep(-.0015-.2*extent,.0015+.2*extent,mask);
      // The broken edge is a finger thick: lit from above it, dark below.
      let lip=exp2(-square(mask/(.0075+.3*extent)))*exp2(-square(extent/.04));
      rgb=mix(rgb*(1.+.35*lip),under.rgb*(1.-.45*lip),gone);
      o.n=unit(mix(o.n,under.n,gone)+U*(.55*lip*(1.-2.*gone)));
      o.rough=mix(o.rough,under.rough,gone);
      o.joint=under.joint*gone;o.spread=mix(o.spread,under.spread,gone);
    }
  }
  o.rgb=rgb;
  return o;
}
