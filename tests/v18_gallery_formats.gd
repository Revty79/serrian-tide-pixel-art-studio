extends SceneTree

# Use an isolated folder of synthetic regression fixtures from the earlier passes.
const Reader = preload("res://src/gallery_reader.gd")
const Guard = preload("res://src/conversion_task.gd")
const FORMATS := ["pixelbuild", "pixelcharacter", "pixelpiece", "pixelassembly", "pixelcollection",
	"pixelmotion", "pixelstudio", "pixelrig", "pixelfit", "gif", "png"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--testing-profile" not in args or "--artwork-home" not in args or "--samples" not in args:
		quit(2)
		return
	var folder := args[args.find("--samples") + 1]
	var observed := {}
	var errors := 0
	for file in DirAccess.get_files_at(folder):
		var ext := file.get_extension()
		if ext not in FORMATS:
			continue
		var path := folder.path_join(file)
		var before := FileAccess.get_sha256(path)
		var thumb := Reader.load_picture(path, false, Guard.new())
		var info := Reader.load_picture(path, true, Guard.new())
		var ok := thumb.has("image") and info.has("image") and FileAccess.get_sha256(path) == before
		if ok:
			var size: Vector2i = thumb.image.get_size()
			ok = maxi(size.x, size.y) <= 160 and not info.image.is_empty()
			if ext == "gif":
				ok = ok and info.frames.size() > 1 and info.frames.size() == info.times.size()
			if ext == "png":
				ok = ok and "Sprite sheet" in info.notes
		if not ok:
			printerr("FAIL ", file, " ", info.get("error", "Preview, metadata or file changed"))
			errors += 1
			continue
		observed[ext] = true
		print("PASS ", file, " ", info.notes.get_slice("\n", 0))
	for ext in FORMATS:
		if not observed.has(ext):
			printerr("Missing preview for ", ext)
			errors += 1
	print("GALLERY_FORMATS ", observed.size(), " errors=", errors)
	quit(1 if errors else 0)
