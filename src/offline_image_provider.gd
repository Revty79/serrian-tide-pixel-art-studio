extends "res://src/image_provider.gd"

const Artwork = preload("res://src/artwork.gd")
const Art = preload("res://src/assisted_art.gd")
const Catalog = preload("res://src/offline_catalog.gd")
const Hardware = preload("res://src/offline_hardware.gd")
const Installation = preload("res://src/offline_install.gd")
const MAX_RUN_MS := 20 * 60 * 1000

signal stop_failed

var installation: Installation
var model_id: String
var working_directory := ""
var last_device := ""
var last_elapsed_ms := 0
var _worker: Thread
var _pid := -1
var _scratch := ""
var _output := ""
var _started := 0
var _channels: Array[FileAccess] = []
var _tails := ["", ""]
var _progress := RegEx.create_from_string(r"\|[=> ]{10,80}\| +([0-9]{1,5})/([0-9]{1,5}) - +[0-9.]+(?:s/it|it/s)")
var _drawing_steps := 0
var _drawing_started := false
var _next_read := 0
var _timeout := false
var _stop := false
var _is_test := false


func _init(manager: Installation, id: String) -> void:
	installation = manager
	model_id = id
	var model: Dictionary = Catalog.MODELS[id]
	provider_id = id
	provider_title = model.title + " · Offline"
	model_title = model.title
	qualities.assign(["Draft", "Standard", "Fine"])
	sizes.assign(model.sizes)
	supports_references = true
	max_references = 1
	supports_style_reference = false


func _ready() -> void:
	set_process(false)


func ready_to_create() -> bool:
	return Hardware.windows_supported() and installation.model_ready(model_id) and installation.runtime_ready(installation.backend)


func start(job: Dictionary) -> String:
	if busy or installation.busy or installation.generating:
		return "Wait for the local installation or picture already in progress."
	if not ready_to_create():
		return "Install the model and processing option in Offline AI before starting."
	if job.size not in sizes or job.quality < 0 or job.quality >= qualities.size() or job.images.size() > max_references:
		return "Choose a supported picture size, quality, and number of source pictures."
	if job.get("mode", 0) in [3, 5] or job.get("background") == "transparent":
		return "This model supports descriptions and whole-picture changes with a solid background."
	var cpu_memory := int(OS.get_memory_info().get("free", 0))
	var model: Dictionary = Catalog.MODELS[model_id]
	if cpu_memory > 0 and cpu_memory < int(model.available_gib) * Catalog.GIB:
		return "Close other apps to free system memory, or choose the lighter model."
	var problem := Hardware.model_problem(model_id, installation.hardware, installation.backend) if not installation.hardware.is_empty() else ""
	if not problem.is_empty():
		return problem
	var base := working_directory if not working_directory.is_empty() else installation.directory.path_join("work")
	_scratch = base.path_join(Crypto.new().generate_random_bytes(12).hex_encode())
	if DirAccess.make_dir_recursive_absolute(_scratch) != OK:
		_scratch = ""
		return "The studio could not open temporary space for the local picture. Check available storage."
	_output = _scratch.path_join("result.png")
	_started = Time.get_ticks_msec()
	_drawing_steps = model.steps[job.quality]
	_drawing_started = false
	_next_read = 0
	_timeout = false
	_stop = false
	_is_test = job.get("installation_test", false)
	busy = true
	installation.generating = true
	installation.changed.emit()
	_worker = Thread.new()
	var file := installation.model_file(model_id)
	var exe := installation.executable(installation.backend)
	var hardware := installation.hardware.duplicate(true)
	if _worker.start(_prepare.bind(job, file, exe, installation.backend, hardware, _scratch, _output)) != OK:
		_worker = null
		_cleanup()
		busy = false
		installation.generating = false
		installation.changed.emit()
		return "The studio could not start the local model. Try closing other apps."
	announce("Checking the local model and reference" if not job.images.is_empty() else "Checking the local model", 1)
	set_process(true)
	return ""


func _process(_delta: float) -> void:
	if _worker != null:
		if _worker.is_alive():
			return
		var ready: Dictionary = _worker.wait_to_finish()
		_worker = null
		if _stop:
			_finish({"error": "Local generation cancelled. Your artwork is unchanged."})
		elif ready.has("error"):
			_finish(ready)
		else:
			last_device = ready.device
			# Read both streams without blocking the editor. Only measured
			# counts reach the UI. Do not log the runtime output.
			var child := OS.execute_with_pipe(ready.executable, ready.arguments, false)
			_pid = child.get("pid", -1)
			if _pid < 0:
				_finish({"error": "The verified local runtime could not start. Reinstall it from Offline AI or check the graphics driver."})
			else:
				_channels.assign([child.stdio, child.stderr])
				announce("Starting the model on " + _device_label(), 1)
		return
	if _pid < 0:
		return
	var now := Time.get_ticks_msec()
	var alive := OS.is_process_running(_pid)
	if now >= _next_read or not alive:
		_next_read = now + 80
		_read_progress()
	if alive:
		if now - _started > MAX_RUN_MS and not _stop and not _timeout:
			_timeout = true
			cancel()
		return
	var code := OS.get_process_exit_code(_pid)
	_pid = -1
	if _stop:
		_finish({"error": "The local model took longer than 20 minutes. Try Draft quality or the lighter model." if _timeout else "Local generation cancelled. Your artwork is unchanged."})
		return
	if code != 0:
		_finish({"error": "The local model could not finish this picture. Try Draft quality, close other apps, or test the runtime in Offline AI."})
		return
	announce("Opening the finished picture", 3)
	var read := Artwork.read_local(_output, Artwork.MAX_PNG_BYTES)
	var picture := Artwork.decode_png(read.bytes) if read.has("bytes") else null
	if picture == null:
		_finish({"error": "The local model finished without a readable picture. Try testing its installation."})
		return
	_finish({"image": picture, "device": last_device})


func _device_label() -> String:
	return "the CPU" if last_device == "CPU" else "the graphics card"


func _read_progress() -> void:
	for index in _channels.size():
		var bytes := _channels[index].get_buffer(16384)
		if bytes.is_empty() or _stop:
			continue
		# A progress line may span two reads and use a carriage return.
		var text: String = _tails[index] + bytes.get_string_from_ascii()
		var end := 0
		for entry in _progress.search_all(text):
			end = entry.get_end()
			_report_step(int(entry.get_string(1)), int(entry.get_string(2)))
		_tails[index] = text.substr(end).right(128)


func _report_step(done: int, steps: int) -> void:
	if done < 1 or done > steps:
		return
	# SDXL can prepare and finish in tiles. Image edits use fewer drawing
	# steps than a fresh generation. Use the actual denominator in each case.
	if steps > _drawing_steps:
		announce("Finishing the picture" if _drawing_started else "Preparing the reference", 3 if _drawing_started else 1, done, steps)
	else:
		_drawing_started = true
		announce("Drawing on " + _device_label(), 2, done, steps)
		if done == steps:
			announce("Finishing the picture on " + _device_label(), 3)


func cancel() -> void:
	if not busy or _stop:
		return
	_stop = true
	if _pid >= 0 and OS.is_process_running(_pid):
		if OS.kill(_pid) != OK and OS.is_process_running(_pid):
			_stop = false
			stop_failed.emit()
			return
	# Keep the job active until the child exits or preparation returns.
	announce("Stopping the local request…", status_part)


func _exit_tree() -> void:
	if _pid >= 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	if _worker:
		_worker.wait_to_finish()
	_cleanup()


func _finish(reply: Dictionary) -> void:
	last_elapsed_ms = Time.get_ticks_msec() - _started
	_pid = -1
	_cleanup()
	set_process(false)
	busy = false
	installation.generating = false
	installation.changed.emit()
	reply.installation_test = _is_test
	completed.emit(reply)


func _cleanup() -> void:
	_channels.clear()
	_tails = ["", ""]
	if _scratch.is_empty():
		return
	for item in ["source.png", "result.png"]:
		var path := _scratch.path_join(item)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(_scratch)
	_scratch = ""


static func _prepare(job: Dictionary, model: String, executable: String, backend: String, hardware: Dictionary, scratch: String, output: String) -> Dictionary:
	var device := "CPU"
	if backend == "vulkan":
		var devices := []
		if OS.execute(executable, PackedStringArray(["--list-devices"]), devices) != OK or devices.is_empty():
			return {"error": "The runtime could not find a Vulkan graphics card. Check the driver or explicitly choose the computer processor."}
		device = _choose_vulkan(str(devices[0]), hardware.get("graphics", []))
		if device.is_empty():
			return {"error": "No Vulkan graphics card is available for this runtime. Choose the processor or update the driver."}
	var size: Vector2i = job.size
	var prompt: String = str(job.prompt).replace("<", "(").replace(">", ")").left(4000)
	var model_info: Dictionary = Catalog.MODELS[job.provider]
	var steps: int = model_info.steps[job.quality]
	var args := PackedStringArray(["--mode", "img_gen", "--model", model, "--prompt", prompt, "--output", output,
		"--width", str(size.x), "--height", str(size.y), "--steps", str(steps), "--seed", str(job.get("seed", randi() & 0x7fffffff)),
		"--backend", device.to_lower(), "--sampling-method", "euler_a", "--cfg-scale", "7",
		"--threads", str(clampi(OS.get_processor_count() / 2, 2, 8)), "--log-level", "error"])
	var avoid := str(job.options.get("Details to avoid", "")).replace("<", "(").replace(">", ")").strip_edges().left(300)
	if not avoid.is_empty():
		args.append_array(PackedStringArray(["--negative-prompt", avoid]))
	if backend == "vulkan" and job.provider == "sdxl":
		args.append_array(PackedStringArray(["--flash-attn", "off,diffusion=on", "--vae-tiling", "--max-vram", "6"]))
	if not job.images.is_empty():
		var source: Image = Art.fit_picture(job.images[0], size, 1)
		if source == null:
			return {"error": "There is not enough room to prepare the source picture. Try a smaller picture."}
		var input_path := scratch.path_join("source.png")
		if source.save_png(input_path) != OK:
			return {"error": "The local source picture could not be written. Check available storage."}
		var amount := "0.72" if job.options.get("reinterpret", false) else "0.55"
		args.append_array(PackedStringArray(["--init-img", input_path, "--strength", amount]))
	return {"executable": executable, "arguments": args, "device": device}


static func _choose_vulkan(output: String, adapters: Array) -> String:
	var best := ""
	var best_bytes := -1
	for line in output.split("\n", false):
		var fields := line.strip_edges().split("\t", false, 1)
		if fields.size() != 2 or not fields[0].begins_with("Vulkan"):
			continue
		var memory := 0
		for adapter: Dictionary in adapters:
			if str(adapter.name).to_lower() in fields[1].to_lower():
				memory = maxi(memory, int(adapter.dedicated))
		if memory > best_bytes:
			best = fields[0]
			best_bytes = memory
	return best
