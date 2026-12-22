// Shared by all art studies. Vertex colour R is baked occlusion, G is edge wear (0.5 is flat).
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

vec4 tri(sampler2D tex, vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(tex, p.zy * scale) * w.x + texture(tex, p.xz * scale) * w.y + texture(tex, p.xy * scale) * w.z;
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5);
}
