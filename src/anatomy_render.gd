extends Node

const Artwork = preload("res://src/artwork.gd")
const Conversion = preload("res://src/picture_conversion.gd")
const Task = preload("res://src/conversion_task.gd")
const Model = preload("res://src/anatomy_model.gd")
const MAX_RENDER_PIXELS := 4096 * 4096
const PALETTES := [
	[],
	["151625", "333450", "515b72", "687da0", "aacecf", "f2e5ca", "e4ba8a", "bc865f", "845742", "573848", "9c4356", "d26b64", "e79b81", "695b52", "50644a", "798857"],
	["171d23", "2e3f3c", "455858", "657676", "87948a", "c8c8a7", "e5d7bb", "c0987b", "9f6e60", "694b45", "433036", "6f687a", "908595", "acadb7"],
	["231b20", "493039", "744a48", "9c6660", "ce9276", "edbc92", "ffe6b2", "c4ab7c", "8e8055", "5b5d45", "404e40", "2f4244", "596a68", "9baf99"],
]

var _viewport: Model
var _worker: Thread
var _task: Task
var _busy := false
var _cancelled := false


func busy() -> bool:
	return _busy


func stop() -> void:
	_cancelled = true
	if _task:
		_task.cancel()


func status() -> String:
	return _task.status() if _task else ""


func picture(value: Dictionary, study: bool, angle := INF, pose: Variant = null, lift := 0.0, gear := "") -> Dictionary:
	if _busy:
		return {"error": "A picture is already being prepared. Let it finish or choose Cancel."}
	if DisplayServer.get_name() == "headless":
		return {"error": "Open the desktop app to render a 3D character."}
	var settings: Dictionary = value.render
	var finished := Vector2i(settings.width, settings.height)
	var source := Vector2i((Vector2(finished) * float(settings.detail)).round()).clamp(Vector2i(2, 2), Vector2i(4096, 4096))
	if source.x * source.y > MAX_RENDER_PIXELS or not Artwork.memory_available(Artwork.pixel_bytes(source) * 8 + Artwork.pixel_bytes(finished) * 4):
		return {"error": "There is not enough room for this render. Try a smaller picture or lower the rendering detail."}
	_busy = true
	_cancelled = false
	if not _viewport:
		_viewport = Model.new()
		add_child(_viewport)
	_viewport.size = source
	if not _viewport.show_character(value, study, true, angle, pose):
		_busy = false
		return {"error": "The character model could not be opened. Re-extract the studio and try again."}
	# Reuse the same camera and skinned pose. Only explicitly wearable
	# meshes can be isolated. Always restore visibility on subsequent renders.
	if not gear.is_empty() and (study or gear not in ["helmet", "hat", "armor", "belt", "pendant", "left_glove", "right_glove", "left_hand", "right_hand", "left_band", "right_band", "shoes", "casual_clothes", "training_clothes"]):
		_busy = false
		return {"error": "Choose a clothing or equipment item on the character."}
	for name in _viewport.meshes:
		_viewport.meshes[name].visible = gear.is_empty() or gear == name
	for name in _viewport.attachments:
		_viewport.attachments[name].visible = gear.is_empty() or gear == name
	if not is_zero_approx(lift):
		_viewport.apply_pose(value.pose if pose == null else pose, lift)
	await RenderingServer.frame_post_draw
	var raw := _viewport.get_texture().get_image()
	var projected := _viewport.camera.unproject_position(Vector3.ZERO)
	var origin := Vector2i((projected * Vector2(finished) / Vector2(source)).round()).clamp(Vector2i.ZERO, finished - Vector2i.ONE)
	_viewport.size = Vector2i(2, 2)
	if _cancelled or not is_instance_valid(raw) or raw.is_empty():
		_busy = false
		return {"cancelled": true} if _cancelled else {"error": "The graphics driver did not return a picture. Try a smaller render."}
	var converted_settings := Conversion.defaults(finished)
	converted_settings.merge({"detail": finished, "size": finished, "colors": settings.colors, "fit": 1,
		"method": int(float(settings.softness) < 0.12), "edges": 0.26 * (1.0 - float(settings.softness)),
		"outline": settings.outline > 0, "thickness": maxi(1, settings.outline),
		"outline_color": Color("#292233"), "accuracy": 0.7,
		"custom": _palette(settings.palette, settings.colors, settings.outline > 0),
		"hue": 0.0, "contrast": 1.04 if settings.style == 0 else 1.0}, true)
	_task = Task.new()
	_worker = Thread.new()
	var code := _worker.start(_finish.bind(raw, converted_settings, settings, _task))
	if code != OK:
		_worker = null
		_task = null
		_busy = false
		return {"error": "The studio could not start the finishing step. Try the render again."}
	while _worker.is_alive():
		await get_tree().process_frame
	var result: Dictionary = _worker.wait_to_finish()
	_worker = null
	_task = null
	_busy = false
	if _cancelled:
		return {"cancelled": true}
	if result.has("picture"):
		result.origin = origin
	return result


static func _palette(index: int, maximum: int, outline: bool) -> Array:
	var entries: Array = PALETTES[index]
	var result: Array = []
	for i in mini(entries.size(), maximum if maximum > 0 else entries.size()):
		var shade := Color(entries[i])
		result.append(Color("#292233") if i == 0 and outline else shade)
	return result


static func _finish(raw: Image, options: Dictionary, settings: Dictionary, task: Task) -> Dictionary:
	raw.convert(Image.FORMAT_RGBA8)
	var converted := Conversion.convert(raw, options, task, false)
	if not converted.has("picture") or not task.update("Finishing the background…"):
		return converted
	var result: Image = converted.picture
	if not settings.transparent:
		var background := Artwork.blank(result.get_size())
		background.fill(Color(settings.background))
		background.blend_rect(result, Rect2i(Vector2i.ZERO, result.get_size()), Vector2i.ZERO)
		converted.picture = background
	return converted


func _exit_tree() -> void:
	stop()
	if _worker and _worker.is_started():
		_worker.wait_to_finish()


func release_preview() -> void:
	stop()
	if _viewport and not _busy:
		_viewport.queue_free()
		_viewport = null
