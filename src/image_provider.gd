extends Node

signal completed(result: Dictionary)
signal status_changed(status: String)

# Providers return images in the drawing engine's RGBA format. The shared
# workspace owns prompts, sources, previews, history, and acceptance.
var provider_id := ""
var provider_title := ""
var model_title := ""
var destination := ""
var online := false
var supports_references := false
var supports_style_reference := false
var supports_selection := false
var supports_transparency := false
var supports_animation := false
var max_references := 0
var sizes: Array[Vector2i] = []
var qualities: Array[String] = []
var busy := false
var status_part := 2
var status_done := 0
var status_total := 0


# Counts describe this particular part of the job, never the whole request.
func announce(text: String, part: int, done := 0, total := 0) -> void:
	status_part = part
	status_done = done
	status_total = total
	status_changed.emit(text)


func ready_to_create() -> bool:
	return false


func output_estimate(_size: Vector2i, _quality: int) -> int:
	return 0


func allowance_estimate(_request: Dictionary) -> int:
	return 0


func request_problem(_request: Dictionary) -> String:
	return ""


func request_output(request: Dictionary) -> int:
	return output_estimate(request.size, request.quality)


func is_simulated() -> bool:
	return false


func start(_request: Dictionary) -> String:
	return "This artwork service is unavailable."


func cancel() -> void:
	pass
