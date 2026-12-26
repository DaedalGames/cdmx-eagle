// No 202 carries one pressure solution, lit at the live wheel position.
// Keep the first scattering at full resolution. The subsequent, wider
// lobes are represented by energy and its first angular moment, in the
// frame of the engine. Every stored source is per metre of extinction.
@group(1) @binding(10) var stationReturn:texture_3d<f32>;
@group(1) @binding(11) var radiantOut:texture_storage_3d<rgba16float,write>;
@group(1) @binding(12) var radiantIn:texture_3d<f32>;
@group(1) @binding(13) var primaryLight:texture_3d<f32>;
const momentOffset=vec3u(0u,0u,32u);

const plumeSize=vec3f(160.,56.,64.);
const steamY=vec3f(.2126,.7152,.0722);
const sphereMean=.07957747154594767;
struct BeamSum {
  eye:vec3f,
  mean:vec3f,
  axis:vec3f,
}
struct CloudPoint {
  q:vec3f,
  step:vec3f,
  gaze:vec3f,
  coverage:f32,
  slots:f32,
  forward:f32,
}
fn steamAlbedo(water:f32)->vec3f{
  return mix(vec3f(.338,.351,.372),vec3f(.986,.994,1.),water);
}
fn steamLobe(water:f32)->f32{return .30+.12*water;}
// Midpoint optical depth. Near the source of the scattered light
// resolve the absorbing skin, then widen the intervals geometrically.
fn steamPass(site:CloudPoint,d:vec3f,extent:f32)->f32{
  let delta=site.step*d;
  var dt=min(9.18,extent)*.02433255;
  var t=.0;
  var depth=.0;
  for(var i=0u;i<12u;i++){
    let q=site.q+delta*(t+.5*dt);
    if(any(q<=vec3f(0.))||any(q>=vec3f(1.))){break;}
    depth+=dt*textureSampleLevel(medium,linearField,steamUV(q,0u,site.slots),0.).r;
    t+=dt;
    dt*=1.206;
  }
  return exp(-depth*site.coverage);
}
fn addBeam(s:ptr<function,BeamSum>,p:CloudPoint,d:vec3f,range:f32,power:vec3f){
  let flux=power*(steamPass(p,d,range)*sphereMean);
  let axis=p.forward*d;
  (*s).eye+=flux*scatterShape(axis,p.gaze);
  (*s).mean+=flux;
  (*s).axis+=axis*dot(flux,steamY);
}
// The cone and its penumbra use the actual projector. Its glass is
// also an emitter outside the cone. Do not project the carbon a second
// time to simulate spill.
fn carbonArc(p:vec3f,lamp:u32,distance2:f32,r:f32)->vec3f{
  if(lamp>=yardStart){
    // The same shutters, glazing bars and moving train occlude the
    // engine volume and visible surfaces. No unshadowed side spill
    // from the blue jacket on the far side of the brickwork.
    return arcDirect(p,vec3f(.0),lamp,screens,fluxTap)*exp(-.00527*r);
  }
  let source=f.arc[lamp];
  let h=source.clip*vec4f(p,1.);
  var light=vec3f(.0);
  if(lamp>=2u){
    light=vec3f(1.39921,1.06298,.58996)/(distance2+.08);
  }
  let lens=transpose(source.clip)[0].xyz;
  let lip=sqrt(dot(lens,lens)/(1.+dot(lens,lens)));
  let opening=smoothstep(lip,lip+.49*(1.-lip),h.w/r);
  if(opening>.0&&h.w>.55){
    let q=h.xyz/h.w;
    let visible=arcClear(p,lamp,ndcToUv(q.xy),q.z,h.w,screens,fluxTap);
    let spectrum=select(vec3f(.8,.905,1.)*source.energy.r,source.energy.rgb,yardCount>0u);
    light+=spectrum*(opening*visible/max(distance2,.007225));
  }
  return light*(exp(-.00527*r)*f.fittings.x*(1.-smoothstep(.75,1.,distance2*source.energy.w)));
}
// The hall field contains the light returning from the stationary
// surfaces, including the arched lights and wet brick. Resolve its
// direction through the actual overhead, side and underside of the
// cloud. The six directions carry equal solid angle.
const steamDirections=array<vec4f,14>(
  vec4f(1.,0.,0.,1./15.),vec4f(-1.,0.,0.,1./15.),
  vec4f(0.,1.,0.,1./15.),vec4f(0.,-1.,0.,1./15.),
  vec4f(0.,0.,1.,1./15.),vec4f(0.,0.,-1.,1./15.),
  vec4f(.57735027,.57735027,.57735027,.075),vec4f(-.57735027,.57735027,.57735027,.075),
  vec4f(.57735027,-.57735027,.57735027,.075),vec4f(-.57735027,-.57735027,.57735027,.075),
  vec4f(.57735027,.57735027,-.57735027,.075),vec4f(-.57735027,.57735027,-.57735027,.075),
  vec4f(.57735027,-.57735027,-.57735027,.075),vec4f(-.57735027,-.57735027,-.57735027,.075));
fn hallScatter(s:ptr<function,BeamSum>,site:CloudPoint,p:vec3f,axis:vec2f){
  let across=vec2f(stationAxis.y,-stationAxis.x);
  let pos=p.xz-cannonOrigin;
  let q=vec3f(dot(pos,stationAxis),p.y,dot(pos,across));
  let along=smoothstep(101.,110.,q.x)*(1.-smoothstep(312.,321.,q.x));
  let sides=1.-smoothstep(29.9,32.6,abs(q.z+3.4-.0198*(q.x-125.)));
  let fraction=f.fittings.x*along*sides*smoothstep(11.,12.5,p.y)*(1.-smoothstep(40.,43.,p.y));
  var axes=vec3f(.0);
  var brightness=vec3f(.0);
  var cover=.0;
  if(fraction>.0&&textureNumLevels(stationReturn)>1u){
    let hall=shedField(q,stationReturn,linearField);
    let bearing=stationAxis*hall.axis.x+across*hall.axis.z;
    axes=stackLocal(axis,vec3f(bearing.x,hall.axis.y,bearing.y));
    brightness=hall.power*(fraction/PI);
    cover=fraction*hall.cover;
  }
  let skylight=vec3f(.0197,.0251,.0418)*(1.-cover);
  var weight=.0;
  for(var i=0u;i<6u;i++){
    weight+=max(.0,1.+3.*dot(axes,steamDirections[i].xyz));
  }
  for(var i=0u;i<6u;i++){
    let d=steamDirections[i].xyz;
    let light=brightness*(max(.0,1.+3.*dot(axes,d))/max(weight,.001))+skylight*((1.+d.z)/6.);
    let flux=light*steamPass(site,d,9.18);
    let lobe=site.forward*d;
    (*s).eye+=flux*max(.0,1.+3.*dot(lobe,site.gaze));
    (*s).mean+=flux;
    (*s).axis+=lobe*dot(flux,steamY);
  }
}
fn illuminateSteam(q:vec3f,wet:f32)->BeamSum{
  let axis=boiler[0].axis.xy;
  let slope=boiler[0].scale.xyz;
  let p=stackWorld(boiler[0].mouth.xyz,axis,q/slope+boiler[0].box.yzw);
  let gaze=stackLocal(axis,unit(p-f.eye.xyz));
  let slots=f32(textureDimensions(medium).z)/64.;
  let site=CloudPoint(q,slope,gaze,boiler[0].strips[0].pressure.w,slots,steamLobe(wet));
  var light:BeamSum;
  if(f.fittings.x>.0){
    for(var j=0u;j<10u+yardCount;j++){
      let i=select(j,yardStart+j-10u,j>=10u);
      let u=f.arc[i].pos.xyz-p;
      let d2=dot(u,u);
      if(d2>=f.arc[i].pos.w){continue;}
      let r=sqrt(max(.000001,d2));
      let flux=carbonArc(p,i,d2,r);
      if(dot(flux,steamY)<.0006){continue;}
      addBeam(&light,site,stackLocal(axis,u/r),r,flux);
    }
  }
  let cell=vec2i(floor((p.xz-f.lightField.xy)*f.lightField.z));
  if(f.hearth.y>.5&&all(cell>=vec2i(0))&&all(cell<vec2i(i32(f.lightField.w)))){
    let index=u32(cell.x)+u32(f.lightField.w)*u32(cell.y);
    let end=benchCells[index+1u];
    for(var k=benchCells[index];k<end;k++){
      let g=benchLamps[benchCells[k]];
      let u=g.p.xyz-p;
      let d2=dot(u,u);
      if(d2>=g.energy.w){continue;}
      let fishtail=g.orientation.w< -1.;
      let reach=select(min(81.,g.energy.w),g.energy.w,fishtail);
      if(d2>=reach){continue;}
      var power=g.energy.rgb/(d2+square(g.p.w));
      if(fishtail){
        let globe=vec3f(7.75,4.47625,1.73002)*(-1.-g.orientation.w);
        // At a steep angle the enamel visor intercepts the direct
        // gas jet. Its warm reflection still reaches the wet platform.
        let high=smoothstep(.121,.748,-u.y*inverseSqrt(.003025+d2));
        let shutter=select(1.,1.-.77*high,yardCount>0u);
        let sleeve=select(vec3f(1.),opalTint,yardCount>0u);
        power=(g.orientation.xyz/max(.003025,d2)+sleeve*globe/(d2+.08))*shutter;
      }
      let r=sqrt(max(.000001,d2));
      var open=screenedLight(g.sector,-u.xz);
      if(g.tile.z>.5){open*=wickVisibility(-u,g.tile,g.orientation);}
      let flux=power*(open*exp(-.00527*r)*(1.-smoothstep(.68,1.,d2/reach)));
      if(dot(flux,steamY)<.0006){continue;}
      addBeam(&light,site,stackLocal(axis,u/r),r,flux);
    }
  }
  hallScatter(&light,site,p,axis);
  let albedo=steamAlbedo(wet);
  let ratio=dot(light.mean*albedo,steamY)/max(.0000001,dot(light.mean,steamY));
  return BeamSum(light.eye*albedo,light.mean*albedo,light.axis*ratio);
}
var<workgroup> firstEnergy:array<vec4f,128>;
var<workgroup> firstDirection:array<vec4f,128>;
// The final row pointer is also the address of the support table.
// It is independent of the current pair of pressure fields. No
// clearing pass, stream compaction or CPU readback between frames.
fn chargeStart()->u32{return exhaustRows[128u*64u*56u];}
fn chargeCell(code:u32)->vec3u{
  return vec3u(code%80u,code/80u%28u,code/(80u*28u));
}
fn chargeSubcell(code:u32,i:u32)->vec3u{
  return chargeCell(code)*2u+vec3u(i&1u,(i>>1u)&1u,(i>>2u)&1u);
}
@compute @workgroup_size(128)
fn arrive(@builtin(global_invocation_id) ray:vec3u,@builtin(local_invocation_index) id:u32){
  let code=exhaustRows[chargeStart()+1u+ray.x/8u];
  let valid=code!=0xffffffffu;
  let gid=chargeSubcell(code,ray.x);
  var gas=vec4f(0.);
  if(valid){gas=textureLoad(medium,vec3i(gid),0);}
  let wet=saturate((gas.g-.60)*2.5);
  var light:BeamSum;
  let density=select(.0,gas.r,gas.r>=.003);
  if(density>.0){light=illuminateSteam((vec3f(gid)+.5)/plumeSize,wet);}
  if(valid){textureStore(mixture,gid,vec4f(light.eye,1.)*density);}
  let weight=density*(.125*boiler[0].strips[0].pressure.w);
  firstEnergy[id]=weight*vec4f(light.mean,1.);
  firstDirection[id]=weight*vec4f(light.axis,wet);
  workgroupBarrier();
  if(valid&&(id&7u)==0u){
    var intensity=vec4f(.0);
    var lobe=vec4f(.0);
    for(var i=0u;i<8u;i++){
      let k=id+i;
      intensity+=firstEnergy[k];
      lobe+=firstDirection[k];
    }
    textureStore(radiantOut,gid/2u,intensity);
    textureStore(radiantOut,gid/2u+momentOffset,lobe);
  }
}
// The mean and directional moment have the same source convention.
// Probe a neighbouring parcel in the direction that continues the
// reversed sight ray. Divide only after filtering by extinction.
@compute @workgroup_size(128)
fn scatterSteam(@builtin(global_invocation_id) ray:vec3u){
  let base=chargeStart();
  if(ray.x>=exhaustRows[base]){return;}
  let code=exhaustRows[base+1u+ray.x];
  if(code==0xffffffffu){return;}
  let gid=chargeCell(code);
  let source=textureLoad(primaryLight,vec3i(gid),0);
  if(source.a<=.00001){
    textureStore(radiantOut,gid,vec4f(.0));
    textureStore(radiantOut,gid+momentOffset,vec4f(.0));
    return;
  }
  let primary=textureLoad(primaryLight,vec3i(gid+momentOffset),0);
  let wet=saturate(primary.w/source.a);
  let albedo=steamAlbedo(wet);
  let q=(vec3f(gid)+.5)*(2./plumeSize);
  let step=boiler[0].scale.xyz;
  let layers=f32(textureDimensions(radiantIn).z);
  var sum=vec3f(.0);
  var direction=vec3f(.0);
  for(var n=0u;n<14u;n++){
    let leg=steamDirections[n];
    let d=leg.xyz*step;
    var energy=vec3f(.0);
    var open=1.;
    var t=.0;
    var dt=.309234605;
    for(var i=0u;i<6u;i++){
      let at=q+d*(t+.5*dt);
      if(any(at<=vec3f(.0))||any(at>=vec3f(1.))){break;}
      let uv=angleUV(at,layers);
      let src=textureSampleLevel(radiantIn,linearField,uv.xyz,0.);
      let lobe=textureSampleLevel(radiantIn,linearField,uv.xyw,0.).xyz;
      let axis=lobe/max(.000001,dot(src.rgb,steamY));
      let through=exp(-dt*src.a);
      energy+=src.rgb*(scatterShape(axis,leg.xyz)*open*(1.-through)/max(.00001,src.a));
      open*=through;
      t+=dt;
      dt*=1.42;
    }
    let arrival=energy*albedo*leg.w;
    sum+=arrival;
    direction+=leg.xyz*dot(arrival,steamY);
  }
  textureStore(radiantOut,gid,source+vec4f(sum*source.a,.0));
  textureStore(radiantOut,gid+momentOffset,primary+vec4f(direction*(steamLobe(wet)*source.a),.0));
}
@compute @workgroup_size(128)
fn gatherSteam(@builtin(global_invocation_id) ray:vec3u){
  let base=chargeStart();
  let count=8u*exhaustRows[base];
  if(ray.x>=count){
    // The following engines use the uncompressed grid.
    let k=ray.x-count;
    let at=vec3u(k%160u,k/160u%56u,k/(160u*56u)+64u);
    textureStore(mixture,at,textureLoad(medium,vec3i(at),0));
    return;
  }
  let code=exhaustRows[base+1u+ray.x/8u];
  if(code==0xffffffffu){return;}
  let gid=chargeSubcell(code,ray.x);
  let direct=textureLoad(medium,vec3i(gid),0);
  if(direct.a<=.0){textureStore(mixture,gid,direct);return;}
  let q=(vec3f(gid)+.5)/plumeSize;
  let axis=boiler[0].axis.xy;
  let metres=q/boiler[0].scale.xyz+boiler[0].box.yzw;
  let eye=stackLocal(axis,f.eye.xyz-boiler[0].mouth.xyz);
  let gaze=unit(metres-eye);
  let uv=angleUV(q,f32(textureDimensions(radiantIn).z));
  let init=angleUV(q,f32(textureDimensions(primaryLight).z));
  let allLight=textureSampleLevel(radiantIn,linearField,uv.xyz,0.);
  let first=textureSampleLevel(primaryLight,linearField,init.xyz,0.);
  let light=max(vec3f(.0),allLight.rgb-first.rgb);
  let moment=textureSampleLevel(radiantIn,linearField,uv.xyw,0.).xyz-textureSampleLevel(primaryLight,linearField,init.xyw,0.).xyz;
  // Roundoff when the next order is tiny must not make the fitted
  // angular moment longer than an incident pencil of light.
  let lobe=moment/max(max(.000001,dot(light,steamY)),length(moment)/.42);
  let indirect=light*(scatterShape(lobe,gaze)/max(first.a,.00001));
  textureStore(mixture,gid,direct+vec4f(indirect*direct.a,.0));
}
