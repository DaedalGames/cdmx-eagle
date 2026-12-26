// The keel of Kestrel is the frame of the indirect-light field. World
// coordinates always include the motion of the boat, even from the
// reflection camera. Its ellipsoids of spray gradually clear into fog.
fn riverBank(p:vec3f)->f32{
  let reach=smoothstep(36.,126.,p.z)*(1.-smoothstep(239.,351.,p.z));
  return reach*smoothstep(134.,252.,p.x)*(1.-smoothstep(449.,578.,p.x));
}
// One while the bird is out over the river below St Paul's, between the wharf roofs and the bridge. The street, the quay stairs,
// the nave and the station keep their own air. lamp-light.js has the same measure for the quay gas.
fn overWharves()->f32{
  let e=f.focus.xyz;let q=e.xz-vec2f(-25.05,-421.1);
  return smoothstep(11.,19.,e.y)*(1.-smoothstep(36.,50.,e.y))*
    smoothstep(-64.,-28.,dot(q,vec2f(-.903,.430)))*smoothstep(400.,480.,dot(q,vec2f(.430,.903)));
}
// One on the road up to Southwark Bridge and out along it, from the turn out of Upper Thames Street to the last pier.
fn overApproach()->f32{
  let e=f.focus.xyz;
  return smoothstep(-97.,-80.,e.z)*(1.-smoothstep(24.,62.,e.z))*smoothstep(284.,300.,e.x)*(1.-smoothstep(350.,372.,e.x))*(1.-smoothstep(22.,32.,e.y));
}
// One in the opening seconds beside the western towers. It lets go as the bird climbs past them towards the dome.
fn overLudgate()->f32{
  let e=f.focus.xyz;
  return (1.-smoothstep(-97.,-72.,e.x))*smoothstep(42.,52.,e.y)*(1.-smoothstep(-330.,-290.,e.z));
}
// The dock at Bull Wharf and the lane beside it, from the river wall up to Upper Thames Street.
fn quayReach(p:vec3f)->f32{
  let along=smoothstep(-108.,-88.,p.z)*(1.-smoothstep(30.,58.,p.z));
  return along*smoothstep(128.,158.,p.x)*(1.-smoothstep(236.,262.,p.x))*(1.-smoothstep(21.,33.,p.y));
}
// The same place as the bird sees it. From the open river the wharves keep the light they had.
fn quayNear(p:vec3f)->f32{return quayReach(p)*(1.-smoothstep(28.,104.,f.focus.z))*smoothstep(-122.,-88.,f.focus.z)*step(f.focus.x,300.);}
// The strip of cloud over the lane is the brightest thing the wet dock can reflect. It lies ahead of the bird as it turns in.
const laneOpening=vec3f(-.0601,.6212,-.7813);
fn laneSky(r:vec3f,soft:f32)->vec3f{
  return vec3f(.150,.226,.372)*smoothstep(.955-soft,.985,dot(r,laneOpening))/(1.+9.*soft);
}
fn tugAxis(p:vec3f)->vec3f{
  let d=p-vec3f(f.keel[0].w,f.keel[1].w,f.keel[2].w);
  return d.x*f.keel[0].xyz+d.y*f.keel[1].xyz+d.z*f.keel[2].xyz;
}
fn atTug(p:vec3f)->bool{
  return p.y<8.&&abs(p.x-f.keel[0].w)<19.&&abs(p.z-f.keel[2].w)<19.;
}
fn keelCell(i:u32,uv:vec2f)->vec4f{
  // Four adjacent 160 by 40 pages store red, green, blue and visibility.
  // Their pitch is in texels. The tower surveys can extend the atlas
  // to the right without moving the tug's pages.
  let tile=vec2f(640.*f32(i%9u),6144.+40.*f32(i/9u));
  let q=uv+tile;
  let s=1./vec2f(textureDimensions(lampDepth));
  return vec4f(textureSampleLevel(lampDepth,envFilter,q*s,0.).r,
    textureSampleLevel(lampDepth,envFilter,(q+vec2f(160.,.0))*s,0.).r,
    textureSampleLevel(lampDepth,envFilter,(q+vec2f(320.,.0))*s,0.).r,
    textureSampleLevel(lampDepth,envFilter,(q+vec2f(480.,.0))*s,0.).r);
}
fn oilReturn(p:vec3f)->vec4f{
  let t=tugAxis(p);
  let edge=min(12.-abs(t.x),min(3.-abs(t.z),3.-abs(t.y-2.76)));
  let full=vec4f(.0,.0,.0,1.);
  if(edge<=0.){return full;}
  let st=(t+vec3f(12.,.24,3.))*(1./.15);
  let h=clamp(st.y-.5,.0,38.999);
  let y=u32(h);
  let a=clamp(st.xz,vec2f(.51),vec2f(159.49,39.49));
  let flux=mix(keelCell(y,a),keelCell(y+1u,a),fract(h));
  return mix(full,flux,smoothstep(.0,.513,edge));
}
fn wetBell(q:vec3f,r:vec3f)->f32{
  let a=q/r;
  let reach=max(.0,1.-dot(a,a));
  return reach*reach*(.37+.63*reach);
}
fn washAt(p:vec3f,wind:vec3f)->f32{
  var air=.0;
  if(atTug(p)){
    let t=tugAxis(p)+.52*(wind-.5);
    air+=.0533*wetBell(t-vec3f(7.96,.611,-1.4),vec3f(2.294,.712,2.588));
    air+=.04835*wetBell(t-vec3f(-11.38,.232,-.153),vec3f(5.426,1.241,3.418));
    air+=.0172*wetBell(t-vec3f(-6.46,1.892,-1.027),vec3f(4.77,2.81,3.414));
    air+=.0297*wetBell(t-vec3f(3.899,3.456,-.857),vec3f(3.14,2.372,2.17));
  }
  if(p.x>282.&&p.x<442.&&p.y<27.&&p.z>191.&&p.z<268.){
    let q=p+2.713*(wind-.5);
    air+=.0300*wetBell(q-vec3f(347.,6.106,248.622),vec3f(8.,4.8,8.31));
    air+=.0178*wetBell(q-vec3f(337.5,3.151,241.622),vec3f(12.,2.7,6.31));
    air+=.0287*wetBell(q-vec3f(301.53,5.471,251.2),vec3f(16.,8.4,6.3));
    air+=.0187*wetBell(q-vec3f(370.494,5.43,254.2),vec3f(11.81,5.41,8.96));
    air+=.0216*wetBell(q-vec3f(397.,15.8,211.131),vec3f(7.457,8.338,11.31));
    air+=.015*wetBell(q-vec3f(389.,11.161,238.341),vec3f(8.34,9.091,16.7));
    air+=.00974*wetBell(q-vec3f(407.77,6.634,226.53),vec3f(29.31,7.41,32.47));
  }
  return air*(.343+1.259*wind.b);
}
