class_name GameUi
extends CanvasLayer
## Complete interface, built in code. Reads the simulation every frame and
## sends the player's choices to the game node.

const GOLD := Color("d9b36a")
const INK := Color(0.035, 0.05, 0.1, 0.9)
const TEXT := Color("e9e4d6")
const MUTED := Color("a9a698")

## First letters of the gods' Greek names.
const LETTERS := {"Zeus": "Ζ", "Poseidon": "Π", "Boreas": "Β", "Hephaistos": "Η", "Artemis": "Α", "Athene": "Θ", "Dädalus": "Δ",
	"Ariadne": "Ν", "Hermes": "Ε", "Hestia": "Σ", "Hades": "Ω", "Hekate": "Κ", "Ares": "Ρ", "Nike": "Ν", "Aphrodite": "Φ"}

var game: Node3D

var _root := Control.new()
var _hud := Control.new()
var _hope: Label
var _gold: Label
var _wave: Label
var _wave_info: Label
var _favor_bar: ProgressBar
var _favor_text: Label
var _start: Button
var _speed: Button
var _pause: Button
var _cards: Dictionary[String, Button] = {}
var _card_costs: Dictionary[String, Label] = {}
var _spells: Dictionary[String, Button] = {}
var _info: PanelContainer
var _info_text: RichTextLabel
var _hovered_card := ""
var _hint: Label
var _next_list: VBoxContainer
var _medals: HFlowContainer
var _met_foes: Dictionary[String, bool] = {}
var _selection: PanelContainer
var _selection_box: VBoxContainer
var _damage_label: Label
var _upgrades: Array[Dictionary] = []
var _boss_panel: PanelContainer
var _boss_name: Label
var _boss_bar: ProgressBar
var _boon_row: HBoxContainer
var _toasts: VBoxContainer
var _banner: VBoxContainer
var _vignette: ShaderMaterial
var _modal: Control
var _modal_closable := false
## Tower card under the finger, "" if none.
var carried := ""
## Areas where a touch is meant for the interface and not for the board.
var _blocks: Array[Control] = []
var _bar: PanelContainer
var _magic: PanelContainer
var _top_right: HBoxContainer
var _cancel: Button
var _card_keys: Array[Label] = []
var _volumes := {"Music": 0.8, "Effects": 0.9}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.theme = _make_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_full(_root)
	var shade := ColorRect.new()
	_vignette = ShaderMaterial.new()
	_vignette.shader = load("res://shaders/vignette.gdshader")
	shade.material = _vignette
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	_full(shade)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hud)
	_full(_hud)
	_build_top()
	_build_bottom()
	_build_side()
	_build_messages()
	_blocks = [_hope.get_parent().get_parent().get_parent(), _wave.get_parent().get_parent(), _top_right, _bar, _magic, _start, _cancel, _selection]


## Moves everything within reach of the thumbs and drops the hints about keys.
## The start button and the spells share the lower right corner, as they never matter at the same time.
func use_touch() -> void:
	_pin(_bar, Vector2(0, 1), Vector2(20, -18))
	_pin(_magic, Vector2(1, 1), Vector2(-20, -18))
	_pin(_info, Vector2(0, 1), Vector2(20, -200))
	_start.custom_minimum_size = Vector2(320, 120)
	for b: Button in _top_right.get_children():
		b.custom_minimum_size.y = 64
	for key in _card_keys:
		key.hide()
	for b: Button in _spells.values():
		b.custom_minimum_size = Vector2(124, 100)
	_root.theme.set_font_size("font_size", "PopupMenu", 26)
	_root.theme.set_constant("v_separation", "PopupMenu", 22)
	_root.theme.set_constant("h_separation", "PopupMenu", 14)
	if game.in_menu and _modal != null and not _modal_closable:
		show_title()


# --- Building blocks ---------------------------------------------------------

func _make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = UiStyle.body
	theme.default_font_size = 22
	theme.set_color("font_shadow_color", "Label", UiStyle.LIT_EDGE)
	theme.set_constant("shadow_offset_x", "Label", 0)
	theme.set_constant("shadow_offset_y", "Label", 1)
	theme.set_stylebox("panel", "PanelContainer", UiStyle.panel())
	theme.set_stylebox("normal", "Button", UiStyle.button())
	theme.set_stylebox("hover", "Button", UiStyle.button(14, 1.2))
	theme.set_stylebox("pressed", "Button", UiStyle.button(14, 0.85))
	theme.set_stylebox("disabled", "Button", UiStyle.button(14, 0.84))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	# The caption of a Plate is a label of its own.
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		theme.set_color(state, "Button", Color.TRANSPARENT)
		theme.set_color(state, "OptionButton", UiStyle.TEXT)
	theme.set_font("font", "Button", UiStyle.bold)
	theme.set_constant("modulate_arrow", "OptionButton", 1)
	theme.set_constant("arrow_margin", "OptionButton", 14)
	theme.set_stylebox("panel", "PopupMenu", UiStyle.panel())
	theme.set_stylebox("hover", "PopupMenu", _box(Color(UiStyle.BRONZE, 0.3), UiStyle.BRONZE, 1, 0))
	theme.set_color("font_color", "PopupMenu", UiStyle.TEXT)
	theme.set_color("font_hover_color", "PopupMenu", UiStyle.TITLE)
	theme.set_stylebox("panel", "TooltipPanel", UiStyle.button())
	theme.set_color("font_color", "TooltipLabel", UiStyle.TEXT)
	theme.set_stylebox("slider", "HSlider", _box(Color("2c241b"), UiStyle.BRONZE, 1, 5))
	theme.set_stylebox("grabber_area", "HSlider", _box(Color("d9b36a"), UiStyle.BRONZE, 1, 5))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _box(Color("f0cd86"), UiStyle.BRONZE, 1, 5))
	theme.set_stylebox("background", "ProgressBar", _box(Color("6d6155"), UiStyle.BRONZE.darkened(0.3), 1, 0))
	theme.set_stylebox("fill", "ProgressBar", _box(Color("6b4bb8"), Color("b19be0"), 1, 0))
	theme.set_font("normal_font", "RichTextLabel", UiStyle.body)
	theme.set_font("bold_font", "RichTextLabel", UiStyle.bold)
	theme.set_font_size("normal_font_size", "RichTextLabel", 22)
	theme.set_font_size("bold_font_size", "RichTextLabel", 22)
	theme.set_color("default_color", "RichTextLabel", UiStyle.TEXT)
	theme.set_color("font_shadow_color", "RichTextLabel", UiStyle.LIT_EDGE)
	theme.set_constant("shadow_offset_x", "RichTextLabel", 0)
	theme.set_constant("shadow_offset_y", "RichTextLabel", 1)
	return theme


func _box(fill: Color, border: Color, width := 1, margin := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(6)
	s.set_content_margin_all(margin)
	return s


func _meander(parent: Control, color := UiStyle.BRONZE) -> void:
	var m := Meander.new()
	m.color = color
	m.custom_minimum_size.y = 12
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(m)


func _full(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Pins a control to a corner or edge; it grows away from that edge.
func _pin(c: Control, anchor: Vector2, offset: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_right = offset.x
	c.offset_top = offset.y
	c.offset_bottom = offset.y
	c.grow_horizontal = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][roundi(anchor.x * 2)]
	c.grow_vertical = [Control.GROW_DIRECTION_END, Control.GROW_DIRECTION_BOTH, Control.GROW_DIRECTION_BEGIN][roundi(anchor.y * 2)]


## "free" text stands in front of the scene and not on a plate.
func _label(content: String, size := 22, color := TEXT, font: Font = null, free := false) -> Label:
	var l := Label.new()
	l.text = content
	l.add_theme_font_size_override("font_size", size)
	_tint(l, color, free)
	if font != null:
		l.add_theme_font_override("font", font)
	if font == UiStyle.title:
		_raise(l, free)
	elif free:
		l.add_theme_font_override("font", UiStyle.bold)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _tint(l: Label, color: Color, free := false) -> void:
	if color == GOLD:
		color = UiStyle.FREE_TITLE if free else UiStyle.TITLE
	elif not free:
		color = UiStyle.paint(color)
	elif color == MUTED:
		color = UiStyle.FREE_MUTED
	l.add_theme_color_override("font_color", color)


## Gives large letters their relief. The outline is drawn by the shader.
func _raise(l: Label, free := false) -> void:
	l.material = UiStyle.letters(free)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 1)
	l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)


func _paragraph(content: String, width: float, size := 21, color := TEXT) -> Label:
	var l := _label(content, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


func _button(content: String, action: Callable, size := 24, min_size := Vector2.ZERO) -> Plate:
	var b := Plate.new()
	b.caption = _label("", size, TEXT, UiStyle.bold)
	b.add_child(b.caption)
	_full(b.caption)
	b.text = content
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = min_size
	b.pressed.connect(func() -> void:
		game.sfx.play("click")
		action.call())
	return b


func _vbox(gap := 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


func _hbox(gap := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


func _tween() -> Tween:
	return create_tween().set_ignore_time_scale(true)


# --- HUD ---------------------------------------------------------------------

func _build_top() -> void:
	var left := PanelContainer.new()
	_hud.add_child(left)
	_pin(left, Vector2(0, 0), Vector2(20, 20))
	var row := _hbox(26)
	left.add_child(row)
	for entry: Array in [["HOFFNUNG", Color("ffb98a")], ["GOLD", Color("ffd34d")]]:
		var v := _vbox(-4)
		v.custom_minimum_size.x = 110
		v.add_child(_label(entry[0], 16, MUTED, UiStyle.bold))
		var value := _label("0", 38, entry[1], UiStyle.title)
		v.add_child(value)
		row.add_child(v)
		if entry[0] == "GOLD":
			_gold = value
		else:
			_hope = value

	var middle := PanelContainer.new()
	_hud.add_child(middle)
	_pin(middle, Vector2(0.5, 0), Vector2(0, 20))
	var v := _vbox(-2)
	v.custom_minimum_size.x = 300
	middle.add_child(v)
	_wave = _label("", 30, GOLD, UiStyle.title)
	_wave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_wave)
	_wave_info = _label("", 19, MUTED)
	_wave_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_wave_info)
	_next_list = _vbox(2)
	v.add_child(_next_list)

	_boss_panel = PanelContainer.new()
	_hud.add_child(_boss_panel)
	_pin(_boss_panel, Vector2(0.5, 0), Vector2(0, 122))
	var boss := _vbox(4)
	_boss_panel.add_child(boss)
	_boss_name = _label("", 22, Color("ff9a7a"), UiStyle.title)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss.add_child(_boss_name)
	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.custom_minimum_size = Vector2(620, 16)
	_boss_bar.max_value = 1.0
	_boss_bar.step = 0.0
	_boss_bar.add_theme_stylebox_override("fill", _box(Color("c0392b"), Color("ff8a6a"), 1, 0))
	boss.add_child(_boss_bar)

	var right := _hbox(8)
	_top_right = right
	_hud.add_child(right)
	_pin(right, Vector2(1, 0), Vector2(-20, 20))
	_pause = _button("Pause", func() -> void: game.toggle_pause(), 22, Vector2(110, 52))
	_speed = _button("1x", func() -> void: game.cycle_speed(), 22, Vector2(70, 52))
	_speed.tooltip_text = "Tempo (Tab)"
	right.add_child(_pause)
	right.add_child(_speed)
	right.add_child(_button("Hilfe", show_help, 22, Vector2(90, 52)))
	right.add_child(_button("Menü", toggle_menu, 22, Vector2(90, 52)))


func _build_bottom() -> void:
	var bar := PanelContainer.new()
	_bar = bar
	_hud.add_child(bar)
	_pin(bar, Vector2(0.5, 1), Vector2(0, -18))
	var row := _hbox(8)
	bar.add_child(row)
	for i in Defs.TOWER_ORDER.size():
		row.add_child(_build_card(Defs.TOWER_ORDER[i], i + 1))

	_info = PanelContainer.new()
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_info)
	_pin(_info, Vector2(0.5, 1), Vector2(0, -196))
	_info_text = RichTextLabel.new()
	_info_text.bbcode_enabled = true
	_info_text.fit_content = true
	_info_text.scroll_active = false
	_info_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_text.custom_minimum_size.x = 640
	_info.add_child(_info_text)

	_hint = _label("", 26, Color("9fe8ff"), UiStyle.bold, true)
	_hint.add_theme_constant_override("outline_size", 8)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_root.add_child(_hint)

	# Favor and spells.
	var magic := PanelContainer.new()
	_magic = magic
	_hud.add_child(magic)
	_pin(magic, Vector2(0, 1), Vector2(20, -18))
	var v := _vbox(8)
	magic.add_child(v)
	var head := _hbox()
	v.add_child(head)
	head.add_child(_label("GUNST DER GÖTTER", 16, MUTED, UiStyle.bold))
	_favor_text = _label("", 18, Color("c3a8ff"), UiStyle.bold)
	_favor_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_favor_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_favor_text)
	_favor_bar = ProgressBar.new()
	_favor_bar.show_percentage = false
	_favor_bar.custom_minimum_size.y = 12
	v.add_child(_favor_bar)
	var spells := _hbox(8)
	v.add_child(spells)
	for id in Defs.SPELL_ORDER:
		var s: Dictionary = Defs.SPELLS[id]
		var b := _button("", func() -> void: game.pick_spell(id), 18, Vector2(122, 72))
		_tint(b.caption, s.color)
		b.mouse_entered.connect(func() -> void: _hovered_card = "spell:" + id)
		b.mouse_exited.connect(func() -> void: _hovered_card = "")
		_spells[id] = b
		spells.add_child(b)

	_start = _button("Welle starten", func() -> void: game.start_wave(), 30, Vector2(310, 92))
	_engrave(_start, 30)
	_start.add_theme_stylebox_override("normal", UiStyle.panel())
	_start.add_theme_stylebox_override("hover", UiStyle.panel(20, 1.2))
	_hud.add_child(_start)
	_pin(_start, Vector2(1, 1), Vector2(-20, -18))

	_cancel = _button("Abbrechen", func() -> void: game.cancel(), 24, Vector2(200, 64))
	_hud.add_child(_cancel)
	_pin(_cancel, Vector2(1, 1), Vector2(-20, -212))
	_cancel.hide()


func _build_card(type: String, key: int) -> Button:
	var def: Dictionary = Defs.TOWERS[type]
	var b := _button("", func() -> void: game.pick_build(type), 18, Vector2(108, 140))
	for state: Array in [["normal", 1.0], ["hover", 1.2], ["pressed", 0.8], ["disabled", 0.6]]:
		b.add_theme_stylebox_override(state[0], UiStyle.card(state[1]))
	b.mouse_entered.connect(func() -> void: _hovered_card = type)
	b.mouse_exited.connect(func() -> void: _hovered_card = "")
	b.button_down.connect(func() -> void: carried = type if game.touch else "")
	var icon := TextureRect.new()
	icon.texture = _render_icon(type)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	icon.position = Vector2(12, 10)
	icon.size = Vector2(84, 80)
	var title := _label(def.name, 17, TEXT, UiStyle.bold)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(title)
	title.position = Vector2(0, 91)
	title.size.x = 108
	var cost := _label("", 20, Color("ffd34d"), UiStyle.bold)
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(cost)
	cost.position = Vector2(0, 109)
	cost.size.x = 108
	_card_costs[type] = cost
	var number := _label(str(key), 15, Color("d8cfba"), UiStyle.bold, true)
	b.add_child(number)
	number.position = Vector2(17, 72)
	_card_keys.append(number)
	_cards[type] = b
	return b


## Renders the real tower model once as its icon.
func _render_icon(type: String) -> Texture2D:
	var view := SubViewport.new()
	view.size = Vector2i(200, 200)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(view)
	view.add_child(Models.tower(type, 1))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 1.9
	view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.sky = Models.sky()
	env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("9fb0d8")
	env.environment.ambient_light_energy = 0.7
	view.add_child(env)
	var cam := Camera3D.new()
	cam.fov = 32
	view.add_child(cam)
	cam.look_at_from_position(Vector3(0.9, 1.9, 2.75), Vector3(0, 0.80, 0))
	return view.get_texture()


func _build_side() -> void:
	_medals = HFlowContainer.new()
	_medals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_medals.custom_minimum_size.x = 280
	_hud.add_child(_medals)
	_pin(_medals, Vector2(0, 0), Vector2(20, 126))

	_selection = PanelContainer.new()
	_hud.add_child(_selection)
	_pin(_selection, Vector2(1, 0), Vector2(-20, 92))
	_selection_box = _vbox(8)
	_selection_box.custom_minimum_size.x = 330
	_selection.add_child(_selection_box)
	_selection.hide()


func _build_messages() -> void:
	_toasts = _vbox(6)
	_root.add_child(_toasts)
	_pin(_toasts, Vector2(0.5, 1), Vector2(0, -215))
	_banner = _vbox(0)
	_root.add_child(_banner)
	_pin(_banner, Vector2(0.5, 0.5), Vector2(0, -190))


# --- Per-frame refresh -------------------------------------------------------

func update_hud() -> void:
	if not _hud.visible:
		return
	var sim: Sim = game.sim
	_hope.text = str(sim.hope)
	_gold.text = str(sim.gold)
	_favor_bar.value = sim.favor
	_favor_text.text = "%d / %d" % [sim.favor, Defs.MAX_FAVOR]
	var fighting := sim.phase == Sim.Phase.WAVE
	var shown := sim.wave if fighting else sim.wave + 1
	_wave.text = "Welle %d" % shown if shown > Defs.FINAL_WAVE else "Welle %d / %d" % [shown, Defs.FINAL_WAVE]
	if game.paused:
		_wave_info.text = "Pausiert. Bauen geht weiterhin."
	elif fighting:
		_wave_info.text = "Noch %d Gegner" % sim.remaining()
	else:
		_wave_info.text = "Weg der Gegner: %d Felder" % sim.path_length()
	_start.visible = sim.phase == Sim.Phase.BUILD
	_magic.visible = fighting or not game.touch
	_cancel.visible = game.touch and (game.build_type != "" or game.spell != "") and _modal == null
	_pause.text = "Weiter" if game.paused else "Pause"
	_pause.disabled = not fighting
	_speed.text = "%dx" % game.SPEEDS[game.speed_index]
	for type: String in _cards:
		var cost := sim.cost_of(type)
		_card_costs[type].text = "%d" % cost if cost > 0 else "frei"
		_tint(_card_costs[type], Color("ffd34d") if sim.gold >= cost else Color("e0604a"))
		_cards[type].modulate = Color(1.35, 1.25, 1.0) if game.build_type == type else Color.WHITE if sim.gold >= cost else Color(0.62, 0.62, 0.68)
	for id: String in _spells:
		var s: Dictionary = Defs.SPELLS[id]
		var key: String = "" if game.touch else s.key + "  "
		_spells[id].text = "%s%s\n%d Gunst" % [key, s.name.replace("Sand des Kronos", "Kronos"), sim.spell_cost(id)]
		_spells[id].disabled = not fighting or sim.favor < sim.spell_cost(id)
		_spells[id].modulate = Color(1.4, 1.3, 1.0) if game.spell == id else Color.WHITE
	_update_upgrades()
	_update_info()
	var boss: Sim.Foe = null
	for f in sim.foes:
		if f.boss:
			boss = f
	_boss_panel.visible = boss != null
	if boss != null:
		_boss_name.text = boss.def.name
		_boss_bar.value = boss.hp / boss.max_hp
	if game.selected != null and _damage_label != null:
		_damage_label.text = "Schaden: %d   Besiegt: %d" % [game.selected.damage_done, game.selected.kills]



func _update_info() -> void:
	var id: String = _hovered_card if _hovered_card != "" and not game.touch else game.build_type
	if game.touch and game.spell != "":
		id = "spell:" + game.spell
	_info.visible = id != "" and _modal == null
	if id == "" or _info.get_meta("id", "") == id:
		return
	_info.set_meta("id", id)
	if id.begins_with("spell:"):
		var s: Dictionary = Defs.SPELLS[id.trim_prefix("spell:")]
		_info_text.text = "[b][color=#%s]%s[/color][/b]\n%s" % [UiStyle.paint(s.color).to_html(false), s.name, s.desc]
	else:
		var d: Dictionary = Defs.TOWERS[id]
		var content := "[b][color=#%s]%s[/color][/b]  ·  %s\n%s" % [UiStyle.paint(d.color).to_html(false), d.name, d.role, d.desc]
		if d.has("combo"):
			content += "\n[color=#%s]%s[/color]" % [UiStyle.paint(Color("9fe8ff")).to_html(false), d.combo]
		_info_text.text = content


func show_build_hint(problem: String, longer: int, visible_now: bool) -> void:
	_hint.visible = visible_now and (problem != "" or longer != 0)
	if not _hint.visible:
		return
	_hint.text = problem if problem != "" else "Weg +%d Felder" % longer
	_hint.add_theme_color_override("font_color", Color("ff8a75") if problem != "" else Color("9fe8ff"))
	if game.touch:
		# Above the finger, where the hand does not cover it.
		var at: Vector2 = game._aim_at + Vector2(-_hint.size.x / 2, -150)
		_hint.position = at.clamp(Vector2(20, 100), _root.size - _hint.size - Vector2(20, 20))
	else:
		_hint.position = _root.get_local_mouse_position() + Vector2(26, -46)


## True when a finger at this place touches the interface.
func covers(at: Vector2) -> bool:
	if _modal != null:
		return true
	for block in _blocks:
		if block.is_visible_in_tree() and block.get_global_rect().has_point(at):
			return true
	return false


func mouse_over_panel() -> bool:
	return _modal != null or get_viewport().gui_get_hovered_control() != null


# --- Next wave and selected tower --------------------------------------------

func _clear(box: Control) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _rebuild_next() -> void:
	_clear(_next_list)
	_clear(_medals)
	var sim: Sim = game.sim
	for id: String in sim.boons:
		var b: Dictionary = Defs.BOONS[id]
		var medal := Medal.new()
		medal.letter = LETTERS[b.god]
		medal.color = Defs.GOD_COLORS[b.god]
		medal.font = UiStyle.greek
		medal.count = sim.boons[id]
		medal.custom_minimum_size = Vector2(44, 44)
		medal.tooltip_text = "%s\n%s" % [b.name, b.desc]
		medal.gui_input.connect(_explain.bind("%s: %s" % [b.name, b.desc]))
		_medals.add_child(medal)
	_next_list.visible = sim.phase == Sim.Phase.BUILD or sim.phase == Sim.Phase.BOON
	if not _next_list.visible:
		for e: Array in Defs.wave_entries(sim.wave):
			_met_foes[e[0]] = true
	else:
		var totals := {}
		for e: Array in sim.upcoming():
			totals[e[0]] = totals.get(e[0], 0) + e[1]
		var row := _hbox(18)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		_next_list.add_child(row)
		for type: String in totals:
			var def: Dictionary = Defs.FOES[type]
			var chip := _label("%d× %s" % [totals[type], def.name], 22, Color("ff9a7a") if def.has("boss") else def.color.lightened(0.45), UiStyle.bold)
			chip.tooltip_text = def.trait
			chip.mouse_filter = Control.MOUSE_FILTER_STOP
			chip.gui_input.connect(_explain.bind("%s: %s" % [def.name, def.trait]))
			row.add_child(chip)
			# The first time a foe shows up, its trait is spelled out.
			if not _met_foes.has(type):
				var line := _label(("" if def.has("boss") else "Neu: %s. " % def.name) + def.trait, 18, MUTED)
				line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				_next_list.add_child(line)
		if sim.next_plague != "":
			var p: Dictionary = Defs.PLAGUES[sim.next_plague]
			var plague := _label("Plage %s: %s" % [p.name, p.desc], 19, Color("c89bff"), UiStyle.bold)
			plague.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_next_list.add_child(plague)
	_shrink.call_deferred(_wave.get_parent().get_parent())


## Fingers cannot hover, so a tap shows what the tooltip says.
func _explain(event: InputEvent, content: String) -> void:
	if event is InputEventScreenTouch and event.pressed:
		toast(content)


func _shrink(panel: Control) -> void:
	panel.reset_size()


func rebuild_selection() -> void:
	_clear(_selection_box)
	_upgrades.clear()
	_damage_label = null
	var t: Sim.Tower = game.selected
	_selection.visible = t != null
	_medals.show()
	if t == null:
		return
	var sim: Sim = game.sim
	var s := sim.stats(t)
	_selection_box.add_child(_label(t.def.name, 34, t.def.color, UiStyle.title))
	_meander(_selection_box)
	var sub: String = t.def.role
	if t.type != "column":
		sub += "  ·  Stufe %d von 3" % t.level
	_selection_box.add_child(_label(sub, 19, MUTED))
	if t.spec != "":
		_selection_box.add_child(_label(t.def[t.spec].name, 22, GOLD, UiStyle.bold))
		_selection_box.add_child(_paragraph(t.def[t.spec].desc, 330, 19))
	if t.def.has("dmg"):
		_selection_box.add_child(_label(("Treffer: %d   Pro Sekunde: %.1f" % [s.dmg, s.dmg / s.cd]).replace(".", ","), 20))
		_damage_label = _label("", 20)
		_selection_box.add_child(_damage_label)
		# With two blessings to choose from, a tablet has no room to spare.
		if not (game.touch and t.level == 2):
			_selection_box.add_child(_paragraph(t.def.combo, 330, 19, Color("9fe8ff")))
	if s.aura > 0.0:
		_selection_box.add_child(_label("Von Athene gestärkt", 19, Defs.TOWERS.athena.color))
	if sim.shrines.has(t.cell):
		_selection_box.add_child(_paragraph("%s: %s" % [Defs.SHRINES[sim.shrines[t.cell]].name, Defs.SHRINES[sim.shrines[t.cell]].desc], 330, 19, Color("ffc89a")))
	if sim.upgrade_cost(t) > 0:
		if t.level == 1:
			_selection_box.add_child(_upgrade_card(t, "", "Auf Stufe 2" if game.touch else "Auf Stufe 2 (U)"))
		else:
			_selection_box.add_child(_label("Stufe 3: Wähle eine Weihe", 20, GOLD, UiStyle.bold))
			for spec: String in ["a", "b"]:
				_selection_box.add_child(_upgrade_card(t, spec, t.def[spec].name))
	var sell := _button(("Verkaufen: +%d Gold" if game.touch else "Verkaufen (X): +%d Gold") % sim.sell_value(t), func() -> void: game.sell_selected(), 20, Vector2(0, 60 if game.touch else 0))
	sell.disabled = not sim.can_sell()
	_selection_box.add_child(sell)
	# Keep the panel away from the tower it describes.
	if t.cell.x > Defs.GRID_W / 2 and game.touch:
		_pin(_selection, Vector2(0, 0), Vector2(20, 116))
		_medals.hide()
	elif t.cell.x > Defs.GRID_W / 2:
		_pin(_selection, Vector2(0, 0), Vector2(20, 270 if _medals.get_child_count() > 12 else 230 if _medals.get_child_count() > 0 else 130))
	else:
		_pin(_selection, Vector2(1, 0), Vector2(-20, 92))
	_update_upgrades()
	_shrink.call_deferred(_selection)


## Button that shows what an upgrade brings and what it costs.
func _upgrade_card(t: Sim.Tower, spec: String, title: String) -> Button:
	var sim: Sim = game.sim
	var b := _button("", func() -> void: game.upgrade_selected(spec), 20)
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 12)
	b.add_child(pad)
	var v := _vbox(2)
	v.custom_minimum_size.x = 306
	pad.add_child(v)
	var head := _hbox(8)
	v.add_child(head)
	var name_label := _label(title, 22, GOLD, UiStyle.bold)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var cost := sim.upgrade_cost(t)
	var price := _label("%d Gold" % cost, 22, Color("ffd34d"), UiStyle.bold)
	head.add_child(price)
	if spec != "":
		v.add_child(_paragraph(t.def[spec].desc, 306, 18))
	var now := sim.stats(t)
	var then := sim.next_stats(t, spec)
	var lines: Array[String] = []
	if t.def.has("dmg"):
		lines.append("Treffer  %d  →  %d" % [now.dmg, then.dmg])
		if then.range > now.range:
			lines.append(("Reichweite  %.1f  →  %.1f" % [now.range, then.range]).replace(".", ","))
		if t.level == 1:
			lines.append("Durchdringt dicke Haut")
	else:
		lines.append("Nachbarn: +%d %% Schaden, +%d %% Tempo" % [25 + 10 * t.level + 15 * sim.boon("aura"), 10 * (t.level + 1)])
	for line in lines:
		v.add_child(_label(line, 19, Color("a8e6a0")))
	var missing := _label("", 18, Color("ff9a85"), UiStyle.bold)
	v.add_child(missing)
	pad.minimum_size_changed.connect(func() -> void: b.custom_minimum_size = pad.get_combined_minimum_size())
	b.custom_minimum_size = pad.get_combined_minimum_size()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_upgrades.append({"button": b, "price": price, "missing": missing, "cost": cost, "lines": v})
	return b


## Grays out what the player cannot afford and says how much is missing.
func _update_upgrades() -> void:
	for u in _upgrades:
		var lack: int = u.cost - game.sim.gold
		u.button.disabled = lack > 0
		u.missing.text = "Es fehlen %d Gold" % lack if lack > 0 else "Bereit"
		_tint(u.missing, Color("ff9a85") if lack > 0 else Color("a8e6a0"))
		_tint(u.price, Color("ffd34d") if lack <= 0 else Color("ff7a66"))
		for i in u.lines.get_child_count():
			var line: Control = u.lines.get_child(i)
			line.modulate = Color(1, 1, 1, 0.75) if lack > 0 and line != u.missing else Color.WHITE


# --- Messages ----------------------------------------------------------------

func toast(content: String, warning := false) -> void:
	for c in _toasts.get_children():
		if c.get_meta("text", "") == content:
			return
	if _toasts.get_child_count() >= 3:
		_toasts.get_child(0).queue_free()
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.set_meta("text", content)
	panel.add_child(_label(content, 23, Color("ff9a85") if warning else Color("d8f3ff"), UiStyle.bold))
	_toasts.add_child(panel)
	var tween := _tween()
	tween.tween_property(panel, "modulate:a", 0.0, 0.4).set_delay(1.8 if warning else 3.6)
	tween.tween_callback(panel.queue_free)


func banner(title: String, sub: String, color: Color) -> void:
	for c in _banner.get_children():
		c.queue_free()
	var big := _label(title, 84, color, UiStyle.title, true)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_child(big)
	if sub != "":
		var small := _label(sub, 30, TEXT, UiStyle.bold, true)
		small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		small.add_theme_constant_override("outline_size", 12)
		small.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.06, 0.85))
		_banner.add_child(small)
	_banner.modulate.a = 0.0
	if _banner.has_meta("tween"):
		_banner.get_meta("tween").kill()
	var tween := _tween()
	_banner.set_meta("tween", tween)
	tween.tween_property(_banner, "modulate:a", 1.0, 0.2)
	tween.tween_property(_banner, "modulate:a", 0.0, 0.5).set_delay(1.2 if sub == "" else 3.2)


func hurt() -> void:
	_vignette.set_shader_parameter("strength", 0.8)
	_tween().tween_property(_vignette, "shader_parameter/strength", 0.0, 0.7)


# --- Overlays ----------------------------------------------------------------

func modal_open() -> bool:
	return _modal != null


func can_close() -> bool:
	return _modal != null and _modal_closable


func close_modal() -> bool:
	if _modal == null:
		return false
	if _modal_closable:
		_drop_modal()
		if game.in_menu:
			show_title()
		elif game.sim.phase == Sim.Phase.BOON:
			rebuild_boons()
		else:
			game.paused = false
	return true


func _drop_modal() -> void:
	if _modal != null:
		_modal.queue_free()
		_modal = null


func _open_modal(dim: float, closable := false) -> VBoxContainer:
	_drop_modal()
	_modal_closable = closable
	# A banner would shine through behind the texts.
	if _banner.has_meta("tween"):
		_banner.get_meta("tween").kill()
	_banner.modulate.a = 0.0
	var back := ColorRect.new()
	back.color = Color(0.01, 0.02, 0.05, dim)
	_root.add_child(back)
	_full(back)
	_modal = back
	var center := CenterContainer.new()
	back.add_child(center)
	_full(center)
	var v := _vbox(18)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(v)
	back.modulate.a = 0.0
	_tween().tween_property(back, "modulate:a", 1.0, 0.25)
	return v


func _heading(parent: Control, content: String, size: int, color := GOLD) -> void:
	var l := _label(content, size, color, UiStyle.title, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)


func _centered(parent: Control, content: String, size := 24, color := TEXT, free := true) -> void:
	var l := _label(content, size, color, null, free)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)


func _modal_button(parent: Control, content: String, action: Callable) -> Button:
	var b := _button(content, action, 28, Vector2(360, 66))
	_engrave(b, 26)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(b)
	return b


## Captions of the large buttons look like the titles.
func _engrave(b: Plate, size: int) -> void:
	b.add_theme_font_override("font", UiStyle.title)
	b.add_theme_font_size_override("font_size", size)
	b.caption.add_theme_font_override("font", UiStyle.title)
	b.caption.add_theme_font_size_override("font_size", size)
	_tint(b.caption, GOLD)
	_raise(b.caption)


func show_title() -> void:
	_hud.hide()
	var v := _open_modal(0.35)
	var name_box := _vbox(-46)
	v.add_child(name_box)
	_heading(name_box, "PANDORA", 150)
	_heading(name_box, "DEFENCE", 62)
	_centered(v, "In der Büchse ist nur noch eines geblieben: die Hoffnung. Verteidige sie.", 28)
	if game.best_wave > 0:
		_centered(v, "Bestleistung: Welle %d   ·   Siege: %d" % [game.best_wave, game.wins], 22, MUTED)
	v.add_child(Control.new())
	_modal_button(v, "Neuer Lauf", func() -> void: game.start_run())
	_modal_button(v, "So wird gespielt", show_help)
	if Web.active():
		_watch_install(_modal_button(v, "Als App installieren", Web.install))
		if Web.can_fill_screen():
			_modal_button(v, "Vollbild an, aus", Web.fill_screen)
	else:
		_modal_button(v, "Beenden", func() -> void: get_tree().quit())


## The browser decides when it offers to install, often a few seconds after the start.
func _watch_install(button: Button) -> void:
	while is_instance_valid(button):
		button.visible = Web.can_install()
		await get_tree().create_timer(0.5, true, false, true).timeout


func enter_game() -> void:
	_hud.show()
	_met_foes.clear()
	on_phase()


func show_help() -> void:
	if not game.in_menu:
		game.paused = game.sim.phase == Sim.Phase.WAVE
	var v := _open_modal(0.8, true)
	_heading(v, "SO WIRD GESPIELT", 48)
	var row := _hbox(22)
	v.add_child(row)
	var combos := "[b][color=#%s]Nass[/color][/b] macht Poseidon oder die Flutwelle.\n\n[b]Nass + Blitz[/b]\nÜberladung, doppelter Schaden\n\n[b]Nass + Kälte[/b]\nGefroren, der Gegner steht still\n\n[b]Nass + Feuer[/b]\nDampfexplosion im Umkreis\n\n[b]Gefroren + Pfeil[/b]\nZersplittert, dreifacher Schaden\n\nKombinationen füllen die Gunst für deine Zauber." % UiStyle.paint(Color("4fc3e8")).to_html(false)
	var basics := "Gegner laufen auf dem kürzesten Weg vom Tor zur Büchse.\n\n[b]Bau ihnen ein Labyrinth.[/b] Säulen und Türme versperren Felder. Je länger der Weg, desto länger feuern deine Türme.\n\nVor jeder Welle wählst du eine [b]Göttergabe[/b].\n\n[b]Pandoras Büchse[/b] schenkt dir eine zweite Gabe, dafür trifft dich in der nächsten Welle eine Plage.\n\nLeuchtende Felder stärken den Turm, der darauf steht.\n\n[b]Verbessere deine Türme.[/b] Stufe 1 schadet Riesen und späten Bossen nur halb, und jeder weitere Turm desselben Gottes kostet 15 % mehr. Ein goldener Pfeil zeigt, was du dir leisten kannst."
	var keys := "[b]1 bis 7[/b]  Turm wählen\n[b]Linksklick[/b]  bauen, auswählen\n[b]Umschalt[/b]  mehrere bauen\n[b]Rechtsklick[/b]  abbrechen\n[b]Leertaste[/b]  Welle starten, Pause\n[b]Tab[/b]  Tempo 1x, 2x, 3x\n[b]Q W E[/b]  Zauber\n[b]U[/b]  verbessern\n[b]X[/b]  verkaufen (zwischen Wellen)\n[b]Mausrad[/b]  Zoom\n[b]F11[/b]  Vollbild an, aus\n[b]Esc[/b]  Menü"
	if game.touch:
		keys = "[b]Turm antippen[/b], dann ein Feld: Er wird gebaut, wo du den Finger hebst. Solange du ihn hältst, siehst du Reichweite und neuen Weg.\n\n[b]Karte ziehen[/b] geht genauso.\n\n[b]Doch nicht bauen?[/b] Heb den Finger über der Leiste oder tippe auf Abbrechen.\n\n[b]Turm auf dem Feld antippen[/b]  verbessern, verkaufen (zwischen Wellen)\n\n[b]Zwei Finger[/b]  zoomen und verschieben\n\n[b]Zauber[/b] findest du während der Welle unten rechts.\n\n[b]Gaben und Gegner antippen[/b]  zeigt, was sie können"
	for entry: Array in [["Das Ziel", basics], ["Kombinationen", combos], ["Steuerung", keys]]:
		var panel := PanelContainer.new()
		row.add_child(panel)
		var col := _vbox(10)
		panel.add_child(col)
		col.add_child(_label(entry[0], 28, GOLD, UiStyle.title))
		var text := RichTextLabel.new()
		text.bbcode_enabled = true
		text.fit_content = true
		text.scroll_active = false
		text.custom_minimum_size.x = 400
		text.text = entry[1]
		col.add_child(text)
	_modal_button(v, "Verstanden", close_modal)


func toggle_menu() -> void:
	if close_modal():
		return
	game.paused = game.sim.phase == Sim.Phase.WAVE
	var v := _open_modal(0.7, true)
	_heading(v, "PAUSE", 60)
	for entry: Array in [["Musik", "Music"], ["Effekte", "Effects"]]:
		var row := _hbox(16)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var name_label := _label(entry[0], 24, TEXT, null, true)
		name_label.custom_minimum_size.x = 90
		row.add_child(name_label)
		var slider := HSlider.new()
		slider.custom_minimum_size = Vector2(260, 52 if game.touch else 30)
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = _volumes[entry[1]]
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(func(value: float) -> void:
			_volumes[entry[1]] = value
			Sfx.set_volume(entry[1], value))
		row.add_child(slider)
		v.add_child(row)
	var row := _hbox(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := _label("Grafik", 24, TEXT, null, true)
	title.custom_minimum_size.x = 90
	row.add_child(title)
	var choice := OptionButton.new()
	choice.custom_minimum_size = Vector2(260, 60 if game.touch else 44)
	choice.focus_mode = Control.FOCUS_NONE
	for level in Stage.LEVELS:
		choice.add_item(level)
	choice.select(game.stage.quality)
	choice.item_selected.connect(func(level: int) -> void: game.stage.choose_quality(level))
	row.add_child(choice)
	v.add_child(row)
	var rate_row := _hbox(16)
	rate_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var rate_title := _label("Bildrate", 24, TEXT, null, true)
	rate_title.custom_minimum_size.x = 90
	rate_row.add_child(rate_title)
	var rates := OptionButton.new()
	rates.custom_minimum_size = Vector2(260, 60 if game.touch else 44)
	rates.focus_mode = Control.FOCUS_NONE
	for rate: int in Stage.RATES:
		rates.add_item("%d Bilder" % rate if rate > 0 else "Unbegrenzt")
	rates.select(maxi(0, Stage.RATES.find(game.stage.frame_rate)))
	rates.item_selected.connect(func(i: int) -> void: game.stage.choose_rate(Stage.RATES[i]))
	rate_row.add_child(rates)
	v.add_child(rate_row)
	_modal_button(v, "Weiter", close_modal)
	_modal_button(v, "Aufgeben und zum Titel", func() -> void: game.to_menu())
	if not Web.active():
		_modal_button(v, "Spiel beenden", func() -> void: get_tree().quit())
	elif Web.can_fill_screen():
		_modal_button(v, "Vollbild an, aus", Web.fill_screen)


func on_phase() -> void:
	if game.in_menu:
		return
	_rebuild_next()
	match game.sim.phase:
		Sim.Phase.BOON: rebuild_boons()
		Sim.Phase.WON: _show_end(true)
		Sim.Phase.LOST: _show_end(false)
		_: _drop_modal()


func rebuild_boons() -> void:
	var sim: Sim = game.sim
	_rebuild_next()
	var v := _open_modal(0.55)
	if sim.pandora_open:
		_heading(v, "DIE BÜCHSE IST OFFEN", 50, Color("c89bff"))
		_centered(v, "Wähle zwei Gaben nacheinander. Die Plage „%s“ trifft dich in der nächsten Welle." % Defs.PLAGUES[sim.next_plague].name)
	else:
		_heading(v, "WÄHLE EINE GÖTTERGABE", 50)
		_centered(v, "Sie gilt für den ganzen Lauf." if sim.wave > 0 else "Sie gibt deinem Lauf eine Richtung.")
	_boon_row = _hbox(24)
	_boon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_boon_row)
	for i in sim.offer.size():
		_boon_row.add_child(_boon_card(sim.offer[i]))
	if sim.offered_plague != "" and not sim.pandora_open:
		var p: Dictionary = Defs.PLAGUES[sim.offered_plague]
		var b := _button("Pandoras Büchse öffnen: zwei Gaben statt einer\nPreis: %s. %s" % [p.name, p.desc], func() -> void: sim.open_pandora(), 24, Vector2(820, 92))
		_tint(b.caption, Color("dcbcff"))
		var violet := UiStyle.panel(16)
		violet.tint = Color(0.9, 0.78, 1.06)
		var bright := UiStyle.panel(16)
		bright.tint = Color(1.08, 0.95, 1.28)
		b.add_theme_stylebox_override("normal", violet)
		b.add_theme_stylebox_override("hover", bright)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(b)


func _boon_card(id: String) -> Button:
	var def: Dictionary = Defs.BOONS[id]
	var color: Color = Defs.GOD_COLORS[def.god]
	var rarity: Dictionary = Defs.RARITY[def.rarity]
	var b := _button("", func() -> void: game.sim.choose_boon(id), 20, Vector2(330, 410))
	b.add_theme_stylebox_override("normal", UiStyle.panel(16))
	b.add_theme_stylebox_override("hover", UiStyle.panel(16, 1.18))
	var v := _vbox(8)
	b.add_child(v)
	_full(v)
	v.offset_left = 20
	v.offset_right = -20
	v.offset_top = 18
	var medal := Medal.new()
	medal.letter = LETTERS[def.god]
	medal.color = color
	medal.font = UiStyle.greek
	medal.custom_minimum_size = Vector2(120, 120)
	medal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(medal)
	_centered(v, def.god, 22, color, false)
	var title := _paragraph(def.name, 290, 28, Color.WHITE)
	title.add_theme_font_override("font", UiStyle.title)
	_raise(title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	_meander(v, UiStyle.BRONZE if def.rarity == 1 else UiStyle.paint(rarity.color))
	var desc := _paragraph(def.desc, 290, 23)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(desc)
	var foot: String = rarity.name
	if def.max > 1 and game.sim.boon(id) > 0:
		foot += "  ·  hast du %d×" % game.sim.boon(id)
	var foot_label := _label(foot, 18, rarity.color, UiStyle.bold)
	foot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(foot_label)
	foot_label.position = Vector2(0, 372)
	foot_label.size.x = 330
	return b


func _show_end(won: bool) -> void:
	var sim: Sim = game.sim
	var v := _open_modal(0.7)
	if won:
		_heading(v, "DIE HOFFNUNG LEBT", 84)
		_centered(v, "Die Hydra ist gefallen und die Büchse bleibt geschlossen.", 28)
	else:
		_heading(v, "DIE HOFFNUNG ERLISCHT", 76, Color("ff8a75"))
		_centered(v, "Du bist in Welle %d gefallen." % sim.wave, 28)
	_centered(v, "Besiegt: %d    Kombinationen: %d    Schaden: %d    Weg: %d Felder" % [sim.kills, sim.combos, sim.total_damage, sim.path_length()], 24, MUTED)
	var best: Sim.Tower = null
	for t: Sim.Tower in sim.towers.values():
		if t.def.has("dmg") and (best == null or t.damage_done > best.damage_done):
			best = t
	if best != null:
		_centered(v, "Stärkster Turm: %s mit %d Schaden" % [best.def.name, best.damage_done], 24, best.def.color)
	v.add_child(Control.new())
	if won:
		_modal_button(v, "Endlos weiterspielen", func() -> void: sim.continue_endless())
	_modal_button(v, "Neuer Lauf", func() -> void: game.start_run())
	_modal_button(v, "Zum Titel", func() -> void: game.to_menu())


class Medal:
	extends Control
	var letter := ""
	var color := Color.WHITE
	var font: Font
	var count := 1

	func _draw() -> void:
		var c := size / 2
		var r := minf(size.x, size.y) / 2
		var small := r < 40
		draw_circle(c, r, color.darkened(0.72))
		draw_arc(c, r - 2, 0, TAU, 64, color, 2.0 if small else 3.0, true)
		if not small:
			draw_arc(c, r - 11, 0, TAU, 64, color.darkened(0.35), 1.5, true)
			# A laurel wreath around the letter.
			for i in 9:
				for side: float in [-1.0, 1.0]:
					var a := PI / 2 + side * (0.28 + i * 0.27)
					var p := c + Vector2.from_angle(a) * (r - 20)
					var dir := Vector2.from_angle(a + side * 1.15)
					var n := dir.orthogonal() * 3.4
					draw_colored_polygon(PackedVector2Array([p - dir * 7, p + n, p + dir * 7, p - n]), color.darkened(0.1))
		var height := 26 if small else 58
		var width := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
		draw_string(font, c + Vector2(-width / 2, height * 0.35), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, height, color.lightened(0.35))
		if count > 1:
			draw_string(font, c + Vector2(r * 0.35, r), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)


## Button whose caption is a label, because a button cannot give its own text a relief.
class Plate:
	extends Button
	var caption: Label

	func _draw() -> void:
		caption.text = text
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.modulate.a = 0.7 if disabled else 1.0


## Greek key pattern as a dividing line.
class Meander:
	extends Control
	var color := Color.WHITE

	func _draw() -> void:
		var u := size.y / 4.0
		var count := int(size.x / (u * 5.0))
		var x := (size.x - count * u * 5.0) / 2.0
		var line := PackedVector2Array()
		for i in count:
			for p: Vector2 in [Vector2(0, 4), Vector2(0, 0), Vector2(4, 0), Vector2(4, 3), Vector2(2, 3), Vector2(2, 1.6)]:
				line.append(Vector2(x, 0) + p * u)
			for p: Vector2 in [Vector2(2, 3), Vector2(4, 3), Vector2(4, 4), Vector2(5, 4)]:
				line.append(Vector2(x, 0) + p * u)
			x += u * 5.0
		draw_polyline(line, color, maxf(1.5, u * 0.55), true)
