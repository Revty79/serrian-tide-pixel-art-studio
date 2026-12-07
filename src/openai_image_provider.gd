extends "res://src/image_provider.gd"

const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/assisted_art.gd")
const BASE := "https://api.openai.com/v1/images/"
const MODEL := "gpt-image-2.6-sunburst"
const QUALITY_IDS := ["low", "medium", "high"]
const MAX_REFERENCE_SIDE := 1536
const MAX_REFERENCES := 3
const MAX_BODY_BYTES := 52 * 1024 * 1024
const RATE_TEXT := 5
const RATE_INPUT_IMAGE := 8
const RATE_OUTPUT := 30

var simulated_transport: Callable
var _key := ""
var _http: HTTPRequest
var _worker: Thread
var _phase := ""
var _cancelled := false


func _init() -> void:
	provider_id = "openai"
	provider_title = "OpenAI · Online"
	model_title = "GPT Image 2.6 Sunburst"
	destination = "OpenAI"
	online = true
	supports_references = true
	supports_style_reference = true
	supports_selection = true
	supports_transparency = true
	max_references = MAX_REFERENCES
	sizes.assign([Vector2i(1024, 1024), Vector2i(1536, 1024), Vector2i(1024, 1536)])
	qualities.assign(["Draft", "Standard", "Fine"])


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.max_redirects = 0
	_http.timeout = 300.0
	_http.body_size_limit = MAX_BODY_BYTES
	_http.use_threads = true
	_http.request_completed.connect(_response)
	add_child(_http)
	set_process(false)


func ready_to_create() -> bool:
	return not _key.is_empty()


func is_simulated() -> bool:
	return simulated_transport.is_valid()


func connect_key(value: String) -> bool:
	var key := value.strip_edges()
	if busy or key.length() < 16 or key.length() > 512:
		return false
	for symbol in key.to_ascii_buffer():
		if not (symbol in [45, 95] or (symbol >= 48 and symbol <= 57) or (symbol >= 65 and symbol <= 90) or (symbol >= 97 and symbol <= 122)):
			return false
	_key = key
	return true


func disconnect_key() -> void:
	_key = ""
	if busy:
		cancel()


func output_estimate(size: Vector2i, quality: int) -> int:
	# OpenAI's GPT Image output calculator. Amounts are millionths of a dollar.
	var units: int = [16, 24, 48][quality]
	var short_units := roundi(float(units) * mini(size.x, size.y) / maxi(size.x, size.y))
	var tokens := ceili(units * short_units * ((2000000.0 + size.x * size.y) / 4000000.0))
	return ceili(tokens * float([4.2, 3.3, 1.0][quality])) * RATE_OUTPUT


func allowance_estimate(request: Dictionary) -> int:
	var prompt: String = request.prompt
	# Image input totals are known only when OpenAI returns usage. Reserve an
	# allowance of 20,000 input tokens for each uploaded picture or mask.
	var inputs: int = request.images.size() + int(request.area.has_area())
	return output_estimate(request.size, request.quality) + prompt.to_utf8_buffer().size() * RATE_TEXT + inputs * 20000 * RATE_INPUT_IMAGE


func start(request: Dictionary) -> String:
	if busy:
		return "A request is already in progress."
	if not ready_to_create():
		return "Connect an OpenAI API key before requesting a picture."
	if request.size not in sizes or request.quality < 0 or request.quality >= QUALITY_IDS.size() or request.images.size() > MAX_REFERENCES or request.prompt.is_empty():
		return "Check the description, picture size, quality, and reference choices."
	busy = true
	_cancelled = false
	status_changed.emit("Preparing artwork for OpenAI…")
	if not _run_worker("prepare", _make_request.bind(request)):
		busy = false
		return "The studio could not prepare this request. Try closing another app."
	return ""


func _run_worker(phase: String, work: Callable) -> bool:
	_worker = Thread.new()
	_phase = phase
	if _worker.start(work) != OK:
		_worker = null
		return false
	set_process(true)
	return true


func _process(_elapsed: float) -> void:
	if _worker == null or _worker.is_alive():
		return
	var result: Dictionary = _worker.wait_to_finish()
	_worker = null
	set_process(false)
	if _cancelled:
		_finish({"error": "Stopped waiting for the picture.", "unsent": _phase == "prepare"})
	elif _phase == "decode" or result.has("error"):
		_finish(result)
	else:
		_send(result)


func _exit_tree() -> void:
	if _worker:
		_worker.wait_to_finish()


func _send(result: Dictionary) -> void:
	_phase = "sent"
	status_changed.emit("Waiting for OpenAI. You can keep drawing while you wait.")
	if simulated_transport.is_valid():
		var response: Dictionary = simulated_transport.call(result.endpoint, result.body)
		_response.call_deferred(response.code, response.http, PackedStringArray(), response.body)
		return
	var headers := PackedStringArray(["Authorization: Bearer " + _key, "Content-Type: application/json", "Accept: application/json"])
	if _http.request_raw(BASE + result.endpoint, headers, HTTPClient.METHOD_POST, result.body) != OK:
		_finish({"error": "The studio could not start the connection to OpenAI.", "unsent": true})


func _response(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not busy or _phase != "sent":
		return
	if result != HTTPRequest.RESULT_SUCCESS:
		var explanation := "The connection ended without a picture. Check your connection and the OpenAI usage page before trying again."
		if result == HTTPRequest.RESULT_TIMEOUT:
			explanation = "OpenAI took too long to answer. Check OpenAI usage before trying again."
		_finish({"error": explanation})
		return
	if not _run_worker("decode", _read_reply.bind(code, body)):
		_finish({"error": "The reply arrived, but the studio could not open it. Check OpenAI usage before trying again."})


func cancel() -> void:
	if not busy:
		return
	_cancelled = true
	if _worker == null:
		_http.cancel_request()
		_finish({"error": "Stopped waiting. OpenAI may still charge for a submitted request."})
	else:
		status_changed.emit("Stopping this request…")


func _finish(result: Dictionary) -> void:
	busy = false
	_phase = ""
	completed.emit(result)


static func _make_request(job: Dictionary) -> Dictionary:
	var size: Vector2i = job.size
	var data := {"model": MODEL, "prompt": job.prompt, "n": 1, "size": "%dx%d" % [size.x, size.y],
		"quality": QUALITY_IDS[job.quality], "background": job.background, "output_format": "png"}
	var endpoint := "generations"
	if not job.images.is_empty():
		endpoint = "edits"
		data.images = []
		for picture: Image in job.images:
			var scaled := _upload_picture(picture)
			var uri := _png_url(scaled)
			if uri.is_empty():
				return {"error": "A reference picture could not be prepared. Try a smaller picture.", "unsent": true}
			if data.images.is_empty() and job.area.has_area():
				var ratio := Vector2(scaled.get_size()) / Vector2(picture.get_size())
				var region: Rect2i = job.area
				var first := Vector2i((Vector2(region.position) * ratio).floor())
				var last := Vector2i((Vector2(region.end) * ratio).ceil())
				var mask := Art.mask_for(scaled.get_size(), Rect2i(first, last - first))
				if job.has("mask") and job.mask and job.mask.bits:
					var exact: Image = job.mask.alpha_mask(true)
					exact.resize(maxi(1, last.x - first.x), maxi(1, last.y - first.y), Image.INTERPOLATE_NEAREST)
					exact.convert(Image.FORMAT_RGBA8)
					mask.blit_rect(exact, Rect2i(Vector2i.ZERO, exact.get_size()), first)
				var mask_url := _png_url(mask)
				if mask_url.is_empty():
					return {"error": "The selected area could not be prepared for OpenAI.", "unsent": true}
				data.mask = {"image_url": mask_url}
			data.images.append({"image_url": uri})
	var body := JSON.stringify(data).to_utf8_buffer()
	if body.size() > MAX_BODY_BYTES:
		return {"error": "These references are too large to send together. Try fewer or smaller pictures.", "unsent": true}
	return {"endpoint": endpoint, "body": body}


static func _upload_picture(picture: Image) -> Image:
	var size := picture.get_size()
	var scale := minf(1.0, float(MAX_REFERENCE_SIDE) / maxi(size.x, size.y))
	if scale == 1.0:
		return picture
	var target := Vector2i((Vector2(size) * scale).round()).max(Vector2i.ONE)
	return Art.fit_picture(picture, target, 2)


static func _png_url(image: Image) -> String:
	if image == null:
		return ""
	var png := image.save_png_to_buffer()
	if png.is_empty() or png.size() > 15 * 1024 * 1024 - 32:
		return ""
	return "data:image/png;base64," + Marshalls.raw_to_base64(png)


static func _read_reply(code: int, body: PackedByteArray) -> Dictionary:
	if code != 200:
		var explanations := {
			400: "OpenAI did not accept this request. Review the description, picture size, and references.",
			401: "OpenAI did not accept this key. Replace it in OpenAI setup.",
			402: "OpenAI reported a billing problem. Check your API billing and project access.",
			403: "This OpenAI project does not have permission for the image model. Check project access or organization verification.",
			404: "The image model is unavailable to this OpenAI project. Check model access.",
			413: "OpenAI reported that the pictures are too large. Try fewer or smaller references.",
			429: "OpenAI reported a rate limit or insufficient API quota. Check usage, billing, and project limits.",
		}
		return {"error": explanations.get(code, "OpenAI could not complete this request. Check service status and usage before trying again."),
			"rejected": code in [400, 401, 402, 403, 404, 413, 429]}
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary:
		return {"error": "OpenAI returned an unreadable reply. Check OpenAI usage before trying again."}
	var cost := _usage_cost(parsed.get("usage"))
	var data: Variant = parsed.get("data")
	if data is Array and not data.is_empty() and data[0] is Dictionary:
		var payload: Variant = data[0].get("b64_json")
		if payload is String and not payload.is_empty():
			var image := Artwork.decode_png(Marshalls.base64_to_raw(payload))
			if image:
				return {"image": image, "cost": cost}
	return {"error": "OpenAI did not return a readable picture. Check OpenAI usage before trying again.", "cost": cost}


static func _usage_cost(usage: Variant) -> int:
	if not usage is Dictionary:
		return -1
	var details: Variant = usage.get("input_tokens_details")
	if not details is Dictionary or not details.has_all(["text_tokens", "image_tokens"]) or not usage.has("output_tokens"):
		return -1
	for count in [details.text_tokens, details.image_tokens, usage.output_tokens]:
		if not count is float and not count is int:
			return -1
		if count < 0 or count > 10000000:
			return -1
	return int(details.text_tokens) * RATE_TEXT + int(details.image_tokens) * RATE_INPUT_IMAGE + int(usage.output_tokens) * RATE_OUTPUT
