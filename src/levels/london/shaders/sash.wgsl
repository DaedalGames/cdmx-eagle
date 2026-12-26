// The surveyed blocks carry the number of bays and the floor as UVs.
// These are half widths and heights of the daylight openings measured on
// the twelve authored sash masks, in units of one bay and one storey.
const reveals=array<vec2f,12>(
  vec2f(.183,.257),vec2f(.183,.257),vec2f(.183,.257),
  vec2f(.204,.274),vec2f(.201,.262),vec2f(.233,.224),
  vec2f(.233,.224),vec2f(.232,.198),vec2f(.198,.281),
  vec2f(.196,.237),vec2f(.173,.247),vec2f(.163,.236));
struct Bay {uv:vec2f, shade:f32, flame:f32}
fn baySample(uv:vec2f,p:vec3f,n:vec3f,v:vec3f,id:i32,du:vec2f,dv:vec2f,dx:vec3f,dy:vec3f)->Bay{
  let pitch=vec2f(6.,-5.);
  let footprint=(abs(du)+abs(dv))*abs(pitch);
  let edge=max(footprint.x,footprint.y);
  let strength=1.-smoothstep(.061,.312,edge);
  if(strength<.0001){return Bay(uv,1.,1.);}
  let bay=uv*pitch;
  let local=fract(bay)-.5;
  let width=reveals[u32(id)%12u];
  let band=clamp(footprint*.714,vec2f(.004),vec2f(.099));
  let aperture=1.-smoothstep(width-band,width+band,abs(local));
  let opening=aperture.x*aperture.y;
  if(opening<.001){return Bay(uv,1.,1.);}
  // Intersect the sight line with the inset frame, then the curtains
  // behind it. Use the local UV differential, including corner buildings
  // with narrower bays, so a 4-inch reveal is always 4 inches deep.
  let det=du.x*dv.y-du.y*dv.x;
  let scale=sign(det)*.92/max(.0000000001,abs(det));
  let U=(dx*dv.y-dy*du.y)*scale;
  let V=(dy*du.x-dx*dv.x)*scale;
  let tangent=vec2f(dot(v,U),dot(v,V))/max(vec2f(.01),vec2f(dot(U,U),dot(V,V)));
  let ray=-pitch*tangent/max(.143,dot(v,n));
  let panel=local+ray*.1016;
  let hit=1.-smoothstep(width-band,width+band,abs(panel));
  let inner=hit.x*hit.y;
  let limit=clamp(panel,-width,width);
  let amount=opening*strength;
  let shifted=uv+(limit-local)*(amount/pitch);
  let occlusion=mix(1.,.411+.589*inner,amount);
  if(!dark()){return Bay(shifted,occlusion,1.);}
  // The facade survey is measured in bays. Recover real horizontal and
  // vertical dimensions here, using the same physical interiors as the
  // individual sheets across the road. A backing wall can be seen from
  // the front and a side partition from the wet road beneath it.
  let axis=U/6.;
  let metres=clamp(vec2f(length(axis),length(V)*.2),vec2f(1.17,1.93),vec2f(5.24,5.81));
  let footprintM=max(length(metres*du*pitch),length(metres*dv*pitch))/.92;
  let record=floor(bay)+vec2f(f32(id)*13.,round(dot(n,p)*.25));
  let seed=hash(record);
  let style=hash(record+vec2f(19.7,31.17));
  let unitRight=unit(vec3f(mix(n.z,axis.x,step(.05,length(axis))),0.,mix(-n.x,axis.z,step(.05,length(axis)))));
  let room=behindSash(limit*metres,width*metres,vec2f(seed,2.+style),unitRight,v,n,footprintM);
  let roomPower=dot(room.light,vec3f(.631,.317,.052));
  let lamp=(.823+1.758*seed)*roomPower;
  return Bay(shifted,occlusion,mix(1.,lamp*inner,amount));
}

// The modelled frontages use actual mullions, sills and jambs. Work in
// metres from the centre of the single backing plate. Intersect a room,
// then the closer desk, drapery and blind. The room and light positions
// remain fixed when a second camera sees the plate in the Thames.
struct Parlour {body:vec3f,light:vec3f,daylight:vec3f,sun:vec3f}
// The measured opening in a pitching roof. Local X follows the
// ridge, Y goes up the pitch, and positive depth enters the well.
// A well runs behind several contiguous pieces of glass.
fn underLantern(panel:vec2f,radius:vec2f,mark:vec2f,along:vec3f,eye:vec3f,face:vec3f,span:f32)->Parlour{
  let rise=unit(cross(face,along));
  let origin=panel+vec2f(mark.x,.0);
  let size=vec2f(.5*(mark.y-4.),radius.y);
  let view=vec2f(dot(eye,along),dot(eye,rise));
  let travel=-view/max(.077,dot(eye,face));
  let u=.5+.5*sin(17.65*size.x+8.08*size.y);
  let deep=1.645+.795*u;
  let edge=size+.029;
  // A lowered edge flares away from the frame into whitewashed
  // reveals. Grazing views see its underside instead of a flat glow.
  let splay=vec2f(.31,.246);
  let t=(edge-origin*sign(travel))/max(abs(travel)-splay,vec2f(.0001));
  let stop=min(deep,min(t.x,t.y));
  let spot=origin+travel*stop;
  let w=clamp(.69*span*(1.+.52*length(travel)),.004,.19);
  // The well is metres deep. It stays a room until the whole pane is a
  // few pixels, long after its boards have gone.
  let far=smoothstep(.19,.71,span);
  let clear=1.-smoothstep(.064,.294,span);
  let cheek=select(.0,1.,stop<deep);
  let grain=abs(fract((spot.x+.117*spot.y)*4.07)-.5);
  let board=(1.-smoothstep(.013,.091+2.*w,grain))*clear;
  let lining=mix(vec3f(.38,.311,.225),vec3f(.729,.593,.475),cheek);
  let lamp=vec2f((u-.5)*size.x*.82,.069-.271*u);
  let bulbDepth=1.138+.316*u;
  let lampRange=spot-lamp;
  let lampRadiance=.37+.918/(.671+dot(lampRange,lampRange)+square(stop-bulbDepth));
  let lit=lining*lampRadiance*(1.-.264*board);
  // The footprint of the mantle broadens as it gets smaller. Keep
  // the top of the burner below the first transverse iron tie.
  let aim=origin+travel*bulbDepth-lamp;
  let footprint=.0079+w*w*1.49;
  let fire=exp(-dot(aim,aim)/footprint)*(.0079/footprint)*smoothstep(bulbDepth-.06,bulbDepth+.06,stop);
  let tiePlane=.233;
  let rafters=origin+travel*tiePlane;
  let spacing=2.*size.x/max(1.,round(1.487*size.x));
  let iron=abs(fract(rafters.x/spacing+.5)*spacing-.5*spacing);
  let junction=abs(rafters.y-.337*radius.y);
  let shade=1.-smoothstep(.018-w,.041+w,min(iron,junction));
  let aperture=1.-.831*shade*smoothstep(tiePlane-.029,tiePlane+.029,stop)*clear;
  let light=mix(aperture*(lit+vec3f(2.39,2.82,3.28)*fire),vec3f(.391,.337,.301),far);
  let sky=lining*(.071+.106*cheek)*mix(aperture,1.,far);
  return Parlour(vec3f(.412)*aperture,light,sky,sky*(.178+.114*cheek));
}
// Cosine-weighted view of the window from a wall, floor or desk. The
// finite-area denominator bounds the return when the eye is just inside.
fn roomAperture(origin:vec3f,normal:vec3f,area:f32)->f32{
  let d=max(.00001,dot(origin,origin));
  return area*origin.z*max(.0,dot(normal,-origin))/(d*(PI*d+area));
}
fn behindSash(panel:vec2f,radius:vec2f,mark:vec2f,along:vec3f,eye:vec3f,face:vec3f,span:f32)->Parlour{
  let shop=mark.y<2.;
  let seed=vec2f(mark.x,fract(mark.y));
  let u=fract(seed.x*17.81+seed.y*3.28);
  let w=fract(seed.y*43.318+seed.x*.872);
  let distant=smoothstep(.137,.497,span);
  if(distant>=1.){
    let diffuse=vec3f(.082,.075,.062);
    return Parlour(vec3f(.502),vec3f(.382,.339,.276),diffuse,vec3f(.0));
  }
  let v=vec2f(dot(eye,along),eye.y);
  let incidence=saturate(dot(eye,face));
  let travel=-v/max(.093,incidence);
  // Side walls, floor and ceiling. Use the actual width of the light.
  let low=vec2f(.47+.554*u,.62+.255*seed.y);
  let high=vec2f(.46+.621*w,.31+.382*seed.x);
  // A counting room may extend to a second bay. Carry its partition
  // and window together so the returning light stays inside the room.
  let twoBays=seed.y>.446&&radius.x>.417;
  let nextBay=select(.0,select(-1.,1.,seed.x>.5)*(2.*radius.x+.73+.47*u),twoBays);
  let sideRoom=select(.0,abs(nextBay),nextBay*travel.x>.0);
  let size=radius+select(low,high,travel>vec2f(.0))+vec2f(sideRoom,.0);
  let farWall=2.414+2.18*seed.y;
  let time=(size-sign(travel)*panel)/max(vec2f(.001),abs(travel));
  let stop=min(farWall,min(time.x,time.y));
  let point=vec3f(panel+travel*stop,stop);
  var normal=vec3f(.0,.0,-1.);
  if(stop<farWall){
    normal=select(vec3f(.0,-sign(travel.y),.0),vec3f(-sign(travel.x),.0,.0),time.x<time.y);
  }
  let aa=clamp(.016+.674*span,.018,.37);
  let bulb=vec3f((seed.x-.5)*radius.x*1.42,
                  mix(-.471,.645,u)*radius.y,.746+1.185*w);
  let fromLight=bulb-point;
  let cosTerm=max(.0,dot(normal,unit(fromLight)));
  let reflected=.182+1.97*cosTerm/(.914+dot(fromLight,fromLight));
  let lining=mix(vec3f(1.,.759,.54),vec3f(.817,1.,.962),seed.y);
  let floorEdge=smoothstep(.55,.975,normal.y);
  let sill=-low.y-radius.y;
  let aboveFloor=point.y-sill;
  let skirting=1.-smoothstep(.111-aa,.19+aa,aboveFloor);
  let joints=abs(fract((point.x+.066*point.z)*5.64+u)-.5);
  let seam=1.-smoothstep(.01,.051+aa*3.,joints);
  let boards=1.-.27*seam*exp2(-175.*span*span);
  let trim=mix(1.-.69*skirting,boards,floorEdge);
  let wall=reflected*lining*(1.-.53*floorEdge)*trim;
  // A small shielded source appears only if the sightline through the
  // opening passes its real position. Conserve area as it gets smaller.
  let d=panel+travel*bulb.z-bulb.xy;
  let kernel=.0053+aa*aa;
  let mantle=exp(-dot(d,d)/kernel)*(.0053/kernel)*smoothstep(bulb.z-.14,bulb.z+.14,stop);
  // A suspended opal bowl and stem seen through the opening. The
  // silhouette belongs to the depth of the burner, including in a
  // reflection. At long range recover its area in a single footprint.
  let seenBulb=smoothstep(bulb.z-aa,bulb.z+aa,stop);
  let pull=1.-smoothstep(.051,.182,aa);
  let post=(1.-smoothstep(-aa,.011+aa,abs(d.x)))*.023/(.023+aa);
  let stem=post*smoothstep(.074-aa,.143+aa,d.y)*seenBulb;
  let cone=1.-smoothstep(.142-aa,.142+aa,length((d-vec2f(0.,.028))*vec2f(.887,1.349)));
  let rim=1.-smoothstep(.004,.018+aa,abs(d.y-.083));
  let dish=seenBulb*cone*(1.-rim*.68)*pull;
  let litShade=vec3f(1.66,1.779,1.746)*dish;
  let ambientShade=wall*(1.-stem*.827)*(1.-dish*.73);
  let wallLight=ambientShade+litShade+vec3f(3.28,3.72,3.83)*mantle;
  // Vary depth, position and the height of a cabinet seen through
  // the actual opening. Round the boundary across a pixel footprint.
  let tableZ=.426+.911*u;
  let table=panel+travel*tableZ;
  let height=mix(-1.163,-.32,w)*radius.y;
  let across=table.x+(.587-u)*radius.x*2.09;
  let side=1.-smoothstep(.289+.89*seed.y-aa,.289+.89*seed.y+aa,abs(across));
  let k=fract((across+.38)*8.317);
  let backs=smoothstep(.0,.2,k)*(1.-smoothstep(.81,1.,k));
  let ledgers=select(.0,.064+.27*fract(seed.x*6.71),shop&&u>.21);
  let books=ledgers*mix(.82,backs,.8*exp2(-147.*span*span));
  let edgeTop=smoothstep(height+books-aa,height+books+aa,table.y);
  let seen=smoothstep(tableZ-aa,tableZ+aa,stop);
  let desk=1.-(1.-edgeTop)*side*smoothstep(.04,.16,seed.x)*seen;
  // Subdivide the wall in the counting houses with real sightlines
  // through a waist-high balustrade and stacks of ledgers. Leave the
  // illuminant in front of furniture for the nearer depth ordering.
  let rearDepth=.79+.77*seed.x;
  let rear=panel+travel*rearDepth;
  let cases=abs(rear.x+1.584*(seed.x-.5));
  let shelves=smoothstep(.282+w-aa,.332+w+aa,cases)*
    smoothstep(.263-aa,.292+aa,1.16-rear.y-u)*smoothstep(rearDepth-aa,rearDepth+aa,stop);
  let gapLine=abs(fract((rear.y+.445)*2.93)-.5);
  let bind=abs(fract(rear.x*7.72+floor(rear.y*2.93+.8)*.344)-.5);
  let railLight=1.-smoothstep(.029,.072+aa,gapLine);
  let bandLight=(1.-smoothstep(.128,.153+aa,bind))*exp2(-211.*aa*aa);
  let bookcase=vec3f(.132,.085,.033)*(.764+.71*bandLight)*(1.-railLight*.824);
  let furniture=shelves*smoothstep(.414,.612,seed.y)*.931*(1.-smoothstep(.102,.262,span));
  let nearer=smoothstep(.0,.09,rearDepth-bulb.z);
  let stack=mix(wallLight,bookcase+nearer*(litShade+vec3f(3.28,3.72,3.83)*mantle),furniture);
  let room=stack*mix(.082,1.,desk);
  // Soot-dark drapery and a translucent roller shade. Sight of the
  // lamp through a drawn blind is broad, warm and heavily attenuated.
  let behind=panel+.162*travel;
  let back=behind/radius;
  let band=aa/max(.198,min(radius.x,radius.y));
  let bias=.35*(u-.5);
  let gap=select(1.28,.28+.78*w,(shop||seed.x>.64)&&seed.y<.79);
  let edge=gap+.071*back.y;
  let curtain=smoothstep(edge-band,edge+band,abs(back.x+bias));
  let linen=select(.0,1.,(shop&&seed.x<.524)||(!shop&&w<.37));
  let shadeEdge=mix(-.927,.932,seed.y);
  let blind=linen*smoothstep(shadeEdge-band,shadeEdge+band,back.y);
  let distance2=dot(behind-bulb.xy,behind-bulb.xy)+square(bulb.z-.162);
  let spot=.61/(.438+distance2);
  let folds=cos(behind.x*32.+u*9.+.477*sin(behind.y*1.82+seed.y))*exp2(-114.*span*span);
  let rail=1.-smoothstep(.009,.032+band,abs(back.y-shadeEdge));
  let hem=1.-.61*linen*rail*(1.-smoothstep(.049,.158,span));
  let shade=vec3f(.45,.383,.237)*(.817+spot);
  let linenLight=mix(room,shade,blind);
  let drape=vec3f(.145,.089,.043)*(.771+.243*folds+spot);
  let transmitted=mix(hem*linenLight,drape,curtain);
  let body=mix(wall*.784,mix(vec3f(.668,.565,.437),vec3f(.272,.191,.142),curtain),max(curtain,blind));
  let edgeFall=max(.0,min(radius.x-abs(behind.x),radius.y-abs(behind.y)));
  let lip=.76+.24*smoothstep(.0,.114+aa,edgeFall);
  let through=(1.-.912*pow5(1.-incidence))*lip;
  let visibility=mix(through,1.,distant);
  var lit=vec3f(.0);
  var beam=vec3f(.0);
  if(!dark()){
    // Diffuse incoming light from the solid angle of the opening as
    // seen at the struck wall. The window is the only bright boundary.
    let sideArea=4.*radius.x*radius.y;
    let own=roomAperture(point,normal,sideArea);
    let other=roomAperture(point-vec3f(nextBay,.0,.0),normal,sideArea);
    let shape=own+select(.0,.81*other,twoBays);
    let distemper=mix(vec3f(.33,.351,.307),vec3f(.671,.535,.384),w);
    let floorTint=vec3f(.263,.143,.079)*(.69+.51*seed.x);
    let liningColour=mix(distemper,floorTint,floorEdge)*trim;
    // A portion of light admitted by the opening returns once from
    // the pale ceiling. The first-bounce term scales with glazed area.
    let bounce=sideArea*(1.+.65*f32(twoBays))/(2.*farWall*(size.x+size.y)+4.*size.x*size.y);
    let roomDay=liningColour*(.016+.437*bounce+1.07*shape);
    let onDesk=mix(vec3f(.032,.018,.009),vec3f(.091,.054,.026),seed.y);
    let paper=vec3f(.368,.337,.275)*(.69+.34*w);
    let fabric=mix(vec3f(.108,.058,.029),vec3f(.21,.182,.159),seed.y);
    let cloth=fabric*(.864+.287*folds);
    let scene=mix(mix(onDesk,roomDay,desk),paper,blind);
    lit=mix(mix(scene*hem,cloth,curtain),vec3f(.082,.075,.062),distant);
    // Trace back to the same lintel. A square of sunlight can move
    // over the inside wall as the eye turns. It cannot leak through
    // the jamb or brighten the whole window like a diffuse plaque.
    let opening=dot(face,f.sun.xyz);
    if(opening>.018){
      let localSun=vec3f(dot(along,f.sun.xyz),f.sun.y,-opening);
      let enter=point.xy+localSun.xy*point.z/opening;
      let clear=radius-abs(enter);
      let free=smoothstep(-aa,aa,min(clear.x,clear.y));
      let fabric=(1.-.931*curtain)*(1.-.883*blind);
      let litFraction=max(.0,dot(normal,localSun))*smoothstep(.018,.16,opening);
      beam=liningColour*(.639*litFraction*free*fabric*desk*(1.-distant)*visibility);
    }
  }
  return Parlour(mix(body,vec3f(.502),distant)*visibility,
      mix(transmitted,vec3f(.382,.339,.276),distant)*visibility,lit*visibility,beam);
}
