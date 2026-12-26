@group(2) @binding(14) var districtUse:texture_2d<f32>;
var<private> transfer:vec2u;
var<private> interfaces:vec2u;
fn directionCode(n:vec3f,bits:u32)->u32{
  let k=n.xy/max(.00001,dot(abs(n),vec3f(1.)));
  let t=(1.-abs(k.yx))*select(vec2f(-1.),vec2f(1.),k>=vec2f(0.));
  let r=select(t,k,n.z>=0.);
  let q=vec2u(round(saturate(.5*r+.5)*f32((1u<<bits)-1u)));
  return q.x|(q.y<<bits);
}
// Three projections avoid a seam over the lip and spiral. The same
// rough stone runs through the pigments and the worn edges of a carving.
struct CutStone {stone:vec3f,slope:vec3f,pit:f32,matte:f32}
fn carving(p:vec3f,n:vec3f,dx:vec3f,dy:vec3f)->CutStone{
  let power=n*n*n*n;
  let weight=power/max(.0001,dot(power,vec3f(1.)));
  var grain=vec3f(0.);var slope=grain;
  var ao=0.;var rough=0.;
  let scale=.561;
  let xyz=scale*p;
  for(var j=0u;j<3u;j++){
    if(weight[j]<.006){continue;}
    let a=(j+1u)%3u;
    let b=(j+2u)%3u;
    let uv=vec2f(xyz[a],xyz[b]);
    let u=vec2f(dx[a],dx[b])*scale;
    let v=vec2f(dy[a],dy[b])*scale;
    let mat=textureSampleGrad(surface,repeatTex,uv,2,u,v);
    let basalt=textureSampleGrad(atlas,repeatTex,uv,2,u,v).rgb;
    let pores=textureSampleGrad(atlas,repeatTex,uv*1.53,8,u*1.53,v*1.53).rgb;
    let grainPore=clamp(25.*pores.r,.36,1.94);
    grain+=weight[j]*basalt*(.129+.238*grainPore);
    slope[a]+=weight[j]*(mat.x-.5);
    slope[b]-=weight[j]*(mat.y-.5);
    ao+=weight[j]*mat.a;
    rough+=weight[j]*mat.b;
  }
  return CutStone(grain,slope,ao,rough);
}
struct Differentials {footprint:f32,dpX:vec3f,dpY:vec3f,dx:vec2f,dy:vec2f}
fn gradients(v:VS)->Differentials{
  return Differentials(fwidth(v.rim.x),dpdx(v.p),dpdy(v.p),dpdx(v.uv),dpdy(v.uv));
}
// Evaluate texture footprints during rasterisation, before any screen
// space filtering. The forward and split paths share this evaluation and
// the light functions below, including the face and feather models.
struct Coating {
  pigment:vec3f,rough:f32,ao:f32,n:vec3f,perturbed:vec3f,
  b:vec3f,t:vec3f,fibre:vec4f,
}
fn shade(v:VS,g:Differentials)->vec3f{
  let m=materialAt(v,g);
  let family=lightFamily(v.flags.x,v.flags.y&65535u,v.uv);
  if(family==2u){return highlandLight(v,m);}
  if(family==1u){return avianLight(v,m);}
  return townLight(v,m);
}
fn lightFamily(id:u32,mode:u32,uv:vec2f)->u32{
  if(id==30u||id==31u||id==33u||id==39u||id==40u){return 2u;}
  if(id==36u||(mode==1u&&(id==26u||(id==9u&&uv.x<.875))&&f.plumage.x>.0)){return 1u;}
  return 0u;
}
fn mineralCoat(v:VS,g:Differentials,m:Coating,eye:vec3f,d:f32)->Coating{
  let n=m.n;let id=v.flags.x;let dpX=g.dpX;let dpY=g.dpY;
  var rough=m.rough;var pigment=m.pigment;var ao=m.ao;var perturbed=m.perturbed;
  // Submillimetre mineral relief. Measure the shape in world units so
  // lime, puddles and stone have the same physical scale across parcels.
  // The coarse maps stay responsible for the larger cracks and joints.
  let stone=id==2u||id==41u||id==45u||id==73u||id==99u||id==104u||id==115u||id==116u||id==122u;
  let grainMineral=stone||id==1u||id==3u||id==32u||(id>=41u&&id<=46u)||id==54u||id==62u||id==63u||
    (id>=71u&&id<=74u)||id==79u||id==85u||id==86u||id==93u||id==96u||id==97u||
    id==98u||id==102u||id==103u||id==111u||id==113u||id==114u||id==121u;
  if(grainMineral&&d<10.4){
    let weight=1.-smoothstep(4.56,10.4,d);
    let packed=i32(textureNumLayers(surface))-2;
    let side=abs(n.x)>abs(n.z);
    let top=abs(n.y)>.731;
    let A=select(vec3f(1.,0.,0.),vec3f(0.,0.,1.),side&&!top);
    let B=select(vec3f(0.,1.,0.),vec3f(0.,0.,1.),top);
    let basis=transpose(mat2x3f(A,B));
    let q=v.p;
    let rate=1.5625;
    let scale=rate*basis;
    let ux=scale*dpX*.867;
    let uy=scale*dpY*.867;
    let face=scale*q;
    let initial=textureSampleGrad(surface,repeatTex,face,packed,ux,uy);
    var sample=initial;
    if(d<4.69){
      // One local height correction. Limit lateral travel at grazing
      // incidence to prevent a chip crossing an adjoining stone.
      let fade=1.-smoothstep(2.03,4.69,d);
      let ray=(basis*eye)/max(.281,dot(eye,n));
      let hit=face+.005*fade*(initial.b-.561)*ray;
      sample=textureSampleGrad(surface,repeatTex,hit,packed,ux,uy);
    }
    let exposed=smoothstep(.174,.584,rough);
    let grain=weight*(.173+.827*exposed);
    let grit=sample.rg*2.-1.;
    let slope=A*grit.x+B*grit.y;
    let mineral=sample.a-.651;
    let fragment=sample.b-.513;
    let lightRock=select(.89,1.14,stone);
    let pale=smoothstep(.13,.31,mineral);
    let warmth=vec3f(.932,1.,1.068);
    let fleck=vec3f(.622,.511,.395)*.044;
    let treated=pigment*(1.+1.183*mineral+.352*fragment)*mix(vec3f(1.),warmth,pale)+pale*fleck;
    pigment=mix(pigment,max(vec3f(.0),treated),grain*lightRock);
    ao*=1.-.394*grain*smoothstep(.099,.432,-mineral-.319*fragment);
    rough=clamp(rough+grain*(.116*fragment-.179*mineral-.106*pale),.085,.997);
    perturbed=unit(perturbed+(slope-n*dot(n,slope))*(.967*grain*lightRock));
  }
  return Coating(pigment,rough,ao,n,perturbed,m.b,m.t,m.fibre);
}
fn materialAt(v:VS,g:Differentials)->Coating{
  shadowPixel=v.h.xy;
  let id=v.flags.x;let mode=v.flags.y&65535u;
  let ray=f.eye.xyz-v.p;
  let eye=unit(ray);
  let d=length(ray);
  var n=unit(v.n);
  let exposed=dot(n,eye)>=0.;
  if(dot(n,eye)<0. && mode!=5u&&mode!=10u){n=-n;}
  if(id>=71u){return mineralCoat(v,g,cityFinish(v,g,n,eye,d),eye,d);}
  let footprint=g.footprint;
  let dpX=g.dpX;let dpY=g.dpY;
  let span=paintWidth(id,mode);
  let dx=g.dx*span;let dy=g.dy*span;
  let det=sign(dx.x*dy.y-dy.x*dx.y);
  let t=unit((dpX*dy.y-dpY*dx.y)*det);
  let b=unit((dpY*dx.x-dpX*dy.x)*det);
  if(mode==1u&&(id==9u||id==26u)){
    // Follow the actual bent web through a wrist fold. The skinning
    // basis alone misses change in joint weights along the vane.
    let surfaceN=unit(cross(dpY,dpX));
    let meshN=select(-surfaceN,surfaceN,dot(surfaceN,eye)>0.);
    let mismatch=smoothstep(.073,.417,1.-dot(meshN,n));
    n=unit(mix(n,meshN,.012+.887*mismatch));
  }
  rejectPixel(inTheWay(v,d));
  rejectPixel(f.screen.z==2.&&lakeSide(v.p.y)<0.);
  if(id==40u){
    let branch=textureSampleGrad(atlas,repeatTex,v.uv,25,dx,dy);
    let opaque=opacity(id,mode,v.uv,d,v.h.xy);
    rejectPixel(branch.a<opaque);
    let foliage=v.color*mix(vec3f(.377),branch.rgb/max(.391,branch.a),.677);
    return Coating(foliage,1.,1.,n,n,b,t,vec4f(0.));
  }
  if(id==30u||id==31u||id==33u||id==39u){
    return Coating(v.color,1.,1.,n,n,b,t,vec4f(0.));
  }
  if(id==6u&&mode>=64u&&v.p.y>1.21&&v.p.y<1.808&&n.y>.733){
    let soil=gardenPath(v.p,v.color,max(length(dpX),length(dpY)));
    return Coating(soil.colour,soil.roughness,soil.cavity,n,soil.direction,b,t,vec4f(0.));
  }
  let deck=id==62u||id==63u;
  let layer=select(surfaceLayer(id),1u,deck);
  var pigment=v.color;
  var rough=.865;
  var ao=1.;
  var perturbed=n;
  var fibre=vec4f(.5,.5,.641,.54);
  if(mode==1u||mode==11u||mode==3u||mode==4u||mode==13u||mode==16u||mode==17u||mode==18u||mode==21u||mode==23u||mode==24u){
    // Two sided transfer follows the rig. Preserve fill on the inside
    // of thin layered surfaces, especially near the elbow and mantle.
    let face=select(v.rim.yw,v.rim.xz,exposed);
    let visibility=mix(face.x,face.y,.316);
    ao=mix(select(.208,.377,mode==1u),1.,visibility);
  }
  if(mode==10u){
    // Evaluate the two hemi-spheres separately. Near shoots see more
    // light through the back of the fan than does the thicker wood.
    let side=select(v.rim.y,v.rim.x,exposed);
    let opposite=select(v.rim.x,v.rim.y,exposed);
    let blade=select(0.,1.,id==16u||id==25u);
    let exposure=mix(side,opposite,.263*blade);
    let range=1.-smoothstep(69.,149.,d);
    ao=mix(1.,.282+.718*exposure,range);
  }
  if(id==36u){
    return Coating(pigment,rough,ao,n,n,b,t,vec4f(max(length(g.dx),length(g.dy))));
  }
  if(id==37u){
    let form=rhamphotheca(v.uv,max(length(g.dx),length(g.dy)),pigment);
    pigment*=form.z;
    rough=form.w;
    perturbed=unit(n+t*form.x+b*form.y);
  }
  if(id==38u){
    rough=.729;
    if(v.uv.x>100.){
      // Curved leading edge. Continue the flow between small tufts
      // without a visible change of direction along the front seam.
      let pixel=max(length(g.dx),length(g.dy));
      let q=v.uv-vec2f(126.,0.);
      let weave=noise(q*.05)-.5;
      let drift=6.14*sin(.022*q.x)-1.291*cos(.087*q.x-.029*q.y);
      let r=q+vec2f(.073*q.y,drift+3.382*weave);
      let row=vec2f(.168*r.x,.427*r.y+.87*weave);
      let over=noise(row)-.5;
      let lock=noise(row*2.71+.371*weave)-.5;
      let fine=1.-smoothstep(.141,.618,pixel);
      let thread=(noise(row*vec2f(3.77,7.94)+.41*lock)-.5)*fine;
      let slope=.142*over+.161*lock+.206*thread;
      let read=1.-smoothstep(1.41,6.74,pixel);
      pigment*=1.+read*(.369*over+.32*lock+.343*thread+.241*weave);
      perturbed=unit(n+read*(b*slope+t*.041*lock));
      rough=.723+read*(.061*thread+.072*over);
    }
  }
  if(id==59u){
    // Suspended maize and small ripples around the stirring spoon.
    let surface=v.p.xz;
    let t=f.eye.w;
    let ripple=noise(surface*37.+vec2f(.31,.19)*t);
    let lobe=noise(spin(surface,.5)*16.+vec2f(-.53,.741)*t);
    let wet=unit(n+vec3f(.073*(lobe-.5),0.,.052*(ripple-.5)));
    perturbed=wet;
    rough=.207+.146*ripple;
    pigment*=.737+.217*lobe+.263*ripple;
  }
  if(id==57u){
    // Irregular reticulate scales on the sides of the toes and pads.
    // A spatial filter lets the separate scutes carry the long silhouette.
    let scute=v.uv.x>60.;
    let q=v.uv*select(vec2f(1.),vec2f(3.01,5.7),scute);
    let size=max(length(dx),length(dy))*select(1.,3.2,scute);
    let fade=1.-smoothstep(.186,.838,size);
    let grain=noise(q*7.163);
    let uneven=noise(q*.373);
    let moisture=(1.-smoothstep(.018,.182,v.p.y))*f.eagle.w;
    var center=vec2f(0.);
    var pore=0.;
    var height=0.;
    var closest=3.1;
    var edge=3.1;
    if(fade>.018){
      let cell=floor(q);
      let d=fract(q);
      for(var j=-1;j<2;j++){
        for(var i=-1;i<2;i++){
          let offset=vec2f(f32(i),f32(j));
          let coords=cell+offset;
          let jitter=vec2f(hash(coords),hash(coords+40.1))-.5;
          let point=d-offset-.5-jitter*.718;
          let r=dot(point,point);
          if(r<closest){
            edge=closest;closest=r;center=point;pore=hash(coords-33.1);
          }else{edge=min(edge,r);}
        }
      }
      height=(.51+.49*pore)*smoothstep(.018,.219,edge-closest);
    }
    let breakage=pow(1.-saturate(fract(v.uv.y*.607)),3.);
    let ridge=select(0.,breakage*.25,scute);
    pigment*=vec3f(.932,1.,1.12)*(.712+.306*uneven+.147*grain-ridge);
    pigment*=1.+fade*((height-.44)*.281+(pore-.48)*.133);
    perturbed=unit(n+(t*center.x+b*center.y)*fade*(.186+.212*height)-b*ridge);
    rough=.519+.136*(1.-height)-.287*moisture;
    pigment*=1.-.124*moisture;
  }
  if(id==58u){
    let angle=vec2f(v.uv.x*47.,v.uv.y*8.);
    let grooves=noise(angle);
    let stain=noise(angle*vec2f(.373,.926));
    let chalk=pow(saturate(1.-v.uv.y),7.);
    pigment=mix(pigment*(.476+stain*.534+.383*grooves),vec3f(.136,.072,.022),chalk*.312);
    rough=.208+.129*stain+.084*grooves;
    perturbed=unit(n+.039*(grooves-.5)*t);
  }
  if(id==56u){
    // Exposed end grain. Growth rings follow the cut across the trunk.
    let p=vec2f(v.uv.x,(1.-v.uv.y)-.22);
    let q=p*vec2f(.97,1.1)+.007*noise(p*4.1)+.0013*noise(p*26.);
    let r=length(q);
    let age=128.*r+2.*noise(p*7.81);
    let a=atan2(q.y,q.x);
    let grit=noise(p*231.);
    let strength=1.-smoothstep(.31,.78,128.*max(length(dx),length(dy)));
    let pores=noise(p*53.)-.5;
    let grooves=pow(.5+.5*cos(age*TAU),4.)*strength;
    let drying=noise(vec2f(166.*a,r*19.));
    let split=smoothstep(.66,.93,drying)*smoothstep(.087,.36,r);
    pigment*=vec3f(.514,.337,.184)*(.797+.291*grit+.347*pores-.42*grooves-.591*split);
    perturbed=unit(n+t*.21*(grit-.5)-b*pores*.119+(q.x*t+q.y*b)*sin(TAU*age)*strength*.34);
    rough=.756;
  }
  if(id==54u){
    let rock=carving(v.p,n,dpX,dpY);
    let lithic=rock.stone*vec3f(3.15,3.613,3.79);
    let uv=v.p.xy+v.p.z*vec2f(-.61,.547);
    let tide=noise(uv*1.3)*.52+.48*noise(uv*5.81);
    let grain=clamp(dot(lithic,luminance),0.,.87);
    let cut=1.-smoothstep(.451,.592,.34*tide+.296*rock.pit+.52*grain+.032*n.y);
    let loose=clamp(.382+grain*1.426+.289*tide,.28,1.33);
    pigment=mix(pigment*loose,lithic*.359,cut*.836);
    let transverse=rock.slope-n*dot(n,rock.slope);
    perturbed=unit(n+transverse*(1.29+.963*cut));
    rough=.389+.47*rock.matte;
    ao*=.486+.514*rock.pit;
  }
  if(id==53u){
    let local=traits(round(v.prior.z)+2165.);
    let pixel=max(length(dx),length(dy));
    let crisp=1.-smoothstep(.012,.082,pixel);
    let grain=spin(v.uv,.614)*vec2f(4.,22.)+local.xy*13.;
    let veins=noise(grain)-.5;
    let fleck=(noise(v.uv*54.+local.zw)-.5)*crisp;
    let mark=smoothstep(.229,.479,veins+fleck*.223)*crisp;
    pigment*=1.+.523*veins+.279*fleck;
    pigment=mix(pigment,pigment.ggg+vec3f(.149,.161,.082),.214*mark);
    perturbed=unit(n+.033*(veins*t+fleck*b));
    rough=clamp(.251+.111*fleck+.137*veins+.093*mark,.157,.427);
  }
  if(id==61u){
    let needles=straw(v.uv,max(abs(dx.x),abs(dy.x)));
    let sample=ig(v.h.xy+f.sun.w%16.);
    rejectPixel(needles.x*v.rim.x<.408+.118*sample);
    let q=vec2f(v.uv.x*.089,v.uv.y*.338);
    let blade=textureSampleGrad(atlas,repeatTex,q,5,dx*vec2f(.089,.338),dy*vec2f(.089,.338)).rgb;
    let dry=noise(vec2f(13.9*v.uv.x,4.31*v.uv.y));
    let fissure=1.-smoothstep(.183,.736,needles.x);
    let sheen=(1.022+.657*needles.y+.284*(dry-.5))*(1.-.434*fissure);
    // At the very ends, more pale marrow is exposed. The body
    // retains the same diffuse spectrum as a complete bundle.
    let tip=smoothstep(.54,.967,v.uv.y);
    pigment*=mix(vec3f(.267,.211,.143),blade*2.467,.889-.11*tip)*sheen;
    perturbed=unit(n+.628*needles.z*t+.17*needles.y*b);
    rough=.706-.182*needles.y;
    ao=.848+.147*smoothstep(.1,.68,v.uv.y);
  }
  if(id==52u){
    if(v.uv.x>1.67){
      let mass=selvage(v.uv,d);
      rejectPixel(mass<ig(v.h.xy+f.sun.w%16.));
    }
    let coord=vec2f(v.uv.x*4.,v.uv.y*147.+1.3*sin(17.*v.uv.x+9.*v.uv.y));
    let fine=1.-smoothstep(.31,3.,max(abs(dx.y),abs(dy.y))*147.);
    let groove=(noise(coord)-.5)*fine;
    let broad=noise(coord*vec2f(.482,.138))-.5;
    pigment*=.837+.817*groove+.32*broad;
    rough=.497+.197*broad+.108*groove;
    if(v.uv.x<-.019&&v.uv.x> -1.48){
      // The root of a fine filament picks up reflected skin colour.
      let edge=saturate(.5+.5*(groove+broad));
      let colour=traits(round(v.prior.z)+4913.);
      let grain=1.+.336*colour.x+.225*colour.z;
      let root=1.-smoothstep(-1.09,-.37,v.uv.x);
      pigment=pigment*grain+vec3f(.036,.019,.011)*(.079+.571*root+.26*edge);
      rough+=.187;
    }
    perturbed=unit(n+(groove*.397+broad*.179)*b);
  }
  if(deck&&n.y>.665){
    let finish=terrado(v.p,n,v.color,max(vec4f(0.),v.rim),d,id==63u,max(length(dpX),length(dpY)),coveredFloor(v.p));
    pigment=finish.colour;
    perturbed=finish.direction;
    ao*=finish.cavity;
    rough=finish.roughness;
  }else if(layer==3u&&n.y>.891&&f.paving.x>.5){
    let stone=pavers(v.p,eye,d,dpX.xz,dpY.xz,v.color);
    pigment=stone.colour;
    rough=stone.roughness;
    perturbed=stone.direction;
    ao*=stone.cavity;
  }else if(layer>0u){
    let cutTimber=layer==4u&&v.uv.x>47.;
    let albedoLayer=select(layer,textureNumLayers(atlas)-1u,cutTimber);
    let paint=textureSampleGrad(atlas,repeatTex,v.uv,i32(albedoLayer),dx,dy);
    let threshold=sprayOpacity(id,mode,v.uv,d,v.h.xy,v.p,cross(dpX,dpY));
    if(id==22u&&(v.uv.x>.5||v.uv.y>.5)){pigment*=select(1.286,1.014,v.uv.y>.5);}
    rejectPixel(paint.a<threshold);
    pigment*=paint.rgb;
    if(canopyMaterial(id)||id==16u){
      // Resolve coverage in linear space. Filtering between leaflets
      // conserves their energy and the gaps remain transparent.
      pigment/=max(.223,paint.a);
      let nearLeaf=1.-smoothstep(18.,51.,d);
      let face=select(-1.,1.,exposed);
      var growth=.704;
      if(canopyMaterial(id)&&nearLeaf>0.){
        let blade=textureSampleGrad(surface,repeatTex,v.uv,select(33,37,id==65u),dx,dy).rgb;
        let tilt=(blade.xy-.502)*1.68*nearLeaf;
        // Preserve the cell's radial normal on distant cutouts. On the
        // nearest shoots, roll each individual blade in its own frame.
        let tangent=t-n*dot(t,n);let chord=b-n*dot(b,n);
        perturbed=unit(n+tilt.x*tangent+tilt.y*chord);
        growth=mix(growth,blade.b,nearLeaf);
      }else if(id==16u){
        let structural=unit(cross(dpY,dpX));
        let dorsal=select(-structural,structural,dot(structural,n)>0.);
        // Use the bent geometry's surface direction for the fine tips.
        // The wider crown still supplies a fraction of the light.
        let fibre=clamp(dot(pigment,vec3f(1.36,1.29,.21)),.0,.32);
        let fold=noise(v.uv*184.)-.5;
        perturbed=unit(mix(n,dorsal,.289*nearLeaf)+(.123*fold+.234*(fibre-.12))*t);
        growth=.756;
      }
      let petiole=1.-smoothstep(.136,.49,growth);
      let lightBack=select(1.,.0,exposed);
      let willow=select(.0,1.,(id==25u&&v.uv.y>.25&&v.uv.y<.5)||(id==65u&&v.uv.y<.334));
      let scale=select(mix(.911,1.164,nearLeaf),1.253,id==16u);
      let silver=vec3f(.102,.119,.193)+willow*vec3f(.073,.097,.179);
      pigment*=scale*(1.+lightBack*silver)*mix(vec3f(.997,1.018,1.109),vec3f(1.397,.856,.752),petiole);
      // Broad sky scattered through the wax and hairs of the lower
      // epidermis reduces chroma, especially at the exposed margins.
      let chalk=(.146+.068*lightBack+.048*willow)*(1.-petiole);
      pigment=mix(pigment,vec3f(dot(pigment,luminance)),chalk);
      rough=.693-.149*growth+.086*petiole+.061*lightBack;
      // Two-sided thin film. Orient towards the eye only after choosing
      // the adaxial / abaxial colour and the radial crown gradient.
      perturbed*=face;n*=face;
    }
    if(id==26u){rough=.621;}
    if(mode==1u&&id==26u&&f.plumage.x>.0){
      // Fine, softer contour feathers carry their own grit, gloss and
      // optical depth instead of borrowing the shaft of a flight feather.
      fibre=textureSampleGrad(surface,repeatTex,v.uv,35,dx,dy);
      let relief=fibre.xy-.502;
      perturbed=unit(n+(t*relief.x+b*relief.y)*1.546*f.plumage.x);
      rough=fibre.z;
    }
    if(mode==1u&&id==9u&&v.uv.x<.875&&f.plumage.x>.0){
      fibre=textureSampleGrad(surface,repeatTex,v.uv,32,dx,dy);
      let strands=vaneRidges(v.uv,g.dx,g.dy);
      let across=unit(cross(n,t));
      let axis=across*sign(dot(across,b));
      let relief=(fibre.xy-.502)*1.493+strands.xy;
      perturbed=unit(n+(t*relief.x+axis*relief.y)*f.plumage.x);
      pigment*=1.+strands.z;
      rough=clamp(fibre.z-.423*strands.z,.201,.976);
    }
    if(layer>=17u&&layer<=20u){
      let pore=textureSampleGrad(surface,repeatTex,v.uv,i32(layer)+11,dx,dy);
      perturbed=unit(n+f.softness.y*.939*(t*(pore.x-.5)+b*(pore.y-.5)));
      fibre=vec4f(0.);
      rough=mix(.524,pore.b,f.softness.y);
      ao*=1.-.667*(1.-pore.a)*f.softness.y;
      // A 24 cm island fitted to the eyes, nose, cheeks and lips. The
      // two mipped pairs leave the original body textures untouched.
      let facial=(v.uv-vec2f(.746,.39683))/.24;
      let fade=smoothstep(vec2f(0.),vec2f(.114),min(facial,1.-facial));
      let area=fade.x*fade.y*f.softness.y;
      // Larger pores give a matte surface on the limbs. Break the broad
      // highlight over the shoulders with oil and tiny changes in slope.
      if(d<13.){
        let strength=f.softness.y*(1.-smoothstep(7.,13.,d));
        let style=traits(round(v.prior.z)+19491.);
        let seed=style.xy*42.76;
        let pixel=max(length(dx),length(dy));
        let cell=noise(v.uv*147.+seed+.937)-.5;
        // The body's UV is far less dense than the face. Use a
        // shorter, less saturated fleck on shoulders and upper arms.
        let detail=1.-smoothstep(.00063,.00216,pixel);
        let granule=(noise(v.uv*873.-seed*.891)-.5)*detail;
        let mottling=noise(v.uv*46.+seed*.073+.623)-.5;
        let fleck=smoothstep(.281,.493,granule+.17*cell);
        let change=.142*cell+.091*granule+.172*mottling-(.115+.087*area)*fleck;
        let shift=1.-.279*area;
        pigment*=1.+strength*shift*(vec3f(.871,1.07,1.28)*change-vec3f(.031,.045,.033));
        rough+=strength*(.063+.111*cell+.074*granule)*shift;
        perturbed=unit(perturbed+strength*shift*.114*(t*cell+b*granule));
      }
      if(area>.001&&d<24.){
        let age=i32(layer-17u)/2;
        let person=traits(round(v.prior.z)+2917.);
        let mirror=vec2f(1.,select(1.,-1.,person.z>.0));
        let du=dx*mirror/.24;let dv=dy*mirror/.24;
        let temple=smoothstep(.137,.31,length(facial-vec2f(.48,.5)));
        let pull=.0032+.014*temple;
        let station=(facial-.5)*mirror+.5+person.xy*pull;
        let veil=textureSampleGrad(atlas,repeatTex,station,41+age,du,dv);
        let shape=textureSampleGrad(surface,repeatTex,station,24+age,du,dv);
        let amount=area*(1.-smoothstep(15.,24.,d))*(.907+.091*person.w);
        let detail=(shape.xy-.502)*mirror*2.061;
        perturbed=unit(perturbed+amount*(t*detail.x+b*detail.y));
        rough=mix(rough,shape.z,amount*.918);
        rough=clamp(rough+.026+.047*person.y,.236,.897);
        // The grain of the cheek stays pale above a pore. Dark
        // creases receive the longer optical path through pigment.
        pigment*=mix(vec3f(1.),clamp(veil.rgb*2.942-.471,vec3f(.108),vec3f(1.38)),amount);
        ao*=1.-.674*(1.-shape.w)*amount;
        // The geometry chart is indexed by the fitted head. Do not
        // mirror this with the pigment or slide it under the eyelids.
        let model=v.flags.y>>24u;
        let tile=vec2f(vec2u(model&3u,model>>2u))*.25;
        let scale=248./1024.;
        let pos=tile+vec2f(4./1024.)+scale*facial;
        let path=textureSampleGrad(surface,repeatTex,pos,i32(textureNumLayers(surface))-3,dx*(scale/.24),dy*(scale/.24));
        let micro=path.r*path.r;
        let hollow=max(.0,path.g*path.g-micro);
        let convexity=clamp((path.a-.5)*2.,-1.,1.);
        // Only the last millimetres of the actual light path tint the
        // crease. The coarser field already attenuates the sky dome.
        let hold=area*(1.-smoothstep(10.,19.,d));
        let occlusion=saturate(1.32*micro+.438*hollow+.327*max(0.,-convexity));
        let thin=path.b*path.b;
        let arc=max(0.,convexity);
        let pathGain=clamp(thin+.178*arc,0.,1.);
        pigment*=mix(vec3f(1.),exp2(-vec3f(.88,1.21,1.37)*occlusion),hold);
        pigment*=1.+hold*(arc*vec3f(.041,.009,-.009)+thin*vec3f(.12,-.079,-.034));
        ao*=1.-.63*hold*occlusion;
        rough=clamp(rough+hold*(.061+.089*occlusion-.076*arc),.274,.877);
        fibre=vec4f(hold*pathGain,hold*occlusion,.0,.0);
        // Sparse follicles and a slightly cooler reflected colour on
        // the chin. The bound chart follows the lips when speaking.
        let q=(facial.yx-.5)*240.+vec2f(0.,29.);
        let lower=smoothstep(79.,91.,q.y);
        let side=smoothstep(21.,38.,abs(q.x));
        let mask=lower+side*(1.-lower)*smoothstep(43.,72.,q.y);
        let stubble=select(.0,(.63+.34*person.w)*mask,layer==17u||layer==19u);
        let whiskers=smoothstep(.597,.947,shape.z+abs(detail.y)*.94);
        let cool=vec3f(.119,.073,.017)+vec3f(.41,.37,.352)*whiskers;
        pigment*=1.-cool*(amount*stubble);
        pigment=mix(pigment,vec3f(dot(pigment,luminance)),amount*.034);
        // Work in millimetres on the facial island. Use distinct
        // frequencies for the uneven oil film and pigment under it.
        // Both travel with the skin when the mouth and eyelids move.
        if(d<6.81){
          let near=amount*(1.-smoothstep(3.8,6.81,d));
          let seed=person.xy*53.71;
          let pixel=1000.*max(length(dx),length(dy));
          let coarse=noise(q*.117+seed)-.5;
          let variation=noise(q*.361+seed.yx+coarse)-.5;
          let fine=(noise(q*1.117-seed)-.5)*(1.-smoothstep(.37,1.27,pixel));
          let cheeks=exp2(-(square((abs(q.x)-41.)/23.)+square((q.y-27.)/21.)));
          let eyeBay=exp2(-square((abs(q.x)-31.)/18.)-square((q.y-3.7)/10.6));
          let nose=exp2(-square(q.x/13.6)-square((q.y-26.)/18.));
          let lips=exp2(-square(q.x/19.6)-square((q.y-65.)/8.79));
          // Follow the upper bow and the fanned lower lip in UV mm.
          // The free edge is recessed. It catches less of the white sky.
          let radius=abs(q.x)/21.6;
          let upper=59.9-2.05*exp2(-square((abs(q.x)-5.4)/4.21))+7.37*radius*radius;
          let bottom=80.2-10.87*radius*radius;
          let lip=(1.-smoothstep(.829,1.116,radius))*smoothstep(upper-1.69,upper+1.42,q.y)*(1.-smoothstep(bottom-1.26,bottom+2.1,q.y));
          let blood=vec3f(1.016,.752,.823)+vec3f(.031,.057,.068)*variation;
          let shade=1.-.152*(1.-smoothstep(60.,65.,q.y));
          let valley=exp2(-square((q.y-69.)/3.71));
          let streak=sin(5.27*q.x+coarse*6.7+sin(.641*q.y));
          let line=lip*near*(.842+.078*person.w);
          pigment*=mix(vec3f(1.),blood*(shade-.154*valley+.043*streak),line);
          rough=clamp(rough-.058*line,.293,.903);
          let oil=clamp(.103+.473*nose+.162*cheeks+.274*lips+.286*coarse,.0,1.);
          let flush=cheeks*(.613+.319*person.y+.457*coarse)+.237*nose+.381*lips;
          let freckles=smoothstep(.287,.51,variation+.237*coarse+.593*fine);
          let bronze=vec3f(.23,.346,.472)*(.693*cheeks+.324)*freckles;
          let hue=vec3f(.024,-.014,.003)*flush-vec3f(.021,.057,.032)*eyeBay;
          let grit=vec3f(.184,.289,.306)*(.468*variation+.32*coarse+.329*fine);
          let hollow=exp2(-square((abs(q.x)-30.)/18.)-square((q.y-12.+.026*q.x)/5.33));
          let fold=vec3f(.104,.084,.029)*hollow*(1.-.457*variation);
          pigment*=1.+near*(hue+grit-bronze-fold);
          // Light caught in the two recessed folds around the mouth.
          // Do not flatten the cuticle as the lip moves across teeth.
          let rim=exp2(-square((abs(q.x)-18.2)/5.8)-square((q.y-68.)/3.88));
          let moist=line*exp2(-square((q.y-74.+1.77*radius)/3.17));
          pigment*=1.-near*rim*vec3f(.143,.216,.217);
          rough-=.071*moist*(.921+.5*coarse);
          let lobe=.044-.076*oil-.063*lips+.136*variation+.091*fine;
          rough=clamp(rough+near*lobe,.257,.869);
          perturbed=unit(perturbed+near*(t*(.047*variation+.101*fine)+b*(.027*coarse-.077*fine)));
        }
      }
    }
    if(layer==21u){
      let strength=f.softness.y;
      rough=mix(.501,.464+.104*noise(v.uv*442.),strength);
      // Small-scale variation across the anisotropic lobe breaks up
      // the reflection of the sky along a lock.
      let hair=textureSampleGrad(atlas,repeatTex,v.uv+vec2f(.001,0.),21,dx,dy);
      let tufts=clamp(log2((paint.r+.007)/(hair.r+.007))*.237,-.201,.201);
      perturbed=unit(n+strength*tufts*t);
      pigment+=vec3f(.016,.011,.008)*(1.-smoothstep(.282,.779,paint.a));
    }
    if(layer==22u){
      if(v.uv.x<.5&&v.uv.y<.5){
        // The iris lies behind the tear film. Refract towards the
        // recessed pigment. The sclera stays on the curved outer globe.
        let uv=v.uv;
        let centre=select(vec2f(.353,.149),vec2f(.145,.355),uv.y>.25);
        let lens=(uv-centre)/.058;
        let depth=.268*(1.-smoothstep(.27,1.39,length(lens)));
        let into=refract(-eye,n,.749);
        let q=lens+depth*vec2f(dot(into,t),dot(into,b));
        let r=length(q);
        let footprint=clamp(max(length(dx),length(dy))/.058,.031,.511);
        let band=.061+footprint*.432;
        let identity=traits(round(v.prior.z)+25.);
        let ring=.865+.029*identity.y;
        let iris=1.-smoothstep(ring-band,ring+band,r);
        let amber=clamp(dot(pigment,vec3f(.584,.317,.099)),.008,.124);
        let radial=q/max(.063,r);
        let fibre=noise(radial*47.1+r*1.83)-.5;
        let cloud=noise(radial*13.+r*1.7)-.5;
        let resolve=1.-smoothstep(.041,.237,footprint);
        let weave=1.+(.486*fibre+.437*cloud)*resolve;
        // Pigment between the fibres of the collarette has a longer
        // optical path. Small variations in hue are stable per actor.
        let amberBand=exp2(-square((r-.517-.093*cloud)/.103))*resolve;
        let amberDye=vec3f(1.036,.597,.312)+vec3f(.218,.127,.016)*amberBand;
        let irisBody=amberDye*(1.+.276*identity.z)*(.037+amber*.867);
        let flecks=1.+.303*smoothstep(.49,.707,r)*resolve;
        let eyeSize=.331+.036*identity.x-.068*f.sun.y;
        let pupil=smoothstep(eyeSize-band*.62,eyeSize+band*.62,r);
        let stria=mix(vec3f(.0013,.001,.00093),irisBody*weave*flecks,pupil);
        let rim=1.-.816*smoothstep(.627,.896,r);
        // The two distances follow the eyelids in head space while the
        // cornea rotates under them. The top lashes shade more strongly.
        let under=smoothstep(-.427,2.38,v.rim.x);
        let over=smoothstep(-.23,1.57,v.rim.y);
        let side=smoothstep(.572,1.02,abs(v.rim.z));
        let crease=min(under,over);
        let canthus=saturate(side*.833+(1.-crease)*.255);
        // The tear follows the lower lid in head space even when the
        // globe is rotating beneath it. Filter the meniscus in mm.
        let lidY=v.rim.y-.361;
        let width=.273+.941*footprint;
        let edge=(1.-smoothstep(.024,width,abs(lidY)))*(.311+.689*under);
        let toward=clamp(lidY/width,-1.,1.);
        let wet=edge*(1.-.676*side)*(1.-smoothstep(2.6,5.11,d));
        let edgeAxis=b-n*dot(n,b);
        perturbed=unit(n-wet*edgeAxis*(.163+.369*toward));
        let shell=clamp(pigment.rgb,vec3f(.115),vec3f(.404));
        let porcelain=mix(vec3f(.251,.238,.221),shell*vec3f(1.074,1.021,.992),.641);
        let haze=exp2(-square((r-.933)/.143));
        let rose=mix(porcelain,vec3f(.222,.102,.096),canthus)*(.984-.195*haze);
        let sclera=rose*(.642+.358*smoothstep(.877,1.154,r));
        let red=vec3f(.119,.024,.016)*smoothstep(.621,.996,-v.rim.z);
        pigment=mix(sclera+red,stria*rim,iris);
        pigment*=mix(vec3f(.737,.648,.591),vec3f(1.),crease)*(.878+.122*under);
        let field=.433+.567*v.rim.w;
        ao=field*(.573+.427*under)*(.891+.109*over)*(1.-.211*side);
        rough=.123+.058*(1.-under)-.087*edge*(1.-.7*side);
      }else{
        let lash=v.uv.y>.5;
        let skin=vec3f(.219,.104,.059)*complexion(round(v.prior.z));
        let strands=traits(round(v.prior.z)+2917.);
        // Resolve a bed of short hairs against the complexion instead
        // of a continuous black stripe under the separate arch fibres.
        let groups=noise(v.uv*vec2f(137.2,33.8)+strands.yw*3.17)-.5;
        let fringe=smoothstep(.156,.897,paint.a);
        let density=saturate((.671+.273*strands.z+.531*groups)*fringe);
        let shade=mix(skin*.609,max(pigment*.733,vec3f(.017,.009,.006)),density);
        pigment=select(shade,mix(skin*.327,vec3f(.013,.007,.005),density),lash);
        rough=.674;
      }
    }
    if(layer==24u){
      let bark=textureSampleGrad(surface,repeatTex,v.uv,9,dx,dy);
      perturbed=unit(n+(bark.x-.5)*t*1.84-(bark.y-.5)*b*1.84);
      rough=max(.55,bark.b);
      // A furrow in the bark remains sheltered by the tree. Retain
      // both the angular integral and the fine scale texture.
      ao=bark.a*select(1.,.358+.642*ao,mode==10u);
      if(mode==10u&&d<24.){
        // Pale scales, moisture in the low furrows, and a little
        // lichen on bark near the canal. The texture coordinates move
        // with the limb, also in its water reflection.
        let area=1.-smoothstep(9.,24.,d);
        let ridges=noise(v.uv*vec2f(21.,8.));
        let scale=noise(v.uv*vec2f(124.,98.));
        let dust=smoothstep(.38,.84,.741*ridges+.259*scale);
        let moss=(1.-smoothstep(1.68,2.56,v.p.y+.32*scale))*area;
        pigment*=1.+area*clamp(.126+.72*(ridges-.51)+.46*(scale-.5),-.28,.72);
        pigment=mix(pigment,pigment*vec3f(.526,.831,.578),moss);
        pigment+=vec3f(.068,.062,.038)*dust*dust*area*(.367+.77*moss);
        ao=mix(ao,sqrt(max(0.,ao)),.728*area);
        rough=clamp(rough+.125*dust*area-.16*moss,.431,.951);
      }
    }
    if((layer>=35u&&layer<=44u)||id==66u){
      let material=textureSampleGrad(surface,repeatTex,v.uv,select(i32(layer)-17,38,id==66u),dx,dy);
      let dv=2.*(material.xy-.5);
      perturbed=unit(n+dv.x*t+dv.y*b);
      ao*=.39+.61*material.a;
      rough=material.b;
      if(id==47u&&d<19.){
        // The exposed lip and burnished shoulder catch the sky. Soot
        // collects at the foot, with a broad matte band above it.
        let h=fract(4.*(1.-v.uv.y));
        let radius=max(length(dx),length(dy));
        let near=1.-smoothstep(.006,.016,radius);
        let rim=smoothstep(.913,.978,h)*near;
        let foot=1.-smoothstep(.054,.286,h);
        let shoulder=(1.-smoothstep(.013,.285,abs(h-.496)))*near;
        let gloss=smoothstep(.036,.218,paint.r);
        let response=vec3f(.213,.127,.057)*rim;
        let weight=1.-smoothstep(9.,19.,d);
        pigment+=weight*response*(.286+.321*gloss);
        rough=clamp(rough+weight*(.112*foot-.094*shoulder*gloss-.139*rim),.213,.86);
      }
    }
    if(mode==3u&&id==49u&&v.uv.x< -21.5){
      // Nested, tightly curled petals. The first row grows upwards
      // against the centre and the fringe rolls back toward the stem.
      let q=vec2f(fract(v.uv.x),saturate((1.-v.uv.y)/.19));
      let pixel=max(length(dx),length(dy));
      let sharp=1.-smoothstep(.009,.072,pixel);
      let rings=fract(q.y*3.67+.358*sin(q.x*56.549+.34));
      let turn=q.x*69.115+q.y*4.677+1.344*sin(q.x*37.7);
      let ribbon=sin(turn);
      let ripple=smoothstep(.412,.868,rings)-.49;
      let side=cos(turn);
      let tips=smoothstep(.08,.69,q.y);
      let pattern=sharp*(.263*ripple+.141*ribbon);
      pigment=mix(pigment,v.color*vec3f(.922,.876,.714),.354)*(.909+.354*tips+pattern);
      perturbed=unit(mix(n,perturbed,.416)+sharp*(t*.291*side+b*.427*ripple));
      rough=.639-pattern*.267;
      ao=mix(ao,1.,.276+.292*tips);
    }
    if(mode==11u&&id==23u&&d<12.){
      // The raised yarn of a rolled tie or tump strap. Preserve the
      // broad fold beneath the close, oblique fibre highlight.
      let pixel=max(length(dx),length(dy));
      let fade=1.-smoothstep(.002,.012,pixel);
      let warp=noise(v.uv*vec2f(307.,24.))-.5;
      let weft=noise(v.uv*vec2f(58.,419.)+.12*warp)-.5;
      let slub=noise(v.uv*vec2f(32.,9.))-.5;
      let grit=warp+.553*weft;
      pigment*=1.+.179*slub+.341*grit*fade;
      perturbed=unit(n+fade*(.38*warp*t+.361*weft*b)+.12*slub*b);
      rough=.716+.082*slub+.183*grit*fade;
    }
    if(mode==11u&&id==51u&&d<16.){
      // Small darning rectangles follow the yarn directions. Tint gently
      // sun-worn fibre and inhibit its specular response at the edge.
      let lot=traits(round(v.prior.z)+876.);
      let lengthwise=fract(v.uv.y*4.);
      let motif=traits(round(v.prior.z)+13542.);
      let st=vec2f(fract(v.uv.x),lengthwise);
      let edge=min(lengthwise,1.-lengthwise);
      let near=1.-smoothstep(5.4,16.,d);
      let grime=noise(st*vec2f(37.1,17.4)+.713*lot.zx);
      let dirty=1.-smoothstep(.024,.227,edge);
      let dust=dirty*(.059+.051*lot.y+.119*grime);
      let thread=noise(st*vec2f(121.7,17.9)+lot.zx*9.)-.481;
      let loom=noise(st*vec2f(8.,7.)+motif.wz*1.65);
      let load=.997+.123*thread+.126*(grime-.5)+.086*(loom-.5)-dust;
      // Blue and red embroidery age differently. At oblique angles
      // the weave is compressed and the raised borders scatter light.
      let red=saturate((paint.r-paint.g*1.41)*5.74);
      let blue=saturate((paint.b-paint.r)*5.72);
      let stitch=red*vec3f(.172,-.097,-.172)+blue*vec3f(-.16,.243,.271);
      let fade=mix(vec3f(1.),vec3f(load)+dust*vec3f(.312,-.065,-.261),near);
      pigment*=fade*(1.+.74*motif.y*stitch);
      rough=clamp(rough+near*(.091*grime-.072*(red+blue)),.422,.953);
      if(lot.w>.736){
        let band=fract(floor(v.uv.y*4.)*.367);
        let xy=st-(vec2f(.378+.338*band,.541)+vec2f(.316,.168)*lot.xy);
        let tear=.0018*thread+.0023*(grime-.5);
        let rect=abs(xy+vec2f(.073,-.169)*xy.yx)-vec2f(.021,.048)-tear;
        let outside=max(rect.x,rect.y*.476);
        let pixel=clamp(.739*max(length(dx),length(dy)),.00047,.021);
        let fill=1.-smoothstep(-pixel,pixel,outside);
        let seam=1.-smoothstep(.0006,.0016+pixel,abs(outside+.0047));
        let stitches=.5+.35*cos(dot(xy,vec2f(886.,376.)));
        let threadFade=1.-smoothstep(.001,.005,pixel);
        let hem=near*seam*threadFade;
        pigment=mix(pigment,pigment*vec3f(1.12,.954,.81)+vec3f(.033,.021,.012),near*fill*.519);
        pigment*=1.+hem*(stitches-.386);
        perturbed=unit(perturbed+.128*hem*sign(outside+.005)*(t*sign(xy.x)+b*sign(xy.y)));
      }
    }
    if(mode==16u&&(id==51u||id==23u||id==48u)&&d<93.){
      // Sun exposure and stains accumulate along the yarn. These use
      // cloth coordinates so a gust never slides dye over the surface.
      let uv=v.uv;
      let bloom=noise(uv*vec2f(12.789,19.812)+5.14);
      let cracks=noise(uv*vec2f(62.5,36.177)+1.953);
      let wisp=noise(uv*vec2f(313.61,173.31)+.71);
      let local=textureSampleGrad(atlas,repeatTex,uv*vec2f(9.,10.14),8,9.17*dx,9.17*dy).r;
      let mark=bloom*.419+cracks*.271+.194*wisp+1.611*local;
      let stain=1.-smoothstep(.23,.42,mark);
      let dust=saturate(.21+.683*(mark-.512));
      let pale=vec3f(.582,.404,.239);
      let face=mix(pigment,pale,dust*.301);
      let porosity=1.-smoothstep(.186,.63,341.*max(length(dx),length(dy)));
      let thread=noise(uv*vec2f(164.77,468.36))-.5;
      let fresh=face*(.853+.221*mark+.286*porosity*thread)*(1.-.246*stain);
      let influence=(1.-smoothstep(32.,93.,d));
      pigment=mix(pigment,fresh,influence);
      perturbed=unit(perturbed+influence*(t*thread*.117*porosity+b*(wisp-.5)*.087));
      rough=clamp(rough+.082*stain,.49,.948);
    }
    if(id==55u){
      // Cypress has two waterlines while rolling. The surface of the
      // lake cuts across the moving wood, leaving a dark band along
      // its original waterline. The upturned bottom stays wet.
      let uv=v.uv;
      let heel=1.-smoothstep(.194,.969,v.rim.z);
      let near=1.-smoothstep(19.,47.,d);
      let stria=noise(uv*vec2f(193.,22.));
      let flow=noise(uv*vec2f(43.,9.61));
      let strake=noise(uv*vec2f(17.36,1.41));
      let capillary=.068+.063*flow+.041*stria;
      let meniscus=hullLine(v,d);
      let wash=1.-smoothstep(meniscus-.013,max(meniscus+.018,capillary+.137),v.p.y);
      let sheen=1.-smoothstep(meniscus,max(meniscus+.025,capillary),v.p.y);
      let old=1.-smoothstep(-.021,.147,v.rim.y+.039*(flow-.49));
      let raised=smoothstep(-.031,.394,v.p.y-meniscus);
      let film=heel*old*(1.-.143*raised);
      let sat=max(wash,film);
      let lines=uv*vec2f(473.,23.);
      let scratch=(noise(lines)-.5)*(1.-smoothstep(.33,1.3,473.*max(abs(dx.x),abs(dy.x))));
      let flank=noise(uv*vec2f(11.,8.));
      let pore=noise(uv*vec2f(41.9,237.));
      let worn=mix(vec3f(.806,.76,.669),vec3f(1.27,1.185,1.133),strake);
      pigment*=.79+.414*flank+.401*scratch;
      pigment*=mix(vec3f(1.),worn,.763*near);
      // Only the pore layer below the outer water film absorbs here.
      // Leave the glossy interface and its angle to the second pass.
      pigment*=mix(vec3f(1.),vec3f(.691,.617,.532)+.073*heel*old,sat);
      rough=mix(rough,.257-.101*max(sheen,film),sat);
      perturbed=unit(perturbed+t*(.333*scratch-.159*(flow-.5))+b*(pore-.5)*.061);
      if(near*heel>.002){
        let down=t.y*uv.x+b.y*uv.y;
        // Advect by distance along the surface. Multiplying absolute
        // time by an instantaneous tangent makes the highlight jump
        // when the log rolls, especially late in a long session.
        let drift=.993*uv.y+.023*(strake-.5)+.008*(flow-.5);
        let broad=noise(vec2f(51.37*drift,6.81*uv.x+.207*f.eye.w));
        let lane=vec2f(162.*drift+1.119*broad,9.74*uv.x+.47*down+.448*f.eye.w+1.257*v.rim.w);
        let fine=1.-smoothstep(.431,1.19,162.*max(abs(dx.y),abs(dy.y)));
        let drops=noise(lane);
        let lip=noise(lane+vec2f(.676,.051));
        let trickle=smoothstep(.416,.817,.346*broad+.447*drops+.207*pore);
        let fall=max(film,trickle*heel*raised);
        let pool=noise(uv*vec2f(6.1,42.42)+2.76*broad);
        let seam=(drops-lip)*fine;
        let slope=.164*(pool-.5)+.058*seam;
        let still=unit(n+t*(.061*(stria-.5)+.072*(broad-.5))+b*slope);
        let glint=near*fall;
        perturbed=unit(mix(perturbed,still,.74*glint)+b*(seam*.211*glint));
        rough=mix(rough,.179+.173*(1.-trickle)-.029*pool+.029*(1.-fine),glint);
        pigment*=1.-.291*glint*(1.-sat);
      }
      let cut=1.-smoothstep(.025,.091,abs(v.p.y-meniscus));
      ao*=.731+.26*flow+.06*pore;
      pigment*=1.-.181*cut;
    }
    if(layer<=8u||(layer>=27u&&layer<=34u)){
      let baseLayer=select(i32(layer),i32(layer)-17,layer>=27u);
      let traceLayer=select(baseLayer,i32(textureNumLayers(surface))-1,cutTimber);
      let trace=textureSampleGrad(surface,repeatTex,v.uv,traceLayer,dx,dy);
      let normal=(trace.xy-.5)*2.;
      // Reconstruct the third tangent component of the measured normal.
      // A strongly raked flake loses most of its contrast if Z is fixed
      // at one. Reproject onto an orthonormal frame for sheared UVs.
      let sn=dot(normal,normal);
      let z=sqrt(max(.047,1.-sn));
      let tangent=unit(t-n*dot(n,t));
      let bitangent=cross(n,tangent)*sign(dot(cross(n,tangent),b));
      let scale=select(select(.885,.649,layer==1u||layer==3u),1.096,layer==5u);
      let detail=unit(n*z+normal.x*tangent-normal.y*bitangent);
      perturbed=unit(mix(n,detail,scale));
      ao*=mix(.25,1.,trace.a);
      rough=clamp(trace.b,.43,1.);
      pigment*=reflectance(layer);
      if(mode==16u&&id==4u&&d<29.){
        // Water on split cane wicks down the grain and stops at the
        // harder ring. Dirt and sun act on different spatial scales.
        let span=1.-smoothstep(14.,29.,d);
        let uv=v.uv;
        let pixel=max(length(dx),length(dy));
        let fleck=(noise(vec2f(51.,6.15)*uv)-.5)*(1.-smoothstep(.009,.037,pixel));
        let detail=1.-smoothstep(.004,.017,pixel);
        let vein=(noise(vec2f(134.,22.67)*uv+.624)-.5)*detail;
        let field=noise(v.p.xz*2.66+v.p.y*.42)-.5;
        let weather=noise(v.p.xz*1.076+v.p.y*1.42+1.3)-.5;
        let crown=abs(2.*fract(uv.y*3.09+.14*fleck)-1.);
        let crisp=1.-smoothstep(.034,.137,max(abs(dx.y),abs(dy.y)));
        let seam=(1.-smoothstep(.018,.109,crown))*crisp;
        let scar=smoothstep(.064,.493,field+.24*weather+.21*fleck);
        let wear=1.-smoothstep(.286,.537,trace.r+.13*vein);
        let grey=vec3f(.871,.994,1.312);
        let rain=mix(vec3f(1.),vec3f(.653,.603,.562),scar);
        let value=1.-.374*seam+.346*weather+.197*field+.192*fleck+.133*vein;
        let bark=span*mix(vec3f(1.),grey,wear)*rain;
        pigment*=vec3f(1.-span)+bark*value;
        let scratch=.18*vein-.098*fleck;
        perturbed=unit(perturbed+span*(scratch*t+b*(.12*seam+.052*fleck)));
        rough=clamp(rough+span*(.076*scar+.043*wear-.103*seam),.361,.927);
      }
      if(mode==21u&&id==5u){
        // The grass scan spans one mat. Short grooves and split straw
        // parallel to the grain are band limited by the pixel footprint.
        let fine=1.-smoothstep(.339,1.21,412.*max(abs(dx.x),abs(dy.x)));
        let chaff=noise(v.uv*vec2f(412.,8.7))-.5;
        let tow=noise(v.uv*vec2f(109.8,3.81))-.5;
        let dry=noise(v.p.xz*1.196+.79*v.p.y);
        let tan=mix(vec3f(.806,.872,.789),vec3f(1.191,1.206,1.188),dry);
        let strand=noise(v.uv*vec2f(54.21,1.449))-.5;
        let patches=noise(v.p.xz*.471-.627*v.p.y);
        let darken=smoothstep(.581,.889,patches+.331*strand+.24*tow);
        let mildew=mix(vec3f(1.02,1.,.981),vec3f(.376,.418,.324),darken*.737);
        pigment*=tan*mildew*(.998+.39*tow+.615*fine*chaff+.297*strand);
        perturbed=unit(mix(n,perturbed,.979)+t*(.121*tow+.268*fine*chaff+.107*strand));
        rough=mix(.824,rough,.47);
        ao*=.947+.106*(tow+.5);
      }
      let world=v.p;
      let sheet=select(select(world.xy,world.zy,abs(n.x)>abs(n.z)),world.xz,abs(n.y)>.73);
      let erosion=textureSampleLevel(atlas,repeatTex,sheet*.172+vec2f(.271,.615),8,clamp(log2(max(.02,d*.134)),0.,7.)).g*17.2;
      let coarse=textureSampleLevel(atlas,repeatTex,spin(sheet,.46)*.039,8,clamp(log2(max(.02,d*.038)),0.,7.)).r*15.3;
      if(id==46u){
        // Sandals polish the centre. Loose stone, water and packed earth
        // collect beside the raised curbs. Use the actual road section.
        let path=abs(v.rim.x+.062*(coarse-.9)+.04*(erosion-.71));
        let sand=textureSampleGrad(atlas,repeatTex,v.uv*.571,6,dx*.571,dy*.571);
        let gravel=textureSampleGrad(atlas,repeatTex,v.uv*1.837,32,dx*1.837,dy*1.837);
        let gravelTrace=textureSampleGrad(surface,repeatTex,v.uv*1.837,15,dx*1.837,dy*1.837);
        let edges=smoothstep(.184,.521,path+.046*(coarse+erosion-1.89)+.129*(sand.r-.5));
        let scuff=smoothstep(.174,.583,gravel.r+.157*coarse);
        let loose=mix(gravel.rgb*vec3f(1.46,1.48,1.57),sand.rgb*vec3f(.937,.99,1.06),scuff*.82);
        let firm=mix(pigment*vec3f(1.27,1.11,1.),sand.rgb*v.color*vec3f(1.13,1.37,1.66),smoothstep(.332,.617,sand.r));
        pigment=mix(firm,loose*v.color,edges);
        let slope=2.*(gravelTrace.xy-.5);
        let aggregate=unit(n+.841*(slope.x*t-slope.y*b));
        perturbed=unit(mix(perturbed,aggregate,edges));
        ao=mix(ao,gravelTrace.a,edges*.67);
        rough=mix(.76,.948,edges);
      }
      let age=clamp(.48+.295*coarse+.261*erosion,.56,1.21);
      let border=min(v.rim.xz,v.rim.yw);
      let chip=1.-smoothstep(.0,.069,min(border.x,border.y)*1.5);
      let damp=(1.-smoothstep(1.49,2.44,world.y+.55*(erosion-.91)))*(1.-abs(n.y)*.79);
      let wet=1.-smoothstep(.016,.64,world.y+.21*(erosion-1.));
      pigment*=age*mix(vec3f(1.),vec3f(.65,.585,.49),damp);
      pigment*=mix(vec3f(1.),vec3f(.383,.381,.267),wet);
      rough=mix(rough,.253,wet);
      if(mode==19u){
        // Each step covers one period. The integrated fundamental fades
        // continuously as the pixel footprint reaches one tread. Keep
        // the broad polished paths and occasional courses visible.
        let t=v.rim.x;
        let footprintWidth=clamp(footprint,.002,1.)*PI;
        let coverage=sin(footprintWidth)/footprintWidth;
        let stair=fract(t);
        let ledge=-cos(t*TAU)*coverage;
        let back=abs(stair-.5);
        let visibility=1.-smoothstep(.006,.067,v.rim.y);
        let close=1.-smoothstep(19.,61.,d);
        let x=abs(v.p.x)-12.;
        let horizontal=abs(x);
        let scuff=exp(-.169*square(x-.811*sin(.039*t)-.521))+.359*exp(-.876*square(x+6.1));
        let reach=1.-smoothstep(7.61,10.72,horizontal);
        let clean=(1.-smoothstep(.096,.376,back))*(1.-v.rim.z);
        let bed=noise(vec2f(x*.841,t*.051));
        let ash=noise(vec2f(x*.311,t*.127))*.337+coarse*.439+erosion*.221;
        let stain=clamp(.756+.332*ash+.14*bed,.733,1.23);
        let course=.779+.236*smoothstep(.193,1.076,abs((t-66.)/11.-round((t-66.)/11.))*4.2);
        let e=.827+.256*scuff+.157*reach;
        let grey=vec3f(1.21,1.224,1.206);
        let dull=mix(vec3f(.66,.573,.471),grey,.387+.593*reach);
        pigment*=dull*e*stain*course*(1.+.415*v.rim.z*ledge+.181*clean)*(1.053-.419*v.rim.z);
        ao*=1.-.238*visibility*close;
        rough=mix(rough,.513,scuff*clean*.66);
      }
      if(world.y<1.95&&f.shallows.y>.001){
        let axis=vec2f(world.x+world.z,world.y);
        let stone=id==2u||id==41u||id==45u;
        let spall=noise(axis*vec2f(4.37,11.36));
        let splash=noise(axis*vec2f(1.33,3.81))-.5;
        let stain=world.y+.11*(erosion-.89)+.24*splash+.079*(spall-.5);
        let film=1.-smoothstep(.008,.25,stain+.067*(.5-spall));
        let dry=smoothstep(.48,1.29,stain);
        let green=(1.-dry)*smoothstep(.29,.78,spall*.71+.32*coarse+.371*splash);
        let salts=exp(-square((stain-.424)*12.))*(.21+.79*spall);
        let algae=mix(vec3f(.365,.49,.217),vec3f(.668,.79,.456),spall);
        let newColor=pigment*mix(vec3f(1.),algae,green*select(.5,.867,stone));
        pigment=mix(pigment,newColor+(.036*salts+.003)*vec3f(1.,.913,.767),f.shallows.y);
        let stoneRough=mix(clamp(trace.b+.14,.63,.98),.357+.28*spall,film);
        rough=mix(rough,stoneRough,f.shallows.y);
      }
      if(f.lens.z>.001&&d<216.&&mode!=3u&&mode!=10u&&mode!=14u&&mode!=15u){
        let strength=f.lens.z*(1.-smoothstep(148.,216.,d));
        let near=abs(world.y-1.614);
        let axial=abs(n.y);
        let chalk=textureSampleLevel(atlas,repeatTex,sheet*vec2f(.374,.318)-.26,8,clamp(log2(max(.02,d*.31)),0.,6.)).g*16.8;
        let dust=clamp(.481*coarse+.339*erosion+.247*chalk,.17,1.6);
        let uvQ=spin(sheet,.582)*.271;
        let dd=vec2f(length(dpX),length(dpY));
        let mip=clamp(log2(max(.01,max(dd.x,dd.y)*287.)),0.,9.);
        let site=textureSampleLevel(districtUse,bilinear,(world.xz+.15*vec2f(erosion-.9,chalk-.83))/1408.+.5,0.);
        if(mode==18u&&world.y>9.&&axial<.712){
          // Fine runoff follows the fall line, even on the battered
          // walls. Broken limewash reveals rough pink aggregate.
          let wallUv=sheet*vec2f(.278,.061);
          let flow=textureSampleLevel(atlas,repeatTex,wallUv,8,mip-.71).g*18.;
          let dusting=textureSampleLevel(atlas,repeatTex,sheet*.292,31,mip+.138).rgb;
          let flake=textureSampleLevel(surface,repeatTex,sheet*.292,14,mip+.074);
          let run=vec2f(sheet.x*12.44,sheet.y*.63)+noise(sheet*.631)*.71;
          let tint=noise(run*vec2f(.39,1.))*.5+noise(run*vec2f(1.98,1.713))*.31+noise(sheet*4.67)*.19;
          let scar=.476*dust+.179*flow+.314*tint+.44*flake.a+.12*dusting.x;
          let lime=1.-smoothstep(.847,.946,scar);
          let pigmentDye=clamp(.756+.153*flow+.332*(tint-.27)+.117*(chalk-.724),.54,1.129);
          let ochre=vec3f(.326,.196,.128)*flow+dusting*vec3f(.612,.55,.37);
          let dustColor=mix(vec3f(.74,.605,.572),vec3f(1.034,1.,.99),smoothstep(.393,1.29,flow));
          let erosionColor=mix(dustColor*pigment*pigmentDye,ochre,lime*.526);
          pigment=mix(pigment,erosionColor,strength);
          let substrate=unit(n+1.557*(t*(flake.x-.5)-b*(flake.y-.5)));
          perturbed=unit(mix(perturbed,substrate,strength*(.12+.69*lime)));
          rough=mix(rough,mix(.781,flake.b,lime),.39*strength);
        }
        if(near<.173&&axial>.725&&(id==3u||id==6u||id==46u||id==2u||id==1u)){
          // Dust is polished away along the heavily used parts of the lane.
          // Moist soil, grit and organic material collect beside objects.
          let scuff=site.z;
          let dirt=site.r;
          let roots=site.g;
          let coast=textureSampleLevel(banks,bilinear,world.xz/6144.+.5,0.).x;
          let shore=smoothstep(.004,.077,coast);
          let trace=textureSampleLevel(surface,repeatTex,uvQ,15,mip);
          let grit=textureSampleLevel(atlas,repeatTex,uvQ,32,mip+.371).rgb;
          let clay=textureSampleLevel(atlas,repeatTex,uvQ*.536,33,mip-.412).rgb;
          let dry=clay*vec3f(1.03,1.113,1.279);
          let loose=grit*vec3f(1.197,1.156,1.09);
          let aggregate=mix(dry,loose,smoothstep(.252,.696,.45*grit.r+.34*erosion));
          let pattern=clamp(.37+.52*grit.r+.28*chalk+.331*coarse,.61,1.66);
          let edge=clamp(dirt+.57*roots+.34*shore,0.,1.);
          let weight=dust+.521*pattern;
          let track=smoothstep(.46,1.,scuff)*smoothstep(.87,1.56,weight);
          let bark=smoothstep(.28,.72,roots+.36*(1.438-weight)-.22*track);
          let ceremonial=(1.-smoothstep(100.,111.,max(abs(world.x),abs(world.z))));
          let deposition=.238*(1.-track)+.613*edge+.36*roots+.409*(1.38-weight)+.417*(1.-trace.a)-.107*ceremonial;
          let scatter=smoothstep(.391,.952,deposition);
          let mud=.23*roots+.56*bark;
          let grains=max(bark,scatter*.941);
          var albedo=mix(pigment*mix(vec3f(.889,.844,.777),vec3f(1.11,1.064,1.043),track),aggregate,grains);
          albedo*=mix(vec3f(1.),vec3f(.419,.438,.246),mud);
          let wet=clamp(1.-.227*shore-.337*dirt*dirt-.301*bark,.417,1.07);
          albedo*=wet*clamp(.63+.379*dust,.69,1.14);
          let slope=vec2f(trace.x-.5,trace.y-.5)*1.881;
          let ground=unit(vec3f(slope.x*.834+slope.y*.55,1.,-.55*slope.x+.834*slope.y));
          perturbed=unit(mix(perturbed,ground,grains*strength));
          pigment=mix(pigment,albedo,strength);
          ao*=mix(1.,(.816+.184*trace.a)*(1.-.48*pow(dirt,6.)),strength);
          rough=mix(rough,clamp(.959-.151*track-.251*shore,.53,1.),strength);
        }else if(layer==1u&&(mode>=64u||mode==20u||mode==25u)){
          let distanceToLip=min(border.x,border.y);
          let relief=textureSampleLevel(atlas,repeatTex,uvQ*.64,30,mip).rgb;
          let trace=textureSampleLevel(surface,repeatTex,uvQ*.64,13,mip-.443);
          let scratch=textureSampleLevel(atlas,repeatTex,sheet*vec2f(.92,.13),8,mip).g*18.;
          let hard=saturate(1.-distanceToLip*.761);
          let drip=saturate(.45*scratch+.35*chalk+.266*erosion);
          let leak=saturate(site.w+.44*hard)*axial;
          let rain=1.-smoothstep(1.754,3.18,world.y+.525*(chalk-.737));
          let erode=.672*chalk+.176*erosion+.289*coarse+.21*trace.a+.118*drip;
          let loss=.492*rain+.16*hard+.347*leak+.145*(1.-drip);
          let hole=(1.-smoothstep(.551,.678,erode-loss))*(1.-axial);
          let stone=relief*vec3f(1.588,1.844,2.144);
          let slope=(trace.xy-.5)*1.886;
          let exposed=unit(n+t*slope.x-b*slope.y);
          let grime=mix(vec3f(.307,.294,.238),vec3f(1.038,1.022,.991),saturate(.423+.574*dust-.278*loss-.18*rain-.154*hard*(1.-drip)));
          var albedo=mix(pigment,stone,hole*.927)*grime;
          let lower=1.-smoothstep(.0,1.,v.rim.z);
          let run=smoothstep(.46,.994,1.33-drip)*hard;
          albedo*=1.-.17*run-.24*lower*(1.-axial)-.147*leak;
          ao*=mix(1.,(1.-.316*leak-.19*lower*(1.-axial))*mix(1.,trace.a,hole),strength);
          perturbed=unit(mix(perturbed,exposed,hole*strength));
          if(axial<.731&&d<94.){
            let fall=wallCoat(world,n,v.rim,albedo,perturbed,mip);
            let coat=(1.-smoothstep(.372,.731,axial))*(1.-smoothstep(43.,94.,d))*(1.-.841*hole);
            albedo=mix(albedo,fall.colour,coat);
            ao*=mix(1.,fall.cavity,coat*strength);
            rough=mix(rough,fall.roughness,coat*strength);
            perturbed=unit(mix(perturbed,fall.direction,coat*strength));
          }
          pigment=mix(pigment,albedo,strength);
        }
      }
      if(layer==1u){
        let under=textureSampleGrad(atlas,repeatTex,v.uv*.73+vec2f(.164,.88),2,dx*.73,dy*.73).rgb;
        let scar=1.-smoothstep(.46,.688,.68*erosion+.32*coarse-.097*chip);
        pigment=mix(pigment,mix(under,vec3f(.44,.385,.315),.153),scar*.58+chip*.056);
      }
    }
  }
  if(mode==11u&&(v.flags.y&16711680u)!=0u){
    // A wet fibre darkens much more than skin. Small changes in
    // film thickness leave beads visible across the shoulder and hair.
    // Noise follows the real UVs while the person turns and climbs.
    let wet=f32((v.flags.y>>16u)&255u)/255.;
    let skin=layer>=17u&&layer<=20u;
    let hair=layer==21u;
    let cloth=id==51u||id==23u||id==48u;
    if(skin||cloth||hair){
      let ripple=noise(v.uv*vec2f(183.,57.));
      let bead=smoothstep(.67,.96,noise(v.uv*vec2f(306.,248.)+.29*ripple));
      let damp=wet*(.792+.208*ripple);
      let dye=select(select(.847,.579,hair),.483,cloth);
      pigment*=mix(1.,dye,damp);
      let finish=select(.231,.369,cloth)+.11*(ripple-.5)-.077*bead;
      rough=mix(rough,finish,damp);
      perturbed=unit(perturbed+(t*(ripple-.5)+b*(bead-.173))*.153*wet);
    }
  }
  if((mode==16u||mode==13u)&&id==0u&&d<18.){
    // Hand-shaped ears on the vessels and small turned goods. Their
    // tube charts follow the curve, including on an airborne sherd.
    let span=1.-smoothstep(8.,18.,d);
    let snub=vec2f(.62,.348);
    let q=v.uv*snub;
    let ware=textureSampleGrad(surface,repeatTex,q,18,dx*snub,dy*snub);
    let heat=textureSampleGrad(atlas,repeatTex,q*1.7,33,dx*snub*1.7,dy*snub*1.7).r;
    let glaze=saturate(.518+heat*.797);
    let score=2.*ware.xy-1.;
    pigment*=1.+span*clamp(2.35*(heat-.144),-.31,.308);
    perturbed=unit(perturbed+span*(t*score.x+b*score.y)*1.48);
    rough=mix(rough,mix(.756,ware.b,glaze),span);
  }
  if(mode==5u&&id==0u&&v.uv.x>=7.99){
    // Ridges are parallel to the leaf. Water loss and abrasion first
    // show on the raised lip and on the imprint of the previous blade.
    n=select(-n,n,exposed);
    let q=v.uv;
    let across=q.x-2.*floor((q.x+.01)*.5)-.5;
    let edge=abs(across)*2.08;
    let tip=smoothstep(.862,1.,q.y);
    let wear=smoothstep(.556,.921,edge);
    let extent=length(dx)+length(dy);
    let fine=1.-smoothstep(.012,.116,extent);
    let detail=1.-smoothstep(.0016,.021,extent);
    let stain=noise(q*vec2f(4.7,22.37));
    let side=noise(q*vec2f(21.39,14.73));
    let fibre=noise(q*vec2f(64.,7.12));
    let ridge=(1.-smoothstep(.012,.064,abs(edge+.113*sin(q.y*9.)-.654-.087*stain)))*fine;
    let white=(.071*ridge+.043*wear)*smoothstep(.091,.55,q.y);
    let scab=smoothstep(.71,.846,.59*stain+.41*side)*(wear+.25*tip)*fine;
    let score=(fibre-.5)*detail;
    let cloud=(stain-.5)*.41+(side-.5)*.153;
    pigment*=1.16+cloud*fine+.37*score;
    pigment+=vec3f(.974,1.033,1.167)*white;
    pigment=mix(pigment,vec3f(.146,.079,.037),scab*.78);
    perturbed=unit(n+t*(.237*score+.061*sign(across)*ridge+.223*scab)+b*(.087*cloud*fine));
    rough=.432+.077*wear+.104*cloud+.228*scab-.093*score;
    ao*=.719+.281*smoothstep(.016,.52,q.y);
  }
  if(mode==24u&&id==0u){
    let lightGate=1.-smoothstep(.023,.113,length(dx)+length(dy));
    if(v.uv.x>=3.99&&v.uv.x<=5.01){
      // Pale primary rib and tapering lateral veins, rolled lengthwise.
      let q=v.uv-vec2f(4.5,0.);
      let crease=1.-smoothstep(.004,.037,abs(q.x));
      let ribs=9.*(q.y+abs(q.x)*.486+q.x*q.x*.312);
      let lattice=1.-smoothstep(.0,.127,abs(fract(ribs)-.5));
      let vein=(crease*.416+lattice*.173)*lightGate;
      let stoma=noise(v.uv*vec2f(71.1,34.77))-.5;
      pigment*=vec3f(1.,1.,1.)+vein*vec3f(1.,.774,.409)+.173*stoma;
      perturbed=unit(n+lightGate*(t*(.22*sign(q.x)*crease+.187*stoma)+b*.109*lattice));
      rough=.606+.128*stoma+.128*vein;
    }else if(v.uv.x>=5.99){
      let bloom=noise(v.uv*27.8);
      pigment=mix(pigment,pigment*vec3f(1.416,1.267,1.594),bloom*.28);
      rough=.608+.183*bloom;
    }else{rough=.717;}
  }
  if(mode==1u&&(id==26u||(id==9u&&v.uv.x<.875))&&f.plumage.x>.0){
    let axes=webAxes(perturbed,b,t,v.uv,id==26u);
    return Coating(pigment,rough,ao,n,perturbed,axes[0],axes[1],fibre);
  }
  if((id==21u||id==52u)&&d<11.){
    // The braid uses U for length. On a flat lock the long axis is V.
    // Straighten each chart before following a clump down the head.
    let solid=id==52u;
    let cap=solid&&v.uv.x>1.67;
    let lone=solid&&v.uv.x<-.016;
    let grain=select(v.uv.yx,v.uv,solid);
    let sx=select(g.dx.yx,g.dx,solid);let sy=select(g.dy.yx,g.dy,solid);
    let lengthAxis=select(b,t,solid);let sideAxis=select(t,b,solid);
    let strength=f.softness.y*(1.-smoothstep(6.42,11.,d))*select(1.,.136,lone);
    // The outside row of a tied braid has many starts and ends. A
    // single twist has short adjoining bundles and irregular ridges.
    let rates=select(vec2f(25.,286.),select(vec2f(17.,97.),vec2f(6.7,517.),cap),solid);
    let pitch=rates*max(abs(sx),abs(sy));
    let reach=1.-smoothstep(.23,1.43,max(pitch.x,pitch.y));
    let group=1.-smoothstep(.28,2.27,max(pitch.x,pitch.y)*.201);
    let v0=grain*rates;
    let sweep=sin(v0.x*1.32+.281*v0.y)+.416*sin(.583*v0.y-.634*v0.x);
    let crossLock=v0.y+.362*sweep;
    let bundle=noise(vec2f(.671*v0.x,crossLock*.203))-.5;
    let thread=noise(vec2f(.154*v0.x,crossLock+bundle*.777))-.5;
    let fleck=noise(vec2f(1.394*v0.x,crossLock*1.842+.211*sweep))-.5;
    let glint=clamp((1.19*thread+.717*fleck)*reach+bundle*group,-.853,.984);
    let tilt=strength*(.401*thread*reach+.296*bundle*group+.069*group*sweep);
    let side=strength*(.522*glint+.116*group*sweep);
    let flow=unit(lengthAxis+tilt*sideAxis);
    perturbed=unit(perturbed+side*sideAxis+lengthAxis*(.336*tilt+.113*glint*strength));
    // Keep separate diffuse values for deep, overlapped locks and
    // bright flyaways. Roughness changes along each short fibre.
    let pale=smoothstep(.389,.826,glint);
    let lock=clamp(1.12+.79*glint+.421*bundle*group,.399,2.016);
    pigment=mix(pigment,pigment*lock+vec3f(.0038,.0027,.0021)*max(.0,.58+glint+pale),strength);
    rough=clamp(rough+strength*(.121-.238*glint+.094*group*bundle),.202,.914);
    return Coating(pigment,rough,ao,n,perturbed,select(flow,b,solid),select(t,flow,solid),fibre);
  }
  return mineralCoat(v,g,Coating(pigment,rough,ao,n,perturbed,b,t,fibre),eye,d);
}
fn highlandLight(v:VS,m:Coating)->vec3f{
  let id=v.flags.x;let mode=v.flags.y&65535u;
  let ray=f.eye.xyz-v.p;
  let eye=unit(ray);
  let d=length(ray);
  let n=m.n;
  if(id==30u){return mountain(v.p,n,v.uv,m.pigment,eye);}
  if(id==31u||id==40u){return distant(v.p,n,m.pigment,eye,d,id==40u||mode==12u);}
  if(id==33u){return vec3f(3.6,1.72,.213)*m.pigment;}
  {
    // Narrow flows and the settling pool at the end of the aqueduct.
    let coord=v.p.xz+vec2f(.37,-2.071)*v.p.y;
    let a=noise(coord*vec2f(7.4,11.7)+f.eye.w*vec2f(.156,3.1));
    let c=noise(coord*vec2f(13.1,8.5)+f.eye.w*vec2f(-1.5,2.6));
    let watern=unit(n+vec3f(a-.5,c*a-.25,c-.5)*.16);
    let r=reflect(-eye,watern);
    let lit=shadow(v.p,watern,false);
    let shallow=m.pigment*(.135+lit*sunColor()*.107)*(.731+.39*a);
    let fresnel=.033+.692*pow5(1.-saturate(dot(eye,watern)));
    let radiance=mix(shallow,skyColor(r)*(.45+.55*lit),fresnel);
    return aerial(radiance,-eye,d,(v.p.y+f.eye.y)*.5);
  }
}
fn avianLight(v:VS,m:Coating)->vec3f{
  let eye=unit(f.eye.xyz-v.p);
  // Feather and cornea share the geometric normal and the same
  // incident beam. Keep the whole shadow traversal before the fork.
  let sunlit=shadow(v.p,m.n,true);
  // Evaluate the lighting field once for the whole avian pass. Use the
  // iris axis behind the refracting shell, and the web on every feather.
  let optic=v.flags.x==36u;
  var n=m.perturbed;
  if(optic){n=cornealAxis(m.n,m.t,m.b,v.uv);}
  let access=skyAccess(v.p,select(m.n,n,optic));
  let ambient=mix(vec3f(.175,.119,.083),vec3f(.307,.408,.541),n.y*.5+.5);
  let reflectedLight=vec3f(1.,.698,.402)*(access.y*(.77-.38*n.y)+access.z*.16);
  let cornealFill=mix(vec3f(.112,.079,.051),vec3f(.423,.442,.472),access.x);
  let prior=select(ambient*access.x+reflectedLight,cornealFill,optic);
  // Istrian stone and water return light into the wing even when
  // the eagle drops into the shadow of the arch.
  let steps=basinStrength(v.p);
  let quay=vec3f(.211,.163,.124)*(.6+.4*n.y);
  let channel=vec3f(.064,.172,.136)*(.7-.3*n.y);
  let returnFlux=mix(quay,channel,1.-smoothstep(1.5,9.4,v.p.y));
  // The bright side of the cloud deck lifts the open dorsal plane
  // once the eagle is above the roofs. Keep the occluded roots dense.
  let layer=.346*smoothstep(13.,35.,v.p.y)+.654*smoothstep(84.,678.,v.p.y);
  let vault=vec3f(.156,.184,.207)*(.25+.75*max(.0,n.y));
  let warm=vec3f(.167,.137,.096)*max(0.,dot(n,unit(vec3f(.076,.82,-.57))));
  let highSky=(vault+warm)*layer*(.29+.71*m.ao);
  let sky=volumeIrradiance(v.p,n,m.n,1u,prior)*f.params.z+returnFlux*(steps*(.19+.77*(1.-sunlit)))+highSky;
  if(optic){
    let cornea=raptorEye(v.p,m.n,eye,m.t,m.b,v.uv,m.fibre.w,sunlit,sky);
    if(v.p.y<.23&&usePrism()){return belowLake(cornea,v.p,m.n,eye,cornea,1.,true);}
    return cornea;
  }
  let color=featherBSDF(v.p,m.perturbed,m.n,eye,m.pigment,m.rough,m.ao,m.b,m.t,v.uv,m.fibre,v.flags.x==26u,v.prior.z,sunlit,sky);
  return mediumLight(v,m,eye,color);
}
fn townLight(v:VS,m:Coating)->vec3f{
  let eye=unit(f.eye.xyz-v.p);
  let id=v.flags.x;let mode=v.flags.y&65535u;
  if(id>=17u&&id<=20u){skinOptics=m.fibre.xy;}
  var color=lighting(v.p,m.perturbed,m.n,eye,m.pigment,m.rough,m.ao,id,mode,select(m.b,m.t,id==52u),v.uv);
  if(venetianGlass){
    // Tetti L/H: a shaded coppi roof takes about half its light as warm bounce from the sunlit roofs and
    // walls around it (bounce/sky ~1, E_bounce ~2% of the sun's). The game's shaded roofs read grey-magenta.
    // A constant warm term is invisible under direct sun (~14x larger) and dominant in shade.
    // Walls too (Tetti L/N): shaded walls under eaves and in narrow gaps went near-black; bounce there is 1-8x the sky.
    let roofTile=id==74u||id==111u;
    let tile=mix(vec3f(dot(m.pigment,vec3f(.2126,.7152,.0722))),m.pigment,select(.6,.7,roofTile));
    // Paving already sees the open sky; the deficit is on vertical and downward faces.
    let open=select(1.-smoothstep(.3,.8,m.n.y),.55+.45*saturate(m.n.y),roofTile);
    color+=tile*sunColor()*vec3f(.30,.22,.18)*(select(4.,6.,roofTile)/14./3.14159)*mix(m.ao,1.,select(.6,0.,roofTile))*open;
  }
  if(venetianGlass&&id==116u){
    // Cycles (Luce C): a bridge soffit sees no sky. The crown goes near-black (29,15,5),
    // only the haunches near the water carry warm bounce (~5x crown). The probe fill is too even here.
    let down=smoothstep(.15,.9,-m.n.y);
    let low=1.-smoothstep(.5,2.8,v.p.y);
    color*=mix(1.,.2+.45*low,down)*mix(vec3f(1.),vec3f(1.04,.94,.8),down);
  }
  if(venetianGlass&&v.p.y<4.74&&v.p.y>-.152&&
      (id==116u||id==99u||id==73u||id==86u||id==115u||id==71u)){
    // The rio is in open shade. Its vault sees a strip of reflected
    // daylight from the mouth of the canal. Fold the ripples toward
    // both spandrels and attenuate the return under the first storey.
    let delta=v.p.xz-vec2f(4.445,-13.245);
    let u=dot(delta,vec2f(.76792365,.64054139));
    let q=dot(delta,vec2f(.64054139,-.76792365));
    let bank=q+122.736+.169*(u-52.);
    let court=smoothstep(14.,24.2,u)*(1.-smoothstep(43.,67.,u))*
      (1.-smoothstep(3.45,9.07,abs(bank)))*(1.-smoothstep(24.,49.,distance(v.p,f.eye.xyz)));
    if(court>.002){
      let t=f.eye.w;
      let h=max(0.,v.p.y);
      let broad=vec2f(u-.56*h,bank+.318*h);
      let flex=noise(broad*.842+vec2f(-.281,.168)*t);
      let swell=noise(broad*vec2f(1.397,.763)+vec2f(.247,-.379)*t+.496*flex);
      let focus=broad*vec2f(1.177,1.324)+vec2f(.298*swell,.497*flex);
      let a=dot(focus,vec2f(4.39,1.429))+2.26*t+1.39*swell;
      let b=dot(focus,vec2f(-2.46,3.293))-1.58*t+.779*cos(a*.833);
      let c=dot(focus,vec2f(1.91,-3.06))+1.13*t+1.173*sin(b*.49);
      let drift=.566*sin(a)+.298*cos(b)+.471*sin(c);
      let caustic=exp(-22.4*drift*drift)*(.286+.714*flex);
      let tilt=.32+.68*smoothstep(-.23,.92,-m.n.y);
      let datum=(1.-smoothstep(.428,4.61,h))*(1.-smoothstep(.28,.81,m.n.y));
      let seen=court*datum*tilt*m.ao*(1.-smoothstep(29.,74.,u)*.774);
      let wash=vec3f(.0039,.0103,.0121)*(.746+.581*swell);
      let ribbon=vec3f(.042,.052,.043)*caustic;
      color+=seen*(.361+1.279*m.pigment)*(wash+ribbon);
    }
  }
  if(id==76u||id==107u||id==126u){
    let fresnel=.061+.61*pow5(1.-saturate(dot(eye,m.n)));
    let r=reflect(-eye,m.perturbed);
    let glint=min(vec3f(1.347),skyColor(r))*(.22+.76*smoothstep(.017,.473,r.y));
    if(id==126u||(!venetianGlass&&id==76u&&v.uv.x>=32.)){
      // In a narrow street a pane reflects the house across the way
      // long before it can see blue sky. Use the local light probes'
      // measured opening and return radiance for that split.
      let facing=dot(r,skyWindow.xyz);
      let reach=1.-clamp(.093+skyWindow.w*.955,.077,.891);
      let opening=smoothstep(reach-.154,reach+.136,facing);
      let opposite=.861*min(wallReturn.xyz,vec3f(.66))+vec3f(.047,.041,.038);
      let sight=fieldTrust*(1.-smoothstep(46.,78.,distance(v.p,f.eye.xyz)));
      let mirror=mix(glint,mix(opposite,glint,opening),sight);
      let clean=1.-smoothstep(.339,.661,m.rough);
      color=mix(color,mirror,fresnel*.681*clean);
      if(id==126u){
        color+=m.pigment*vec3f(.37,.319,.266)*clean;
      }
    }else{
      color=mix(color,glint,fresnel*.741);
    }
  }
  if(id==83u){color+=vec3f(1.54,.634,.201)*m.pigment;}
  if(id==120u){
    // The lighter face looks through the sheet towards the sky. Sample
    // the transmitted daylight and retain exterior sky reflections.
    let facing=smoothstep(.19,.46,m.pigment.g);
    let rim=.061+.731*pow5(1.-saturate(dot(eye,m.n)));
    let r=reflect(-eye,m.perturbed);
    let outside=min(vec3f(2.),skyColor(r));
    let beam=directSky*saturate(-dot(m.n,f.sun.xyz));
    let through=m.pigment*(vec3f(.514,.622,.703)+beam*vec3f(.911,.668,.43));
    color=mix(.289*color+facing*through,outside,rim*(.68-.54*facing));
  }
  if(mode==1u&&(id==37u||id==57u||id==58u)){
    color+=keratinBounce(v.p,m.perturbed,eye,m.pigment,m.rough,m.ao,id,v.uv);
  }
  return mediumLight(v,m,eye,color);
}
fn mediumLight(v:VS,m:Coating,eye:vec3f,color:vec3f)->vec3f{
  let id=v.flags.x;let mode=v.flags.y&65535u;
  let d=distance(f.eye.xyz,v.p);
  let n=m.n;let perturbed=m.perturbed;let pigment=m.pigment;let ao=m.ao;
  // Preserve both axes. A meniscus can span the pores in stone. Keep
  // the rough surface beneath it so the two sets of highlights differ.
  if(f.screen.z==1.&&d<577.&&mode!=1u&&!((id==63u||id==41u||id==1u||id==6u||id==2u)&&coveredFloor(v.p))){
    let slope=directionCode(perturbed,12u);
    let plane=directionCode(n,8u);
    let rough=u32(round(31.*saturate(m.rough)));
    let sun=u32(round(63.*irradianceMask.x));
    let dome=u32(round(31.*irradianceMask.y));
    interfaces=vec2u(slope|((id+1u)<<24u),plane|(rough<<16u)|(sun<<21u)|(dome<<27u));
  }
  if(f.screen.z==1.&&d<236.){
    let thin=id==61u||id==66u||id==123u||mode==16u||mode==1u||mode==14u||canopyMaterial(id)||id==16u||mode==24u;
    let size=select(select(select(.416,.196,mode==11u||mode==13u||mode==17u),.082,thin),-.103,id>=17u&&id<=20u);
    let face=unit(mix(n,perturbed,.129));
    transfer=vec2u(pack4x8unorm(vec4f(sqrt(max(vec3f(0.),pigment)),diffuseShare)),
                   pack4x8snorm(vec4f(face,size)));
  }
  if(v.p.y<.26&&(usePrism()||f.focus.y<.22||f.dive.x>.001)){
    return belowLake(color,v.p,perturbed,eye,pigment,ao,mode==1u);
  }
  return aerial(color,-eye,d,(v.p.y+f.eye.y)*.5);
}
struct Film {
  @location(0) color:vec4f,
  @location(1) motion:vec4f,
}
struct OpaqueResult {
  @location(0) color:vec4f,
  @location(1) motion:vec4f,
  @location(2) material:vec2u,
  @location(3) interfaceBits:vec2u,
}
fn assemble(v:VS,g:Differentials)->OpaqueResult{
  let radiance=shade(v,g);
  let delta=ndcToUv(v.prior.xy/max(.0001,v.prior.w))-v.h.xy/f.screen.xy;
  return composeSurface(v,radiance,delta);
}
fn composeSurface(v:VS,radiance:vec3f,delta:vec2f)->OpaqueResult{
  // A fractional response coefficient travels beside the true motion
  // vector. Keep the water and spray at the fast end of the range.
  let mode=v.flags.y&65535u;
  let blade=mode==10u&&(v.flags.x==16u||canopyMaterial(v.flags.x));
  let actor=mode==11u||mode==13u||mode==17u;
  let response=select(select(select(.0,.18,mode==5u||blade||mode==22u),.125,actor),.0625,mode==1u);
  // The path field already knows about static neighbours. Retain the
  // short-range visibility of moving feet, skirts and birds above it.
  // Negative values identify receivers illuminated by the angular
  // field. Atmospheric layers preserve this channel through compositing.
  let influence=select(.922-.263*pathTrust,-localCone.w,localCone.w>.001&&pathTrust<.001);
  let nearby=select(influence,.53,mode==1u);
  if(f.nearby.w==4.){
    return OpaqueResult(vec4f(pathTrust,pathExposure,.17,.9),vec4f(delta,v.prior.w,response),transfer,interfaces);
  }
  if(f.nearby.w==5.){
    return OpaqueResult(vec4f(localCone.w,localAperture,.13,.9),vec4f(delta,v.prior.w,response),transfer,interfaces);
  }
  return OpaqueResult(vec4f(radiance,nearby),vec4f(delta,v.prior.w,response),transfer,interfaces);
}
@fragment fn opaque(v:VS)->OpaqueResult{return assemble(v,gradients(v));}
@fragment fn reflected(v:VS)->@location(0) vec4f{return vec4f(shade(v,gradients(v)),1.);}
@fragment fn sky(v:Screen)->Film{
  let p=projectBack(v.uv,0.);
  let ray=unit(p-f.eye.xyz);
  let prior=f.previous*vec4f(skyTravel(ray),0.);
  if(f.eye.y<-.327){
    return Film(vec4f(deepSky(ray),1.),vec4f(ndcToUv(prior.xy/prior.w)-v.uv,10000.,0.));
  }
  return Film(vec4f(skyColor(ray)*select(1.,1.105,f.sun.y>.6),1.),vec4f(ndcToUv(prior.xy/prior.w)-v.uv,10000.,0.));
}
@fragment fn mirrorSky(v:Screen)->@location(0) vec4f{
  let ray=unit(projectBack(v.uv,0.)-f.eye.xyz);
  let origin=f.eye.xyz+ray*clamp(-f.eye.y/max(.002,ray.y),.0,AIR_END);
  return vec4f(aboveWater(origin,ray),1.);
}
