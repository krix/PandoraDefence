shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled;
uniform vec4 color : source_color = vec4(0.55, 0.2, 1.0, 1.0);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float swirl = sin(a * 3.0 + r * 9.0 - TIME * 3.0) * 0.5 + 0.5;
	float swirl2 = sin(a * 5.0 - r * 14.0 - TIME * 2.0) * 0.5 + 0.5;
	float mask = smoothstep(1.0, 0.7, r);
	ALBEDO = color.rgb * (0.25 + swirl * 0.8 + swirl2 * 0.35) * mask * 1.5 + vec3(1.0, 0.7, 1.0) * smoothstep(0.35, 0.0, r) * 0.6;
}
