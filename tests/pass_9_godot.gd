extends SceneTree

func _initialize() -> void:
	_test.call_deferred()


func _test() -> void:
	var path := "res://bracken-keeper-movements.frames.json"
	var importer: Script = load("res://pixel-studio-import.gd")
	var loaded: Dictionary = importer.sprite_frames(path)
	if loaded.has("error"):
		printerr(loaded.error)
		quit(1)
		return
	var frames: SpriteFrames = loaded.frames
	var movements: Array = loaded.movements
	var first: String = movements[0].key
	var second: String = movements[1].key
	var valid: bool = frames.get_frame_count(first) == 3 and frames.get_frame_count(second) == 2 and movements[1].direction == "Facing the river"
	for index in 3:
		var texture: AtlasTexture = frames.get_frame_texture(first, index)
		var seconds := frames.get_frame_duration(first, index) / frames.get_animation_speed(first)
		valid = valid and texture.region.size == Vector2(72, 96) and absf(seconds * 1000 - [72, 110, 174][index]) < 0.01
	var backdrop := ColorRect.new()
	backdrop.color = Color("#232b3a")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)
	var title := Label.new()
	title.text = "Art imported into a separate Godot project"
	title.position = Vector2(24, 25)
	title.add_theme_font_size_override("font_size", 25)
	root.add_child(title)
	var note := Label.new()
	note.text = "Lantern sway · Front   /   River salute · Facing the river\nPNG atlas textures and independent SpriteFrames playback"
	note.position = Vector2(24, 62)
	root.add_child(note)
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2(210, 300)
	sprite.scale = Vector2.ONE * 3
	root.add_child(sprite)
	var image := Image.load_from_file("res://bracken-watch-keeper.png")
	valid = valid and image != null and image.get_size() == Vector2i(72, 96)
	if image:
		var still := Sprite2D.new()
		still.texture = ImageTexture.create_from_image(image)
		still.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		still.position = Vector2(470, 300)
		still.scale = Vector2.ONE * 3
		root.add_child(still)
	var seen := {}
	sprite.frame_changed.connect(func() -> void: seen[sprite.frame] = true)
	sprite.play(first)
	await create_timer(0.60).timeout
	valid = valid and sprite.is_playing() and seen.size() == 3
	sprite.play(second)
	await create_timer(0.24).timeout
	valid = valid and sprite.animation == second
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw(false)
		valid = valid and root.get_texture().get_image().save_jpg("res://godot-import-playback.jpg", 0.92) == OK
	print("Independent Godot: %s, %d directions/movements, timed frames %d/%d, origin %s." % [str(valid), movements.size(), frames.get_frame_count(first), frames.get_frame_count(second), loaded.origin])
	quit(0 if valid else 1)
