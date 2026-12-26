@group(1) @binding(1) var streetLight:texture_depth_2d_array;
@group(1) @binding(2) var localLight:texture_depth_2d;
@group(1) @binding(3) var sunTap:sampler_comparison;
@group(1) @binding(4) var medium:texture_storage_3d<rgba16float,write>;
