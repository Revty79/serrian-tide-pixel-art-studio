extends SceneTree

# A normal exit must succeed even when nothing reaches _ready. Check the
# native process exit as well as this message. No user files or network I/O.
const Studio = preload("res://studio.tscn")
const Web = preload("res://src/web_image_provider.gd")
const Comfy = preload("res://src/comfy_image_provider.gd")


func _initialize() -> void:
	var valid := Studio.can_instantiate()
	for key in ["gemini", "stability", "flux", "comfyui"]:
		var provider = Comfy.new() if key == "comfyui" else Web.new(key)
		valid = valid and provider.provider_id == key and not provider.busy
		valid = valid and provider.online == (key != "comfyui") and not provider.sizes.is_empty()
		provider.free()
	print("PROVIDER_LOAD ", "PASS" if valid else "FAIL")
	quit(0 if valid else 1)
