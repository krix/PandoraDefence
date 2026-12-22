class_name UiStyle
extends RefCounted
## Look of the interface: fonts, plates and the relief of large letters.

const STYLES := {
	"marble": {
		"title": "title-stone", "body": "quattrocento-400", "bold": "quattrocento-700", "carved": true,
		"gold": Color("8a2a1a"), "free": Color("f2e6cc"), "shadow": Color(1, 0.98, 0.92, 0.65), "shadow_at": Vector2(0, 1),
		"line": Color("7c4f22"), "bar": Color("6b4bb8"), "bar_back": Color("6d6155"),
	},
	"bronze": {
		"title": "title-bronze", "digits": "title-stone", "body": "philosopher-400", "bold": "philosopher-700", "carved": false,
		"gold": Color("f0b954"), "free": Color("f6c766"), "shadow": Color(0, 0, 0, 0.85), "shadow_at": Vector2(1, 2),
		"line": Color("d19a48"), "bar": Color("8d6bff"), "bar_back": Color("0f0a07"), "bands": 1.0, "fill_start": "bronze_warm", "initials": true,
	},
	"storm": {
		"title": "title-storm", "digits": "title-storm-digits", "body": "gfs-neohellenic-400", "bold": "gfs-neohellenic-700", "carved": false,
		"gold": Color("ffd98a"), "free": Color("eaf7ff"), "shadow": Color(0.2, 0.55, 1.0, 0.35), "shadow_at": Vector2(0, 0),
		"line": Color("6cc8ff"), "bar": Color("5aa8ff"), "bar_back": Color("060a14"), "frame_start": "storm_gold", "halo": Color(0.25, 0.62, 1.0, 0.85),
	},
}

static var style_name := ""
static var style: Dictionary
static var title: Font
static var body: Font
static var bold: Font
static var _materials: Dictionary[String, ShaderMaterial] = {}


static func use(which: String) -> void:
	style_name = which
	style = STYLES[which]
	var spare: Array[Font] = [load("res://assets/fonts/alegreya-sans-greek-700.woff2"), load("res://assets/fonts/alegreya-sans-700.woff2")]
	title = _font(style.title, spare if not style.has("digits") else [load("res://assets/fonts/%s.woff2" % style.digits)] + spare)
	body = _font(style.body, spare)
	bold = _font(style.bold, spare)
	_materials.clear()


static func _font(file: String, spare: Array) -> Font:
	var font: FontFile = load("res://assets/fonts/%s.woff2" % file)
	font.fallbacks.assign(spare)
	return font


## Relief for letters of this size. "free" letters stand in front of the scene and not on a plate.
static func letters(size: int, free := false) -> ShaderMaterial:
	var key := "%d%s" % [size, free]
	if not _materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/letters.gdshader")
		m.set_shader_parameter("relief", -1.0 if style.carved and not free else 1.0)
		m.set_shader_parameter("line_height", title.get_height(size) + 3.0)
		m.set_shader_parameter("bands", style.get("bands", 0.0))
		m.set_shader_parameter("halo", style.get("halo", Color(0, 0, 0, 0)))
		_materials[key] = m
	return _materials[key]


## Fits a colour to the plate: bright on dark metal, like old paint on marble.
static func ink(color: Color) -> Color:
	if not style.carved:
		return color
	if color.s < 0.18:
		return Color("2a1f15") if color.v > 0.8 else Color("62513b")
	# Dark yellow would look green.
	var hue := 0.09 if color.h > 0.09 and color.h < 0.17 else color.h
	return Color.from_hsv(hue, minf(1.0, color.s * 1.2 + 0.25), color.v * 0.45, color.a)


## Titles in the spelling that suits the font: large swinging initials only at the start of a word.
static func heading(content: String) -> String:
	return content.to_lower().capitalize() if style.has("initials") and content == content.to_upper() else content


## Plate of a "panel", "button", "start" button or tower "card".
static func plate(kind: String, margin := 14, tint := Color.WHITE) -> StyleBox:
	var box := Slab.new()
	if kind == "card":
		box.frame = _picture(style_name + "_card")
	else:
		box.fill = _picture(style.get("fill_" + kind, style_name + "_fill"))
		box.frame = _picture(style.get("frame_" + kind, style_name + ("_edge" if kind == "button" else "_frame")))
	box.tint = tint
	box.set_content_margin_all(margin)
	return box


static func _picture(file: String) -> Texture2D:
	return load("res://assets/ui/%s.png" % file)


## Stone or metal with a frame around it. The pictures have twice the size of
## the interface to stay sharp in 4K.
class Slab:
	extends StyleBox
	const CORNER := 32.0
	var fill: Texture2D
	var frame: Texture2D
	var tint := Color.WHITE

	func _draw(item: RID, rect: Rect2) -> void:
		var size := frame.get_size()
		if fill == null:
			frame.draw_rect(item, rect, false, tint)
			return
		# Every plate is cut from another place of the same block.
		var inner := rect.grow(-11 if frame.resource_path.contains("storm") else -7)
		var from := Vector2(int(rect.size.x * 7.3) % 400, int(rect.size.y * 5.7) % 300)
		var block := fill.get_size()
		var y := 0.0
		while y < inner.size.y:
			var v := fmod(from.y + y * 2.0, block.y)
			var h := minf(inner.size.y - y, (block.y - v) / 2.0)
			var x := 0.0
			while x < inner.size.x:
				var u := fmod(from.x + x * 2.0, block.x)
				var w := minf(inner.size.x - x, (block.x - u) / 2.0)
				fill.draw_rect_region(item, Rect2(inner.position + Vector2(x, y), Vector2(w, h)), Rect2(u, v, w * 2.0, h * 2.0), tint)
				x += w
			y += h
		var corner := minf(CORNER, minf(rect.size.x, rect.size.y) / 2.0)
		var xs := [0.0, corner, rect.size.x - corner, rect.size.x]
		var ys := [0.0, corner, rect.size.y - corner, rect.size.y]
		var us := [0.0, corner * 2.0, size.x - corner * 2.0, size.x]
		var vs := [0.0, corner * 2.0, size.y - corner * 2.0, size.y]
		for i in 3:
			for j in 3:
				var to := Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j])
				if to.has_area() and (i != 1 or j != 1):
					to.position += rect.position
					frame.draw_rect_region(item, to, Rect2(us[i], vs[j], us[i + 1] - us[i], vs[j + 1] - vs[j]), tint)
