extends SceneTree

const Art = preload("res://src/artwork.gd")
var opened := Semaphore.new()
var failed := 0
var checks := 0


func read_thumbnail(path: String) -> bool:
	var reader := FileAccess.open(path, FileAccess.READ)
	opened.post()
	if not reader:
		return false
	OS.delay_msec(45)
	reader.close()
	return true


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		print("FAIL ", label)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--artwork-home")
	if not args.has("--testing-profile") or i < 0 or i + 1 >= args.size():
		quit(2)
		return
	var home := args[i + 1].replace("\\", "/")
	if not home.is_absolute_path() or DirAccess.dir_exists_absolute(home) or DirAccess.make_dir_recursive_absolute(home) != OK:
		quit(2)
		return
	var drawing := preload("res://src/demo_art.gd").landscape()
	var path := home.path_join("Editable.pixelstudio")
	check(drawing.save_project(path) == OK, "Original")
	var original := FileAccess.get_sha256(path)
	drawing.set_palette_color(Color.RED)
	var reader := Thread.new()
	if reader.start(read_thumbnail.bind(path)) != OK:
		quit(2)
		return
	opened.wait()
	var start := Time.get_ticks_msec()
	var error := drawing.save_project(path)
	print("V190 save while reading ", error_string(error), " ms ", Time.get_ticks_msec() - start)
	check(reader.wait_to_finish(), "Reader opened")
	check(error == OK, "Saved through a short read")
	check(Art.load_project(path).has("document") and FileAccess.get_sha256(path) != original, "New revision readable")
	var last := FileAccess.get_sha256(path)
	var held := FileAccess.open(path, FileAccess.READ)
	drawing.set_palette_color(Color.BLUE)
	start = Time.get_ticks_msec()
	error = drawing.save_project(path)
	print("V190 persistent read ", error_string(error), " ms ", Time.get_ticks_msec() - start)
	check(held != null and error != OK and Time.get_ticks_msec() - start < 2000, "Busy destination returns a bounded failure")
	held.close()
	check(FileAccess.get_sha256(path) == last, "Original still available")
	check(DirAccess.get_files_at(home).size() == 1, "Temporary copy cleaned")
	check(drawing.save_project(path) == OK and Art.load_project(path).has("document"), "Can save once free")
	print("LOCK_RESULT ", checks, " checks, ", failed, " failures")
	quit(1 if failed else 0)

