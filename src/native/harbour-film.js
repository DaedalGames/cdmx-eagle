import reconstruction from './shaders/temporal.wgsl?raw'
import contact from './shaders/contact-vis.wgsl?raw'
import bindings from './shaders/filmbind.wgsl?raw'
import plume from './shaders/plume.wgsl?raw'

// All three waterfronts retain the distinct near-water samples and use
// the same reprojection of plume radiance with the surface behind it.
export const harbourFilm=bindings+contact+reconstruction+plume
