extends RefCounted

const Artwork = preload("res://src/artwork.gd")
const MAX_INDEX := 4 * 1024 * 1024
const MAX_IMAGES := 384 * 1024 * 1024
const MAX_RESULTS := 80

var directory: String
var allowance := 0
var allowances := {}
var calls: Array = []
var results: Array = []
var _usage_ok := true
var _results_ok := true


func _init(folder: String) -> void:
	directory = folder
	var usage := _read("usage.json")
	_usage_ok = not usage.has_error
	allowance = maxi(0, int(usage.get("allowance", 0)))
	if usage.get("allowances") is Dictionary:
		allowances = usage.allowances
	if usage.get("calls") is Array:
		calls = usage.calls.filter(func(entry: Variant) -> bool: return entry is Dictionary)
	var history := _read("results.json")
	_results_ok = not history.has_error
	if history.get("results") is Array:
		results = history.results.filter(func(entry: Variant) -> bool: return entry is Dictionary)


func _read(name: String) -> Dictionary:
	var path := directory.path_join(name)
	if not FileAccess.file_exists(path):
		return {"has_error": false}
	var file := Artwork.read_local(path, MAX_INDEX)
	var value: Variant = JSON.parse_string(file.bytes.get_string_from_utf8()) if file.has("bytes") else null
	if not value is Dictionary or value.get("version") != 1:
		return {"has_error": true}
	value.has_error = false
	return value


func set_allowance(amount: int) -> bool:
	var previous := allowance
	allowance = maxi(0, amount)
	if not _write_usage():
		allowance = previous
		return false
	return true


func allowance_for(provider: String) -> int:
	return allowance if provider == "openai" else maxi(0, int(allowances.get(provider, 0)))


func set_provider_allowance(provider: String, amount: int) -> bool:
	if provider == "openai":
		return set_allowance(amount)
	var previous := allowances.duplicate()
	allowances[provider] = maxi(0, amount)
	if not _write_usage():
		allowances = previous
		return false
	return true


func _month() -> String:
	return Time.get_date_string_from_system().left(7)


func monthly_estimate(provider := "openai") -> int:
	var total := 0
	for entry: Dictionary in calls:
		if str(entry.get("date", "")).begins_with(_month()) and entry.get("provider", "openai") == provider:
			total += int(entry.get("estimate", 0))
	return total


func last_completed_estimate() -> int:
	for index in range(calls.size() - 1, -1, -1):
		var entry: Dictionary = calls[index]
		if entry.get("status") == "Estimated from reported usage":
			return int(entry.get("estimate", 0))
	return -1


func spending_issue(estimate: int, provider := "openai") -> String:
	if not _usage_ok:
		return "The studio could not read its local spending history. Online requests are paused."
	if allowance_for(provider) == 0:
		return "Set this provider's monthly spending allowance in Manage AI Providers before sending an online request."
	if monthly_estimate(provider) + estimate > allowance_for(provider):
		return "This request would exceed this provider's local allowance. Review the provider settings or change the allowance."
	return ""


func reserve(estimate: int, provider: String, model: String) -> int:
	if not spending_issue(estimate, provider).is_empty():
		return -1
	var old := calls
	# Keep the current month's full allowance and useful recent request details.
	var month := _month()
	if calls.size() >= 1024:
		calls = calls.filter(func(entry: Dictionary) -> bool: return str(entry.get("date", "")).begins_with(month))
	calls.append({"date": Time.get_datetime_string_from_system(), "estimate": estimate, "provider": provider, "model": model, "status": "Pending or unconfirmed"})
	if not _write_usage():
		calls.pop_back()
		calls = old
		return -1
	return calls.size() - 1


func settle(index: int, reply: Dictionary) -> bool:
	if index < 0 or index >= calls.size():
		return true
	var entry: Dictionary = calls[index]
	var previous := entry.duplicate()
	var cost: int = reply.get("cost", -1)
	if cost >= 0:
		entry.estimate = cost
		entry.status = "Estimated from reported usage"
	elif reply.get("unsent", false) or reply.get("rejected", false):
		entry.estimate = 0
		entry.status = "Unsent or rejected"
	else:
		entry.status = "Reserved estimate · charge unknown"
	if not _write_usage():
		calls[index] = previous
		return false
	return true


func _write_usage() -> bool:
	return _usage_ok and _write("usage.json", {"version": 1, "allowance": allowance, "allowances": allowances, "calls": calls})


func _write(name: String, data: Dictionary) -> bool:
	var bytes := JSON.stringify(data).to_utf8_buffer()
	return bytes.size() <= MAX_INDEX and DirAccess.make_dir_recursive_absolute(directory) == OK and Artwork.write_local(directory.path_join(name), bytes) == OK


func storage_issue() -> String:
	if not _results_ok or results.size() >= MAX_RESULTS or bytes_used() >= MAX_IMAGES:
		return "Make room in local Creation history before sending a paid request. The studio needs to keep the returned artwork."
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return "The local Creation history folder is unavailable. Choose a writable location before sending a paid request."
	return ""


func add_result(picture: Image, sources: Array, metadata: Dictionary, raw_gif := PackedByteArray()) -> String:
	var original := ""
	if not raw_gif.is_empty():
		original = str(metadata.get("id", ""))
		if original.length() != 24 or not original.is_valid_hex_number(false) or Artwork.write_local(directory.path_join(original + ".gif"), raw_gif) != OK:
			return "This animation could not be stored. Use Save original GIF before leaving the result."
	if not _results_ok:
		return "The saved results list could not be read. Your new picture is still available to open in Draw Artwork."
	if results.size() >= MAX_RESULTS:
		return "The results list is full. Remove an old result to make room. This picture can still be opened in Draw Artwork."
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return "The results folder could not be opened. Save the picture from Draw Artwork to keep it."
	var items: Array[Image] = []
	if picture:
		items.append(picture)
	items.append_array(sources)
	var written: Array[String] = []
	var keys: Array[String] = []
	var storage := bytes_used()
	for image in items:
		var bytes := image.save_png_to_buffer()
		if bytes.is_empty():
			_rollback(written)
			return "The studio could not store the picture in local history. Open it in Draw Artwork to keep it."
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(bytes)
		var key := hash.finish().hex_encode()
		if not FileAccess.file_exists(_image_path(key)):
			if storage + bytes.size() > MAX_IMAGES or Artwork.write_local(_image_path(key), bytes) != OK:
				_rollback(written)
				return "There is no room to keep this result in local history. Remove old results or save it in Draw Artwork."
			written.append(key)
			storage += bytes.size()
		keys.append(key)
	var entry := metadata.duplicate(true)
	entry.date = Time.get_datetime_string_from_system()
	entry.id = metadata.get("id", Crypto.new().generate_random_bytes(12).hex_encode())
	entry.picture = keys.pop_front() if picture else ""
	entry.sources = keys
	if not original.is_empty():
		entry.gif = original
	results.push_front(entry)
	if not _write("results.json", {"version": 1, "results": results}):
		results.pop_front()
		_rollback(written)
		return "The studio could not update local history. Open the picture in Draw Artwork to keep it."
	return ""


func open_gif(key: String) -> PackedByteArray:
	if key.length() != 24 or not key.is_valid_hex_number(false):
		return PackedByteArray()
	var read := Artwork.read_local(directory.path_join(key + ".gif"), 40 * 1024 * 1024)
	return read.get("bytes", PackedByteArray())


func open_image(key: String) -> Image:
	if not _hash_name(key):
		return null
	var read := Artwork.read_local(_image_path(key), Artwork.MAX_PNG_BYTES)
	return Artwork.decode_png(read.bytes) if read.has("bytes") else null


func accept_result(id: String, destination: String, finished := Vector2i.ZERO) -> bool:
	for index in results.size():
		var entry: Dictionary = results[index]
		if entry.get("id") == id:
			var prior := entry.duplicate()
			entry.accepted = destination.left(200)
			if finished != Vector2i.ZERO:
				entry.finished_size = [finished.x, finished.y]
			if _write("results.json", {"version": 1, "results": results}):
				return true
			results[index] = prior
			break
	return false


func delete_result(id: String) -> bool:
	for index in range(results.size()):
		if results[index].get("id") == id:
			var entry: Dictionary = results.pop_at(index)
			if not _write("results.json", {"version": 1, "results": results}):
				results.insert(index, entry)
				return false
			var unused: Array = entry.get("sources", []).duplicate()
			unused.append(entry.get("picture", ""))
			for kept: Dictionary in results:
				unused = unused.filter(func(key: String) -> bool: return key != kept.get("picture") and key not in kept.get("sources", []))
			_rollback(unused)
			var original: String = str(entry.get("gif", ""))
			if original.length() == 24 and original.is_valid_hex_number(false):
				DirAccess.remove_absolute(directory.path_join(original + ".gif"))
			return true
	return false


func bytes_used() -> int:
	if not DirAccess.dir_exists_absolute(directory):
		return 0
	var total := 0
	for name in DirAccess.get_files_at(directory):
		if (name.ends_with(".png") and _hash_name(name.get_basename())) or (name.ends_with(".gif") and name.get_basename().length() == 24 and name.get_basename().is_valid_hex_number(false)):
			var file := FileAccess.open(directory.path_join(name), FileAccess.READ)
			if file:
				total += file.get_length()
	return total


func _rollback(keys: Array) -> void:
	for key: String in keys:
		if _hash_name(key):
			DirAccess.remove_absolute(_image_path(key))


func _image_path(key: String) -> String:
	return directory.path_join(key + ".png")


func _hash_name(key: String) -> bool:
	return key.length() == 64 and key.is_valid_hex_number(false)
