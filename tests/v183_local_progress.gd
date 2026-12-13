extends SceneTree

# Explicitly requires a separate verified developer installation. No online branch.
const Studio = preload("res://studio.tscn")
const Offline = preload("res://src/offline_image_provider.gd")
const Demo = preload("res://src/demo_art.gd")
var app
var view
var model: Offline
var bar
var problems := 0
var output := ""
var device := ""
var seen: Array[int] = []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		problems += 1


func run() -> void:
	var args := OS.get_cmdline_user_args()
	for flag in ["--model-store", "--model", "--receipt", "--testing-profile", "--artwork-home", "--backend"]:
		if flag not in args:
			quit(2)
			return
	var id := args[args.find("--model") + 1]
	output = args[args.find("--receipt") + 1].replace("\\", "/")
	var directory := args[args.find("--model-store") + 1].replace("\\", "/")
	var home := args[args.find("--artwork-home") + 1].replace("\\", "/")
	device = args[args.find("--backend") + 1]
	if id not in ["sd15", "sdxl"] or device not in ["cpu", "vulkan"] or not directory.is_absolute_path() or not output.is_absolute_path() or not home.is_absolute_path() or directory.begins_with("user://") or DirAccess.dir_exists_absolute(home.path_join("Artwork")):
		quit(2)
		return
	app = Studio.instantiate()
	app.personal_folder = home
	app.offline_ai_path = directory
	root.add_child(app)
	await process_frame
	view = app._assisted
	bar = view.activity
	app._install_document(Demo.landscape())
	app._show_workspace("Create Artwork")
	view.offline_install.selected_model = id
	view.offline_install.backend = device
	view._select_offline_model(id)
	if not view.provider is Offline or view.provider.online or view.provider.model_id != id or not view.provider.ready_to_create():
		print("FAIL Missing verified developer model")
		quit(2)
		return
	model = view.provider
	model.working_directory = output.path_join("work")
	model.status_changed.connect(observe)
	if device == "vulkan":
		await generate(false)
		if not problems:
			await generate(true)
	else:
		await cancel_cpu()
	check(view.store.calls.is_empty(), "No spending records")
	print("LOCAL_RESULT ", id, " ", device, " failures=", problems)
	app.queue_free()
	await process_frame
	quit(1 if problems else 0)


func submit(editing: bool) -> void:
	seen.clear()
	if editing:
		view.set_source(Demo.landscape().composite(), "Test landscape")
		view._set_mode(2)
	view._prompt.text = "Small terracotta pot of flowers in front of a gold sunset, detailed pixel art"
	view._quality.select(0)
	var job: Dictionary = view._job()
	job.seed = 18271
	job.prompt = view._prompt.text
	job.draft = job.prompt
	job.size = model.sizes[0]
	job.drawing_size = job.size
	job.quality = 0
	view._submit(job, model, 0)
	check(bar.visible and bar.running and bar.stop.visible and bar.phase == 1, "Started with a cancellable preparation stage")


func observe(text: String) -> void:
	print("STAGE ", model.status_part, " ", text, " ", model.status_done, "/", model.status_total, " ", Time.get_ticks_msec() - bar.started)
	if model.status_done > 0 and model.status_part == 2:
		seen.append(model.status_done)
		if bar.current != model.status_done or bar.total != model.status_total or bar.meter.indeterminate or bar.meter.value != model.status_done:
			check(false, "Meter matches measured steps")


func generate(editing: bool) -> void:
	submit(editing)
	var start := Time.get_ticks_msec()
	var shot := false
	while bar.running and Time.get_ticks_msec() - start < 300000:
		await create_timer(0.05).timeout
		if not shot and bar.current >= bar.total / 2 and bar.total > 0 and bar.phase == 2 and DisplayServer.get_name() != "headless":
			shot = true
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(output.path_join(model.model_id + ("-edit-progress.png" if editing else "-draw-progress.png")))
	print("LOCAL_MS ", Time.get_ticks_msec() - start, " ", bar.stage.text)
	check(seen.size() >= 2 and seen[0] == 1 and seen[-1] == (7 if editing else 12), "Actual drawing steps reported through the last step")
	check(not view.active and bar.outcome == "Ready" and not bar.stop.visible and not model.busy and view.prepared != null, "Ready only after a readable preview and local History")
	check(view.store.results.size() == (2 if editing else 1), "Correct number of saved results")


func cancel_cpu() -> void:
	var drawing = app.document
	var before: PackedByteArray = drawing.composite().get_data()
	view._test_offline_model(model.model_id)
	check(view.active.get("installation_test", false) and bar.heading.text == "Offline AI test" and bar.stop.visible, "Make a test picture uses the same bar")
	var start := Time.get_ticks_msec()
	while bar.running and seen.is_empty() and Time.get_ticks_msec() - start < 90000:
		await create_timer(0.05).timeout
	var pid := model._pid
	check(pid > 0 and OS.is_process_running(pid) and model.last_device == "CPU", "Real CPU process running")
	check(not seen.is_empty(), "CPU progress is measured")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(output.path_join("cpu-test-progress.png"))
	app._show_workspace("Draw Artwork")
	await process_frame
	check(bar.is_visible_in_tree() and bar.stop.is_visible_in_tree(), "Can cancel outside Create Artwork")
	var cancelled := Time.get_ticks_msec()
	bar.stop.pressed.emit()
	check(bar.stopping and bar.stop.disabled, "Stopping is visible without duplicate cancellation")
	while bar.running and Time.get_ticks_msec() - cancelled < 10000:
		await process_frame
	print("CANCEL_MS ", Time.get_ticks_msec() - cancelled)
	check(pid > 0 and not OS.is_process_running(pid) and not model.busy and bar.outcome == "Stopped", "CPU child exited and status confirms it")
	check(app.document == drawing and before == drawing.composite().get_data() and view.store.results.is_empty(), "Preserved drawing and no partial result")
	check(model._scratch.is_empty() and not view.offline_install.generating, "Temporary files and busy flags released")
