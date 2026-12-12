extends FileDialog

const Reader = preload("res://src/gallery_reader.gd")
const Preview = preload("res://src/gallery_preview.gd")
const Guard = preload("res://src/conversion_task.gd")
const Files = preload("res://src/library_files.gd")
const Drawing = preload("res://src/artwork.gd")
const Renderer = preload("res://src/anatomy_render.gd")
const UI = preload("res://src/studio_style.gd")
const PAGE := 60
const CACHE := 96
const SIZES := [80, 120, 160]

var studio
var prefs := ConfigFile.new()
var prefs_path := ""
var workflow := ""
var allowed := []
var folder := ""
var history := []
var cursor := -1
var rows := []
var filtered := []
var cards := {}
var cache := {}
var stamps := {}
var recheck := 0.0
var chosen := PackedStringArray()
var page := 0
var pending := {}
var guard := Guard.new()
var worker: Thread
var job := {}
var renderer: Renderer
var rendering := false
var scan_needed := false
var detail_needed := ""
var detail := {}
var playing := false
var frame := 0
var elapsed := 0.0
var grid := GridContainer.new()
var scroll := ScrollContainer.new()
var picture := Preview.new()
var address := LineEdit.new()
var search := LineEdit.new()
var places := OptionButton.new()
var types := OptionButton.new()
var sort_order := OptionButton.new()
var layout := OptionButton.new()
var sizes := OptionButton.new()
var notes := UI.wrapped("Select artwork for a closer look.")
var summary := UI.label("", 13)
var play: Button
var open_button: Button
var pin: Button
var star: Button
var mode_multi := false
var actual_button: Button


static func extensions(filter: String) -> Array:
	var result := []
	for line in filter.split("\n"):
		for part in line.get_slice(";", 0).split(","):
			var ext := part.strip_edges().trim_prefix("*.").to_lower()
			if (Files.TYPE.has(ext) or Reader.TYPES.has(ext)) and ext not in result:
				result.append(ext)
	return result


func present(owner_studio, heading: String, filter: String, multi: bool, handle: Callable, parent: Node) -> void:
	studio = owner_studio
	mode_multi = multi
	allowed = extensions(filter)
	workflow = (studio._workspace + " / " + heading).sha256_text()
	prefs_path = studio._artwork_locations().data.path_join("gallery.cfg")
	prefs.load(prefs_path)
	access = ACCESS_FILESYSTEM
	file_mode = FILE_MODE_OPEN_FILES if multi else FILE_MODE_OPEN_FILE
	filters = filter.split("\n", false)
	title = heading
	parent.add_child(self)
	if studio.practice_session:
		root_subfolder = studio.personal_folder
	var done := func(value: Variant) -> void:
		hide()
		queue_free()
		handle.call(value)
	if multi:
		files_selected.connect(done)
	else:
		file_selected.connect(done)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)
	for child in get_vbox().get_children():
		if child is Control:
			child.hide()
	get_ok_button().hide()
	get_cancel_button().hide()
	var box := UI.column(get_vbox(), 8)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var nav := UI.row(box, 5)
	for entry in [["Back", _travel.bind(-1)], ["Forward", _travel.bind(1)], ["Up", _parent_folder], ["Artwork", _home], ["Refresh", refresh]]:
		nav.add_child(UI.button(entry[0], entry[0], entry[1]))
	places.fit_to_longest_item = false
	places.clip_text = true
	places.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.add_child(places)
	places.item_selected.connect(func(i): navigate(places.get_item_metadata(i)))
	pin = UI.button("Favorite folder", "Keep this folder in Places.", _favorite.bind(true))
	nav.add_child(pin)
	nav.add_child(UI.button("By filename…", "Use the standard file chooser.", _standard.bind(heading, filter, handle, parent)))
	var bar := UI.row(box)
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address.placeholder_text = "Enter a folder path"
	address.text_submitted.connect(navigate)
	bar.add_child(address)
	bar.add_child(UI.button("Go", "Visit this folder.", func(): navigate(address.text)))
	var tools := UI.row(box, 6)
	search.placeholder_text = "Search this view"
	search.clear_button_enabled = true
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(search)
	search.text_changed.connect(func(_text): _filter())
	types.add_item("All matching types")
	for ext in allowed:
		types.add_item(Reader.kind("x." + ext) + " (." + ext + ")")
	types.fit_to_longest_item = false
	types.clip_text = true
	types.custom_minimum_size.x = 170
	tools.add_child(types)
	types.item_selected.connect(func(_i): _filter())
	for group in [[sort_order, "sort", ["Name A–Z", "Newest", "Type"], 0], [layout, "layout", ["Grid", "List"], 0], [sizes, "size", ["Small", "Medium", "Large"], 1]]:
		var choice: OptionButton = group[0]
		for option in group[2]:
			choice.add_item(option)
		choice.select(clampi(int(prefs.get_value("view", group[1], group[3])), 0, choice.item_count - 1))
		tools.add_child(choice)
		choice.item_selected.connect(_setting.bind(group[1]))
	var body := UI.row(box, 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	scroll.resized.connect(_columns)
	var right := UI.column(body, 6)
	right.custom_minimum_size.x = 292
	right.add_child(picture)
	var controls := UI.row(right, 4)
	play = UI.button("Play", "Play this preview.", _play)
	play.disabled = true
	controls.add_child(play)
	actual_button = UI.button("1:1", "Show one screen pixel per artwork pixel.", func(): _show_still(true))
	controls.add_child(actual_button)
	controls.add_child(UI.button("Fit", "Show all of the picture.", func(): _show_still(false)))
	star = UI.button("Favorite", "Save this file in Favorites.", _favorite.bind(false))
	controls.add_child(star)
	var details := ScrollContainer.new()
	details.custom_minimum_size.y = 112
	details.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(details)
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(notes)
	var footer := UI.row(box)
	footer.add_child(UI.button("Previous", "Previous page.", _page.bind(-1)))
	footer.add_child(summary)
	footer.add_child(UI.button("Next", "Next page.", _page.bind(1)))
	UI.spacer(footer)
	footer.add_child(UI.button("Cancel", "Leave without choosing.", queue_free))
	open_button = UI.button("Add selected" if multi else "Open selected", "Use your selection.", _open_selected, "primary")
	footer.add_child(open_button)
	studio._library._ensure_catalog()
	_places()
	var start: String = prefs.get_value("folders", workflow, studio._artwork_folder)
	navigate(start if _allowed(start) and DirAccess.dir_exists_absolute(start) else studio._artwork_folder)
	popup_centered_clamped(Vector2i(1210, 760), 0.93)
	search.grab_focus.call_deferred()


func _standard(heading: String, filter: String, handle: Callable, parent: Node) -> void:
	hide()
	studio._standard_picker(heading, filter, file_mode, handle, "", parent, folder if not folder.begins_with("@") else studio._artwork_folder)
	queue_free()


func _setting(index: int, key: String) -> void:
	prefs.set_value("view", key, index)
	_save()
	_filter()


func _save() -> void:
	if Drawing.write_local(prefs_path, prefs.encode_to_text().to_utf8_buffer()) != OK:
		notes.text = "Could not remember this choice. Check your artwork folder permissions."


func _places() -> void:
	places.clear()
	for entry in [["Places & projects", studio._artwork_folder], ["Artwork Library", "@library"], ["Recent artwork", "@recent"], ["Favorites", "@favorites"], ["Reusable artwork", "@reusable"]]:
		_place(entry[0], entry[1])
	var catalog = studio._library.catalog
	for project in catalog.projects:
		_place("Project · " + project.name, "@project/" + project.id)
	for group in catalog.collections:
		_place("Collection · " + group.name, "@collection/" + group.id)
	for path in prefs.get_value("favorites", "folders", []):
		_place("Folder · " + path, path)
	if not studio.practice_session:
		for i in DirAccess.get_drive_count():
			var drive := DirAccess.get_drive_name(i)
			_place(drive, drive + "/")


func _place(label: String, path: String) -> void:
	places.add_item(label)
	places.set_item_metadata(places.item_count - 1, path)


func _allowed(path: String) -> bool:
	if not path.is_absolute_path():
		return false
	if studio.practice_session:
		var home := Files.key(studio.personal_folder)
		var target := Files.key(path)
		if target != home and not target.begins_with(home + "/"):
			return false
		while target != home:
			var directory := DirAccess.open(target.get_base_dir())
			if not directory or directory.is_link(target.get_file()) or target.get_base_dir() == target:
				return false
			target = target.get_base_dir()
	return true


func _favorite(directory: bool) -> void:
	if not directory and chosen.is_empty():
		return
	var path := folder if directory else chosen[-1]
	var key := "folders" if directory else "files"
	var saved: Array = prefs.get_value("favorites", key, [])
	if path in saved:
		saved.erase(path)
	else:
		saved.append(path)
	prefs.set_value("favorites", key, saved)
	_save()
	_places()
	_buttons()


func _buttons() -> void:
	pin.disabled = folder.begins_with("@")
	pin.text = "Unpin folder" if folder in prefs.get_value("favorites", "folders", []) else "Favorite folder"
	open_button.disabled = chosen.is_empty()
	star.disabled = chosen.is_empty()
	star.text = "Unfavorite" if not chosen.is_empty() and chosen[-1] in prefs.get_value("favorites", "files", []) else "Favorite"
	if mode_multi:
		open_button.text = "Add selected (%d)" % chosen.size()


func _home() -> void:
	navigate(studio._artwork_folder)


func _parent_folder() -> void:
	if not folder.begins_with("@"):
		var parent := folder.get_base_dir()
		if parent != folder and not parent.is_empty():
			navigate(parent)


func _travel(step: int) -> void:
	if cursor + step >= 0 and cursor + step < history.size():
		cursor += step
		navigate(history[cursor], false)


func navigate(path: String, remember := true) -> void:
	path = path.strip_edges().replace("\\", "/").simplify_path()
	if not path.begins_with("@") and not _allowed(path):
		notes.text = "Choose an available folder or use Artwork."
		return
	if remember and folder != path:
		history.resize(cursor + 1)
		history.append(path)
		cursor += 1
	folder = path
	search.clear()
	types.select(0)
	address.text = path
	places.select(0)
	for i in places.item_count:
		if places.get_item_metadata(i) == path and path.begins_with("@"):
			places.select(i)
			address.text = places.get_item_text(i)
	refresh()


func refresh() -> void:
	rows.clear()
	cache.clear()
	_filter()
	if not folder.begins_with("@"):
		scan_needed = true
		summary.text = "Looking in this folder…"
		return
	scan_needed = false
	var paths := {}
	var catalog = studio._library.catalog
	var ids: Array = catalog.items.keys()
	if folder.begins_with("@project/"):
		ids = catalog.project_items(folder.get_file())
	if folder.begins_with("@collection/"):
		ids = catalog.collection_items(folder.get_file())
	if folder == "@favorites":
		for path in prefs.get_value("favorites", "files", []):
			paths[path] = 0
	if folder == "@recent":
		var rank := 0
		for path in prefs.get_value("view", "recent", []):
			paths[path] = 9999999999 - rank
			rank += 1
		for row in studio._recent:
			if not paths.has(row.path):
				paths[row.path] = 9999999900
	if folder == "@reusable":
		var pieces = studio._components.library
		for record in pieces.records:
			paths[pieces._file(record.asset.id)] = 0
		ids = []
	for id in ids:
		if not catalog.items.has(id):
			continue
		var entry: Dictionary = catalog.items[id]
		if entry.get("archived", false) or (folder == "@favorites" and not entry.favorite) or (folder == "@recent" and not entry.recent):
			continue
		if not paths.has(entry.path):
			paths[entry.path] = entry.get("recent" if folder == "@recent" else "modified", 0)
	for path in paths:
		if Files.extension(path) in allowed and _allowed(path):
			var entry: Dictionary = catalog.items.get(catalog.identified(path), {})
			rows.append({"path": path, "name": entry.get("name", path.get_file()), "folder": false, "time": paths[path]})
	_filter()

func _filter() -> void:
	var query := search.text.strip_edges().to_lower()
	filtered = rows.filter(func(row):
		return (query.is_empty() or query in row.name.to_lower() or query in row.path.get_file().to_lower()) and (row.folder or types.selected <= 0 or Files.extension(row.path) == allowed[types.selected - 1]))
	filtered.sort_custom(func(a,b):
		if a.folder != b.folder:
			return a.folder
		if (sort_order.selected == 1 or folder == "@recent") and a.time != b.time:
			return a.time > b.time
		if sort_order.selected == 2 and Reader.kind(a.path) != Reader.kind(b.path):
			return Reader.kind(a.path) < Reader.kind(b.path)
		return a.name.naturalnocasecmp_to(b.name) < 0)
	page = 0
	_page(0)


func _columns() -> void:
	grid.columns = 1 if layout.selected == 1 else maxi(1, int((scroll.size.x - 16) / (SIZES[sizes.selected] + 34)))


func _cancel() -> void:
	guard.cancel()
	guard = Guard.new()
	if renderer:
		renderer.stop()


func _page(step: int) -> void:
	_cancel()
	page = clampi(page + step, 0, maxi(0, (filtered.size() - 1) / PAGE))
	scroll.scroll_vertical = 0
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	cards.clear()
	stamps.clear()
	pending.clear()
	chosen.clear()
	detail_needed = ""
	detail = {}
	_show_still()
	play.disabled = true
	notes.text = "Choose a picture. Double-click a folder to look inside." if not mode_multi else "Select several files on this page, then choose Add selected."
	_buttons()
	summary.text = "%d entries%s · %d / %d" % [filtered.size(), " (limit)" if rows.size() >= 20000 else "", page + 1, maxi(1, ceili(filtered.size() / float(PAGE)))]
	_columns()
	for row in filtered.slice(page * PAGE, (page + 1) * PAGE):
		var list := layout.selected == 1
		var side: int = SIZES[sizes.selected]
		var label: String = row.name
		if not row.folder:
			var kind := Reader.kind(row.path)
			if Files.extension(row.path) in ["gif", "pixelmotion"]:
				label = "▶ " + label
			if list:
				label += "    ·    " + kind + ("    ·    " + Time.get_datetime_string_from_unix_time(row.time, true).left(10) if row.time > 0 and row.time < 9000000000 else "")
		var card := UI.button(label, row.path, _select.bind(row.path))
		card.clip_text = true
		card.toggle_mode = true
		card.icon = UI.icon("folder" if row.folder else "file")
		if not row.folder:
			card.tooltip_text = Reader.kind(row.path) + " · " + row.path
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT if list else HORIZONTAL_ALIGNMENT_CENTER
		card.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if list else HORIZONTAL_ALIGNMENT_CENTER
		card.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER if list else VERTICAL_ALIGNMENT_TOP
		card.expand_icon = true
		card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		card.add_theme_constant_override("icon_max_width", side if not list else side / 2)
		card.custom_minimum_size = Vector2(0, side / 2 + 18 if list else side + 46)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		cards[row.path] = card
		if not row.folder:
			pending[row.path] = true
		card.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
				if row.folder:
					navigate.call_deferred(row.path)
				else:
					if not chosen.has(row.path):
						chosen.append(row.path)
					_open_selected.call_deferred()
			elif event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
				if row.folder:
					navigate.call_deferred(row.path)
				elif row.path in chosen:
					_open_selected.call_deferred()
		)


func _select(path: String) -> void:
	if not cards.has(path):
		return
	if DirAccess.dir_exists_absolute(path):
		navigate(path)
		return
	if not mode_multi:
		chosen.clear()
	if path in chosen:
		chosen.remove_at(chosen.find(path))
	else:
		chosen.append(path)
	for key in cards:
		cards[key].button_pressed = key in chosen
	_buttons()
	_cancel()
	detail = {}
	_show_still()
	play.disabled = true
	detail_needed = "" if chosen.is_empty() else chosen[-1]
	notes.text = "Preparing preview…\n" + detail_needed


func _open_selected() -> void:
	if chosen.is_empty():
		return
	var recent: Array = prefs.get_value("view", "recent", [])
	for path in chosen:
		if not _allowed(path) or not FileAccess.file_exists(path) or Files.extension(path) not in allowed:
			notes.text = "This artwork is unavailable. Refresh and select it again."
			return
		recent.erase(path)
		recent.push_front(path)
	prefs.set_value("view", "recent", recent.slice(0, 50))
	_save()
	if mode_multi:
		files_selected.emit(chosen)
	else:
		file_selected.emit(chosen[0])


func _show_still(one := false) -> void:
	playing = false
	play.text = "Play"
	picture.reset(one)
	picture.show_image(detail.get("image"))


func _play() -> void:
	playing = not playing
	play.text = "Pause" if playing else "Play"
	picture.reset()


func _process(delta: float) -> void:
	if not visible or is_queued_for_deletion():
		return
	recheck += delta
	if recheck >= 2.0 and not worker and not rendering:
		recheck = 0.0
		for path in stamps.keys():
			if not cards[path].get_global_rect().intersects(scroll.get_global_rect()):
				continue
			if Reader.stamp(path) != stamps[path]:
				cache.erase(path + stamps[path])
				stamps.erase(path)
				cards[path].icon = UI.icon("file")
				pending[path] = true
				if not chosen.is_empty() and chosen[-1] == path:
					_show_still()
					detail_needed = path
	if playing and detail.get("frames", []).size() > 1:
		elapsed += delta * 1000.0
		if elapsed >= detail.times[frame]:
			elapsed = 0
			frame = (frame + 1) % detail.frames.size()
			picture.show_image(detail.frames[frame])
	if rendering:
		return
	if worker:
		if worker.is_alive():
			return
		var result: Variant = worker.wait_to_finish()
		worker = null
		if job.guard == guard and result is Dictionary:
			if job.scan:
				scan_needed = false
				rows = result.get("rows", [])
				_filter()
				if result.has("error"):
					notes.text = result.error
				else:
					prefs.set_value("folders", workflow, folder)
					_save()
			elif result.has("model"):
				_model(result, job)
				return
			else:
				_finish(result, job)
	if scan_needed:
		_start(true, folder, false)
	elif not detail_needed.is_empty():
		var path := detail_needed
		detail_needed = ""
		_start(false, path, true)
	else:
		for path in pending.keys():
			var card: Button = cards[path]
			if not card.get_global_rect().intersects(scroll.get_global_rect()):
				continue
			var stamp := Reader.stamp(path)
			var key: String = path + stamp
			if cache.has(key):
				stamps[path] = stamp
				card.icon = cache[key]
				pending.erase(path)
			else:
				_start(false, path, false)
				return


func _start(scan: bool, path: String, large: bool) -> void:
	job = {"scan": scan, "path": path, "large": large, "guard": guard, "stamp": "" if scan else Reader.stamp(path)}
	worker = Thread.new()
	var task := Reader.scan.bind(path, allowed, guard) if scan else Reader.load_picture.bind(path, large, guard)
	if worker.start(task) != OK:
		worker = null
		scan_needed = false
		pending.erase(path)
		notes.text = "Could not start the preview. Try Refresh."


func _model(result: Dictionary, active: Dictionary) -> void:
	rendering = true
	if not renderer:
		renderer = Renderer.new()
		add_child(renderer)
	var rendered := await renderer.picture(result.model, false)
	result.image = rendered.get("picture")
	rendering = false
	_finish(result, active)


func _finish(result: Dictionary, active: Dictionary) -> void:
	var path: String = active.path
	if active.guard != guard or not cards.has(path):
		return
	if Reader.stamp(path) != active.stamp:
		if active.large:
			notes.text = "The file changed. Select it again."
		return
	var image: Image = result.get("image")
	if active.large:
		detail = result
		_show_still()
		frame = 0
		elapsed = 0
		play.disabled = result.get("frames", []).size() <= 1
		notes.text = path.get_file() + "\n" + result.get("notes", result.get("error", "No preview available.")) + "\n" + path.get_base_dir()
	else:
		pending.erase(path)
		stamps[path] = active.stamp
		if image:
			if cache.size() >= CACHE:
				cache.erase(cache.keys()[0])
			var texture := ImageTexture.create_from_image(image)
			cache[path + active.stamp] = texture
			cards[path].icon = texture
		else:
			if layout.selected == 0:
				cards[path].text = Reader.kind(path) + " · " + path.get_file()
			cards[path].tooltip_text = Reader.kind(path) + " · " + result.get("error", "No preview available.")


func _exit_tree() -> void:
	guard.cancel()
	if worker and worker.is_started():
		worker.wait_to_finish()
