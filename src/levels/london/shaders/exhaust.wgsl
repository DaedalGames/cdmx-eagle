// night-steam. Dense exhaust for the locomotive in the train shed. Same volume, bindings and coordinates as
// blastpipe.wgsl. exhaust.js marks its envelopes by their width.
fn rolls12(slot:u32)->bool{return boiler[slot].axis.w>11.5;}
// Billows are round and the seams between them are sharp. Folding the noise about its middle gives both.
fn bulge(n:f32)->f32{return abs(2.*n);}
fn rollingField(i:vec3u,slot:u32)->vec4f{
  let cell=boiler[slot].strips[i.x];
  if(cell.pressure.x<.00001){return vec4f(0.);}
  let a=boiler[slot].axis;
  let bound=boiler[slot].box;
  let head=boiler[slot].mouth;
  let metres=(vec3f(i)+.5)/vec3f(160.,56.,64.)*vec3f(a.zw,bound.x)+bound.yzw;
  let age=cell.thermal.w;
  let axis=(metres.yz-cell.thermal.xy)/cell.thermal.z;
  let around=dot(axis,axis);
  if(around>7.3){return vec4f(0.);}
  let seed=head.w;
  // Noise is tied to the moment the steam was made, so billows travel, turn and grow with their own puff.
  let made=boiler[slot].scale.w-age+seed;
  let young=smoothstep(.03,.40,age);
  let aged=smoothstep(1.1,3.4,age);
  let sway=batter(vec3f(made*.31,axis.x*.35+seed,axis.y*.35-age*.2));
  let core=axis-sway.xw*(.25+.75*young);
  let r=length(core);
  let turn=.35*(1.7*age-1.2*r+2.*sway.y);
  let c=cos(turn);let s=sin(turn);
  let roll=vec2f(core.x*c-core.y*s,core.x*s+core.y*c);
  let large=batter(vec3f(made*5.2,roll.x*.72+seed,roll.y*.72-.30*age));
  // Older steam dries out from its thin places and drifts apart in clumps.
  var clump=0.;
  if(aged>0.){clump=2.2*batter(vec3f(made*1.5,axis.x*.42+seed*1.7,axis.y*.42-.12*age)).y;}
  let girth=.74+.95*bulge(large.x);
  // The noise is bounded by a half, so past this line no finer billow can reach the cell. More than half the box stops here.
  var dense=.035*exp(-2.6*square(r/(girth+.25)));
  if(r/(girth+.62)+aged*(.8*large.w-.155+clump)<.98){
    let small=batter(vec3f(made*13.,roll.x*2.,roll.y*2.-.5*age)+vec3f(1.4,1.3,1.3)*large.yzw);
    let fine=batter(vec3f(made*22.,roll.x*4.3,roll.y*4.3-.8*age)+1.2*small.yzw);
    let shape=r/(girth+.42*bulge(small.x)+.20*bulge(fine.x));
    let worn=aged*(.42+.8*(large.w+small.w)+.35*fine.w+clump);
    let body=1.-smoothstep(.84,.98,shape+worn);
    dense=5.4*body*(.99+.54*small.z)+.035*exp(-2.6*shape*shape);
  }
  let p=stackWorld(head.xyz,a.xy,metres);
  let station=dot(p.xz-cannonOrigin,stationAxis);
  let under=1.-smoothstep(3.11,5.31,abs(station-signalStation));
  let cover=1.-under*smoothstep(signalSteel-.421,signalSteel-.112,p.y);
  let limit=(1.-smoothstep(5.1,6.05,abs(metres.y)))*smoothstep(bound.w+.05,bound.w+.6,metres.z)*
    (1.-smoothstep(bound.x+bound.w-.9,bound.x+bound.w-.1,metres.z));
  let mass=cell.pressure.x*cover*limit*(.39+.61*cell.pressure.y)*dense/(1.+.70*age);
  let fresh=1.-smoothstep(.05,.5,age);
  let wet=saturate(.97-.30*fresh*(.4+cell.pressure.z)-.10*(1.-cell.pressure.z));
  return vec4f(mass,wet,1.,0.);
}
// Each pointer contains the first nonempty pair and the absolute word
// offset. The following row starts immediately after its last pair.
// Square-root coding preserves the translucent skin of the plume.
fn condensedRow(i:vec3u,key:u32,x:f32)->vec2f{
  let row=(key*64u+i.z)*56u+i.y;
  let a=exhaustRows[row];
  let start=a&0xffffffu;
  let stop=exhaustRows[row+1u]&0xffffffu;
  if(start==stop){return vec2f(.0);}
  let local=x-f32((a>>24u)*2u);
  if(local<=-1.||local>=2.*f32(stop-start)){return vec2f(.0);}
  let floorX=floor(local);
  let word=start+(u32(max(.0,floorX))>>1u);
  let pair=unpack4x8unorm(exhaustRows[word]);
  var left=pair.xy;var right=pair.zw;
  if(floorX<.0){
    left=vec2f(.0);right=pair.xy;
  }else if((u32(floorX)&1u)!=0u){
    left=pair.zw;right=vec2f(.0);
    if(word+1u<stop){right=unpack4x8unorm(exhaustRows[word+1u]).xy;}
  }
  return mix(left*left,right*right,fract(local))*vec2f(1.3,1.6);
}
// Translate each discharge in the surrounding air before interpolating
// the two wheel positions. A particle stays behind as the train moves.
fn movingCharge(i:vec3u,cycle:vec3f)->vec2f{
  let key=u32(cycle.x);
  let x=(f32(i.x)+.5)*1.2-.5;
  let phase=cycle.y;
  let free=smoothstep(7.,7.+1./.21,x);
  let first=condensedRow(i,key,x-2.*phase*free);
  let next=condensedRow(i,(key+1u)&127u,x+2.*(1.-phase)*free);
  return mix(first,next,phase)*cycle.z*(1.-smoothstep(145.,189.,x));
}
fn solvedField(i:vec3u,slot:u32)->vec4f{
  let substance=movingCharge(i,boiler[slot].strips[0].thermal.xyz);
  let amount=substance.x+substance.y;
  // A vanishing skin must clear all channels. This volume is reused
  // for the final scattered radiance only where vapour can survive.
  if(amount<.060){return vec4f(.0);}
  let q=(vec3f(i)+.5)/vec3f(160.,56.,64.);
  let metres=q/boiler[slot].scale.xyz+boiler[slot].box.yzw;
  let p=stackWorld(boiler[slot].mouth.xyz,boiler[slot].axis.xy,metres);
  let station=dot(p.xz-cannonOrigin,stationAxis);
  let under=1.-smoothstep(3.11,5.31,abs(station-signalStation));
  let cover=1.-under*smoothstep(signalSteel-.421,signalSteel-.112,p.y);
  // Condensation hollows out the outer skin. Do this once for the
  // light entering the cloud, the shadow it casts and both eye rays.
  // Read the local material at the centre of this solved voxel.
  // Retain dense water, cut the thinning edges back into small folds.
  let head=exhaustRows[128u*56u*64u];
  let grain=head+1u+exhaustRows[head];
  let index=i.x+160u*(i.y+56u*i.z);
  let quart=exhaustRows[grain+index/4u];
  let curl=f32((quart>>((i.x&3u)*8u))&255u)*.0025;
  // Steam entrains dry shed air as it rolls back over the coaches.
  // The new boundary only removes mass. Every surviving cell still
  // belongs to the conservative sweep in the valve-gear register.
  let skin=curl*1.44*(1.-min(1.,1.35*amount));
  // Unoccupied sites are never visited by the exchange passes. Keep
  // them black in all four channels when the grid becomes radiance.
  if(amount<=skin||cover<=.0){return vec4f(.0);}
  let keep=saturate((amount-skin)/amount);
  // In the first three metres the draught carries both black coal
  // particles and condensing water. Further back, droplets evaporate
  // out of the wake faster than the soot. Keep that spectral change
  // in the shadow field and in every order of scattering.
  let distance=(f32(i.x)+.5)*1.2-.5;
  let trail=smoothstep(28.,92.,distance);
  let absorption=vec2f(.57,.972)*(1.-trail*vec2f(.335,.415));
  let heavy=dot(substance,absorption);
  let wet=absorption.y*substance.y/heavy;
  let core=saturate((amount-.2)*1.32);
  let power=(2.28+1.47*core)*(1.-.538*trail);
  return vec4f(power*heavy*cover*keep,.60+.40*wet,1.,0.);
}
@group(0) @binding(8) var<storage,read> benchLamps:array<Mantle>;
@group(0) @binding(11) var<storage,read> benchCells:array<u32>;
// Steam passes light on many times. Sum three orders: the sharp first one, then two that are broader and reach deeper.
fn steamPhase(mu:f32,tau:f32)->f32{
  let den=max(.042,1.3136-1.12*mu);
  let forward=.05462*inverseSqrt(den*den*den);
  return (.020+forward)*exp(-tau)+(.007+.049*forward)*exp(-.42*tau)+.011*exp(-.16*tau);
}
fn steamDepth(q:vec3f,delta:vec3f,own:f32,j:u32,slots:f32)->f32{
  return .076*own+.32*sampleDensity(q+.19*delta,j,slots)+.58*sampleDensity(q+.624*delta,j,slots)
    +1.03*sampleDensity(q+1.42*delta,j,slots)+1.46*sampleDensity(q+2.72*delta,j,slots);
}
fn steamLight(i:vec3u,j:u32,cloud:vec4f)->vec4f{
  // Below a six-hundredth of the core's density nothing shows. Lighting only the rest spares over half the cells.
  if(cloud.r<.003){return vec4f(0.);}
  let q=(vec3f(vec3u(i.xy,i.z%64u))+.5)/vec3f(160.,56.,64.);
  let a=boiler[j].axis;
  let factor=boiler[j].scale.xyz;
  let metres=q/factor+boiler[j].box.yzw;
  let p=stackWorld(boiler[j].mouth.xyz,a.xy,metres);
  let slots=f32(textureDimensions(medium).z)/64.;
  let rd=unit(p-f.eye.xyz);
  let grey=vec3f(.2126,.7152,.0722);
  var local=vec3f(0.);
  let span=shedSpan(p);
  for(var burner=span.x;burner<span.y;burner++){
    let lamp=shedSlot(burner,span);
    let flux=arcDirect(p,vec3f(0.),lamp,screens,fluxTap);
    if(flux.x<=.00037){continue;}
    let ray=unit(f.arc[lamp].pos.xyz-p);
    let incident=flux*steamPhase(dot(rd,ray),steamDepth(q,stackLocal(a.xy,ray)*factor,cloud.r,j,slots));
    // A billow right under an arc burned to a blank sheet. Rolling it off keeps its folds.
    local+=incident/(1.+.44*dot(incident,grey));
  }
  // The opal globe also shines sideways, above the cone the shadow squares follow. The enamel shade keeps it off what hangs higher.
  if(f.fittings.x>0.){
    for(var lamp=2u;lamp<10u;lamp++){
      let u=f.arc[lamp].pos.xyz-p;let d2=dot(u,u);
      if(d2>196.){continue;}
      let h=f.arc[lamp].clip*vec4f(p,1.);let c=h.xy/max(.55,h.w);
      let cone=(1.-smoothstep(.361,.972,dot(c,c)))*smoothstep(.55,.81,h.w);
      if(cone>.98){continue;}
      let ray=u*inverseSqrt(d2+.0001);
      let shade=mix(1.,.16,smoothstep(-.05,.42,-ray.y));
      let flux=f.arc[lamp].energy.rgb*vec3f(.30,.245,.185)*(f.fittings.x*(1.-cone)*shade*square(1.-d2/196.)/(d2+.9));
      if(flux.x<.002){continue;}
      let incident=flux*steamPhase(dot(rd,ray),steamDepth(q,stackLocal(a.xy,ray)*factor,cloud.r,j,slots));
      local+=incident/(1.+.44*dot(incident,grey));
    }
  }
  // Platform lanterns warm the underside as it rolls past them.
  let tile=vec2i(floor((p.xz-f.lightField.xy)*f.lightField.z));
  if(f.hearth.y>.5&&all(tile>=vec2i(0))&&all(tile<vec2i(i32(f.lightField.w)))){
    let k=u32(tile.x)+u32(f.lightField.w)*u32(tile.y);
    let end=benchCells[k+1u];
    for(var n=benchCells[k];n<end;n++){
      let g=benchLamps[benchCells[n]];
      let u=g.p.xyz-p;let d2=dot(u,u);
      if(d2>min(81.,g.energy.w)){continue;}
      let ray=u*inverseSqrt(d2+.0001);
      let delta=stackLocal(a.xy,ray)*factor;
      if(g.sector.w< -1.){
        // Only rays leaving the cab can strike the overhead plume.
        // The active grate, firedoor and ash pan already follow the
        // piston stroke. Use their actual positions in the light grid.
        let open=wickVisibility(-u,g.tile,g.orientation);
        if(open<=.0){continue;}
        let depth=steamDepth(q,delta,cloud.r,j,slots);
        let intensity=steamPhase(dot(rd,ray),depth)*open*square(1.-d2/81.);
        local+=g.energy.rgb*intensity/(d2+square(g.p.w));
        continue;
      }
      let tau=.076*cloud.r+.62*sampleDensity(q+.35*delta,j,slots)+1.5*sampleDensity(q+1.2*delta,j,slots);
      // The coal bed lights the steam that touches the cab. Further off its red is lost among the gas and the arcs.
      // Between the billows it is scattered many times with the gas and the brick, so it comes out tan, not pink.
      let coals=smoothstep(1.9,2.6,g.energy.r/max(.0001,g.energy.g));
      let ember=1.-.72*coals*smoothstep(2.,14.,d2);
      let incident=g.energy.rgb*mix(vec3f(1.),vec3f(.70,1.03,1.05),coals)*(ember*square(1.-d2/81.)*screenedLight(g.sector,-u.xz)/(d2+.34)*steamPhase(dot(rd,ray),tau));
      local+=incident/(1.+.16*dot(incident,grey));
    }
  }
  // Under the roof there is little sky to fill the shadows.
  let at=p.xz-cannonOrigin;let along=dot(at,stationAxis);
  let shed=f.fittings.x*smoothstep(70.,104.,along)*(1.-smoothstep(318.,340.,along));
  let overhead=sampleDensity(q+vec3f(0.,0.,.084),j,slots);
  let sky=vec3f(.0197,.0251,.0418)*((1.-.86*shed)*(.243+.757*exp(-overhead*1.774)));
  // Lit brick, boards and gas return some of the light to the steam from every side.
  let beside=sampleDensity(q+vec3f(0.,select(-.09,.09,rd.x*a.y-rd.z*a.x<0.),0.),j,slots);
  let hall=vec3f(.0400,.0252,.0112)*shed*(.22+.5*exp(-overhead*1.1)+.28*exp(-beside*1.1));
  let albedo=mix(vec3f(.30,.27,.25),vec3f(.955,.965,.975),cloud.g*cloud.g);
  return vec4f(cloud.r*(local+sky+hall+vec3f(.0077,.0037,.0017))*albedo,cloud.r);
}
// The dense exhaust along one eye ray, for the beams behind and inside it. A ray can cross thirty metres of billows, and ten steps
// let the arcs shine through in a grid of dots. Here one short step serves a whole patch of the screen, so the march can be fine.
fn exhaustSeen(q:vec2u,side:f32)->vec4f{
  let uv=(vec2f(q)+.5)/veilGrid(side);
  if(uv.y>1.||f.booking.z<=0.){return vec4f(0.);} // nothing reads it with the beams off
  let eye=f.eye.xyz;
  let ray=unit(projectBack(uv,.00025)-eye);
  let slots=f32(textureDimensions(medium).z)/64.;
  var sum=vec3f(0.);
  for(var k=0u;k<u32(f.fittings.z);k++){
    let axis=boiler[k].axis.xy;
    let size=boiler[k].scale.xyz;
    let o=(stackLocal(axis,eye-boiler[k].mouth.xyz)-boiler[k].box.yzw)*size;
    let d=stackLocal(axis,ray)*size;
    let inv=select(vec3f(-1.),vec3f(1.),d>=vec3f(0.))/max(abs(d),vec3f(.0000001));
    let t0=-o*inv;let t1=(1.-o)*inv;
    let lo=min(t0,t1);let hi=max(t0,t1);
    let enter=max(0.,max(lo.x,max(lo.y,lo.z)));
    let stop=min(hi.x,min(hi.y,hi.z));
    if(stop<=enter){continue;}
    let count=ceil((stop-enter)/.27);
    let step=(stop-enter)/count;
    let opacity=boiler[k].strips[0].pressure.w*step;
    // Each point starts at its own place in the first step, so the count of steps cannot show as curves.
    for(var n=fract(52.9829189*fract(dot(vec2f(q),vec2f(.06711056,.00583715)))+.61803399*(f.sun.w%16.));n<count&&sum.x<7.;n+=1.){
      let t=enter+step*n;
      sum+=vec3f(1.,t,t*t)*(textureSampleLevel(medium,linearField,steamUV(o+d*t,k,slots),0.).r*opacity);
    }
  }
  if(sum.x<.002){return vec4f(0.);}
  let mean=sum.y/sum.x;
  return vec4f(sum.x,sum.y,sum.x*(.6+1.7*sqrt(max(0.,sum.z/sum.x-mean*mean))),0.);
}
