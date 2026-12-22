shader_type spatial;
#include "common.gdshaderinc"
uniform vec2 island_half = vec2(9.6, 6.1);
varying vec3 world;

float height(vec2 p, float t) {
	float h = textureLod(noise_tex, p * 0.030 + vec2(t * 0.010, t * 0.006), 2.0).r;
	h += (1.0 - abs(textureLod(noise_tex, p * 0.050 - vec2(t * 0.012, 0.0), 2.5).r * 2.0 - 1.0)) * 0.55;
	h += textureLod(noise_tex, p * 0.13 + vec2(0.0, t * 0.02), 2.0).r * 0.22;
	return h;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += (height(world.xz, TIME) - 0.9) * 0.9;
}

void fragment() {
	vec2 p = world.xz;
	float t = TIME;
	float h = height(p, t);
	float e = 0.22;
	vec3 n = normalize(vec3(h - height(p + vec2(e, 0.0), t), e * 0.62, h - height(p + vec2(0.0, e), t)));
	vec2 q = abs(p) - island_half;
	float fine = texture(noise_tex, p * 0.35).r;
	float shore = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) + (texture(noise_tex, p * 0.09).r - 0.5) * 3.2;
	float foam = smoothstep(1.3, 0.0, shore) * smoothstep(0.38, 0.62, fine + 0.15 * smoothstep(1.0, 0.0, shore));
	foam += smoothstep(1.34, 1.50, h) * smoothstep(0.42, 0.62, fine) * 0.8;
	ALBEDO = mix(mix(vec3(0.003, 0.014, 0.026), vec3(0.008, 0.055, 0.075), smoothstep(0.8, 1.45, h) + smoothstep(3.0, 0.0, shore) * 0.5), vec3(0.62, 0.70, 0.72), clamp(foam, 0.0, 1.0));
	ROUGHNESS = mix(0.36, 0.8, clamp(foam, 0.0, 1.0));
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
