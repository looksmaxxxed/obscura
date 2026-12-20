extends SceneTree


func _initialize() -> void:
	create_timer(10.0).timeout.connect(func() -> void:
		push_error("CI smoke test timed out")
		quit(1)
	)
	_run.call_deferred()


func _run() -> void:
	var error := change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	if error != OK:
		push_error("Cannot load main scene: " + error_string(error))
		quit(1)
		return
	await scene_changed
	for _frame in 5:
		await process_frame
	current_scene.get_node("NativeUI/PauseMenu").emit_signal("quit_requested")
