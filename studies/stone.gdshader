shader_type spatial;
// Study 2: physically based marble, bronze and wet stone.
#include "common.gdshaderinc"
uniform vec3 color : source_color = vec3(0.8);
uniform vec3 color2 : source_color = vec3(0.3);
uniform vec3 dirt : source_color = vec3(0.10, 0.08, 0.05);
uniform float veins = 0.0;
uniform float metal = 0.0;
uniform float rough = 0.5;
uniform float bump = 0.3;
uniform float detail = 1.0;
uniform float patina = 0.0;
uniform float moss = 0.0;
uniform float wet = 0.0;
uniform float glow = 0.0;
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
	vec3 p = world * detail + tile_look * vec3(cell * 17.0, 0.0, cell * 31.0);
	float big = tri(noise_tex, p, n, 0.16).r;
	float mid = tri(noise_tex, p + 3.7, n, 0.6).r;
	float fine = tri(noise_tex, p, n, 2.6).r;
	float vein = 1.0 - smoothstep(0.0, 0.035, abs(mid * 0.65 + big * 0.35 - 0.5));
	vein = max(vein * smoothstep(0.35, 0.6, big), 0.6 * (1.0 - smoothstep(0.0, 0.015, abs(fine * 0.4 + mid * 0.6 - 0.52))));
	float ao = COLOR.r;
	float wear = COLOR.g;
	vec3 c = mix(color, color2, smoothstep(0.30, 0.72, mix(big, fine, 0.35)) * 0.5);
	c = mix(c, color2 * 0.55, vein * veins);
	c *= mix(1.0, mix(0.72, 1.12, cell), tile_look);
	float grime = smoothstep(0.85, 0.35, ao + (fine - 0.5) * 0.6);
	c = mix(c, dirt, grime * 0.72);
	float green = patina * smoothstep(0.45, 0.62, mid + (0.75 - ao) * 0.4);
	c = mix(c, vec3(0.10, 0.27, 0.22), green * 0.75);
	float edge = smoothstep(0.58, 0.74, wear + (fine - 0.5) * 0.2);
	c = mix(c, color * 1.25, edge * 0.6);
	float grow = moss * smoothstep(0.55, 0.72, big * 0.75 + mid * 0.25 + (1.0 - ao) * 0.12) * smoothstep(0.2, 0.7, n.y);
	c = mix(c, mix(vec3(0.02, 0.045, 0.012), vec3(0.08, 0.12, 0.025), fine), grow);
	float pool = wet * smoothstep(0.49, 0.38, big * 0.75 + mid * 0.25) * smoothstep(0.90, 0.99, n.y) * (1.0 - grow);
	ALBEDO = mix(c, c * 0.45, pool);
	METALLIC = metal * (1.0 - green) * (1.0 - grime * 0.5);
	float r = rough * mix(0.75, 1.3, fine) + green * 0.35 + grime * 0.2;
	r = mix(r, r * 0.55, wet);
	ROUGHNESS = clamp(mix(mix(r, 0.95, grow), 0.13, pool), 0.03, 1.0);
	AO = mix(1.0, ao, 0.85);
	AO_LIGHT_AFFECT = 0.35;
	vec3 g = vec3(tri(noise_tex, p + vec3(0.03, 0, 0), n, 2.6).r - fine, tri(noise_tex, p + vec3(0, 0.03, 0), n, 2.6).r - fine, tri(noise_tex, p + vec3(0, 0, 0.03), n, 2.6).r - fine);
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(g * bump * 1.7 * (1.0 - pool), 0.0)).xyz);
	EMISSION = color * glow * mix(0.55, 1.4, fine);
}
