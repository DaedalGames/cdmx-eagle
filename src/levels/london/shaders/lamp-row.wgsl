// A row of lamps in a wet street on the Christmas night flight.
// close-work.js adds this after cartway.wgsl. A pool of gaslight ends
// within a few strides of its post, and the road between two posts gets
// almost nothing. A wet crown still shows the flame itself, however far off,
// so every lamp down the street draws one narrow broken streak toward the
// eye. The dark between the streaks is as much of the picture as they are.
// Lamps on the parapets of Southwark Bridge and its approach, with their
// strength beside a street lantern's in the last lane.
const parapet=array<vec4f,/* POSTS */>(/* PARAPET */);
// The flame is hidden by a house, or by a cart or a walker on the road.
fn rowClear(p:vec3f,u:vec3f)->f32{
  let o=p+vec3f(.0,.21,.0);
  var clear=min(headroom(o+.34*u),headroom(o+.69*u));
  if(clear<.01||f.paving.w<=.5){return clear;}
  for(var k=1;k<4;k++){
    let q=p+u*(.17*f32(k)-.05);
    let at=roadUv(q);
    if(any(abs(at-.5)>=vec2f(.49))){break;}
    clear*=smoothstep(-.3,.2,q.y-textureSampleLevel(trafficColumns,envFilter,at,.0).r);
  }
  return clear;
}
fn rowStreak(p:vec3f,n:vec3f,v:vec3f,f0:vec3f,at:vec3f,flame:vec3f,range:f32)->vec3f{
  let u=at-p;
  let d2=dot(u,u);
  // What the pool has already delivered is taken off, so the streak
  // takes over from it without a seam.
  let far=(1.-square(max(.0,1.-square(d2/range))))*(1.-smoothstep(2900.,5600.,d2));
  if(far<=.002){return vec3f(.0);}
  let l=u*inverseSqrt(d2);
  let h=v+l;
  // No stone in the street leans far enough to turn the rest to the eye.
  if(dot(h.xz,h.xz)>.18*h.y*h.y){return vec3f(.0);}
  let lobe=lampOnStone(n,v,l,1.,.00075/(d2*max(.0625,.5+.5*dot(v,l))),f0);
  let light=flame*lobe*(far/(d2+.71));
  if(light.r<.0009){return vec3f(.0);}
  return light*rowClear(p,u);
}
fn lampRow(p:vec3f,n:vec3f,v:vec3f,f0:vec3f,water:f32)->vec3f{
  // Standing water already mirrors the whole street.
  let stone=f.fittings.w*(1.-smoothstep(.2,.9,water));
  if(glint.z<=.0||stone<.01){return vec3f(.0);}
  // lamp-light.js lists, for each 8 m of street, the lamps whose image can
  // fall on it from this eye. The list ends 188 m from the eye.
  let away=1.-smoothstep(160.,188.,distance(p.xz,f.eye.xz));
  let tile=vec2i(floor((p.xz-f.lightField.xy)/8.));
  if(away<=.0||any(tile<vec2i(0))||any(tile>=vec2i(48))){return vec3f(.0);}
  let bin=2u*96u*96u+64u*64u+48u*48u+u32(tile.x)+48u*u32(tile.y);
  let end=lightBins[bin+1u];
  var sum=vec3f(.0);
  for(var k=lightBins[bin];k<end;k++){
    let i=lightBins[k];
    if(i<128u){
      if(p.z< -26.){sum+=rowStreak(p,n,v,f0,f.arc[i].pos.xyz,f.arc[i].energy.rgb,f.arc[i].pos.w);}
    }else if(p.z> -92.&&p.x>240.){
      let q=parapet[i-128u];
      sum+=rowStreak(p,n,v,f0,q.xyz,vec3f(59.,28.9,9.5)*(q.w*(1.+2.4*overApproach())),144.);
    }
  }
  return sum*(.42*stone*away);
}
// What the same posts send past the twelve metres of their pools: up the
// warehouse brick, along the footways and on to the road between two posts.
// It takes over from the pool without a seam, as the streak does. The wet
// ground sends a little of it back up. Levels from the Cycles study at 3540.
fn approachGlow(p:vec3f,n:vec3f,diff:vec3f)->vec3f{
  if(!dark()||p.z< -124.||p.z>74.||p.x<258.||p.x>376.||p.y<3.||p.y>44.){return vec3f(.0);}
  let zone=smoothstep(-124.,-104.,p.z)*(1.-smoothstep(50.,74.,p.z))*smoothstep(258.,280.,p.x)*(1.-smoothstep(358.,376.,p.x));
  var open=.0;var back=.0;
  for(var i=0u;i<14u;i++){
    let u=parapet[i].xyz-p;let d2=dot(u,u);
    if(d2>2704.){continue;}
    let tail=1.-smoothstep(1000.,2704.,d2);
    let past=1.-mix(.72,.96,saturate(n.y))*square(max(.0,1.-square(d2/144.)));
    let nl=saturate((dot(n,u)*inverseSqrt(d2+.01)+.12)/1.12);
    open+=parapet[i].w*(past*tail*nl/(d2+.71));
    back+=parapet[i].w*(tail/(d2+90.));
  }
  let wall=1.-.7*saturate(n.y);
  // The mantles in the study burn at nearly three times the survey's rating, and brick here is sooted twice over.
  return zone*(diff/PI)*(vec3f(236.,128.,55.)*open+vec3f(71.,41.,24.)*(back*wall));
}
