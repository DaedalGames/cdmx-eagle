// Small clouds above individual lit entrances. Their amplitudes and
// ellipsoid radii are properties of the participating media in Blender.
fn courtMist(p:vec3f)->f32{
  var fog=.0;
  if(p.x>240.&&p.x<321.&&p.y<20.){
    /* PLOOM */
  }
  if(fog>.000001){
    let uv=(p-vec3f(.556,.178,.329)*f.eye.w)*vec3f(.026,.049,.058);
    let weather=textureSampleLevel(mixing,windFilter,uv,.0);
    let n=dot(weather.xyz,vec3f(.61,.27,.12));
    fog*=.364+.617*smoothstep(.273,.781,n);
  }
  let valley=smoothstep(8.,13.,p.y)*(1.-smoothstep(14.,23.,p.y));
  return .00303+.954*fog+valley*.000687;
}
fn laneScatter(p:vec3f,ray:vec3f,step:f32)->vec3f{
  var light=winterCell(p,false);
  if(step>.74){
    let j=ray*min(.83,.274*step);
    light=.426*light+.287*(winterCell(p-j,false)+winterCell(p+j,false));
  }
  let diff=winterCell(p,true);
  let x=arcPoint-p;
  let beam=unit(x);
  // Resolve the collimated blue part separately from the diffuse amber,
  // including the partial obscuration of the source by the iron hood.
  let arcRGB=vec3f(.654,.847,1.);
  let blue=max(.0,(light.b-.14*light.r)/.908);
  let across=dot(x,ray);
  let h2=max(.0,dot(x,x)-across*across);
  let radius=sqrt(max(.0,186.-h2));
  let ends=clamp(across+step*vec2f(-.5,.5),vec2f(-radius),vec2f(radius));
  let halo=volumeLight(ends.x,ends.y,h2,.213,186.,.657)/step;
  // A pixel along a 30-metre sightline subtends the hood, its four
  // thin struts and the burner. Keep their mean transmission close to
  // the source, then resolve the full pattern under the eaves.
  let cover=saturate(blue*(dot(x,x)+.66)/(.77*arcWatts));
  let aperture=mix(.701,.19+.81*cover,smoothstep(4.,8.,length(x)));
  let bracket=arcRGB*halo*aperture*arcWatts;
  let lamp=max(vec3f(.0),light.rgb-arcRGB*blue);
  let through=scattering(clamp(dot(ray,beam),-1.,1.),.461);
  let moon=vintryKey*light.a*scattering(dot(ray,vintrySun),.437);
  let glint=through*arcRGB*blue*smoothstep(5.,12.6,length(x));
  let air=vec3f(.00124,.00236,.00488)*(.19+1.62*diff.a);
  return (moon+.84*glint+bracket+.069*lamp+.549*diff.rgb+air)*vec3f(.743,.783,.924);
}
