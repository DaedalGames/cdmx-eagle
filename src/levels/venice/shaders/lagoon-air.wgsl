fn skyline(skyPath:vec4f,rayEnd:f32,uvw:vec3f)->vec4f{
  var vapourPath=skyPath;
  // Shallow lines of sight pass through several kilometres of vapour
  // above the barrier islands. Approximate the second scattering lobe
  // along the stratum. Sample radiance in air at this depth only.
  // Rooftops, spires and islands retain their actual depth and detail.
  if(rayEnd>1273.&&f.eye.y>9.&&f.eye.y<616.){
    let direction=unit(projectBack(uvw.xy,.013)-f.eye.xyz);
    let grazing=1.-smoothstep(.023,.201,abs(direction.y-.016));
    let lifted=smoothstep(9.,29.,f.eye.y)*(1.-smoothstep(219.,616.,f.eye.y));
    let cloud=smoothstep(1273.,3892.,rayEnd)*grazing*lifted;
    let delta=vec3f(.0093,.00037,0.);
    let lateral=(textureSampleLevel(medium,linearSampler,uvw-delta*.65,0.)
                +textureSampleLevel(medium,linearSampler,uvw+delta*.65,0.)
                +textureSampleLevel(medium,linearSampler,uvw+delta*1.638,0.)
                +textureSampleLevel(medium,linearSampler,uvw-delta*1.638,0.)
                +textureSampleLevel(medium,linearSampler,uvw+delta*2.713,0.)
                +textureSampleLevel(medium,linearSampler,uvw-delta*2.713,0.))/6.;
    vapourPath=mix(skyPath,lateral,.816*cloud);
  }
  return vapourPath;
}
