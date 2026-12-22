shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform vec3 color : source_color = vec3(0.0);
uniform float width = 0.02;

void vertex() {
	VERTEX += NORMAL * width / length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	ALBEDO = color;
}
