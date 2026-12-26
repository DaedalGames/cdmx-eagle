// Measure light falling on the eagle from lamps outside the direct
// surface integration cells. One workgroup shares the lamp loop over
// the whole bird. The two moments are spectral irradiance and its
// energy-weighted direction, evaluated at this frame's exact flight pose.
@group(1) @binding(8) var<storage,read_write> hearthField:array<vec4f,12>;
var<workgroup> hearthEnergy:array<vec4f,64>;
var<workgroup> hearthVector:array<vec4f,64>;
var<workgroup> archEnergy:array<vec4f,64>;
var<workgroup> archPair:array<vec2f,64>;
// A compact directional light field for the four low quadrants. Each
// ray is partitioned continuously by squared direction cosines. This
// keeps front and rear lights separate as the pilot crosses a bridge.
var<workgroup> crossingSum:array<array<vec4f,8>,64>;
// Project the low openings to the river from the centre of the rig.
// Each lane integrates skylight emerging beyond a different edge of
// the overhead silhouette. Wider rings have progressively less solid
// angle. Weights integrate to unity on a completely open reach.
fn riverAperture(p:vec3f,u:vec2f)->f32{
  let axis=vec3f(u.x,.127,u.y);
  return .102*roof(p+axis*1.85)+.148*roof(p+axis*3.66)+
         .160*roof(p+axis*5.32)+.155*roof(p+axis*7.57)+
         .126*roof(p+axis*10.03)+.107*roof(p+axis*14.49)+
         .074*roof(p+axis*19.56)+.054*roof(p+axis*25.82)+
         .040*roof(p+axis*36.06)+.034*roof(p+axis*51.31);
}
@compute @workgroup_size(64)
fn sumHearths(@builtin(local_invocation_index) lane:u32){
  let at=f.eagle.xyz;
  var energy=vec4f(.0);
  var incident=vec4f(.0);
  var arch=vec4f(.0);
  var pair=vec2f(.0);
  var reach:array<vec4f,8>;
  if(f.hearth.x>.5){
    let open=roof(at);
    if(f.nearby.x>.001){
      let angle=TAU*(f32(lane)+.5)/64.;
      let axis=vec2f(cos(angle),sin(angle));
      let portion=riverAperture(at,axis);
      let bank=at.xz+axis*29.61;
      let water=district(bank,.771).r;
      let weight=portion*(.22+.78*water)/64.;
      arch=vec4f(axis*weight,weight,portion/64.);
      // First harmonics cancel at the middle of two opposite openings.
      // The second harmonic retains the bearing of the pair of arches.
      pair=vec2f(axis.x*axis.x-axis.y*axis.y,2.*axis.x*axis.y)*weight;
    }
    for(var i=lane;i<u32(f.hearth.y);i+=64u){
      let g=gasRecords[i];
      let delta=g.p.xyz-at;
      let d2=dot(delta,delta);
      if(d2>128.*128.||d2<.0001){continue;}
      let d=sqrt(d2);
      let l=delta/d;
      // The direct integral already contains this part of the inverse
      // square term. Integrate only the residual and damp very close
      // catchlights to avoid duplicating the flame on the other wing.
      let local=square(saturate(1.-d2/g.energy.w));
      let tail=square(saturate(1.-d2/(128.*128.)))*(1.-local);
      let ray=g.energy.xyz*(tail*screenedLight(g.sector,-delta.xz)/(d2+g.p.w*g.p.w+.67));
      if(ray.r<.000002){continue;}
      var access=1.;
      if(g.tile.z>.5){
        // Outside an octahedral page its last texel distance bounds
        // local visibility. Screen the rest of the ray separately.
        let limit=max(.962*sqrt(g.energy.w),-g.tile.w);
        access=wickVisibility(-l*min(d,limit),g.tile,g.orientation);
      }
      // The deeper pages include the true piers, deck, arches and
      // ironwork. The overhead map cannot test a horizontal line of
      // sight through them. Account for the uncovered end of the ray
      // only on shorter, local pages.
      let extended=g.tile.w<-.5;
      let low=select(.0,smoothstep(.0,.47,f.nearby.x),extended);
      if(low>.0){
        let h=max(vec4f(.0),vec4f(l.x,-l.x,l.z,-l.z));
        let shape=(h*h+.00425)/(dot(h,h)+.017);
        let source=access*low*ray;
        for(var k=0u;k<4u;k++){
          let c=source*shape[k];
          let flux=dot(c,luminance);
          reach[2u*k]+=vec4f(c,flux);
          reach[2u*k+1u]+=vec4f(flux*l,.0);
        }
      }
      if(low>=1.){continue;}
      let a=roof(g.p.xyz+vec3f(0.,g.p.w+.53,0.));
      let middle=roof(at+.461*delta);
      let far=roof(at+.746*delta);
      let cover=abs(a-open)+open*(1.-min(middle,far));
      let reaches=access*(1.-low)*select(1.-smoothstep(.19,.98,cover)*.982,1.,extended);
      let arrived=ray*reaches;
      let w=dot(arrived,luminance);
      incident+=vec4f(w*l,w);
      energy+=vec4f(arrived,dot(ray,luminance));
    }
  }
  if(lane==0u&&f.hearth.x>.5){
    let field=windowRadiance(at);
    let colour=field.w*vec3f(.713,.337,.105);
    let w=dot(colour,luminance);
    energy+=vec4f(colour,w);
    incident+=vec4f(w*field.xyz,w);
    let spill=openWindows(at);
    let lum=dot(spill.energy,luminance);
    energy+=vec4f(spill.energy,lum);
    incident+=vec4f(lum*spill.axis,lum);
  }
  hearthEnergy[lane]=energy;
  hearthVector[lane]=incident;
  archEnergy[lane]=arch;
  archPair[lane]=pair;
  crossingSum[lane]=reach;
  workgroupBarrier();
  for(var n=32u;n>0u;n=n>>1u){
    if(lane<n){
      hearthEnergy[lane]+=hearthEnergy[lane+n];
      hearthVector[lane]+=hearthVector[lane+n];
      archEnergy[lane]+=archEnergy[lane+n];
      archPair[lane]+=archPair[lane+n];
      for(var k=0u;k<8u;k++){crossingSum[lane][k]+=crossingSum[lane+n][k];}
    }
    workgroupBarrier();
  }
  if(lane==0u){
    hearthField[0]=hearthEnergy[0];
    hearthField[1]=hearthVector[0];
    hearthField[2]=archEnergy[0];
    hearthField[3]=vec4f(archPair[0],.0,.0);
    for(var k=0u;k<8u;k++){hearthField[k+4u]=crossingSum[0][k];}
  }
}
