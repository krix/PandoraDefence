shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Flat circle for ranges, shockwaves and burning ground.
uniform vec4 color : source_color = vec4(1.0);
uniform float fill = 0.08;
uniform float width = 0.04;
uniform float strength = 1.0;
uniform float flames = 0.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float ring = smoothstep(1.0 - width * 2.0, 1.0 - width, r) * smoothstep(1.0, 1.0 - width * 0.5, r);
	float inner = step(r, 1.0) * fill * (0.4 + r);
	float n = texture(noise_tex, UV * 0.6 + vec2(0.0, TIME * 0.12)).r * texture(noise_tex, UV * 1.1 - vec2(TIME * 0.09, 0.0)).r;
	float fire = smoothstep(0.14, 0.46, n) * smoothstep(1.0, 0.55, r);
	vec3 heat = vec3(2.6, 1.05, 0.20) * vec3(fire, fire * fire, fire * fire * fire);
	ALBEDO = mix(color.rgb * (ring + inner) * color.a, heat, flames) * strength;
}
