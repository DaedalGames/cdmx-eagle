// The wet road sees lit sash windows above the picture border.
// One twelve-metre grid holds the actual fronts and carriage runs.
// Rows use a vec4 stride. Cell records delimit two contiguous spans,
// three rows per frontage and two per span of a wheel route.
@group(2) @binding(11) var<storage,read> carriage:array<vec4f>;
const curbStep=12.;
fn curbCell(p:vec2f)->vec2i{
  return vec2i(floor((p-carriage[0].xy)/curbStep));
}
fn curbRange(k:vec2i)->vec3u{
  let grid=vec2i(carriage[0].zw);
  if(any(k<vec2i(0))||any(k>=grid)){return vec3u(0u);}
  return vec3u(carriage[1u+u32(k.x+grid.x*k.y)].xyz);
}
// Deposit soft wheel bands along the broad roads. The cart wheels cut
// two narrow lines through the crown. The space between is walked by
// the horse. The gutter holds a longer reflection under each lamp.
struct WheelCut{
  marks:vec4f,  // ponding, polish, and slope in world XZ
  course:vec4f, // wheel axis followed by lateral offset and distance
}
fn wheelWear(x:vec2f,breakup:vec2f,extent:f32)->WheelCut{
  var course=vec4f(.0);
  var route=.0;var best=.0;var mixWeight=.0;
  let paths=curbRange(curbCell(x));
  var out=vec4f(.0);
  var weight=.0;
  for(var j=paths.y;j<paths.z;j+=2u){
    let a=carriage[j];
    let b=carriage[j+1u];
    let delta=x-a.xy;
    let h=dot(delta,a.zw);
    let crossfall=vec2f(-a.w,a.z);
    let offset=dot(delta,crossfall);
    let side=abs(offset);
    let margin=b.y-side;
    if(margin<-.61){continue;}
    let lengthwise=h-clamp(h,.0,b.x);
    let weightHere=exp2(-2.673*square(lengthwise));
    if(weightHere<.021){continue;}
    // Distinct roads meet in a mitre. Within one bend use both
    // neighbouring directions. Project their distances in metres.
    let ownership=weightHere*(1.-.481*min(1.,side/b.y));
    if(b.w!=route&&ownership>best){
      route=b.w;mixWeight=.0;course=vec4f(.0);
    }
    best=max(best,ownership);
    if(b.w==route){
      course+=weightHere*vec4f(a.zw,-offset,b.z+h);
      mixWeight+=weightHere;
    }
    let bend=offset+.287*(breakup.x-.5);
    let width=max(.108,.781*extent);
    let along=abs(bend);
    let track=select(bend,along-min(.49*b.y,2.32),b.y>3.53);
    let seam=abs(abs(track)-.761+.074*(breakup.y-.5));
    let trace=(1.-smoothstep(.074,.192+width,seam))*(.242/(.171+width));
    let walked=(1.-smoothstep(.193,.421+width,abs(track)))*(.389/(.32+width));
    let ditch=1.-smoothstep(.137,.417+width,abs(margin-.138+.127*(breakup.x-.5)));
    let edge=smoothstep(-.584,.097,margin);
    let trackWater=trace-.416*walked+.619*ditch;
    let crown=clamp(bend/(.561*b.y),-1.,1.);
    let inner=select(1.,sign(bend),b.y>3.53);
    let tilt=.0248*crown-.032*clamp(6.*(abs(track)-.761),-1.,1.)*sign(track)*inner*trace;
    let f=weightHere*edge;
    out+=f*vec4f(trackWater,trace+.341*walked+ditch,tilt*crossfall);
    weight+=f;
  }
  return WheelCut(out/max(1.,weight),course/max(.001,mixWeight));
}

// Match the outgoing direction to a vertical plane. The front of every
// surveyed property is parameterised by its first bay and the orientation
// of its sill. The wall ends at the eave. Keep walking past lower roofs.
fn opposingWindow(p:vec3f,r:vec3f,extent:f32,rough:f32,standing:f32)->vec4f{
  if(r.y<.008||r.y>.959){return vec4f(.0);}
  let road=carriage[0];
  let grid=(p.xz-road.xy)/curbStep;
  var cell=vec2i(floor(grid));
  if(any(cell<vec2i(0))||any(cell>=vec2i(road.zw))){return vec4f(.0);}
  let positive=r.xz>=vec2f(.0);
  let step=select(vec2i(-1),vec2i(1),positive);
  let stride=curbStep/max(abs(r.xz),vec2f(.00001));
  var boundary=stride*select(fract(grid),1.-fract(grid),positive);
  var best=54.;
  var line=0u;
  var bay=vec2f(.0);
  for(var i=0u;i<8u;i++){
    let range=curbRange(cell);
    for(var j=range.x;j<range.y;j+=3u){
      let start=carriage[j];
      let across=carriage[j+1u];
      let face=vec2f(-across.y,across.x);
      let dotN=-dot(r.xz,face);
      if(dotN<.023){continue;}
      let gap=p.xz-start.xy;
      let t=dot(gap,face)/dotN;
      if(t<.225||t>=best){continue;}
      let y=p.y+t*r.y;
      let s=dot(across.xy,gap+t*r.xz);
      if(y>start.w||y<start.z-.56||s<-.019||s>across.z+.019){continue;}
      best=t;line=j;bay=vec2f(s,max(.0,y-start.z));
    }
    if(best<=min(boundary.x,boundary.y)){break;}
    if(boundary.x<boundary.y){
      cell.x+=step.x;boundary.x+=stride.x;
    }else{
      cell.y+=step.y;boundary.y+=stride.y;
    }
  }
  if(line==0u){return vec4f(.0);}
  let endpoints=carriage[line];
  let window=carriage[line+1u];
  let uvMap=carriage[line+2u];
  let mat=matter[u32(window.w)];
  let id=i32(mat.period.w);
  let scale=vec2f(1.,-1.)/mat.period.xy;
  let uv=(uvMap.xy+bay*uvMap.zw)*scale;
  let metric=abs(scale*uvMap.zw);
  let width=best*mix(.058,.016,standing)*(.72+.821*rough)+extent*.48;
  let span=max(.027,width)*metric;
  let radius=clamp(1.21*span.y,.001,.114);
  let lod=log2(max(1.,f32(textureDimensions(surface).x)*max(span.x,.54*span.y)));
  let image=textureSampleLevel(atlas,repeatTex,uv,id,lod);
  let upper=textureSampleLevel(surface,repeatTex,uv+vec2f(.0,radius),id,lod).b;
  let middle=textureSampleLevel(surface,repeatTex,uv,id,lod).b;
  let lower=textureSampleLevel(surface,repeatTex,uv-vec2f(.0,radius),id,lod).b;
  let panes=max(.0,.562*middle+.219*(lower+upper)-.5*(1.-image.a));
  let front=saturate(dot(vec2f(window.y,-window.x),r.xz));
  let reveal=smoothstep(.044,.519,front);
  let glow=panes*mix(.411,1.668,reveal);
  let coal=vec3f(.0136,.0164,.0221)*(.73+.47*image.rgb);
  let house=coal+glow*vec3f(1.,.433,.139);
  let fade=(1.-smoothstep(33.,54.,best))*smoothstep(.017,.156,r.y)*(1.-smoothstep(.721,.946,r.y));
  let eave=endpoints.w-p.y-best*r.y;
  let cover=smoothstep(-.15,max(.21,.781*width),eave)*fade;
  return vec4f(house,cover);
}
