class_name UiStyle
extends RefCounted
## Look of the interface: marble plates in bronze frames with carved, painted letters.

const TEXT := Color("2a1f15")
const MUTED := Color("54442f")
const TITLE := Color("8a2a1a")
const BRONZE := Color("7c4f22")
## Letters in front of the scene are not carved but stand out in pale stone.
const FREE_TITLE := Color("f2e6cc")
const FREE_MUTED := Color("d3c9b4")
## Lit lower edge of small letters, which are too thin for the shader.
const LIT_EDGE := Color(1, 0.98, 0.92, 0.65)

static var title: FontFile = preload("res://assets/fonts/title-stone.woff2")
static var body: FontFile = preload("res://assets/fonts/quattrocento-400.woff2")
static var bold: FontFile = preload("res://assets/fonts/quattrocento-700.woff2")
static var greek: FontFile = preload("res://assets/fonts/alegreya-sans-greek-700.woff2")
static var _materials: Dictionary[bool, ShaderMaterial] = {}


## Relief for large letters, carved into a plate or free in front of the scene.
static func letters(free := false) -> ShaderMaterial:
	if not _materials.has(free):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/letters.gdshader")
		m.set_shader_parameter("relief", 1.0 if free else -1.0)
		_materials[free] = m
	return _materials[free]


## Turns the bright colours of gods and hints into old paint that is readable on marble.
static func paint(color: Color) -> Color:
	if color.s < 0.18:
		return TEXT if color.v > 0.8 else MUTED
	# Dark yellow would look green.
	var hue := 0.09 if color.h > 0.09 and color.h < 0.17 else color.h
	return Color.from_hsv(hue, minf(1.0, color.s * 1.2 + 0.25), color.v * 0.42, color.a)


static func panel(margin := 20, light := 1.0) -> Slab:
	return _slab("frame", margin, light)


static func button(margin := 14, light := 1.0) -> Slab:
	return _slab("edge", margin, light)


static func card(light := 1.0) -> Slab:
	var s := _slab("card", 8, light)
	s.fill = null
	return s


static func _slab(frame: String, margin: int, light: float) -> Slab:
	var s := Slab.new()
	s.fill = load("res://assets/ui/fill.png")
	s.frame = load("res://assets/ui/%s.png" % frame)
	s.tint = Color(light, light, light)
	s.set_content_margin_all(margin)
	return s


## Stone with a frame around it. The pictures have twice the size of the
## interface to stay sharp in 4K. Without a fill the frame picture is the whole plate.
class Slab:
	extends StyleBox
	const CORNER := 32.0
	var fill: Texture2D
	var frame: Texture2D
	var tint := Color.WHITE

	func _draw(item: RID, rect: Rect2) -> void:
		if fill == null:
			frame.draw_rect(item, rect, false, tint)
			return
		_draw_fill(item, rect.grow(-7))
		var size := frame.get_size()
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

	## Repeats the stone without seams. Plates of different size show different places of the block.
	func _draw_fill(item: RID, rect: Rect2) -> void:
		var block := fill.get_size()
		var from := Vector2(int(rect.size.x * 7.3) % 400, int(rect.size.y * 5.7) % 300)
		var y := 0.0
		while y < rect.size.y:
			var v := fmod(from.y + y * 2.0, block.y)
			var h := minf(rect.size.y - y, (block.y - v) / 2.0)
			var x := 0.0
			while x < rect.size.x:
				var u := fmod(from.x + x * 2.0, block.x)
				var w := minf(rect.size.x - x, (block.x - u) / 2.0)
				fill.draw_rect_region(item, Rect2(rect.position + Vector2(x, y), Vector2(w, h)), Rect2(u, v, w * 2.0, h * 2.0), tint)
				x += w
			y += h
