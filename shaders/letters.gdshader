shader_type canvas_item;
// Gives large letters depth. Needs a font with a distance field and an outline
// in pure black: that pass draws what lies behind the letters (shadow, glow, lit edge).

uniform float relief = 1.0; // above 0 raised, below 0 carved
uniform float line_height = 40.0;
uniform float shine = 0.6;
uniform vec3 shine_color : source_color = vec3(1.0, 0.95, 0.8);
uniform vec4 halo : source_color = vec4(0.0); // glow around the letters
uniform float shadow = 0.8;
uniform float bands = 0.0; // how strongly the sky mirrors in the metal

varying flat vec4 ink;
varying float row;

float field(sampler2D atlas, vec2 uv) {
	vec3 m = texture(atlas, uv).rgb;
	return max(min(m.r, m.g), min(max(m.r, m.g), m.b)) - 0.5;
}

void vertex() {
	ink = COLOR;
	row = VERTEX.y / line_height;
}

void fragment() {
	float d = field(TEXTURE, UV);
	float soft = max(fwidth(d), 0.001) * 0.7;
	vec2 texel = TEXTURE_PIXEL_SIZE;
	if (max(ink.r, max(ink.g, ink.b)) < 0.02) {
		// Further out the shifted lookup would hit the next letter in the atlas.
		float near = smoothstep(-0.47, -0.4, d);
		if (relief < 0.0) {
			// The lower right edge of a carved letter catches the light.
			float lip = smoothstep(-soft, soft, field(TEXTURE, UV - texel * vec2(1.3, 1.9)));
			COLOR = vec4(1.0, 0.97, 0.9, lip * 0.75 * ink.a * near);
		} else {
			float drop = smoothstep(-0.16, 0.06, field(TEXTURE, UV - texel * vec2(1.6, 2.6)));
			float rim = smoothstep(-0.1 - soft, -0.1 + soft, d);
			vec4 under = vec4(vec3(0.03, 0.02, 0.02), max(drop * shadow, rim * shadow));
			float glow = pow(clamp(1.0 + d * 2.1, 0.0, 1.0), 2.2) * halo.a;
			float a = max(under.a, glow);
			COLOR = vec4(mix(under.rgb, halo.rgb, glow / max(a, 0.001)), a * ink.a * near);
		}
	} else {
		vec2 e = texel * 1.2;
		vec2 slope = vec2(field(TEXTURE, UV + vec2(e.x, 0.0)) - field(TEXTURE, UV - vec2(e.x, 0.0)),
			field(TEXTURE, UV + vec2(0.0, e.y)) - field(TEXTURE, UV - vec2(0.0, e.y)));
		vec3 n = normalize(vec3(-slope * 9.0 * relief, 1.0));
		float light = dot(n, normalize(vec3(-0.45, -0.7, 0.6)));
		vec3 c = ink.rgb;
		float y = fract(row);
		if (relief < 0.0) {
			// Paint lies in the groove, the upper left wall throws a shadow.
			float wall = 1.0 - smoothstep(0.0, 0.17, field(TEXTURE, UV - texel * vec2(1.6, 2.4)));
			c *= 0.72 + 0.62 * light;
			c *= 1.0 - 0.45 * wall;
		} else {
			// Bright sky above, dark horizon through the middle, warm ground below.
			float horizon = smoothstep(0.30, 0.56, y) * (1.0 - smoothstep(0.56, 0.60, y));
			c *= mix(1.0, 1.16 - 0.55 * horizon - 0.22 * smoothstep(0.6, 0.95, y), bands);
			c *= 0.5 + 0.78 * light;
			c += shine_color * shine * pow(max(dot(n, normalize(vec3(-0.25, -0.42, 0.87))), 0.0), 26.0) * smoothstep(0.03, 0.3, length(n.xy));
		}
		COLOR = vec4(c, smoothstep(-soft, soft, d) * ink.a);
	}
}
