// The same city field as in the stone shader. Its energy is already
// filtered across the area of a source. In air, couple the first
// moment to a wide angular response instead of a specular lobe.
@group(1) @binding(10) var wardsLit:texture_3d<u32>;
@group(1) @binding(11) var sashGlow:texture_3d<f32>;
@group(1) @binding(14) var streetFallMap:texture_3d<f32>;
fn openWindows(p:vec3f)->Spill{
  return reflectedCity(p,wardsLit,sashGlow,envFilter);
}
fn scatteredWindows(p:vec3f,ray:vec3f,liquid:f32)->vec3f{
  let home=openWindows(p);
  let mu=clamp(dot(home.axis,ray),-1.,1.);
  let phase=scattering(mu,.453+.159*liquid);
  return home.energy*(.282+3.14*phase)*(.761+.398*liquid);
}

// Each line of smoke has a moving frame in the wind, shared by its
// shadow and its own directly integrated density. Eight independent
// probes cover that line in both the direct and reflected camera.
// Avoid a sparse-volume indirection for every sample of every pixel.
struct WarmSource {pos:vec4f,wind:vec4f,rise:vec4f,mode:vec4f}
@group(1) @binding(12) var<storage,read> ashSources:array<WarmSource>;
@group(1) @binding(13) var<storage,read_write> litPuffs:array<vec4f>;
@compute @workgroup_size(8)
fn flueLight(@builtin(global_invocation_id) id:vec3u){
  let vent=ashSources[id.y];
  // Blastpipe exhaust uses its own temperature and light grid.
  if(vent.mode.w>3.5){return;}
  let x=f32(id.x)*vent.mode.x/7.;
  let height=vent.rise.w*(vent.rise.z*(sqrt(1.+.93*x)-1.)+.117*x);
  let down=vent.wind.xy*(vent.wind.z*x);
  let p=vent.pos.xyz+vec3f(down.x,height,down.y);
  let home=openWindows(p);
  let chapel=windowRadiance(p);
  let amber=vec3f(.86,.394,.144)*chapel.w;
  var energy=home.energy+amber;
  var near=vec3f(0.);
  var moment=home.axis*dot(home.energy,luminance)+chapel.xyz*dot(amber,luminance);

  // Integrate the visible lamps within range, including lights on a
  // moving deck. Preserve each sector and its local blocker distances.
  let place=vec2i(floor((p.xz-f.lightField.xy)*f.lightField.z));
  let width=i32(f.lightField.w);
  if(p.y<41.&&all(place>=vec2i(0))&&all(place<vec2i(width))){
    let key=u32(place.x+width*place.y);
    for(var j=gasSquares[key];j<gasSquares[key+1u];j++){
      let lamp=gasRecords[gasSquares[j]];
      let d=p-lamp.p.xyz;
      let rr=dot(d,d);
      if(rr>lamp.energy.w||rr<.0001){continue;}
      var gate=screenedLight(lamp.sector,d.xz);
      if(lamp.tile.z>.5){gate*=wickVisibility(d,lamp.tile,lamp.orientation);}
      if(lamp.tile.z<.5&&d.y>2.){
        gate*=roof(lamp.p.xyz+d*.656);
      }
      let glow=lamp.energy.rgb*(gate*square(1.-rr/lamp.energy.w)/(.294+square(lamp.p.w)+rr));
      energy+=glow;near+=glow;
      moment-=dot(glow,luminance)*d*inverseSqrt(rr);
    }
  }
  // A lamp above is dropped at 24 m. The street as a whole is not: add what
  // the traced field has beyond those lamps. It comes from below.
  let fall=gasfall(p,streetFallMap,envFilter);
  // Half of it: a plume shades itself from a street it has already crossed.
  let street=max(vec3f(0.),hazeGas*(.52*fall.gas)-near);
  energy+=street;
  moment-=vec3f(0.,.8*fall.rise,0.)*dot(street,luminance);
  let upward=streetFlux(p.xz,1.476*max(1.,p.y-9.));
  let cloud=upward*(1.-smoothstep(35.,83.,p.y))*smoothstep(8.,28.,p.y);
  let k=(id.y*8u+id.x)*2u;
  litPuffs[k]=vec4f(energy,cloud);
  litPuffs[k+1u]=vec4f(moment,dot(energy,luminance));
}
