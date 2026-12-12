extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--testing-profile"):
		quit(2)
		return
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	await process_frame
	await process_frame
	var view: Button = current_scene.find_child("WelcomeAnatomy", true, false)
	if not view:
		quit(1)
		return
	view.pressed.emit()
	await RenderingServer.frame_post_draw
	var studio = current_scene.get("_anatomy")
	if not studio.visible or not studio.model or studio.model.meshes.is_empty():
		quit(1)
		return
	if OS.get_cmdline_user_args().has("--render"):
		studio._foundation(1)
		studio._set_character(0.25, "height", "body")
		studio._set_character(-0.2, "r_arm", "body")
		studio._set_character("a77358", "skin")
		studio._set_character(true, "left_band")
		studio._set_character("lantern", "right_hand")
		var settings: Dictionary = studio.project.state.duplicate(true)
		for angle in [0.0, 90.0, 180.0]:
			var result: Dictionary = await studio.render.picture(settings, false, angle)
			if not result.has("picture"):
				quit(1)
				return
		print("Three character renders finished.")
		var path: String = current_scene.personal_folder.path_join("Close probe.pixelanatomy")
		if studio.project.save(path) != OK:
			quit(1)
			return
		var profile: String = current_scene.personal_folder
		await studio.capture()
		studio._set_character({"upperarm01.L": [-24, 0, 55]}, "pose")
		await studio.capture()
		studio.play()
		if not studio._playing or studio.take.save(profile.path_join("Close probe 3D.pixelmotion")) != OK or studio.project.save(path) != OK:
			quit(1)
			return
		studio._frame_action("Start a new capture")
		studio._practice_flat()
		studio.flat.seed(0)
		for i in studio.flat.pieces.layers.size():
			if studio.flat.pieces.layers[i].name == "Left upper arm":
				studio.flat.bind_layer(i, "shoulder.L")
		await studio.capture()
		studio.flat.turn("shoulder.L", -24)
		await studio.capture()
		studio.play()
		if not studio._playing or studio.take.save(profile.path_join("Close probe 2D.pixelmotion")) != OK or studio.flat.save(profile.path_join("Close probe.pixelrig")) != OK:
			quit(1)
			return
		print("Two 3D frames and two 2D frames captured, played, and saved.")
	print("Native Anatomy & Pose Studio opened. Sending the normal window close action.")
	current_scene._close_studio()
