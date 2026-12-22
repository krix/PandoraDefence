// Shared by all shaders. Vertex colour R is baked occlusion, G is edge wear (0.5 is flat).
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

// Noise from three sides. Most points face one side clearly and need a single lookup.
vec4 tri(sampler2D tex, vec3 p, vec3 n, float scale) {
	vec3 w = max(abs(n) - 0.35, 0.0);
	w *= w;
	w /= w.x + w.y + w.z;
	p *= scale;
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	vec4 sum = vec4(0.0);
	if (w.x > 0.02) {
		sum += textureGrad(tex, p.zy, dx.zy, dy.zy) * w.x;
	}
	if (w.y > 0.02) {
		sum += textureGrad(tex, p.xz, dx.xz, dy.xz) * w.y;
	}
	if (w.z > 0.02) {
		sum += textureGrad(tex, p.xy, dx.xy, dy.xy) * w.z;
	}
	return sum;
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}
