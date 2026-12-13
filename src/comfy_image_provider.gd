extends "res://src/web_image_provider.gd"

const NODES := ["CheckpointLoaderSimple", "CLIPTextEncode", "EmptyLatentImage", "KSampler", "VAEDecode", "VAEEncode", "LoadImage", "SaveImage", "PreviewImage", "ImageScale", "ImageScaleBy", "LatentUpscale"]
const MAX_WORKFLOW := 1024 * 1024
var endpoint := ""
var graph := {}
var prompt_node := ""
var reference_node := ""
var job_id := ""
var _current_prompt := ""
var _checking := false
var status := "Configure a server and an API workflow."
signal checked(message: String)


func _init() -> void:
	super("")
	provider_id = "comfyui"
	provider_title = "ComfyUI"
	destination = "ComfyUI"
	model_title = "Selected workflow"
	sizes.assign([Vector2i(512, 512)])
	qualities.assign(["Workflow settings"])


static func valid_endpoint(value: String) -> bool:
	var pattern := RegEx.new()
	pattern.compile("^(?:http://(?:127\\.0\\.0\\.1|localhost):[0-9]{1,5}|https://[A-Za-z0-9.-]+(?::[0-9]{1,5})?)$")
	return pattern.search(value) != null


func configure(value: String, workflow: Dictionary, text_node: String) -> String:
	if busy or not valid_endpoint(value):
		return "Use a local HTTP address such as http://127.0.0.1:8188, or a remote HTTPS address."
	var issue := validate_graph(workflow, text_node)
	if not issue.is_empty():
		return issue
	if endpoint != value:
		_key = ""
	endpoint = value
	online = endpoint.begins_with("https://") and not endpoint.begins_with("https://localhost:") and not endpoint.begins_with("https://127.0.0.1:")
	destination = "ComfyUI at " + endpoint
	graph = workflow.duplicate(true)
	prompt_node = text_node
	reference_node = ""
	verified = false
	status = "Configured locally. Check the server or review a request."
	for id in graph:
		if graph[id].class_type == "LoadImage":
			reference_node = id
	max_references = 0 if reference_node.is_empty() else 1
	supports_references = max_references == 1
	return ""


static func validate_graph(workflow: Dictionary, text_node: String) -> String:
	if workflow.is_empty() or workflow.size() > 150 or not workflow.has(text_node):
		return "Choose a ComfyUI API workflow and identify its positive text node."
	var loads := 0
	var outputs := 0
	for id in workflow:
		var node: Variant = workflow[id]
		if not node is Dictionary or node.get("class_type") not in NODES or not node.get("inputs") is Dictionary:
			return "This workflow contains a node that Pixel Art Studio cannot safely use."
		var kind: String = node.class_type
		if kind == "LoadImage":
			loads += 1
		elif kind in ["SaveImage", "PreviewImage"]:
			outputs += 1
		elif kind == "CheckpointLoaderSimple":
			var name := str(node.inputs.get("ckpt_name", ""))
			if name.is_empty() or name.contains("/") or name.contains("\\") or name.contains(":") or name.contains(".."):
				return "Choose an installed checkpoint by its name in the model folder."
	if loads > 1 or outputs < 1 or workflow[text_node].class_type != "CLIPTextEncode" or not workflow[text_node].inputs.get("text") is String:
		return "Choose one positive text node, at most one image input, and a standard image output."
	return ""


func ready_to_create() -> bool:
	return not endpoint.is_empty() and not graph.is_empty()


func request_problem(job: Dictionary) -> String:
	if job.get("format", "png") != "png":
		return "This workflow connector currently accepts still-image workflows."
	if job.images.size() != max_references:
		return "Choose one reference for the workflow's image input." if max_references == 1 else "This workflow does not have a reference input."
	return ""


func request_output(_job: Dictionary) -> int:
	return -1 if online else 0


func allowance_estimate(_job: Dictionary) -> int:
	return 250000 if online else 0


func test_connection() -> void:
	if busy or endpoint.is_empty():
		return
	_checking = true
	busy = true
	_send("check", endpoint + "/system_stats")


func start(job: Dictionary) -> String:
	if busy or not ready_to_create():
		return "Configure and test a ComfyUI workflow first."
	var issue := request_problem(job)
	if not issue.is_empty():
		return issue
	job_id = ""
	_current_prompt = job.prompt
	busy = true
	_until = Time.get_ticks_msec() + 300000
	set_process(true)
	if reference_node.is_empty():
		_submit_graph("")
	else:
		var image := _upload(job.images[0])
		if not image:
			busy = false
			return "This reference is too large to prepare."
		var data := multipart(endpoint + "/upload/image", {"type": "input", "overwrite": "false"}, {"image": image.save_png_to_buffer()})
		if data.body.size() > MAX_BODY:
			busy = false
			return "This reference is too large to upload."
		announce("Uploading the reference to ComfyUI", 1)
		_send("upload", data.url, data.headers, data.body)
	return ""


func _submit_graph(reference: String) -> void:
	var copy := graph.duplicate(true)
	copy[prompt_node].inputs.text = _current_prompt
	if not reference_node.is_empty():
		copy[reference_node].inputs.image = reference
	for node in copy.values():
		if node.class_type == "SaveImage":
			node.inputs.filename_prefix = "pixel-studio"
	var data := _json(endpoint + "/prompt", {"prompt": copy})
	announce("Sending the workflow to ComfyUI", 1)
	_send("submit", data.url, data.headers, data.body)


func _process(_delta: float) -> void:
	if _poll_at > 0 and Time.get_ticks_msec() >= _poll_at:
		_poll_at = 0
		if Time.get_ticks_msec() >= _until:
			_finish({"error": "The workflow is still on the server. Check its queue before sending another request."})
		else:
			_send("poll", endpoint + "/history/" + job_id)


func _send(phase: String, url: String, headers := PackedStringArray(), data := PackedByteArray(), method := -1) -> void:
	if online and not _key.is_empty():
		headers.append("Authorization: Bearer " + _key)
	super._send(phase, url, headers, data, method)


func _complete(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if not busy:
		return
	if _phase == "cancel":
		_finish({"error": "Stopped waiting and asked ComfyUI to remove this job if it is queued. A running job can still finish on the server."})
		return
	if result != HTTPRequest.RESULT_SUCCESS or code < 200 or code >= 300:
		var message := "ComfyUI could not complete the request. Check the server, installed nodes and model."
		if _checking:
			_finish_check(message, false)
		else:
			_finish({"error": message})
		return
	if _phase == "download":
		_picture(body, {})
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not data is Dictionary:
		if _checking:
			_finish_check("The address did not respond with ComfyUI system information.", false)
		else:
			_finish({"error": "ComfyUI did not return readable workflow information."})
		return
	match _phase:
		"check": _finish_check("The ComfyUI server responded." if data.has("system") else "This address did not respond as ComfyUI.", data.has("system"))
		"upload":
			var name := str(data.get("name", ""))
			if not _safe_file(name) or not str(data.get("subfolder", "")).is_empty() or data.get("type", "input") != "input":
				_finish({"error": "ComfyUI did not confirm the reference upload."})
			else:
				_submit_graph(name)
		"submit":
			job_id = str(data.get("prompt_id", ""))
			if not _safe_file(job_id):
				_finish({"error": "ComfyUI did not accept this workflow."})
			else:
				announce("ComfyUI accepted the job. Waiting for the result", 2)
				_poll_at = Time.get_ticks_msec() + 500
		"poll":
			if not data.has(job_id):
				_poll_at = Time.get_ticks_msec() + 850
			else:
				var record: Variant = data[job_id]
				if not record is Dictionary:
					_finish({"error": "ComfyUI returned an unreadable job."})
				else:
					_download(record)


func _download(record: Dictionary) -> void:
	for output in record.get("outputs", {}).values():
		for item in output.get("images", []):
			var filename := str(item.get("filename", ""))
			var folder := str(item.get("subfolder", ""))
			var type := str(item.get("type", ""))
			if _safe_file(filename) and filename.get_extension().to_lower() == "png" and (folder.is_empty() or _safe_file(folder)) and type in ["output", "temp"]:
				_send("download", endpoint + "/view?filename=" + filename.uri_encode() + "&subfolder=" + folder.uri_encode() + "&type=" + type)
				return
	_finish({"error": "This ComfyUI workflow did not return a supported PNG image."})


static func _safe_file(value: String) -> bool:
	var pattern := RegEx.new()
	pattern.compile("^[A-Za-z0-9_.-]{1,180}$")
	return not value.contains("..") and not value.begins_with(".") and pattern.search(value) != null


func _finish_check(message: String, okay: bool) -> void:
	_checking = false
	busy = false
	verified = okay and not is_simulated()
	status = message
	checked.emit(message)


func cancel() -> void:
	if not busy or _checking:
		return
	_http.cancel_request()
	_poll_at = 0
	if job_id.is_empty():
		_finish({"error": "Stopped waiting. Check the server queue for any submitted job."})
	else:
		var data := _json(endpoint + "/queue", {"delete": [job_id]})
		_send("cancel", data.url, data.headers, data.body)
