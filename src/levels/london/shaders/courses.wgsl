// Pieces laid in courses, for the paving and the walls of the Christmas
// night flight. A joint thinner than the pixel keeps its share of the
// area, and relief the pixel cannot draw widens the highlight instead.
struct Bond{
  gauge:vec2f,  // mean length and course height
  drift:vec2f,  // how far a joint wanders, as a share of each
  gap:f32,      // half the open joint
  arris:vec2f,  // width of the worn edge and its steepest lean
  dome:vec2f,   // lean of the face where it meets the edge
  rock:vec2f,   // spread of single pieces bedded out of true
  sink:vec2f,   // depth of the joint and spread of settlement
}
struct Piece{local:vec2f,size:vec2f,key:vec3f}
struct Paver{
  lean:vec2f,   // outward lean of the face, along and across the course
  spread:vec2f, // variance of lean the pixel cannot resolve
  rise:f32,     // metres above the mean crown
  ragged:f32,   // spread of height inside the pixel
  joint:f32,    // share of the pixel lying in a joint
  hold:f32,     // how much of a single piece survives the pixel
  key:vec3f,
}
// Index, start and end of the piece under x. Each joint moves on its
// own, so no two neighbours in a course are the same length.
fn stagger(x:f32,row:f32,drift:f32)->vec3f{
  let i=floor(x);
  let here=i+drift*hash(vec2f(i,row));
  if(x<here){return vec3f(i-1.,i-1.+drift*hash(vec2f(i-1.,row)),here);}
  return vec3f(i,here,i+1.+drift*hash(vec2f(i+1.,row)));
}
fn setPiece(at:vec2f,b:Bond)->Piece{
  let y=at.y/b.gauge.y;
  let row=stagger(y,17.,b.drift.y);
  let x=at.x/b.gauge.x+9.7*hash(vec2f(row.x,3.));
  let col=stagger(x,row.x,b.drift.x);
  let share=vec2f(col.z-col.y,row.z-row.y);
  let key=vec3f(hash(vec2f(col.x,row.x)),hash(vec2f(row.x+41.,col.x)),hash(vec2f(col.x+7.,row.x+93.)));
  return Piece((vec2f(x,y)-vec2f(col.y,row.y))/share*2.-1.,share*b.gauge,key);
}
fn worked(q:Piece,fp:vec2f,b:Bond)->Paver{
  let local=q.local;let size=q.size;let key=q.key;
  let half=.5*size;
  let room=(1.-abs(local))*half;
  // Integrate each joint over the pixel. One thinner than the pixel
  // keeps its share of the area instead of flickering in and out.
  let gap=b.gap*(.72+.56*key.z);
  let w=max(fp,vec2f(.0014));
  let cut=clamp((vec2f(gap)-room)/w+.5,vec2f(.0),min(vec2f(1.),2.*gap/w));
  let seam=mix(cut,2.*gap/size,smoothstep(vec2f(.38),vec2f(.86),fp/size));
  let joint=1.-(1.-seam.x)*(1.-seam.y);
  let worn=1.-saturate((room-gap)/b.arris.x);
  let roll=sign(local)*worn*worn*b.arris.y;
  let face=local*b.dome*(.55+.9*key.y);
  let rock=(key.zx-.5)*b.rock;
  let part=fp/size;
  let hold=exp2(-2.1*max(part.x*part.x,part.y*part.y));
  let fine=fp/b.arris.x;
  let crisp=hold*exp2(-.55*fine*fine);
  // Whatever the pixel cannot draw goes into the width of the lobe.
  // The arris is half hidden, holds grime and glints on its own, so
  // little of it belongs in the lobe of the face.
  let body=.36*b.dome*b.dome+b.rock*b.rock/12.;
  let edge=.026*b.arris.x/size*b.arris.y*b.arris.y;
  let bend=2.*worn*b.arris.y*fine;
  let spread=(1.-hold*hold)*body+(1.-crisp*crisp)*edge+crisp*crisp*bend*bend*.0833;
  let fall=worn*worn*worn*b.arris.y*b.arris.x*.3333;
  var rise=hold*((key.z-.5)*b.sink.y-dot(local*half,.5*face+rock))-dot(crisp,fall);
  rise=mix(rise,-b.sink.x,joint);
  let ragged=.0011+(1.-hold)*(.24*b.sink.x+.29*b.sink.y);
  return Paver(hold*(face+rock)+crisp*roll,spread,rise,ragged,joint,hold,key);
}
