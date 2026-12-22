extends SceneTree
## Saves stills of the art studies: godot -s studies/capture.gd -- <folder> <style>[:close] ...

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	for job in args.slice(1):
		var study: Node3D = load("res://studies/study.gd").new()
		study.style = job.get_slice(":", 0)
		study.closeup = job.ends_with(":close")
		root.add_child(study)
		for i in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/%s.png" % [args[0], job.replace(":", "_")]
		root.get_texture().get_image().save_png(path)
		print("saved ", path)
		study.free()
	quit()
