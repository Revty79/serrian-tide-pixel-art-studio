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


var saving := false
var choosing_folder := false
var suffix := ""
var incoming: Image
var save_name: LineEdit
var destination: Label
var ending: Label
var preview_label := UI.label("", 14, UI.TEXT, "heading")
var new_folder: Button
var location_button: Button
var dialog_busy := false
var use_new_name := false
var file_options := {}
var _go_to_file := ""
var _scan_failed := false
var _picking := false
var _current_address := ""


static func extensions(filter: String) -> Array:
	var result := []
	for line in filter.split("\n"):
		for part in line.get_slice(";", 0).split(","):
			var ext := part.strip_edges().trim_prefix("*.").to_lower()
			if (Files.TYPE.has(ext) or Reader.TYPES.has(ext) or Reader.ATTACHMENTS.has(ext)) and ext not in result:
				result.append(ext)
	return result


func present(owner_studio, heading: String, filter: String, multi: bool, handle: Callable, parent: Node, options := {}) -> void:
	studio = owner_studio
	file_options = options
	mode_multi = multi
	allowed = extensions(filter)
	workflow = (studio._workspace + " / " + heading).sha256_text()
	prefs_path = studio._artwork_locations().data.path_join("gallery.cfg")
	prefs.load(prefs_path)
	access = ACCESS_FILESYSTEM
	file_mode = options.get("mode", FILE_MODE_OPEN_FILES if multi else FILE_MODE_OPEN_FILE)
	saving = file_mode == FILE_MODE_SAVE_FILE
	choosing_folder = file_mode == FILE_MODE_OPEN_DIR
	if not filter.is_empty():
		filters = filter.split("\n", false)
	var suggested: String = options.get("suggested", "")
	suffix = suggested.get_extension().to_lower()
	incoming = options.get("preview")
	use_new_name = options.get("new_only", false)
	if choosing_folder or saving:
		for ext in Files.TYPE.keys() + Reader.TYPES.keys():
			if ext not in allowed:
				allowed.append(ext)
	title = heading
	parent.add_child(self)
	if studio.practice_session or studio.owner_test:
		root_subfolder = studio.personal_folder
	var done := func(value: Variant) -> void:
		if _picking:
			return
		for path in (value if multi else [value]):
			if not _allowed(path):
				notes.text = "Choose a file inside this profile's artwork folder."
				return
		_picking = true
		if not options.get("private", false) and (not multi or not value.is_empty()):
			var selected: String = value[0] if multi else value
			if choosing_folder or not Reader.ATTACHMENTS.has(Files.extension(selected)):
				studio._folder = selected if choosing_folder else selected.get_base_dir()
		hide()
		queue_free()
		handle.call(value)
	if choosing_folder:
		dir_selected.connect(done)
	elif multi:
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
	var box := UI.column(get_vbox(), 7)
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
	nav.add_child(UI.button("By filename…", "Type a file name or paste a full path here.", _type_path))
	var bar := UI.row(box)
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address.placeholder_text = "Enter a folder or file path"
	address.text_submitted.connect(_go_path)
	bar.add_child(address)
	bar.add_child(UI.button("Go", "Visit this location.", func(): _go_path(address.text)))
	new_folder = UI.button("New folder", "Create a folder here.", _new_folder, "", "folder")
	bar.add_child(new_folder)
	var tools := UI.row(box, 6)
	search.placeholder_text = "Search this view"
	search.clear_button_enabled = true
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(search)
	search.text_changed.connect(func(_text): _filter())
	types.add_item("All artwork" if saving or choosing_folder else "All matching types")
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
	var right := UI.column(body, 5)
	right.custom_minimum_size.x = 292
	preview_label.clip_text = true
	right.add_child(preview_label)
	right.add_child(picture)
	var controls := UI.row(right, 4)
	play = UI.button("Play", "Play this preview.", _play)
	play.disabled = true
	controls.add_child(play)
	actual_button = UI.button("1:1", "Show one screen pixel per artwork pixel.", func(): _show_still(true))
	controls.add_child(actual_button)
	controls.add_child(UI.button("Fit", "Show all of the picture.", func(): _show_still(false)))
	star = UI.button("Favorite", "Save a shortcut in Favorites.", _favorite.bind(false))
	controls.add_child(star)
	var details := ScrollContainer.new()
	details.custom_minimum_size.y = 84 if saving or choosing_folder else 108
	details.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(details)
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(notes)
	location_button = UI.button("Show in folder", "Go to the folder containing this picture.", _containing_folder)
	right.add_child(location_button)
	if saving or choosing_folder:
		destination = UI.label("", 13, UI.ACCENT)
		destination.clip_text = true
		destination.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if saving:
		save_name = LineEdit.new()
		var dock := UI.row(box, 9)
		if incoming:
			var thumb := UI.art_preview(incoming, Vector2(56, 48))
			thumb.tooltip_text = "The work you are saving"
			dock.add_child(thumb)
		var fields := UI.column(dock, 2)
		fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var line := UI.row(fields, 7)
		line.add_child(UI.label("File name", 14, UI.TEXT, "heading"))
		save_name.name = "SaveName"
		save_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		save_name.text = suggested.get_basename()
		save_name.placeholder_text = "Name your work"
		save_name.text_changed.connect(func(_value): _buttons())
		save_name.text_submitted.connect(func(_value): _open_selected())
		line.add_child(save_name)
		ending = UI.label("." + suffix, 14, UI.ACCENT)
		line.add_child(ending)
		if incoming:
			line.add_child(UI.button("My preview", "Show the artwork you are saving.", _incoming_preview))
		fields.add_child(destination)
	elif choosing_folder:
		box.add_child(destination)
	var footer := UI.row(box, 5)
	footer.add_child(UI.button("Previous", "Previous page.", _page.bind(-1)))
	footer.add_child(summary)
	footer.add_child(UI.button("Next", "Next page.", _page.bind(1)))
	UI.spacer(footer)
	if file_options.get("help", false):
		footer.add_child(UI.button("Export help", "Learn about exporting copies.", func(): studio._learning.help_window("Export", self)))
	footer.add_child(UI.button("Cancel", "Leave without choosing.", queue_free))
	open_button = UI.button("Add selected" if multi else "Open selected", "Use your selection.", _open_selected, "primary")
	footer.add_child(open_button)
	studio._library._ensure_catalog()
	_places()
	var start: String = options.get("start", "")
	if start.is_empty() and saving:
		start = prefs.get_value("folders", "type_" + suffix, "")
	if start.is_empty() and options.get("last_artwork", false):
		start = prefs.get_value("folders", "last_artwork", "")
	if start.is_empty():
		start = prefs.get_value("folders", workflow, "")
	if start.is_empty() and not options.get("private", false):
		start = prefs.get_value("folders", "last_artwork", studio._folder)
	if not _allowed(start) or not DirAccess.dir_exists_absolute(start):
		start = studio._artwork_folder
	navigate(start)
	popup_centered_clamped(Vector2i(1210, 760), 0.93)
	if saving:
		save_name.grab_focus.call_deferred()
		save_name.select_all.call_deferred()
	else:
		search.grab_focus.call_deferred()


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
	if not studio.practice_session and not studio.owner_test:
		for pair in [["Desktop", OS.SYSTEM_DIR_DESKTOP], ["Documents", OS.SYSTEM_DIR_DOCUMENTS], ["Pictures", OS.SYSTEM_DIR_PICTURES], ["Downloads", OS.SYSTEM_DIR_DOWNLOADS]]:
			var path := OS.get_system_dir(pair[1])
			if not path.is_empty():
				_place(pair[0], path)
		for i in DirAccess.get_drive_count():
			var drive := DirAccess.get_drive_name(i)
			_place(drive, drive + "/")


func _place(label: String, path: String) -> void:
	places.add_item(label)
	places.set_item_metadata(places.item_count - 1, path)


func _allowed(path: String) -> bool:
	if not path.is_absolute_path():
		return false
	if studio.practice_session or studio.owner_test:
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
	location_button.visible = not chosen.is_empty() and folder.begins_with("@")
	new_folder.disabled = folder.begins_with("@") or _scan_failed
	if mode_multi:
		open_button.text = "Add selected (%d)" % chosen.size()
	elif saving or choosing_folder:
		if saving:
			ending.visible = save_name.text.get_extension().to_lower() != suffix
		var issue := _save_issue()
		destination.text = issue if issue != "" else ("Folder · " if choosing_folder else "Save to · ") + _target()
		destination.tooltip_text = destination.text
		open_button.disabled = issue != ""
		open_button.text = "Use this folder" if choosing_folder else "Save"
		open_button.tooltip_text = destination.text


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
	if not _go_to_file.is_empty() and not studio._same_path(_go_to_file.get_base_dir(), path):
		_go_to_file = ""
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
	_current_address = address.text
	refresh()


func refresh() -> void:
	_scan_failed = false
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
	if folder in ["@library","@recent"]:
		for path in studio._library.pending:
			if not paths.has(path) and Files.TYPE.has(Files.extension(path)) and not file_options.get("private", false) and not studio._library.pending[path].has("source"):
				paths[path] = 9999999800
	var seen := {}
	for path in paths:
		var key := Files.key(path)
		if not seen.has(key) and Files.extension(path) in allowed and _allowed(path):
			seen[key] = true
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
	if not saving:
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
	preview_label.text = "Preview"
	notes.text = "Choose a picture or open a folder." if not mode_multi else "Select several files on this page, then choose Add selected."
	if saving:
		_incoming_preview()
	elif choosing_folder:
		notes.text = "Open a folder to look inside. Choose Use this folder to confirm the location."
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
				elif not saving and not choosing_folder:
					if not mode_multi:
						chosen.clear()
					if not chosen.has(row.path):
						chosen.append(row.path)
					_open_selected.call_deferred()
			elif event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
				if row.folder:
					navigate.call_deferred(row.path)
				elif row.path in chosen and not saving and not choosing_folder:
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
		cards[key].set_pressed_no_signal(key in chosen)
	if saving and not folder.begins_with("@") and path.get_extension().to_lower() == suffix:
		save_name.text = path.get_file().get_basename()
	preview_label.text = "Existing file" if saving else "Preview"
	_buttons()
	_cancel()
	detail = {}
	_show_still()
	play.disabled = true
	detail_needed = "" if chosen.is_empty() else chosen[-1]
	notes.text = "Preparing preview…\n" + detail_needed


func _open_selected() -> void:
	if address.text != _current_address:
		_go_path(address.text)
		return
	if saving or choosing_folder:
		_save_destination()
		return
	if chosen.is_empty() or _picking:
		return
	var recent: Array = prefs.get_value("view", "recent", []).duplicate()
	for path in chosen:
		if not _allowed(path) or not FileAccess.file_exists(path) or Files.extension(path) not in allowed:
			notes.text = "This artwork is unavailable. Refresh and select it again."
			return
		recent.erase(path)
		recent.push_front(path)
	if not file_options.get("private", false) and not Reader.ATTACHMENTS.has(Files.extension(chosen[-1])):
		prefs.set_value("view", "recent", recent.slice(0, 50))
		prefs.set_value("folders", "last_artwork", chosen[-1].get_base_dir())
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
					_scan_failed = true
					_buttons()
					notes.text = result.error
				else:
					prefs.set_value("folders", workflow, folder)
					_save()
					_locate_after_scan()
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
	if active.large and (chosen.is_empty() or chosen[-1] != path):
		return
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
			cards[path].tooltip_text = path + "\n" + result.get("notes", result.get("error", "No preview available."))


func _exit_tree() -> void:
	guard.cancel()
	if worker and worker.is_started():
		worker.wait_to_finish()

func _type_path() -> void:
	if saving:
		save_name.grab_focus()
		save_name.select_all()
		notes.text = "Enter a name below. To use a full path, paste it in the location bar above and choose Go."
	else:
		address.grab_focus()
		address.select_all()
		notes.text = "Type a name in this folder or paste a file or folder path. Press Enter to see it."


func _go_path(value: String) -> void:
	var path := value.strip_edges().trim_prefix('"').trim_suffix('"').replace("\\", "/")
	if path.is_empty():
		return
	if not path.is_absolute_path() and not folder.begins_with("@"):
		path = folder.path_join(path)
	path = path.simplify_path()
	if not _allowed(path):
		notes.text = "Choose a folder you can open here."
		return
	if DirAccess.dir_exists_absolute(path):
		navigate(path)
	elif not choosing_folder and DirAccess.dir_exists_absolute(path.get_base_dir()) and (saving or (FileAccess.file_exists(path) and Files.extension(path) in allowed)):
		if saving:
			save_name.text = _stem(path.get_file())
		if FileAccess.file_exists(path):
			_go_to_file = path
		navigate(path.get_base_dir())
	else:
		notes.text = "That location or file is unavailable here. Check the folder and the file type."


func _containing_folder() -> void:
	if not chosen.is_empty():
		_go_to_file = chosen[-1]
		navigate(_go_to_file.get_base_dir())


func _locate_after_scan() -> void:
	var path := _go_to_file
	_go_to_file = ""
	if path.is_empty():
		return
	var index := filtered.find_custom(func(row): return studio._same_path(path, row.path))
	if index < 0:
		notes.text = "This file could not be found in the current view."
		return
	if index / PAGE != page:
		_page(index / PAGE - page)
	var found: String = filtered[index].path
	if cards.has(found):
		scroll.ensure_control_visible.call_deferred(cards[found])
		_select(found)


static func _name_issue(value: String) -> String:
	if value.strip_edges().is_empty():
		return "Enter a name first."
	if not value.is_valid_filename() or value.ends_with(".") or value != value.strip_edges():
		return "Use a name without slashes, extra spaces at the ends or a final period."
	var stem := value.get_slice(".", 0).strip_edges().to_upper()
	if stem in ["CON", "PRN", "AUX", "NUL", "CONIN$", "CONOUT$"] or (stem.length() == 4 and stem.left(3) in ["LPT", "COM"] and stem.right(1) in "123456789¹²³"):
		return "Windows reserves that name. Choose another."
	for ch in value:
		if ch.unicode_at(0) < 32:
			return "Remove special control characters from the name."
	if value.to_utf16_buffer().size() > 510:
		return "Choose a shorter name."
	return ""


# Long paths must scroll inside the message instead of pushing the buttons off screen.
func _message_area(parent: Node, height: int) -> Label:
	var area := ScrollContainer.new()
	area.custom_minimum_size.y = height
	area.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(area)
	var message := UI.wrapped("", 14)
	message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	area.add_child(message)
	return message


func _new_folder() -> void:
	if address.text != _current_address:
		_go_path(address.text)
		return
	if folder.begins_with("@") or dialog_busy or not _allowed(folder):
		return
	dialog_busy = true
	var dialog := ConfirmationDialog.new()
	dialog.title = "New folder"
	dialog.ok_button_text = "Create folder"
	dialog.dialog_hide_on_ok = false
	add_child(dialog)
	var box := UI.column(dialog)
	box.custom_minimum_size.x = 384
	var field := LineEdit.new()
	field.placeholder_text = "Folder name"
	box.add_child(field)
	var hint := _message_area(box, 66)
	hint.text = "Inside " + folder
	var done := func():
		dialog_busy = false
		dialog.queue_free()
	dialog.canceled.connect(done)
	dialog.confirmed.connect(func():
		var issue := _name_issue(field.text)
		if issue != "":
			hint.text = issue
			return
		var path := folder.path_join(field.text)
		if not _allowed(path) or DirAccess.dir_exists_absolute(path) or FileAccess.file_exists(path):
			hint.text = "That name is unavailable. Try another one."
			return
		if DirAccess.make_dir_absolute(path) != OK:
			hint.text = "The folder could not be created. Choose a writable location."
			return
		done.call()
		navigate(path)
	)
	field.text_submitted.connect(func(_text): dialog.confirmed.emit())
	dialog.popup_centered_clamped(Vector2i(505, 190))
	field.grab_focus.call_deferred()


func _incoming_preview() -> void:
	_cancel()
	chosen.clear()
	for card in cards.values():
		card.set_pressed_no_signal(false)
	detail_needed = ""
	detail = {"image": incoming}
	_show_still()
	play.disabled = true
	preview_label.text = "Your work" if incoming else "Preview"
	notes.text = "Choose a folder and name below. Click an existing picture to compare it." if incoming else "Choose a folder and enter a name below."
	_buttons()


func _stem(value: String) -> String:
	return value.get_basename() if value.get_extension().to_lower() == suffix else value


func _save_issue() -> String:
	if folder.begins_with("@"):
		return "Choose a real folder. Select a picture and use Show in folder, or choose Artwork."
	if _scan_failed:
		return "This folder is unavailable. Choose another folder."
	if choosing_folder:
		return ""
	var value := _stem(save_name.text)
	var issue := _name_issue(value)
	if issue != "":
		return issue
	if suffix.is_empty():
		return "Choose a file type before saving."
	var other := value.get_extension().to_lower()
	if Files.TYPE.has(other) or Reader.TYPES.has(other) or Reader.ATTACHMENTS.has(other):
		return "This saves a ." + suffix + " file. Remove the other file ending."
	return _name_issue(value + "." + suffix)


func _target() -> String:
	return folder if choosing_folder else folder.path_join(_stem(save_name.text) + "." + suffix)


func _save_destination() -> void:
	if dialog_busy or _picking:
		return
	_buttons()
	if open_button.disabled:
		return
	var path := _target()
	if not _allowed(path) or not DirAccess.dir_exists_absolute(folder):
		destination.text = "This folder is unavailable. Choose another folder."
		return
	if choosing_folder:
		dir_selected.emit(folder)
		return
	var base := DirAccess.open(folder)
	if not base or base.is_link(path.get_file()) or DirAccess.dir_exists_absolute(path):
		destination.text = "That name belongs to a folder or a link. Choose another name."
		return
	for source in file_options.get("protected", []):
		if not str(source).is_empty() and studio._same_path(path, str(source)):
			destination.text = "That file is a protected original. Choose a different name."
			return
	var companion: String = file_options.get("companion", "")
	if companion != "" and FileAccess.file_exists(path.get_basename() + companion):
		destination.text = "This name already has a timing file. Use a different name to keep the set together."
		return
	if FileAccess.file_exists(path):
		_confirm_existing(path)
		return
	file_selected.emit(path)


func _confirm_existing(path: String) -> void:
	var stamp := Reader.stamp(path)
	if stamp.is_empty():
		destination.text = "The existing file cannot be checked. Choose another name."
		return
	dialog_busy = true
	var dialog := ConfirmationDialog.new()
	dialog.name = "ExistingDestination"
	dialog.title = "Keep both files?" if use_new_name else "A file already has this name"
	dialog.ok_button_text = "Keep both"
	dialog.cancel_button_text = "Cancel"
	if not use_new_name:
		dialog.add_button("Replace existing", true, "replace")
	add_child(dialog)
	var body := UI.column(dialog, 8)
	body.custom_minimum_size.x = 420
	var images := UI.row(body, 12)
	images.alignment = BoxContainer.ALIGNMENT_CENTER
	if incoming:
		var work := UI.column(images, 3)
		work.add_child(UI.label("Your work", 14, UI.ACCENT, "heading"))
		work.add_child(UI.art_preview(incoming, Vector2(170, 98)))
		if cache.has(path + stamp):
			var existing := UI.column(images, 3)
			existing.add_child(UI.label("Existing file", 14, UI.TEXT, "heading"))
			existing.add_child(UI.art_preview(cache[path + stamp].get_image(), Vector2(170, 98)))
	_message_area(body, 72).text = path.get_file() + "\n" + folder
	var copy_path := ""
	for n in range(2, 10002):
		var candidate := "%s (%d).%s" % [path.get_basename(), n, suffix]
		if not FileAccess.file_exists(candidate) and not DirAccess.dir_exists_absolute(candidate):
			copy_path = candidate
			break
	dialog.get_ok_button().disabled = copy_path == ""
	var proposed := _message_area(body, 56)
	proposed.text = "Keep both saves a separate copy as " + copy_path.get_file() + "." if copy_path != "" else "Choose a new name."
	proposed.add_theme_color_override("font_color", UI.ACCENT)
	body.add_child(UI.label("This kind of file needs a new name." if use_new_name else "Replace existing removes the previous contents of this file.", 13))
	var finish := func():
		dialog_busy = false
		dialog.queue_free()
	dialog.canceled.connect(finish)
	dialog.confirmed.connect(func():
		finish.call()
		if copy_path != "":
			save_name.text = copy_path.get_file().get_basename()
			_save_destination()
	)
	dialog.custom_action.connect(func(action):
		if action != &"replace" or use_new_name:
			return
		finish.call()
		var base := DirAccess.open(folder)
		if not base or not _allowed(path) or path != _target() or base.is_link(path.get_file()) or Reader.stamp(path) != stamp:
			destination.text = "The file changed. Check it again before replacing it."
			return
		file_selected.emit(path)
	)
	dialog.popup_centered_clamped(Vector2i(510, 385 if incoming else 250))


static func drawing_preview(doc: Drawing) -> Image:
	return Files.image({"document": doc}, 360) if doc else null


static func motion_preview(project: Files.Motion) -> Image:
	if not project:
		return null
	if Files.Motion.is_placeholder(project.sequence()) and not project.master.is_empty():
		return project.master_picture()
	return Files.image({"motion": project}, 360, project.current)


static func remember_artwork(home: String, file_path: String) -> void:
	var path := file_path.replace("\\", "/").simplify_path()
	var settings := home.path_join("gallery.cfg")
	var config := ConfigFile.new()
	if FileAccess.file_exists(settings) and config.load(settings) != OK:
		return
	var recent := [path]
	for item in config.get_value("view", "recent", []):
		if item is String and Files.key(item) != Files.key(path):
			recent.append(item)
	config.set_value("view", "recent", recent.slice(0, 50))
	config.set_value("folders", "last_artwork", path.get_base_dir())
	config.set_value("folders", "type_" + Files.extension(path), path.get_base_dir())
	if Drawing.write_local(settings, config.encode_to_text().to_utf8_buffer()) != OK:
		print_verbose("Could not remember the artwork folder.")
