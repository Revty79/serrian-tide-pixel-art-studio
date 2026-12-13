extends SceneTree

const Studio = preload("res://studio.tscn")
const Demo = preload("res://src/demo_art.gd")

# Hold simulated responses until the test explicitly releases them. No transport or credentials.
class ManualReply extends "res://src/openai_image_provider.gd":
	var starts := 0
	var stops := 0

	func ready_to_create() -> bool:
		return true

	func is_simulated() -> bool:
		return true

	func start(_request: Dictionary) -> String:
		starts += 1
		busy = true
		announce("Preparing artwork for OpenAI", 1)
		return ""

	func cancel() -> void:
		stops += 1
		_finish({"error": "Stopped waiting. A submitted request may still cost money."})


var app
var assist
var bar
var service: ManualReply
var out := ""
var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ", label)
		failures += 1


func capture(label: String) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(label + ".png"))


func approve() -> void:
	bar.clear()
	assist._confirm_request()
	await process_frame
	var review: AcceptDialog
	for node in assist._dialogs.get_children():
		if node is AcceptDialog and node.visible and node.title.begins_with("Review your"):
			review = node
	check(review != null and not bar.visible and assist.active.is_empty(), "No progress before online approval")
	if not review:
		print(assist._status.text)
		quit(1)
		return
	review.get_ok_button().pressed.emit()
	await process_frame
	check(bar.running and bar.visible and bar.phase == 1 and bar.stop.visible, "Status starts at approval")


func wait_idle() -> void:
	for i in 600:
		await process_frame
		if not bar.running and not assist._work:
			return
	check(false, "Job should have ended")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--testing-profile") or not args.has("--artwork-home") or not args.has("--receipt"):
		quit(2)
		return
	var home := args[args.find("--artwork-home") + 1].replace("\\", "/")
	out = args[args.find("--receipt") + 1]
	if not home.is_absolute_path() or not out.is_absolute_path() or DirAccess.dir_exists_absolute(home.path_join("Artwork")):
		quit(2)
		return
	app = Studio.instantiate()
	app.personal_folder = home
	root.add_child(app)
	await process_frame
	app._install_document(Demo.landscape())
	var previous = app.document
	app._show_workspace("Create Artwork")
	assist = app._assisted
	bar = assist.activity
	service = ManualReply.new()
	assist.register_provider(service)
	assist._pick_provider(assist._providers.size() - 1)
	assist._prompt.text = "A small cottage in a field of wildflowers."
	assist.store.set_allowance(5000000)
	check(not bar.visible, "No idle bar covering the editor")
	await approve()
	service.announce("Waiting for a picture from OpenAI", 2)
	assist._confirm_request()
	check(service.starts == 1 and bar.meter.indeterminate and bar.count.text == "", "Unknown progress never claims a percentage or retries")
	assist.cloud.announce("Unrelated request", 3)
	check(bar.phase == 2, "Other provider cannot overwrite this status")
	await create_timer(1.1).timeout
	check(bar.elapsed_ms >= 1000 and bar.timer.text != "0:00", "Elapsed time is live")
	await capture("01-waiting")
	check(bar.stop.get_global_rect().end.x <= root.size.x and bar.meter.size.x > 220, "Controls and progress fit")
	app._show_workspace("Draw Artwork")
	await process_frame
	check(bar.is_visible_in_tree() and bar.go.visible and bar.stop.visible, "Change studio while waiting")
	bar.started -= 16000
	bar.last_update -= 16000
	bar._tick(Time.get_ticks_msec())
	check("No update" in bar.count.text, "Long silences are visible")
	await capture("02-away")
	bar.stop.pressed.emit()
	await capture("03-confirm")
	check(bar.confirm_stop.visible and service.stops == 0 and "charge" in bar.confirm_stop.dialog_text, "Online stop explains charge uncertainty")
	bar.confirm_stop.get_cancel_button().pressed.emit()
	check(bar.running and service.stops == 0, "Keep waiting sends nothing")
	bar.stop.pressed.emit()
	bar.confirm_stop.get_ok_button().pressed.emit()
	await process_frame
	check(service.stops == 1 and bar.outcome == "Stopped" and not bar.running and app.document == previous, "Stopped only the live provider")
	check("unknown" in assist.store.calls[0].status and service.starts == 1, "Stopped waiting preserves uncertain spending and never retries")
	bar.go.pressed.emit()
	check(app._workspace == "Create Artwork", "Show returns to creation")
	await approve()
	service.announce("Waiting for a picture from OpenAI", 2)
	service._finish({"error": "The provider rejected these settings.", "rejected": true})
	check(bar.outcome == "Needs attention" and bar.meter.value == 0 and not bar.meter.indeterminate, "Rejection is not reported as done")
	check(service.starts == 2 and int(assist.store.calls[-1].estimate) == 0, "No reroute and rejection released reservation")
	await capture("04-failed")
	bar.dismiss.pressed.emit()
	check(not bar.visible, "Status can be dismissed")
	await approve()
	service.announce("Drawing", 2, 8, 12)
	check("67%" in bar.count.text and "8 of 12" in bar.count.text and bar.meter.value == 8 and bar.meter.max_value == 12, "Measured fraction and rounded percentage")
	await capture("05-measured")
	bar._show_details()
	await capture("06-details")
	check(bar.details.visible and bar.details.size.y <= root.size.y, "Details fit")
	bar.details.get_ok_button().pressed.emit()
	service._finish({"image": Demo.landscape().composite()})
	check(bar.phase == 3 and not bar.stop.visible and bar.running, "Saving has its own stage without a misleading cancel button")
	await wait_idle()
	check(bar.outcome == "Ready" and not bar.running and not bar.meter.indeterminate and bar.meter.value == bar.meter.max_value, "Ready after saving")
	check(assist.store.results.size() == 1 and assist.result_job.simulated, "One labeled simulated result saved")
	await capture("07-ready")
	var frozen: int = bar.elapsed_ms
	await create_timer(0.15).timeout
	check(bar.elapsed_ms == frozen, "Completed timer stops")
	assist._reject_result()
	check(not bar.visible, "Dismissing the preview clears the old status")
	assist.set_source(Demo.landscape().composite(), "Test")
	assist._set_mode(1)
	assist._convert()
	check(bar.running and bar.stop.text == "Cancel", "Local conversion is cancellable without a billing prompt")
	bar.stop.pressed.emit()
	await wait_idle()
	check(bar.outcome == "Stopped" and app.document == previous, "Cancelled conversion keeps the source")
	assist._convert()
	await wait_idle()
	check(bar.outcome == "Ready" and service.starts == 3, "Conversion completes without contacting a provider")
	print("PROGRESS_RESULT ", checks, " checks, ", failures, " failures")
	if failures:
		quit(1)
	else:
		app._finish_close()
