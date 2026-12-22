// Everything solid in the game: marble, bronze, skin, leaves. One draw call per model.
// Vertex colour: R baked occlusion, G edge wear, B role / 63, A tag / 15 (hydra necks).
#include "common.gdshaderinc"
const int ROLES = 48;
uniform vec4 look_color[ROLES];   // rgb, glow
uniform vec4 look_second[ROLES];  // rgb, metal
uniform vec4 look_surface[ROLES]; // roughness, bump, texture scale, veins
uniform vec4 look_weather[ROLES]; // moss, wetness, patina, translucency
uniform sampler2D moves : filter_nearest, repeat_disable;
uniform sampler2D turns : filter_nearest, repeat_disable;
uniform int frames = 0;
uniform int rows = 1;
uniform float sway = 0.0;
instance uniform float phase = 0.0;
instance uniform float necks = 15.0;
instance uniform vec4 state = vec4(0.0); // wet, frozen, burning, stone
instance uniform float charm = 0.0;
instance uniform float hit = 0.0;
#ifdef FADE
uniform float ghost = 0.0;
instance uniform float gone = 0.0;
#endif
varying vec3 local;
varying vec3 local_normal;
varying vec3 world_normal;
varying float cell;
varying flat int role;

vec3 step_move(ivec2 id, int f) {
	return texelFetch(moves, ivec2(id.x, id.y + f * rows), 0).xyz;
}

vec3 step_turn(ivec2 id, int f) {
	return texelFetch(turns, ivec2(id.x, id.y + f * rows), 0).xyz * 2.0 - 1.0;
}

void vertex() {
	role = int(COLOR.b * 63.0 + 0.5);
	local = VERTEX;
	local_normal = NORMAL;
	if (frames > 0) {
		float at = fract(phase) * float(frames);
		int a = int(at) % frames;
		int b = (a + 1) % frames;
		float k = fract(at);
		ivec2 id = ivec2(UV + 0.5);
		VERTEX += mix(step_move(id, a), step_move(id, b), k);
		NORMAL = normalize(mix(step_turn(id, a), step_turn(id, b), k));
	}
	float tag = COLOR.a * 15.0;
	if (tag > necks + 0.5) {
		VERTEX = vec3(0.0, 0.3, 0.0);
	}
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (sway > 0.0) {
		VERTEX.xz += sin(TIME * vec2(1.7, 1.3) + world.xz * 1.1 + VERTEX.y) * sway * max(VERTEX.y - 0.2, 0.0);
	}
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	cell = hash21(floor(MODEL_MATRIX[3].xz * 3.0 + 0.5));
}

void fragment() {
	vec4 main = look_color[role];
	vec4 second = look_second[role];
	vec4 surface = look_surface[role];
	vec4 weather = look_weather[role];
	float stone = state.w;
	vec3 n = normalize(local_normal);
	vec3 up = normalize(world_normal);
	vec3 p = local * surface.z + vec3(cell * 17.0, 0.0, cell * 31.0) * step(0.0, 1.0 - float(frames));
	vec4 broad = tri(noise_tex, p, n, 0.16);
	vec4 mid = tri(noise_tex, p + 3.7, n, 0.6);
	vec4 fine = tri(noise_tex, p, n, 2.6);
	float ao = COLOR.r;
	float edge = smoothstep(0.58, 0.74, COLOR.g + (fine.r - 0.5) * 0.2);
	float vein = (1.0 - smoothstep(0.0, 0.035, abs(mid.r * 0.65 + broad.r * 0.35 - 0.5))) * smoothstep(0.35, 0.6, broad.r);
	vec3 c = mix(main.rgb, second.rgb, smoothstep(0.25, 0.78, mix(broad.r, fine.r, 0.45)) * 0.5);
	c = mix(c, second.rgb * 0.55, vein * surface.w);
	c *= role == 1 ? mix(0.72, 1.12, cell) : 1.0;
	float grime = smoothstep(0.85, 0.35, ao + (fine.r - 0.5) * 0.6) * step(main.a, 0.01);
	c = mix(c, vec3(0.012, 0.008, 0.005) + c * 0.12, grime * 0.75);
	float green = weather.z * smoothstep(0.45, 0.62, mid.r + (0.75 - ao) * 0.4);
	c = mix(c, vec3(0.010, 0.060, 0.042), green * 0.75);
	c = mix(c, main.rgb * 1.3, edge * 0.6);
	float grow = weather.x * smoothstep(0.55, 0.72, broad.r * 0.75 + mid.r * 0.25 + (1.0 - ao) * 0.12) * smoothstep(0.2, 0.7, up.y);
	c = mix(c, mix(vec3(0.012, 0.022, 0.006), vec3(0.045, 0.075, 0.015), fine.r), grow * 0.9);
	float wet = max(weather.y, state.x);
	float pool = weather.y * float(role == 1) * smoothstep(0.46, 0.30, broad.r * 0.7 + mid.r * 0.3) * smoothstep(0.90, 0.99, up.y) * (1.0 - grow);
	c = mix(c, c * 0.5, max(pool, state.x * 0.7));
	float metal = second.a * (1.0 - green) * (1.0 - grime * 0.5);
	float rough = surface.x * mix(0.75, 1.3, fine.r) + green * 0.35 + grime * 0.2;
	rough = mix(mix(rough, rough * 0.5, wet), 0.95, grow);
	rough = mix(rough, 0.16, pool);
	vec3 glow = main.rgb * main.a * mix(0.55, 1.4, fine.r);

	// What the battle does to a figure.
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 rock = mix(vec3(0.16, 0.155, 0.145), vec3(0.30, 0.29, 0.27), fine.r) * mix(0.35, 1.0, ao);
	c = mix(c, rock, stone);
	metal *= 1.0 - stone;
	rough = mix(rough, 0.85, stone);
	glow *= 1.0 - stone;
	float frost = state.y * smoothstep(0.25, 0.55, mid.r + up.y * 0.2 + state.y * 0.25);
	c = mix(c, mix(vec3(0.20, 0.48, 0.68), vec3(0.75, 0.90, 1.0), fine.r), frost * 0.85);
	metal *= 1.0 - frost;
	rough = mix(rough, 0.10, frost);
	glow += vec3(0.10, 0.42, 0.75) * frost * (0.12 + fresnel * 1.3);
	glow += vec3(0.05, 0.32, 0.80) * state.x * fresnel * 1.2;
	float ember = smoothstep(0.42, 0.62, mid.r + 0.10 * sin(TIME * 5.0 + local.y * 9.0));
	c = mix(c, c * 0.25, state.z * 0.8);
	glow += vec3(1.0, 0.22, 0.02) * state.z * (ember * 1.6 + fresnel * 0.9);
	glow += vec3(1.0, 0.16, 0.42) * charm * (0.12 + fresnel * 1.4);
	glow += vec3(1.0, 0.9, 0.7) * hit * (0.10 + fresnel * 0.9);

	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	AO = mix(1.0, ao, 0.85);
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = c * weather.w;
	vec3 slope = vec3(fine.g - 0.5, 0.0, fine.b - 0.5) + 0.5 * vec3(mid.g - 0.5, 0.0, mid.b - 0.5);
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(slope * surface.y * 1.6 * (1.0 - pool) * (1.0 - frost), 0.0)).xyz);
	RIM = role >= 26 || role == 10 ? 0.55 : 0.0;
	RIM_TINT = 0.4;
	EMISSION = glow;
#ifdef FADE
	if (ghost > 0.0) {
		// Building preview: see-through by screen-door dots, so no sorting is needed.
		if (fract(dot(floor(FRAGCOORD.xy), vec2(0.5, 0.25))) < 0.3) {
			discard;
		}
		EMISSION += vec3(0.12, 0.30, 0.40) * (0.25 + fresnel);
	} else {
		// The defeated burn away along the noise.
		float left = mid.r * 0.7 + fine.r * 0.3 - mix(0.15, 0.85, gone);
		if (left < 0.0) {
			discard;
		}
		EMISSION += vec3(1.0, 0.35, 0.08) * smoothstep(0.07, 0.0, left) * 5.0 * step(0.001, gone);
	}
#endif
}
