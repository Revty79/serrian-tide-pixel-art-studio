extends SceneTree

const Studio = preload("res://studio.tscn")
const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/assisted_art.gd")
const History = preload("res://src/assisted_history.gd")
const Cloud = preload("res://src/openai_image_provider.gd")
const PHOTO := "res://tests/fixtures/nasa-blue-marble.jpg"
const SUBJECTS := [
	"A fantasy cartographer in a velvet coat holding a compass", "A six-legged cave creature with crystalline armor", "A Georgian brick building with a brass door",
	"A mountain lake with distant snow at dawn", "A ceramic teapot and two cups", "A cargo shuttle with twin engines", "A decorative website border made of waves and reeds",
]

var _studio: Control
var _view: Control
var _folder := ""
var _desktop := false
var _checks := 0
var _failures := 0
var _calls: Array[Dictionary] = []
var _image: Image
var _status_code := 200


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_desktop = OS.get_cmdline_user_args().has("--desktop")
	_folder = ProjectSettings.globalize_path("res://build/pass-4-run-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_folder)
	print("Pass 4 output folder: %s" % _folder)
	_studio = Studio.instantiate()
	_studio.personal_folder = _folder.path_join("test-profile")
	_studio.preferences_path = ""
	_studio.creation_history_path = _folder.path_join("history")
	_studio.offline_ai_path = _folder.path_join("offline")
	root.add_child(_studio)
	await process_frame
	_view = _studio._assisted
	_view.cloud.simulated_transport = _reply
	await _press(_studio, "WelcomeAssist")
	_check(_studio._workspace == "Create Artwork", "Welcome opens the assisted artwork workspace")
	await _guide()
	await _local_photo()
	await _online_workflow()
	await _region_edit()
	await _save_reopen_export()
	await _stored_results()
	_studio.queue_free()
	await process_frame
	await process_frame
	print("Pass 4: %d checks, %d failures." % [_checks, _failures])
	print("Godot tracked memory peak: %.1f MiB" % (OS.get_static_memory_peak_usage() / 1048576.0))
	quit(0 if _failures == 0 else 1)


func _guide() -> void:
	_view._open_guide()
	var guide := _window("Help me describe my artwork") as AcceptDialog
	_check(guide != null, "optional question guide opens")
	if guide == null:
		return
	var field := guide.find_child("GuideAnswer", true, false) as TextEdit
	field.text = SUBJECTS[0]
	guide.confirmed.emit()
	field.text = "A worn brass compass with blue markings"
	guide.confirmed.emit()
	guide._skip_question()
	field.text = "Warm candlelight"
	guide.confirmed.emit()
	guide._skip_question()
	_check("brass compass" in field.text and "Warm candlelight" in field.text, "guide combines free answers and skips unanswered questions")
	field.text += "\nKeep the background simple."
	await _capture("01-guide")
	guide.confirmed.emit()
	await process_frame
	_check("Keep the background simple." in _view._prompt.text, "edited guide description transfers to the workspace")


func _local_photo() -> void:
	_view._set_mode(1)
	await _press(_view, "AssistOpenPicture")
	await _file("Choose a picture to work from", ProjectSettings.globalize_path(PHOTO))
	_check(_view.pictures.size() == 1 and _view.pictures[0].get_size() == Vector2i(1024, 1024), "the studio imports NASA's JPEG photograph")
	if _view.pictures.is_empty():
		return
	var original: Image = _view.pictures[0]
	var original_hash := FileAccess.get_sha256(PHOTO)
	_view._width.value = 384
	_view._height.value = 384
	_view._conversion.keep_detail.button_pressed = false
	_view._conversion.detail_width.value = 64
	_view._conversion.color_mode.select(5)
	var before := Time.get_ticks_msec()
	await _press(_view, "AssistConvert")
	await _idle()
	print("Local JPEG import conversion to 384 × 384, preview and history: %d ms" % (Time.get_ticks_msec() - before))
	_check(_view.result != null and _view.result.get_size() == Vector2i(384, 384), "local conversion previews independent drawing dimensions")
	_check(_calls.is_empty() and not _view.cloud.ready_to_create(), "local conversion works with no key or transport calls")
	_check(original.get_size() == Vector2i(1024, 1024) and FileAccess.get_sha256(PHOTO) == original_hash, "conversion preserves the original photograph")
	await _capture("02-local-conversion")
	var clear := Artwork.blank(Vector2i(3, 2))
	clear.set_pixel(1, 1, Color(0.9, 0.4, 0.3, 0.5))
	var enlarged := Art.local_pixels(clear, Vector2i(12, 8), 12, 8, 2)
	_check(enlarged.get_pixel(0, 0).a == 0.0 and enlarged.get_pixel(4, 4).a > 0.45, "local scaling and color reduction preserve clear and translucent pixels")


func _online_workflow() -> void:
	_view._reject_result()
	_view._clear_pictures()
	_view._set_mode(0)
	_view._confirm_request()
	_check(_calls.is_empty() and "API key" in _view._status.text, "offline use never connects or submits")
	_view._open_setup()
	var setup := _window("OpenAI setup")
	_check(setup != null, "setup opens without a network request")
	if setup == null:
		return
	var key := setup.find_child("AssistKey", true, false) as LineEdit
	key.text = "test-session-placeholder-" + str(Time.get_ticks_usec())
	var pretend := key.text
	_check(key.secret, "the key entry masks characters")
	await _press(setup, "AssistConnect")
	_check(key.text.is_empty() and _view.cloud.ready_to_create() and _calls.is_empty(), "connecting clears the field and sends nothing")
	setup.confirmed.emit()
	await process_frame
	_view._confirm_request()
	_check(_calls.is_empty() and "allowance" in _view._status.text, "a zero allowance blocks the request")
	_check(_view.store.set_allowance(2000000), "local allowance persists")
	_check(_view.cloud.output_estimate(Vector2i(1024, 1024), 0) == 24720, "published square draft output estimate")
	_image = Artwork.blank(Vector2i(32, 20))
	_image.fill_rect(Rect2i(4, 3, 24, 14), Color("#a89267"))
	for index in range(SUBJECTS.size()):
		_view._prompt.text = SUBJECTS[index]
		_view._confirm_request()
		var confirmation := _window("Review your OpenAI request") as AcceptDialog
		_check(confirmation != null and _calls.size() == index, "confirmation gates subject %d" % (index + 1))
		if confirmation == null:
			return
		if index == 0:
			await _capture("03-simulated-review")
		confirmation.confirmed.emit()
		_view._confirm_request()
		await _idle()
		_check(_calls.size() == index + 1, "request %d sends once" % (index + 1))
		if _calls.size() > index:
			var call: Dictionary = _calls[index]
			_check(call.endpoint == "generations" and call.data.prompt == SUBJECTS[index] and call.data.model == Cloud.MODEL, "subject %d uses the same free-text image endpoint" % (index + 1))
	_check(_view.result != null and _view.result_job.simulated and "Simulated" in _view._after_label.text, "simulated artwork is visibly marked")
	_check(_view.store.monthly_estimate() == SUBJECTS.size() * 4700, "usage-based estimates update the local allowance")
	for file in ["usage.json", "results.json"]:
		_check(not pretend in FileAccess.get_file_as_string(_view.history_directory.path_join(file)), "session key is absent from " + file)
	_view._prompt.text = "A request which should fail"
	_status_code = 401
	await _submit()
	_check("Replace it" in _view._status.text and _view.result != null, "an access error preserves the previous result")
	_status_code = 200


func _region_edit() -> void:
	var document := Artwork.new(Vector2i(32, 20))
	var base := Artwork.blank(document.dimensions)
	base.fill(Color("#315c88"))
	document.layers[0].image = base
	document.add_layer()
	document.layers[1].image.set_pixel(3, 5, Color(0.8, 0.1, 0.2, 0.5))
	document.mark_clean()
	_studio._install_document(document)
	await _press(_studio._editor, "EditorAssist")
	_view._set_mode(3)
	await _press(_view, "AssistCurrentDrawing")
	var original := document.composite()
	var region := Rect2i(8, 5, 8, 7)
	await _drag(_view._before, region)
	_check(_view.area == region and _view.source_id == document.get_instance_id(), "marked area uses exact drawing pixels")
	_view._prompt.text = "Clear the highlighted patch and preserve the framing"
	_view.options = {"background": "transparent"}
	_image = Artwork.blank(document.dimensions)
	_image.fill_rect(Rect2i(11, 6, 3, 3), Color("#efad72"))
	await _submit()
	var latest: Dictionary = _calls.back()
	_check(latest.endpoint == "edits" and latest.data.images.size() == 1 and latest.data.background == "transparent", "selected edit uploads its actual source and requests a transparent PNG")
	var source := _open_data_url(latest.data.images[0].image_url)
	var mask := _open_data_url(latest.data.mask.image_url)
	_check(source != null and source.get_data() == original.get_data(), "uploaded reference contains the actual original pixels")
	_check(mask != null and mask.get_size() == source.get_size() and mask.get_pixelv(region.position).a == 0.0 and mask.get_pixel(0, 0).a == 1.0, "mask size and transparent opening agree with the selection")
	_check(_same_outside(original, _view.prepared, region) and _view.prepared.get_pixelv(region.position).a == 0.0, "protected preview restores every unselected pixel and can clear inside")
	_view._reject_result()
	_check(document.composite().get_data() == original.get_data(), "rejecting a preview keeps the drawing byte-for-byte")
	await _submit()
	await _capture("04-protected-edit")
	await _press(_view, "AssistAddLayer")
	_check(document.layers.size() == 3 and _same_outside(original, document.composite(), region), "accepting adds a layer and preserves every unselected drawing pixel")
	_check(document.composite().get_pixelv(region.position).a == 0.0, "accepting can clear the old layers inside the selected area")
	_check(document.undo() and document.composite().get_data() == original.get_data(), "undo restores all original layers")
	_check(document.redo() and document.layers.size() == 3, "redo restores the accepted edit")
	await _press(_studio._editor, "EditorAssist")
	_view._add_layer()
	_check(document.layers.size() == 3 and "has changed" in _view._status.text, "a stale protected edit cannot overwrite newer drawing changes")
	_view._set_mode(5)
	_view.pictures.append(_image)
	_view.names.append("Second reference")
	_view.show_sources()
	_view._prompt.text = "Use the first reference's palette and the second reference's composition"
	await _submit()
	_check(_calls.back().data.images.size() == 2 and not _calls.back().data.has("mask"), "a reference-based request attaches both pictures without a mask")


func _save_reopen_export() -> void:
	_studio.document.mark_clean()
	await _press(_view, "AssistAccept")
	var editable: Artwork = _studio.document
	_check(_studio._workspace == "Draw Artwork" and editable.layers.size() == 1, "accepted result opens in the regular editor")
	editable.begin_pixels()
	editable.paint_line(Vector2i.ZERO, Vector2i.ZERO, Color.GOLD)
	editable.finish_pixels()
	_check(editable.sample_color(Vector2i.ZERO).to_rgba32() == Color.GOLD.to_rgba32(), "accepted image can be changed at the pixel level")
	var saved := _folder.path_join("accepted.pixelstudio")
	_studio._save_to(saved, Callable())
	var reopened := Artwork.load_project(saved)
	_check(reopened.has("document") and reopened.document.sample_color(Vector2i.ZERO).to_rgba32() == Color.GOLD.to_rgba32(), "editable AI result saves and reopens with manual changes")
	var variation: Artwork = editable.copy_for_variation()
	_check(variation.path.is_empty() and not variation.protected_path.is_empty(), "accepted drawing can be duplicated without replacing its original")
	_studio._export_dialog()
	var exported := _folder.path_join("finished.png")
	await _file("Export a transparent PNG", exported)
	var png := Artwork.decode_png(FileAccess.get_file_as_bytes(exported))
	_check(png != null and png.get_pixel(31, 19).a == 0.0, "transparent export uses the ordinary editor")
	await _capture("05-editable-drawing")


func _stored_results() -> void:
	var restored := History.new(_view.history_directory)
	_check(restored.allowance == 2000000 and restored.calls.size() == _calls.size(), "request history and the allowance survive reopening")
	var previous := _calls.size()
	await _press(_studio._editor, "EditorAssist")
	await _press(_view, "AssistHistory")
	await _capture("06-history")
	var dialog := _window("Creation history") as AcceptDialog
	if dialog:
		dialog.confirmed.emit()
	await process_frame
	_view._restore_result(restored.results[0])
	_check(_calls.size() == previous and _view.result != null, "reopening stored artwork needs no new request")
	var retained: Dictionary = restored.results[0]
	var old: Dictionary = restored.results[1]
	_check(restored.delete_result(old.id) and restored.open_image(retained.picture) != null, "deleting one result preserves images used by another")
	_view.cloud.disconnect_key()
	_check(not _view.cloud.ready_to_create(), "disconnect removes access for the session")


func _submit() -> void:
	_view._confirm_request()
	var dialog := _window("Review your OpenAI request") as AcceptDialog
	_check(dialog != null, "review dialog opened for the request")
	if dialog:
		dialog.confirmed.emit()
	await _idle()


func _reply(endpoint: String, body: PackedByteArray) -> Dictionary:
	var data: Dictionary = JSON.parse_string(body.get_string_from_utf8())
	_calls.append({"endpoint": endpoint, "data": data})
	var usage := {"input_tokens_details": {"text_tokens": 20, "image_tokens": 200}, "output_tokens": 100}
	var response := {"data": [{"b64_json": Marshalls.raw_to_base64(_image.save_png_to_buffer())}], "usage": usage}
	if _status_code != 200:
		response = {"error": {"message": "Private billing diagnostic must not be shown"}}
	return {"code": HTTPRequest.RESULT_SUCCESS, "http": _status_code, "body": JSON.stringify(response).to_utf8_buffer()}


func _open_data_url(url: String) -> Image:
	return Artwork.decode_png(Marshalls.base64_to_raw(url.get_slice(",", 1)))


func _same_outside(left: Image, right: Image, region: Rect2i) -> bool:
	if right == null or left.get_size() != right.get_size():
		return false
	for y in range(left.get_height()):
		for x in range(left.get_width()):
			if not region.has_point(Vector2i(x, y)) and left.get_pixel(x, y) != right.get_pixel(x, y):
				return false
	return true


func _drag(preview: Control, region: Rect2i) -> void:
	if not _desktop:
		preview.selection = region
		preview.selection_changed.emit(region)
		return
	await process_frame
	var screen: Rect2 = preview._picture_area()
	var origin: Vector2 = preview.get_global_rect().position + screen.position
	var scale := screen.size / Vector2(preview._dimensions)
	var start := origin + (Vector2(region.position) + Vector2(0.5, 0.5)) * scale
	var finish := origin + (Vector2(region.end) - Vector2(0.5, 0.5)) * scale
	await _mouse(start, true)
	await _mouse(finish, false)


func _mouse(position: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = position
	event.global_position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	Input.parse_input_event(event)
	await process_frame


func _press(parent: Node, name: String) -> void:
	var button := parent.find_child(name, true, false) as Button
	_check(button != null, "find " + name)
	if button == null:
		return
	if _desktop and parent is not Window:
		var ancestor := button.get_parent()
		while ancestor:
			if ancestor is ScrollContainer:
				ancestor.ensure_control_visible(button)
			ancestor = ancestor.get_parent()
		await process_frame
		await process_frame
		var position := button.get_global_rect().get_center()
		await _mouse(position, true)
		await _mouse(position, false)
	else:
		button.pressed.emit()
		await process_frame


func _idle() -> void:
	var deadline := Time.get_ticks_msec() + 12000
	await process_frame
	while (not _view.active.is_empty() or _view._work != null) and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(_view.active.is_empty() and _view._work == null, "artwork task completed")


func _file(title: String, path: String) -> void:
	await process_frame
	var picker := _window(title) as FileDialog
	_check(picker != null, "find " + title)
	if picker:
		picker.file_selected.emit(path)
		await process_frame


func _window(title: String) -> Window:
	for branch in [_studio, _view, _view._dialogs]:
		for child in branch.get_children():
			if child is Window and child.title == title and not child.is_queued_for_deletion():
				return child
	return null


func _capture(caption: String) -> void:
	if _desktop:
		await process_frame
		await RenderingServer.frame_post_draw
		var screen := root.get_texture().get_image()
		_check(screen != null and screen.save_jpg(_folder.path_join(caption + ".jpg"), 0.92) == OK, "capture " + caption)


func _check(ok: bool, detail: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + detail)
