@group(1) @binding(0) var source:texture_2d<f32>;
@group(1) @binding(1) var mainDepth:texture_depth_2d;
@group(1) @binding(2) var motion:texture_2d<f32>;
@group(1) @binding(3) var ambient:texture_2d<f32>;
@group(1) @binding(4) var prior:texture_2d<f32>;
@group(1) @binding(5) var linearSampler:sampler;
