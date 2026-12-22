class_name Looks
extends RefCounted
## Colours and surfaces of all materials. The order of ROLES must match art/build_models.py.

const ROLES: Array[String] = ["marble", "tile", "skin", "cloth", "cloth2", "hair", "wing", "gold", "bronze", "wood", "bone", "dark", "rock", "leaf", "cypress", "grass",
	"lacquer", "black", "ice", "water", "glow", "eye", "foe_eye", "portal", "hope", "lava", "foe_cloth", "crest", "beast", "fur", "satyr", "cyclops",
	"eyeball", "siren", "siren_cloth", "siren_hair", "harpy", "feather", "horse", "ant", "hydra", "fin", "throat", "medusa", "medusa_tail", "gaze"]

## colour, second colour, roughness, bump, texture scale, then what differs from zero.
const TABLE := {
	"marble": ["b9ae9c", "7d766c", 0.45, 0.35, 1.0, {"veins": 0.5, "moss": 0.45, "wet": 0.5}],
	"tile": ["7f868c", "626a74", 0.42, 0.30, 1.0, {"veins": 0.25, "moss": 0.55, "wet": 1.0}],
	"skin": ["d9d0c0", "9a9186", 0.34, 0.10, 1.4, {"veins": 0.55, "wet": 0.4}],
	"cloth": ["e2dac9", "a59c8f", 0.38, 0.10, 1.4, {"veins": 0.45, "wet": 0.4}],
	"cloth2": ["b9b0a2", "7f776c", 0.38, 0.10, 1.4, {"veins": 0.5, "wet": 0.4}],
	"hair": ["c9bfae", "8c8376", 0.42, 0.10, 1.4, {"veins": 0.4, "wet": 0.4}],
	"wing": ["dcd6ca", "a39b90", 0.36, 0.10, 1.4, {"veins": 0.4, "wet": 0.4}],
	"gold": ["f0a83e", "b06c1c", 0.32, 0.15, 1.5, {"metal": 1.0}],
	"bronze": ["c67a3a", "7a4420", 0.32, 0.2, 2.0, {"metal": 1.0, "patina": 0.55}],
	"wood": ["5a3c28", "2c1b11", 0.75, 0.6, 2.0, {}],
	"bone": ["d9c9a4", "8a7450", 0.42, 0.3, 2.5, {}],
	"dark": ["2f2e36", "15141a", 0.4, 0.6, 1.5, {"moss": 0.3, "wet": 0.8}],
	"rock": ["5a5248", "2f2b27", 0.6, 0.8, 1.0, {"moss": 0.9, "wet": 0.7}],
	"leaf": ["66783f", "33451f", 0.55, 0.0, 1.0, {"thin": 0.5}],
	"cypress": ["2b4a30", "142819", 0.7, 0.0, 1.0, {"thin": 0.3}],
	"grass": ["5f7030", "303f18", 0.7, 0.0, 1.0, {"thin": 0.5}],
	"lacquer": ["6a0e1c", "38060b", 0.14, 0.02, 1.0, {}],
	"black": ["050406", "050406", 0.2, 0.0, 1.0, {}],
	"ice": ["8fd0ea", "3f8fb8", 0.08, 0.15, 1.5, {"glow": 0.22}],
	"water": ["1d6f98", "0c3a5a", 0.06, 0.4, 1.5, {"glow": 0.35}],
	"glow": ["ffc864", "ff9a3a", 0.5, 0.0, 2.0, {"glow": 2.6}],
	"eye": ["ffc864", "ff9a3a", 0.5, 0.0, 2.0, {"glow": 3.5}],
	"foe_eye": ["ff3a12", "ff3a12", 0.5, 0.0, 2.0, {"glow": 2.6}],
	"portal": ["8f3dff", "5a1fd0", 0.5, 0.0, 2.0, {"glow": 3.5}],
	"hope": ["ffb648", "ff9a28", 0.5, 0.0, 2.0, {"glow": 3.5}],
	"lava": ["ff4a0c", "c42a04", 0.5, 0.0, 2.0, {"glow": 2.6}],
	"foe_cloth": ["4c1216", "22080b", 0.85, 0.3, 3.0, {}],
	"crest": ["8c1a16", "440c0a", 0.7, 0.5, 3.0, {}],
	"beast": ["5a3630", "281612", 0.45, 0.5, 3.0, {"wet": 0.3}],
	"fur": ["3a2318", "1a0f0a", 0.6, 0.3, 3.0, {}],
	"satyr": ["98694a", "5c3c28", 0.5, 0.25, 3.0, {}],
	"cyclops": ["7c8468", "474e3a", 0.5, 0.6, 2.5, {}],
	"eyeball": ["efe6cf", "d9b98a", 0.12, 0.0, 2.0, {}],
	"siren": ["8fd0c0", "4f9a90", 0.3, 0.15, 3.0, {"wet": 0.5}],
	"siren_cloth": ["1f7f86", "0f4450", 0.35, 0.2, 3.0, {"wet": 0.6}],
	"siren_hair": ["96405f", "531f38", 0.4, 0.3, 3.0, {}],
	"harpy": ["c79a86", "8a5f58", 0.5, 0.2, 3.0, {}],
	"feather": ["574870", "28203c", 0.5, 0.3, 3.0, {"thin": 0.2}],
	"horse": ["6e4128", "3a2014", 0.4, 0.3, 2.5, {"wet": 0.2}],
	"ant": ["5e221c", "2a0c0a", 0.24, 0.3, 3.0, {}],
	"hydra": ["3c6450", "152e2a", 0.30, 0.9, 5.0, {"wet": 0.5}],
	"fin": ["8a5030", "3e1f14", 0.45, 0.3, 3.0, {"thin": 0.4}],
	"throat": ["80201c", "440c0c", 0.3, 0.2, 3.0, {"glow": 0.25}],
	"medusa": ["a3c08e", "64845a", 0.4, 0.2, 3.0, {}],
	"medusa_tail": ["4a6b3c", "1b3320", 0.28, 0.9, 5.0, {"wet": 0.5}],
	"gaze": ["b8ff3a", "9ae01a", 0.5, 0.0, 2.0, {"glow": 2.6}],
}
const SOLID: Shader = preload("res://shaders/figure.gdshader")
const FADE: Shader = preload("res://shaders/figure_fade.gdshader")

static var noise: Texture2D
static var _made: Dictionary[String, ShaderMaterial] = {}


## Smooth noise in red, its slope in green and blue. Used by every shader.
static func noise_texture() -> Texture2D:
	if noise == null:
		var source := FastNoiseLite.new()
		source.frequency = 0.012
		source.fractal_octaves = 5
		var gray := source.get_seamless_image(512, 512)
		var data := gray.get_data()
		var out := PackedByteArray()
		out.resize(512 * 512 * 4)
		for y in 512:
			for x in 512:
				var i := y * 512 + x
				var v := data[i]
				out[i * 4] = v
				out[i * 4 + 1] = clampi(128 + (data[y * 512 + (x + 2) % 512] - v) * 6, 0, 255)
				out[i * 4 + 2] = clampi(128 + (data[(y + 2) % 512 * 512 + x] - v) * 6, 0, 255)
				out[i * 4 + 3] = 255
		var image := Image.create_from_data(512, 512, false, Image.FORMAT_RGBA8, out)
		image.generate_mipmaps()
		noise = ImageTexture.create_from_image(image)
	return noise


static func _rgb(color: Color, w: float) -> Vector4:
	var c := color.srgb_to_linear()
	return Vector4(c.r, c.g, c.b, w)


## changes: role -> replacement row of TABLE, or only a colour.
static func material(mesh: Mesh, key := "", changes := {}, sway := 0.0, fade := false, ghost := false) -> ShaderMaterial:
	var moving := mesh.has_meta("moves")
	var id := "%s/%s/%s/%s/%s" % [key, mesh.resource_path if moving else "", sway, fade, ghost]
	if _made.has(id):
		return _made[id]
	var rows := [PackedVector4Array(), PackedVector4Array(), PackedVector4Array(), PackedVector4Array()]
	for role in ROLES:
		var row: Array = TABLE[role]
		var change: Variant = changes.get(role)
		var color := Color(row[0])
		var second := Color(row[1])
		if change is Color:
			color = change
			second = color.darkened(0.45)
		elif change is String:
			row = TABLE[change]
			color = Color(row[0])
			second = Color(row[1])
		var more: Dictionary = row[5]
		rows[0].append(_rgb(color, more.get("glow", 0.0)))
		rows[1].append(_rgb(second, more.get("metal", 0.0)))
		rows[2].append(Vector4(row[2], row[3], row[4], more.get("veins", 0.0)))
		rows[3].append(Vector4(more.get("moss", 0.0), more.get("wet", 0.0), more.get("patina", 0.0), more.get("thin", 0.0)))
	for k in rows:
		k.resize(48)
	var m := ShaderMaterial.new()
	m.shader = FADE if fade else SOLID
	m.set_shader_parameter("noise_tex", noise_texture())
	m.set_shader_parameter("look_color", rows[0])
	m.set_shader_parameter("look_second", rows[1])
	m.set_shader_parameter("look_surface", rows[2])
	m.set_shader_parameter("look_weather", rows[3])
	m.set_shader_parameter("sway", sway)
	if ghost:
		m.set_shader_parameter("ghost", 1.0)
	if moving:
		m.set_shader_parameter("moves", mesh.get_meta("moves"))
		m.set_shader_parameter("turns", mesh.get_meta("turns"))
		m.set_shader_parameter("frames", mesh.get_meta("frames"))
		m.set_shader_parameter("rows", mesh.get_meta("rows"))
	_made[id] = m
	return m
