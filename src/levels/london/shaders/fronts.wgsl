// The house fronts over the shops on the Christmas night flight. Billpress
// has each as one of twelve painted sheets, six bays by five storeys, at
// about a centimetre to the texel, so a wall a wingspan away was a blur
// with bricks twice their size. The sheet still gives the windows, sills,
// arches and the broad stains. The plain wall between them is now laid
// brick, lime render or dressed stone, like the walls round the corner.
fn plainWall(id:i32,bay:vec2f,height:f32,glass:f32,dx:vec3f,dy:vec3f)->f32{
  // Past this size a pixel holds several courses and the sheet will do.
  let near=1.-smoothstep(.034,.07,max(length(dx),length(dy)));
  if(near<=.0||id<0||id>11){return .0;}
  // Every sheet has its wall at one level. Mouldings stand proud of it and
  // the windows lie behind.
  let level=near*(1.-smoothstep(.040,.075,abs(height-.565)))*(1.-smoothstep(.05,.3,glass));
  if(id==3){return .55*level;}
  if(id==4||id==10){return level;}
  // Rubbed brick over a window is flush with the wall. It keeps its own
  // courses, which stand on end or follow the curve.
  let at=fract(bay)-.5;let open=reveals[u32(id)];
  let curved=id>4&&id!=8&&id<10;
  let head=(1.-smoothstep(open.x+.085,open.x+.105,abs(at.x)))*
    smoothstep(open.y-.02,open.y-.005,at.y)*(1.-smoothstep(.0,.02,at.y-open.y-select(.085,.125,curved)));
  return level*(1.-head);
}
fn houseWall(p:vec3f,N:vec3f,dx:vec3f,dy:vec3f,tone:vec3f,id:i32)->Walling{
  if(id==3){return wetRender(p,N,dx,dy,tone*1.45,2);}
  if(id==4||id==10){return wetRender(p,N,dx,dy,tone*1.45,1);}
  return wetBrick(p,N,dx,dy,tone*1.3);
}
