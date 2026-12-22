extends SceneTree
## Turns the raw output of build_models.py into meshes with detail levels and movement textures.
## godot --headless -s art/pack_models.gd -- <raw folder>

const WIDTH := 1024
const OUT := "res://assets/models/"


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".raw"):
			_pack(folder.path_join(file), file.get_basename())
	quit()


func _pack(path: String, id: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var count := int(head.vertices)
	var frames := int(head.frames)
	var index := f.get_buffer(int(head.triangles) * 12).to_int32_array()
	var raw := f.get_buffer(count * 16).to_float32_array()
	var colors := PackedColorArray()
	for i in count:
		colors.append(Color(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2], raw[i * 4 + 3]))
	var places: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var bounds := AABB()
	for k in frames:
		var data := f.get_buffer(count * 24).to_float32_array()
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		p.resize(count)
		n.resize(count)
		for i in count:
			p[i] = Vector3(data[i * 3], data[i * 3 + 1], data[i * 3 + 2])
			var j := (count + i) * 3
			n[i] = Vector3(data[j], data[j + 1], data[j + 2])
			if k == 0 and i == 0:
				bounds = AABB(p[0], Vector3.ZERO)
			bounds = bounds.expand(p[i])
		places.append(p)
		normals.append(n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places[0]
	arrays[Mesh.ARRAY_NORMAL] = normals[0]
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	if frames > 1:
		var ids := PackedVector2Array()
		for i in count:
			ids.append(Vector2(i % WIDTH, i / WIDTH))
		arrays[Mesh.ARRAY_TEX_UV] = ids
	var source := ImporterMesh.new()
	source.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	source.generate_lods(60.0, 25.0, [])
	var mesh := source.get_mesh()
	mesh.custom_aabb = bounds.grow(0.05)
	if frames > 1:
		var rows := ceili(float(count) / WIDTH)
		var moves := Image.create_empty(WIDTH, rows * frames, false, Image.FORMAT_RGBAH)
		var turns := Image.create_empty(WIDTH, rows * frames, false, Image.FORMAT_RGBA8)
		for k in frames:
			for i in count:
				var at := Vector2i(i % WIDTH, k * rows + i / WIDTH)
				var d := places[k][i] - places[0][i]
				moves.set_pixelv(at, Color(d.x, d.y, d.z))
				var n := normals[k][i] * 0.5 + Vector3.ONE * 0.5
				turns.set_pixelv(at, Color(n.x, n.y, n.z))
		mesh.set_meta("moves", ImageTexture.create_from_image(moves))
		mesh.set_meta("turns", ImageTexture.create_from_image(turns))
		mesh.set_meta("frames", frames)
		mesh.set_meta("rows", rows)
	ResourceSaver.save(mesh, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS)
	print(id, " ", count, " ", FileAccess.get_file_as_bytes(OUT + id + ".res").size() / 1024, " KB")
