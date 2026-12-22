shader_type spatial;
// Study 1: comic ink. Hard light bands, painted strokes, black shadow shapes, glowing rims.
#include "common.gdshaderinc"
uniform vec3 color : source_color = vec3(0.7);
uniform vec3 shade : source_color = vec3(0.1, 0.05, 0.2);
uniform vec3 rim_color : source_color = vec3(1.0, 0.6, 0.3);
uniform float glow = 0.0;
uniform float shine = 0.0;
uniform float tile_look = 0.0;
varying vec3 world;
varying vec3 wnormal;
varying float cell;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	cell = hash21(floor(MODEL_MATRIX[3].xz * 3.0 + 0.5));
}

void fragment() {
	vec3 n = normalize(wnormal);
	float stroke = tri(noise_tex, world * vec3(1.0, 0.35, 1.0), n, 0.55).r;
	float fine = tri(noise_tex, world, n, 1.7).r;
	float ao = COLOR.r;
	float wear = COLOR.g;
	vec3 base = color * mix(0.78, 1.22, smoothstep(0.35, 0.65, stroke));
	if (tile_look > 0.5) {
		// Slabs: flat colour each, a few broad brush marks, cooler and warmer regions.
		float region = texture(noise_tex, world.xz * 0.045).r;
		float brush = smoothstep(0.60, 0.63, texture(noise_tex, world.xz * vec2(0.10, 0.42) + cell).r);
		base = mix(vec3(0.016, 0.058, 0.090), vec3(0.052, 0.030, 0.105), smoothstep(0.36, 0.62, region));
		base *= mix(0.75, 1.35, cell) * mix(1.0, 1.35, brush);
	}
	// Ink fills the creases, chalk catches the edges.
	float ink = smoothstep(0.60, 0.38, ao + (fine - 0.5) * 0.45);
	float chalk = smoothstep(0.60, 0.72, wear + (fine - 0.5) * 0.12);
	base = mix(base, shade * 0.35, ink * 0.88);
	base = mix(base, color * 1.5 + rim_color * 0.18, chalk * 0.75);
	ALBEDO = base;
	ROUGHNESS = mix(0.95, 0.35, shine);
	SPECULAR = 0.0;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float up = clamp(n.y * 0.5 + 0.6, 0.0, 1.0);
	EMISSION = color * glow * mix(0.75, 1.3, fine) + rim_color * smoothstep(0.30, 0.42, f * up) * (1.0 - ink) * 0.24 * (1.0 - tile_look);
	EMISSION += shade * 0.28 * (1.0 - ink);
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float lit = d * 0.5 + 0.5;
	lit *= ATTENUATION;
	float bands = smoothstep(0.52, 0.56, lit) * 0.62 + smoothstep(0.80, 0.84, lit) * 0.38;
	if (!LIGHT_IS_DIRECTIONAL) {
		bands = smoothstep(0.02, 0.06, lit) * 0.18 + smoothstep(0.16, 0.20, lit) * 0.30 + smoothstep(0.42, 0.47, lit) * 0.52;
	}
	DIFFUSE_LIGHT += bands * LIGHT_COLOR / PI;
	vec3 h = normalize(VIEW + LIGHT);
	float s = smoothstep(0.86, 0.90, dot(NORMAL, h)) * shine * ATTENUATION;
	SPECULAR_LIGHT += s * LIGHT_COLOR * 0.35;
}
