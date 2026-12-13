extends "res://src/image_provider.gd"

const Art = preload("res://src/assisted_art.gd")
const Artwork = preload("res://src/artwork.gd")
const MAX_BODY := 24 * 1024 * 1024
const SIZES := [Vector2i(1024, 1024), Vector2i(768, 1152), Vector2i(1152, 768)]
const ASPECTS := ["1:1", "2:3", "3:2"]
const SERVICES := {
	"gemini": ["Google Gemini", "gemini-nano-banana-3", "gemini-3.1-flash-image"],
	"stability": ["Stability AI", "Stable Image Core", "Stable Image Ultra"],
	"flux": ["Black Forest Labs", "flux-2-pro", "flux-2-klein-9b"],
}

var models: Array[String] = []
var model_index := 0
var verified := false
var simulated_transport: Callable
var _key := ""
var _http: HTTPRequest
var _worker: Thread
var _phase := ""
var _url := ""
var _until := 0
var _poll_at := 0
var _preparation_cancelled := false
var _estimated_cost := -1


func _init(id := "") -> void:
	provider_id = id
	# ComfyUI supplies its own settings. Keep a single exit from _init.
	# In Godot 4.5.2 an explicit return here retains this script and its
	# base until the unsafe script-list walk at shutdown (Godot #117975).
	if not id.is_empty():
		var settings: Array = SERVICES[id]
		destination = settings[0]
		provider_title = destination + " · Online"
		models.assign(settings.slice(1))
		online = true
		sizes.assign(SIZES)
		qualities.assign(["Provider default"])
		pick_model(0)


func pick_model(index: int) -> void:
	if busy or index < 0 or index >= models.size():
		return
	model_index = index
	model_title = models[index]
	verified = false
	max_references = 1 if provider_id == "stability" else 3
	supports_references = true
	supports_style_reference = max_references >= 2
	supports_selection = provider_id == "stability" and index == 0
	supports_transparency = provider_id == "gemini" and index == 0


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.max_redirects = 0
	_http.timeout = 180
	_http.body_size_limit = MAX_BODY
	_http.request_completed.connect(_complete)
	add_child(_http)
	set_process(false)


func connect_key(text: String) -> bool:
	var key := text.strip_edges()
	if busy or key.length() < 12 or key.length() > 512:
		return false
	for value in key.to_utf8_buffer():
		if value < 33 or value >= 127:
			return false
	_key = key
	verified = false
	return true


func disconnect_key() -> void:
	if not busy:
		_key = ""
		verified = false


func ready_to_create() -> bool:
	return not _key.is_empty()


func is_simulated() -> bool:
	return simulated_transport.is_valid()


func request_output(job: Dictionary) -> int:
	match provider_id:
		"stability":
			if not job.images.is_empty():
				return 50000
			return 30000 if model_index == 0 else 80000
		"gemini":
			if model_index == 1:
				return 67000
	return -1


func allowance_estimate(job: Dictionary) -> int:
	var estimate := request_output(job)
	return estimate if provider_id == "stability" else maxi(estimate, 250000)


func request_problem(job: Dictionary) -> String:
	if job.get("format", "png") != "png":
		return "This model returns still pictures. Use it for individual poses."
	if job.images.size() > max_references:
		return "Remove extra references. This model can use up to %d pictures here." % max_references
	if not job.images.is_empty() and provider_id == "stability" and model_index == 1:
		return "Choose Stable Image Core to edit a picture with Structure, or clear the reference to use Ultra."
	return ""


func start(request: Dictionary) -> String:
	if busy or not ready_to_create():
		return "Connect this provider before creating artwork."
	var issue := request_problem(request)
	if not issue.is_empty():
		return issue
	busy = true
	_preparation_cancelled = false
	_estimated_cost = request_output(request) if provider_id == "stability" else -1
	_worker = Thread.new()
	if _worker.start(make_request.bind(provider_id, model_title, model_index, request)) != OK:
		_worker = null
		busy = false
		return "The studio could not prepare the request."
	_until = Time.get_ticks_msec() + 240000
	set_process(true)
	announce("Preparing the artwork request", 1)
	return ""


static func make_request(id: String, model: String, index: int, job: Dictionary) -> Dictionary:
	var choice := SIZES.find(job.size)
	var aspect: String = ASPECTS[maxi(0, choice)]
	var references: Array[PackedByteArray] = []
	for picture: Image in job.images:
		var scaled := _upload(picture)
		if not scaled:
			return {"error": "A reference could not be prepared. Try a smaller picture."}
		var png := scaled.save_png_to_buffer()
		if png.is_empty() or png.size() > 6 * 1024 * 1024:
			return {"error": "This reference is too large. Try a smaller picture."}
		references.append(png)
	match id:
		"gemini":
			var content: Array[Dictionary] = [{"type": "text", "text": job.prompt}]
			for png in references:
				content.append({"type": "image", "mime_type": "image/png", "data": Marshalls.raw_to_base64(png)})
			var format := {"type": "image", "aspect_ratio": aspect, "image_size": "1K"}
			if index == 0:
				format.mime_type = "image/png"
				if job.get("background") in ["transparent", "opaque"]:
					format.background = job.background
			var payload := {"model": model, "input": content, "response_format": format, "store": false}
			return _json("https://generativelanguage.googleapis.com/v1beta/interactions", payload, ["Api-Revision: 2026-05-20"])
		"stability":
			var fields := {"prompt": job.prompt, "output_format": "png"}
			var files := {}
			var route := "generate/core" if index == 0 else "generate/ultra"
			if references.is_empty():
				fields.aspect_ratio = aspect
			else:
				files.image = references[0]
				if job.get("area", Rect2i()).has_area():
					route = "edit/inpaint"
					var mask := _stability_mask(job)
					if mask.is_empty():
						return {"error": "The selected edit area could not be prepared."}
					files.mask = mask
				else:
					route = "control/structure"
					fields.control_strength = "0.7"
			return multipart("https://api.stability.ai/v2beta/stable-image/" + route, fields, files)
		"flux":
			var extent: Vector2i = SIZES[maxi(0, choice)]
			var payload := {"prompt": job.prompt, "width": extent.x, "height": extent.y, "output_format": "png"}
			for i in references.size():
				payload["input_image" if i == 0 else "input_image_%d" % (i + 1)] = Marshalls.raw_to_base64(references[i])
			return _json("https://api.bfl.ai/v1/" + model, payload)
	return {"error": "This provider is unavailable."}


static func _upload(picture: Image) -> Image:
	var size := picture.get_size()
	var ratio := minf(1.0, 1024.0 / maxi(size.x, size.y))
	return picture if ratio == 1.0 else Art.fit_picture(picture, Vector2i((Vector2(size) * ratio).round()).max(Vector2i.ONE), 2)


static func _stability_mask(job: Dictionary) -> PackedByteArray:
	var source: Image = job.images[0]
	var upload := _upload(source)
	var ratio := Vector2(upload.get_size()) / Vector2(source.get_size())
	var area: Rect2i = job.area
	var first := Vector2i((Vector2(area.position) * ratio).floor())
	var last := Vector2i((Vector2(area.end) * ratio).ceil())
	var mask := Image.create_empty(upload.get_width(), upload.get_height(), false, Image.FORMAT_L8)
	var exact = job.get("mask")
	if exact and exact.bits:
		var pixels: Image = exact.alpha_mask(true)
		pixels.resize(maxi(1, last.x - first.x), maxi(1, last.y - first.y), Image.INTERPOLATE_NEAREST)
		for y in pixels.get_height():
			for x in pixels.get_width():
				if pixels.get_pixel(x, y).a > 0.5:
					mask.set_pixelv(first + Vector2i(x, y), Color.WHITE)
	else:
		mask.fill_rect(Rect2i(first, last - first), Color.WHITE)
	return mask.save_png_to_buffer()


static func _json(url: String, value: Dictionary, additional: Array = []) -> Dictionary:
	var headers := PackedStringArray(["Content-Type: application/json"])
	headers.append_array(PackedStringArray(additional))
	return {"url": url, "body": JSON.stringify(value).to_utf8_buffer(), "headers": headers}


static func multipart(url: String, fields: Dictionary, files: Dictionary) -> Dictionary:
	var boundary := "PixelStudio" + Crypto.new().generate_random_bytes(12).hex_encode()
	var body := PackedByteArray()
	for field in fields:
		body.append_array(("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % [boundary, field, fields[field]]).to_utf8_buffer())
	for field in files:
		body.append_array(("--%s\r\nContent-Disposition: form-data; name=\"%s\"; filename=\"reference.png\"\r\nContent-Type: image/png\r\n\r\n" % [boundary, field]).to_utf8_buffer())
		body.append_array(files[field])
		body.append_array("\r\n".to_utf8_buffer())
	body.append_array(("--%s--\r\n" % boundary).to_utf8_buffer())
	return {"url": url, "body": body, "headers": PackedStringArray(["Content-Type: multipart/form-data; boundary=" + boundary])}


func _process(_delta: float) -> void:
	if _worker and not _worker.is_alive():
		var request: Dictionary = _worker.wait_to_finish()
		_worker = null
		if _preparation_cancelled:
			_finish({"error": "Request cancelled before sending.", "unsent": true})
		elif request.has("error") or request.body.size() > MAX_BODY:
			_finish({"error": request.get("error", "The selected references are too large together."), "unsent": true})
		else:
			announce("Waiting for " + destination, 2)
			_send("submit", request.url, request.headers, request.body)
	if _poll_at > 0 and Time.get_ticks_msec() >= _poll_at:
		_poll_at = 0
		if Time.get_ticks_msec() >= _until:
			_finish({"error": "The provider is still working. Check its service before sending another request."})
		else:
			_send("poll", _url)


func _send(phase: String, url: String, headers := PackedStringArray(), data := PackedByteArray(), method := -1) -> void:
	_phase = phase
	if phase == "download":
		announce("Receiving the picture from " + destination, 3)
	else:
		match provider_id:
			"gemini": headers.append("x-goog-api-key: " + _key)
			"stability":
				headers.append("Authorization: Bearer " + _key)
				headers.append("Accept: image/*")
			"flux": headers.append("x-key: " + _key)
	if method < 0:
		method = HTTPClient.METHOD_POST if not data.is_empty() else HTTPClient.METHOD_GET
	if simulated_transport.is_valid():
		var reply: Dictionary = simulated_transport.call(phase, url, headers, method, data)
		_complete.call_deferred(reply.get("result", HTTPRequest.RESULT_SUCCESS), reply.code, PackedStringArray(), reply.body)
		return
	if _http.request_raw(url, headers, method, data) != OK:
		_finish({"error": "Could not connect to " + destination + ".", "unsent": phase == "submit"})


func _complete(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if not busy:
		return
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		var errors := {400: "The provider rejected the picture settings.", 401: "The provider did not accept these credentials.", 402: "This account needs available provider credits.", 403: "The provider denied access to this request or model.", 404: "The selected provider resource or model is unavailable.", 413: "The provider could not accept this much artwork.", 422: "The provider could not process the selected settings.", 429: "The provider has limited requests. Wait and review before trying again."}
		if code == 401 or code == 403:
			verified = false
		_finish({"error": errors.get(code, "The service did not return a usable response. Check the provider before sending again."), "rejected": code in [400, 401, 402, 403, 404, 413, 422, 429]})
		return
	if _phase == "download" or provider_id == "stability":
		for header in headers:
			if header.to_lower().begins_with("finish-reason:") and "CONTENT_FILTERED" in header.to_upper():
				_finish({"error": "The service filtered this result."})
				return
		_picture(body, {})
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary:
		_finish({"error": "The service returned an unreadable response."})
		return
	if provider_id == "gemini":
		for step in data.get("steps", []):
			if step is Dictionary and step.get("type") == "model_output":
				for part in step.get("content", []):
					if part is Dictionary and part.get("type") == "image":
						_picture(Marshalls.base64_to_raw(str(part.get("data", ""))), token_usage(data.get("usage")))
						return
		_finish({"error": "Gemini did not return a picture for this request."})
	elif _phase == "submit":
		_url = str(data.get("polling_url", ""))
		if not valid_flux_url(_url, false):
			_finish({"error": "FLUX returned an invalid status address."})
		else:
			announce("FLUX accepted the request", 2)
			_poll_at = Time.get_ticks_msec() + 750
	elif data.get("status") == "Ready":
		var value: Variant = data.get("result")
		var sample := str(value.get("sample", "")) if value is Dictionary else ""
		if not valid_flux_url(sample, true):
			_finish({"error": "FLUX returned an invalid artwork address."})
		else:
			_send("download", sample)
	elif data.get("status") in ["Pending", "Processing", "Running", "Queued"]:
		announce("Waiting in the FLUX queue" if data.status in ["Pending", "Queued"] else "FLUX is creating the picture", 2)
		_poll_at = Time.get_ticks_msec() + 1000
	else:
		_finish({"error": "FLUX stopped before returning a usable picture."})


static func token_usage(value: Variant) -> Dictionary:
	var usage := {}
	if value is Dictionary:
		for key in value:
			if key in ["total_tokens", "total_input_tokens", "total_output_tokens", "total_thought_tokens"] and (value[key] is int or value[key] is float):
				usage[key] = int(value[key])
	return usage


static func valid_flux_url(url: String, delivery: bool) -> bool:
	if not url.begins_with("https://") or url.contains("\\") or url.contains("\r") or url.contains("\n"):
		return false
	var host := url.substr(8).get_slice("/", 0)
	if delivery:
		return (host.begins_with("delivery.") or host.begins_with("delivery-")) and host.ends_with(".bfl.ai") and not host.contains("@") and not host.contains(":")
	return host in ["api.bfl.ai", "api.eu.bfl.ai", "api.us.bfl.ai"]


func _picture(bytes: PackedByteArray, usage: Dictionary) -> void:
	announce("Opening the returned picture", 3)
	var picture := decode(bytes)
	if not picture:
		_finish({"error": "The returned picture could not be read or was too large."})
		return
	verified = not is_simulated()
	_finish({"image": picture, "usage": usage, "cost": _estimated_cost})


static func decode(bytes: PackedByteArray) -> Image:
	if bytes.is_empty() or bytes.size() > MAX_BODY:
		return null
	var png := Artwork.decode_png(bytes)
	if png:
		return png
	var size := Art.jpeg_size(bytes)
	if not Artwork.valid_size(size) or not Artwork.memory_available(Artwork.pixel_bytes(size) * 3):
		return null
	var jpeg := Image.new()
	if jpeg.load_jpg_from_buffer(bytes) != OK or jpeg.get_size() != size:
		return null
	jpeg.convert(Image.FORMAT_RGBA8)
	return jpeg


func cancel() -> void:
	if _worker:
		_preparation_cancelled = true
	elif busy:
		_http.cancel_request()
		_finish({"error": "Stopped waiting. The provider may still complete or charge for the request."})


func _finish(reply: Dictionary) -> void:
	_poll_at = 0
	busy = false
	set_process(false)
	completed.emit(reply)


func _exit_tree() -> void:
	if _worker:
		_worker.wait_to_finish()
