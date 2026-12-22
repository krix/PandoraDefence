extends SceneTree
## Renders the box model as the program icon and as the icons of the web app.
## godot -s tools/make_icon.gd (needs a display)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(256, 256)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("132347")
	env.environment.sky = Models.sky()
	env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("9fb0d8")
	env.environment.ambient_light_energy = 0.6
	view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -35, 0)
	sun.light_energy = 1.8
	view.add_child(sun)
	view.add_child(Models.pandora_box())
	var cam := Camera3D.new()
	cam.fov = 24
	view.add_child(cam)
	cam.look_at_from_position(Vector3(1.9, 2.3, 3.4), Vector3(0, 0.72, 0))
	await _save(view, 256, "res://assets/icon.png")
	await _save(view, 192, "res://web/icon-192.png")
	await _save(view, 512, "res://web/icon-512.png")
	# Android cuts this one into a circle, so it needs more space around the box.
	cam.fov = 34
	await _save(view, 512, "res://web/icon-maskable-512.png")
	quit()


func _save(view: SubViewport, size: int, path: String) -> void:
	view.size = Vector2i(size, size)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(path)
