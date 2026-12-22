shader_type spatial;
// Study 3: a living Attic vase. Flat glaze colours with a soft ceramic sheen.
#include "common.gdshaderinc"
uniform vec3 color : source_color = vec3(0.8, 0.35, 0.12);
uniform float sheen = 0.5;
uniform float glow = 0.0;
uniform float hatch = 0.0;
uniform vec3 hatch_color : source_color = vec3(0.02);
uniform float floor_look = 0.0;
uniform vec3 dark : source_color = vec3(0.022, 0.014, 0.012);
varying vec3 world;
varying vec3 wnormal;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(wnormal);
	float wash = tri(noise_tex, world, n, 0.12).r;
	float fine = tri(noise_tex, world, n, 1.1).r;
	vec3 c = color * mix(0.84, 1.14, smoothstep(0.3, 0.7, wash)) * mix(0.94, 1.05, fine);
	float ao = COLOR.r;
	// Drawn shading: hatching instead of gradients.
	float lines = step(0.5, fract((world.y * 1.0 + (world.x - world.z) * 0.6) * 17.0));
	float deep = smoothstep(0.62, 0.52, ao);
	c = mix(c, hatch_color, hatch * deep * mix(0.35, 1.0, lines));
	if (floor_look > 0.0) {
		vec2 g0 = vec2(world.x + 0.5, world.z);
		vec2 f = fract(g0) - 0.5;
		vec2 id = floor(g0);
		bool side = abs(world.x) > 8.5;
		bool rim = side || abs(world.z) > 5.0;
		float r = length(f);
		float a = atan(f.y, f.x);
		float pick = hash21(id);
		float px = fwidth(world.x) + fwidth(world.z);
		float seam = max(abs(f.x), abs(f.y));
		float ornament = 0.0;
		if (rim) {
			// Greek key around the board.
			vec2 k = side ? vec2(f.y, f.x * -sign(world.x)) : vec2(f.x, f.y * -sign(world.z));
			if (side && abs(world.z) > 5.0) {
				k = abs(f);
				ornament = step(0.10, max(k.x, k.y)) * step(max(k.x, k.y), 0.22) + step(0.32, max(k.x, k.y)) * step(max(k.x, k.y), 0.44);
			} else {
				ivec2 q = ivec2(floor(vec2((k.x + 0.5) * 8.0, (0.5 - k.y) * 9.0 - 1.0)));
				int rows[7] = {254, 130, 186, 162, 190, 128, 255};
				if (q.y >= 0 && q.y < 7) {
					ornament = float((rows[q.y] >> (7 - q.x)) & 1);
				}
			}
		} else if (pick > 0.86) {
			float petals = 0.16 + 0.15 * abs(cos(a * 4.0));
			ornament = smoothstep(petals + px, petals - px, r) * smoothstep(0.055 - px, 0.055 + px, r);
			ornament = max(ornament, smoothstep(px, 0.0, abs(r - 0.37) - 0.008));
		} else if (pick > 0.74) {
			vec2 g = abs(f);
			float diamond = g.x + g.y;
			ornament = smoothstep(px, 0.0, abs(diamond - 0.32) - 0.014) + smoothstep(0.10 + px, 0.10 - px, diamond);
		}
		c = mix(c, dark, clamp(ornament, 0.0, 1.0) * 0.82 * smoothstep(0.30, 0.42, fine + 0.12));
		c = mix(c, c * 0.62, rim ? 0.0 : smoothstep(0.478, 0.492, seam));
	}
	// Craquelure
	float crack = abs(tri(noise_tex, world + 9.0, n, 0.33).r - 0.5);
	c *= 1.0 - 0.35 * smoothstep(0.0055, 0.0, crack);
	ALBEDO = c;
	ROUGHNESS = mix(0.85, 0.30, sheen);
	SPECULAR = 0.5 * sheen;
	EMISSION = color * glow;
}

void light() {
	float d = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float soft = LIGHT_IS_DIRECTIONAL ? mix(0.55, 1.0, smoothstep(0.42, 0.60, d * mix(0.55, 1.0, ATTENUATION))) : d * ATTENUATION;
	DIFFUSE_LIGHT += soft * LIGHT_COLOR / PI;
	vec3 h = normalize(VIEW + LIGHT);
	SPECULAR_LIGHT += pow(max(dot(NORMAL, h), 0.0), 38.0) * sheen * ATTENUATION * LIGHT_COLOR * 0.14;
}
