fn contactVis(pos:vec2i,depth:f32)->f32{
  if(depth>247.){return 1.;}
  var sum=0.;var weight=.00001;
  let base=pos>>vec2u(1);
  let frac=vec2f(pos&vec2i(1))*.5;
  let inv=1./max(.032,.009*depth);
  for(var y=-1;y<=1;y++){for(var x=-1;x<=1;x++){
    let o=vec2i(x,y);
    let q=textureLoad(ambient,clamp(base+o,vec2i(0),vec2i(textureDimensions(ambient))-1),0).xy;
    let d=vec2f(o)-frac;
    let w=1./(1.+2.1*dot(d,d)+square((q.y-depth)*inv));
    sum+=w*(1.-q.x);
    weight+=w;
  }}
  return 1.-sum/weight;
}
