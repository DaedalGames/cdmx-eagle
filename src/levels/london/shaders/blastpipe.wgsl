@group(1) @binding(0) var<storage,read> boiler:array<Envelope>;
@group(1) @binding(1) var vortices:texture_3d<f32>;
@group(1) @binding(2) var rolls:sampler;
@group(1) @binding(3) var screens:texture_depth_2d_array;
@group(1) @binding(4) var fluxTap:sampler_comparison;
@group(1) @binding(5) var mixture:texture_storage_3d<rgba16float,write>;
@group(1) @binding(6) var medium:texture_3d<f32>;
@group(1) @binding(7) var linearField:sampler;
@group(1) @binding(8) var beamAtlas:texture_storage_2d<rgba16float,write>;
@group(1) @binding(9) var<storage,read> exhaustRows:array<u32>;
fn eddy(q:vec3f)->vec4f{
  return textureSampleLevel(vortices,rolls,(q+.5)/64.,0.)-.5;
}
fn batter(q:vec3f)->vec4f{
  // Smoothstep the coarser cell axes. A fast turn around the stack
  // then reveals continuously rolling surfaces, without voxel edges.
  let r=fract(q);
  return eddy(floor(q)+r*r*(3.-2.*r));
}
fn pressureField(i:vec3u,slot:u32)->vec4f{
  let a=boiler[slot].axis;
  let bound=boiler[slot].box;
  let cell=boiler[slot].strips[i.x];
  if(cell.pressure.x<.00001){return vec4f(0.);}
  let head=boiler[slot].mouth;
  let time=boiler[slot].scale.w;
  let metres=(vec3f(i)+.5)/vec3f(160.,56.,64.)*vec3f(a.zw,bound.x)+bound.yzw;
  let age=cell.thermal.w;
  let width=cell.thermal.z;
  let crossM=metres.yz-cell.thermal.xy;
  let axis=crossM/width;
  if(dot(axis,axis)>5.76){return vec4f(0.);}
  let p=stackWorld(head.xyz,a.xy,metres);
  let free=cell.pressure.y;
  let station=dot(p.xz-cannonOrigin,stationAxis);
  let under=1.-smoothstep(3.11,5.31,abs(station-signalStation));
  let cover=1.-under*smoothstep(signalSteel-.421,signalSteel-.112,p.y);
  let clip=1.-smoothstep(4.42,5.26,abs(metres.y));
  let bottom=smoothstep(-1.04,-.55,metres.z);
  // The age and the release phase move with the water mass. The curl
  // carries dense material up the middle, then out and down at the edge.
  let born=time-age;
  let seed=head.w;
  let flight=born*2.887+seed;
  let young=smoothstep(.041,.433,age);
  let cap=batter(vec3f(flight*.83,axis*.793+vec2f(seed,-age*.411)));
  let intake=axis-cap.xw*(.372+.894*young);
  let rolloff=length(intake);
  // An asymmetric ring of entrained gas wraps around the rising core.
  // Preserve the handedness as it moves downwind, even during a seek.
  let spin=2.073*age-1.353*rolloff+cap.z*1.331;
  let wave=.219*sin(flight*2.529+cap.y*2.31-.947*age);
  let v=vec3f(flight+.473*rolloff+wave,
              intake.x+.37*sin(spin)*intake.y,
              intake.y-.472*cos(spin+.31*intake.x)-wave);
  let fold=batter(v.xzy*vec3f(1.729,1.38,1.38)+cap.zwx*.89+vec3f(0.,-.61*age,.26*age));
  let grain=batter(v.zyx*vec3f(2.827,2.827,3.59)+.973*fold.xwz+.711*cap.xzz+spin*.317);
  let curl=eddy(v.yxz*5.726+.727*grain.xzw+fold.xyz*1.155+age*.436);
  let warp=fold.wz*.729+grain.yz*.284+curl.xy*.126;
  let radius=length(intake+warp*young);
  let ragged=radius+(.383*fold.x+.117*grain.x+.092*curl.y-wave)*young;
  let pattern=cap.y*.91+.697*fold.y+.487*grain.w+.321*curl.z;
  let saturation=1.-smoothstep(.291,1.231,ragged);
  let profile=saturation+pattern*young+.126*wave;
  let facets=smoothstep(.393,.612,profile);
  let fringe=1.-smoothstep(.761,1.529,ragged);
  let condensed=facets*fringe;
  let oil=.32+.464*cell.pressure.z+.38*cap.x+.14*fold.w;
  let fresh=1.-smoothstep(.06,.74,age);
  let mass=cell.pressure.x*cover*clip*bottom*(.39+.61*free);
  let cloud=(.058*fringe+.051*saturation)+condensed*(2.81+1.88*fold.z+1.27*grain.y);
  let fume=mass*(1.041+.331*fresh)*cloud/(1.+.819*age);
  let wet=saturate(.952-(.411+.687*fresh)*oil+.321*pattern);
  let opening=1.-smoothstep(2.38,3.81,age);
  return vec4f(fume,wet,opening,0.);
}
@compute @workgroup_size(8,4,4) fn boil(@builtin(global_invocation_id) gid:vec3u){
  let j=gid.z/64u;
  let local=vec3u(gid.xy,gid.z%64u);
  if(wasSolved(boiler[j].strips[0].thermal.w)){textureStore(mixture,gid,solvedField(local,j));return;}
  if(rolls12(j)){textureStore(mixture,gid,rollingField(local,j));return;} // night-steam
  textureStore(mixture,gid,pressureField(local,j));
}
fn sampleDensity(q:vec3f,j:u32,slots:f32)->f32{
  if(any(q<=vec3f(0.))||any(q>=vec3f(1.))){return 0.;}
  return textureSampleLevel(medium,linearField,steamUV(q,j,slots),0.).r;
}
fn thermalFlux(i:vec3u,j:u32,cloud:vec4f)->vec4f{
  if(cloud.r<.0001){return vec4f(.0);}
  let index=vec3u(i.xy,i.z%64u);
  let q=(vec3f(index)+.5)/vec3f(160.,56.,64.);
  let a=boiler[j].axis;
  let bound=boiler[j].box;
  let factor=boiler[j].scale.xyz;
  let p=stackWorld(boiler[j].mouth.xyz,a.xy,q/factor+bound.yzw);
  let inv=1./64.;
  let slots=f32(textureDimensions(medium).z)*inv;
  let span=shedSpan(p);
  let rd=unit(p-f.eye.xyz);
  var local=vec3f(0.);
  for(var burner=span.x;burner<span.y;burner++){
    let lamp=shedSlot(burner,span);
    let flux=arcDirect(p,vec3f(0.),lamp,screens,fluxTap);
    if(flux.x<=.00037){continue;}
    let ray=unit(f.arc[lamp].pos.xyz-p);
    let delta=stackLocal(a.xy,ray)*factor;
    var tau=.076*cloud.r;
    tau+=.32*sampleDensity(q+.19*delta,j,slots);
    tau+=.58*sampleDensity(q+.624*delta,j,slots);
    tau+=1.03*sampleDensity(q+1.42*delta,j,slots);
    tau+=1.46*sampleDensity(q+2.72*delta,j,slots);
    let leak=.069*exp(-tau*.22);
    let phase=max(.042,1.3136-1.12*dot(rd,ray));
    let scatter=.05462*inverseSqrt(phase*phase*phase);
    let scatterField=(.065*leak+(.022+scatter)*exp(-tau*1.026));
    let incident=flux*scatterField;
    local+=incident/(1.+.239*dot(incident,vec3f(.2126,.7152,.0722)));
  }
  let cooled=cloud.g;
  let albedo=mix(vec3f(.066,.057,.051),vec3f(.925,.941,.959),cooled*cooled);
  let overhead=sampleDensity(q+vec3f(0.,0.,.084),j,slots);
  let sky=vec3f(.0197,.0251,.0418)*(.243+.757*exp(-overhead*1.774));
  let ambient=sky+vec3f(.0128,.0061,.00287)*(.516+.484*cooled);
  return vec4f(cloud.r*(local+ambient)*albedo,cloud.r);
}
@compute @workgroup_size(8,4,4) fn radiate(@builtin(global_invocation_id) index:vec3u){
  let gid=index+vec3u(0u,0u,select(0u,64u,wasSolved(boiler[0].strips[0].thermal.w)));
  let gas=textureLoad(medium,vec3i(gid),0);
  if(rolls12(gid.z/64u)){textureStore(mixture,gid,steamLight(gid,gid.z/64u,gas));return;}
  textureStore(mixture,gid,thermalFlux(gid,gid.z/64u,gas));
}
// A second view of the *same* condensation. Intersect the 3D volume
// from each arc, recording optical mass and its first two range moments.
// Receivers nearer than the steam still see the emitter. Fixed distances
// measured from each electrode prevent a crawl as the plume box moves.
fn arcColumn(slot:u32,origin:vec3f,ray:vec3f,limit:f32,slots:f32)->vec3f{
  let a=boiler[slot].axis.xy;
  let offset=origin-boiler[slot].mouth.xyz;
  let size=boiler[slot].scale.xyz;
  let q=(stackLocal(a,offset)-boiler[slot].box.yzw)*size;
  let d=stackLocal(a,ray)*size;
  let inv=select(vec3f(-1.),vec3f(1.),d>=vec3f(.0))/max(abs(d),vec3f(.0000001));
  let t0=-q*inv;
  let t1=(1.-q)*inv;
  let lo=min(t0,t1);
  let hi=max(t0,t1);
  let enter=max(.198,max(lo.x,max(lo.y,lo.z)));
  let stop=min(limit,min(hi.x,min(hi.y,hi.z)));
  if(stop<=enter){return vec3f(.0);}
  let step=.243;
  let first=step*(ceil(enter/step-.5)+.5);
  let opacity=boiler[slot].strips[0].pressure.w;
  var moments=vec3f(.0);
  for(var t=first;t<stop;t+=step){
    let r=textureSampleLevel(medium,linearField,steamUV(q+d*t,slot,slots),0.).r;
    moments+=vec3f(1.,t,t*t)*(r*step*opacity);
  }
  return moments;
}
@compute @workgroup_size(8,8,1) fn transmit(@builtin(global_invocation_id) id:vec3u){
  let i=select(id.z,yardStart+id.z-11u,id.z>veilSlot);
  let size=textureDimensions(beamAtlas)/4u;
  let cell=id.xy+vec2u(id.z&3u,id.z>>2u)*size;
  if(id.z==veilSlot){textureStore(beamAtlas,cell,exhaustSeen(id.xy,f32(size.x)));return;} // night-steam
  let ndc=((vec2f(id.xy)+.5)/vec2f(size)-.5)*vec2f(2.,-2.);
  var sum=vec3f(.0);
  if(dot(ndc,ndc)<1.){
    // Unit vectors for the actual fixed perspective used by the solid
    // shadow and live train maps. The eye pose never enters this pass.
    let rows=transpose(f.arc[i].clip);
    let x=rows[0].xyz;
    let y=rows[1].xyz;
    let ray=normalize(rows[3].xyz+ndc.x*x/dot(x,x)+ndc.y*y/dot(y,y));
    let slots=f32(textureDimensions(medium).z)/64.;
    for(var k=0u;k<u32(f.fittings.z);k++){
      sum+=arcColumn(k,f.arc[i].pos.xyz,ray,sqrt(f.arc[i].pos.w),slots);
    }
    // night-steam: the smoke about the lamp itself, in the same moments.
    if(f.booking.z>0.){
      let origin=f.arc[i].pos.xyz;
      for(var k=0u;k<7u;k++){
        let t=.45+.6357*(f32(k)+.5);
        sum+=vec3f(1.,t,t*t)*(.6357*smokeShare*min(1.,f.booking.z)*lampSmoke(origin+ray*t,origin,vortices,rolls));
      }
    }
  }
  textureStore(beamAtlas,cell,vec4f(sum,0.));
}
