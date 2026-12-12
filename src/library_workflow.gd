extends Node

const UI = preload("res://src/studio_style.gd")
const View = preload("res://src/library_view.gd")
const Preview = preload("res://src/specialty_preview.gd")
const Files = preload("res://src/library_files.gd")
const Catalog = preload("res://src/library_catalog.gd")
const Pack = preload("res://src/library_package.gd")
const Export = preload("res://src/library_export.gd")
const Task = preload("res://src/library_task.gd")
const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")

var studio
var view: View
var catalog: Catalog
var directory := ""
var pending := {}
var thumbs := {}
var _thread: Thread
var _task: Task
var _completed: Callable
var _thumb_thread: Thread
var _thumb_owner := ""
var _next_thumb := false
var export_folder := ""
var _piece_purpose := ""
var _piece_workspace := "Draw Artwork"


func install(parent: Node, folder: String) -> void:
	directory = folder
	view = View.new()
	view.name = "ArtworkLibrary"
	view.hide()
	parent.add_child(view)
	view.requested.connect(action)
	view.filtered.connect(refresh)
	view.page_changed.connect(_show_page)
	view.selected.connect(_selection)


func visit() -> void:
	_ensure_catalog()
	if not _thread:
		_sync()
	refresh()


func browse_pieces(purpose: String, workspace: String) -> void:
	_piece_purpose = purpose
	_piece_workspace = workspace
	view.piece_picker = true
	view.scope = ""
	view.project = ""
	view.advanced.clear()
	view.search.text = ""
	view.filter_mode.select(0)
	view.page = 0
	view.focus_ids.clear()
	view.focus_id = ""
	studio._show_workspace("Artwork Library")
	view.status("Choose a reusable piece, then select Use this reusable piece.")


func leave_piece_picker() -> void:
	view.piece_picker = false


func placement_source(identity: String) -> String:
	_ensure_catalog()
	var matches := catalog.items.values().filter(func(row: Dictionary) -> bool:
		return row.get("identity", "") == identity and Files.is_reusable(row) and not row.get("archived", false) and FileAccess.file_exists(row.path)
	)
	return matches[0].path if matches.size() == 1 else ""


func remember(path: String, title: String) -> void:
	if Files.TYPE.has(Files.extension(path)):
		pending[path] = {"name": title} if not title.is_empty() else {}


func _ensure_catalog() -> void:
	if not catalog:
		catalog = Catalog.new(directory)
		view.catalog = catalog
		for row in studio._recent:
			if not pending.has(row.path):
				pending[row.path] = {}


func _sync() -> void:
	if not catalog.healthy:
		view.status(catalog.issue, true)
		return
	var pieces = studio._components.library
	var history = studio._assisted.store
	if Files.key(catalog.directory) == Files.key(directory):
		for row in pieces.records:
			var path: String = pieces._file(row.asset.id)
			if catalog.identified(path).is_empty():
				pending[path] = {"name": row.asset.name}
		for row in history.results:
			var key: String = row.get("picture", "")
			if not history._hash_name(key) or row.get("simulated", false):
				continue
			var path: String = history._image_path(key)
			if catalog.identified(path).is_empty():
				var title := str(row.get("prompt", "Saved AI picture")).strip_edges().left(75)
				pending[path] = {"name": title, "source": "Online AI history" if row.get("provider", "") in ["openai", "gemini", "stability", "flux"] else "Local creation history"}
	if pending.is_empty():
		return
	var before := catalog.snapshot()
	var changed := false
	for path in pending:
		if FileAccess.file_exists(path):
			var hints: Dictionary = pending[path] if catalog.identified(path).is_empty() else {}
			changed = not catalog.register(path, hints, false).is_empty() or changed
	if not changed or catalog.persist(before):
		pending.clear()


func refresh() -> void:
	if not catalog:
		return
	view.update_groups()
	view.rows = catalog.search(view.options())
	view.page = clampi(view.page, 0, maxi(0, ceili(float(view.rows.size()) / View.PAGE) - 1))
	_show_page()


func _show_page() -> void:
	view.draw_page(thumbs)
	_selection()
	if _thumb_thread:
		_next_thumb = true
		return
	var missing: Array = []
	for row in view.visible_rows():
		if not thumbs.has(row.id):
			missing.append({"id": row.id, "path": row.path, "modified": int(row.modified)})
	var cover: Dictionary = catalog.items.get(catalog.group(view.project, true).get("cover", ""), {})
	if not cover.is_empty() and not thumbs.has(cover.id) and not missing.any(func(item: Dictionary) -> bool: return item.id == cover.id):
		missing.append({"id": cover.id, "path": cover.path, "modified": int(cover.modified)})
	if missing.is_empty() or not view.visible:
		return
	_thumb_thread = Thread.new()
	_thumb_owner = catalog.directory
	if _thumb_thread.start(_load_thumbs.bind(missing, catalog.directory.path_join("thumbnails"))) != OK:
		_thumb_thread = null


static func _load_thumbs(rows: Array, folder: String) -> Dictionary:
	var result := {}
	DirAccess.make_dir_recursive_absolute(folder)
	for row in rows:
		var path := folder.path_join("%s.png" % row.id)
		var cached := Artwork.read_local(path, 160 * 1024) if FileAccess.get_modified_time(path) >= row.modified else {}
		var picture: Image
		if cached.has("bytes"):
			var size := Artwork.png_dimensions(cached.bytes)
			if size.x <= 96 and size.y <= 96:
				picture = Artwork.decode_png(cached.bytes)
		if not picture:
			picture = Files.thumbnail(row.path)
			if picture:
				Artwork.write_local(path, picture.save_png_to_buffer())
		result[row.id] = picture
	return result


func _selection() -> void:
	var item: Dictionary = catalog.items.get(view.focus_id, {}) if catalog else {}
	view.update_detail(item, thumbs.get(view.focus_id))


func _selected() -> Dictionary:
	var row: Dictionary = catalog.items.get(view.focus_id, {})
	if row.is_empty():
		view.status("Choose artwork first.", true)
	return row


func selected_rows() -> Array:
	var result: Array = []
	for id in view.focus_ids:
		if catalog.items.has(id):
			result.append(catalog.items[id])
	if result.is_empty() and catalog.items.has(view.focus_id):
		result.append(catalog.items[view.focus_id])
	return result


func _selected_ids() -> Array:
	return selected_rows().map(func(row: Dictionary) -> String: return row.id)


func _show_item(id: String) -> void:
	view.focus_id = id
	view.focus_ids = {id: true}
	refresh()


func action(name: String) -> void:
	if name == "cancel":
		if _task:
			_task.cancel()
		return
	if _thread:
		view.status("Wait for the current operation or choose Cancel.", true)
		return
	if not catalog:
		visit()
	match name:
		"place_piece":
			var row := _selected()
			if view.piece_picker and Files.is_reusable(row):
				studio._components.use_catalog_piece(row.path, _piece_purpose, _piece_workspace)
		"leave_picker":
			studio._show_workspace("Asset Library")
		"legacy": studio._components_browse()
		"add": _add_files()
		"add_folder": _folder("Choose an artwork folder", _add_folder)
		"project", "project_edit": _project_form(name == "project_edit")
		"collection", "nested", "collection_edit", "collection_copy": _collection_form(name)
		"collection_up", "collection_down":
			catalog.move_collection(view.scope, -1 if name == "collection_up" else 1)
			refresh()
		"group_add", "group_remove": _organize(name == "group_add")
		"filters": _filters()
		"open", "reference", "reuse": _open_item(name)
		"make_movable":
			var row := _selected()
			if row.get("path", "").is_empty():
				view.status("Choose a saved drawing, picture, or character first.", true)
			else:
				studio._anatomy.open_path(row.path)
		"sprite":
			var row := _selected()
			if row.get("path", "").is_empty():
				view.status("Choose a saved picture or editable artwork first.", true)
			else:
				studio._open_sprite()
				studio._sprite.read_source(row.path)
		"checklist": studio._checklists()
		"compare": _compare()
		"details", "favorite", "archive", "add_to", "variation", "revision", "history", "locate": _item_action(name)
		"export": _export_form()
		"pack", "backup": _prepare_package(name == "backup")
		"import", "restore":
			studio._choose_file("Choose a portable project or backup", Pack.FILTER, FileDialog.FILE_MODE_OPEN_FILE, _check_package.bind(name == "restore"))
		"library_folder": _folder("Choose another library folder", _change_library)
		"storage": _storage()


func export_from(workspace: String) -> void:
	match workspace:
		"Animation Studio":
			var project = studio._animation.view.project
			if project:
				if project.path.is_empty() or project.dirty():
					studio._animation.save(false, func() -> void: _export_existing(project.path))
				else:
					_export_existing(project.path)
		"Original Character":
			if studio.construction:
				studio._save_original(false, func() -> void: _export_existing(studio.construction.path))
		"Fashion Studio":
			if studio._fashion_custom:
				show_export_current()
			elif studio.character:
				studio._save_character(false, func() -> void: _export_existing(studio.character.path))
		"Draw Artwork":
			show_export_current()
		_:
			var project = studio._specialty.project
			if project.path.is_empty() or project.is_dirty():
				studio._specialty.save(false, func() -> void: _export_existing(project.path))
			else:
				_export_existing(project.path)


func show_export_current() -> void:
	if not studio.document:
		view.status("Save or select artwork first.", true)
		return
	var drawing: Artwork = studio.document
	if drawing.path.is_empty() or drawing.is_dirty():
		studio._confirm_changes("Export the saved drawing", func() -> void: studio._save(false, show_export_current), _export_existing.bind(drawing.path), not drawing.path.is_empty())
	else:
		_export_existing(drawing.path)


func _export_existing(path: String) -> void:
	if path.is_empty():
		return
	studio._show_workspace("Artwork Library")
	var id := catalog.identified(path)
	if id.is_empty():
		id = catalog.register(path)
	if id.is_empty():
		view.status(catalog.issue, true)
		return
	_show_item(id)
	_export_form()


func _run(message: String, work: Callable, done: Callable) -> void:
	view.status(message)
	_task = Task.new()
	_thread = Thread.new()
	_completed = done
	view.busy(true)
	if _thread.start(work.bind(_task)) != OK:
		_thread = null
		_task = null
		view.busy(false)
		view.status("The operation could not start. Close other apps and try again.", true)


func _process(_delta: float) -> void:
	if not _thread and not pending.is_empty():
		_ensure_catalog()
		_sync()
	if _thread:
		var state := _task.read()
		if not state.message.is_empty():
			view.status(state.message)
		view.busy(true, state.done, state.total)
		if not _thread.is_alive():
			var result: Dictionary = _thread.wait_to_finish()
			_thread = null
			_task = null
			view.busy(false)
			_completed.call(result)
	if _thumb_thread and not _thumb_thread.is_alive():
		var images: Dictionary = _thumb_thread.wait_to_finish()
		_thumb_thread = null
		if _thumb_owner == catalog.directory:
			for id in images:
				thumbs[id] = Preview.texture_for(images[id])
		while thumbs.size() > 120:
			thumbs.erase(thumbs.keys()[0])
		if view.visible:
			view.draw_page(thumbs)
			_selection()
		if _next_thumb:
			_next_thumb = false
			_show_page()


func _exit_tree() -> void:
	if _thread:
		_task.cancel()
		_thread.wait_to_finish()
	if _thumb_thread:
		_thumb_thread.wait_to_finish()


func _add_files() -> void:
	var picker := FileDialog.new()
	picker.title = "Choose artwork to add"
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.filters = [Files.FILTER]
	studio.add_child(picker)
	if studio.practice_session:
		picker.root_subfolder = studio.personal_folder
	picker.current_dir = studio._folder
	picker.files_selected.connect(func(paths: PackedStringArray) -> void:
		picker.hide()
		picker.queue_free()
		_register(Array(paths))
	)
	picker.canceled.connect(picker.queue_free)
	picker.popup_centered_clamped(Vector2i(765, 520))


func _add_folder(path: String) -> void:
	var names := DirAccess.get_files_at(path)
	var chosen: Array = []
	for filename in names:
		if Files.TYPE.has(Files.extension(filename)):
			chosen.append(path.path_join(filename))
	if chosen.is_empty():
		view.status("This folder has no supported drawings, animations, or pictures.", true)
		return
	_register(chosen)


func _register(paths: Array) -> void:
	var working_directory := catalog.directory
	_run("Adding artwork to the library…", func(_progress: Task) -> Dictionary:
		var copy := Catalog.new(working_directory)
		var result := copy.register_many(paths)
		result.catalog = copy
		return result
	, func(result: Dictionary) -> void:
		if result.has("error"):
			view.status(result.error, true)
			return
		catalog = result.catalog
		view.catalog = catalog
		if not result.ids.is_empty() and (not view.project.is_empty() or not view.scope.is_empty()):
			catalog.arrange(view.project if view.scope.is_empty() else view.scope, view.scope.is_empty(), result.ids, true)
		if not result.ids.is_empty():
			_show_item(result.ids[0])
		else:
			refresh()
		view.status("Linked %d artwork files. %d could not be read or exceeded the library limit." % [result.ids.size(), result.skipped], result.ids.is_empty())
	)


func _folder(title: String, callback: Callable) -> void:
	var picker := FileDialog.new()
	picker.title = title
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	studio.add_child(picker)
	picker.current_dir = export_folder if not export_folder.is_empty() else studio._folder
	picker.dir_selected.connect(func(path: String) -> void:
		picker.hide()
		picker.queue_free()
		callback.call(path)
	)
	picker.canceled.connect(picker.queue_free)
	picker.popup_centered_clamped(Vector2i(765, 505))


func _form(title: String, okay: String, make: Callable, height := 450) -> ConfirmationDialog:
	var dialog := ConfirmationDialog.new()
	dialog.title = title
	dialog.ok_button_text = okay
	dialog.cancel_button_text = "Cancel"
	dialog.dialog_hide_on_ok = false
	dialog.max_size = Vector2i(850, 590)
	var scrolling := ScrollContainer.new()
	scrolling.custom_minimum_size = Vector2(510, height)
	scrolling.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scrolling.follow_focus = true
	dialog.add_child(scrolling)
	var margin := UI.margin(scrolling, 8, 4, 12, 8)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var form := UI.column(margin, 8)
	if title.contains("export") or title.contains("Export"):
		form.add_child(UI.button("Help me use this screen", "Explain export choices and how to keep editable artwork.", func() -> void: studio._learning.help_window("Export", dialog)))
	elif title in ["Move artwork to another computer", "Back up this artwork library", "Review artwork to restore", "Review artwork to import"]:
		form.add_child(UI.button("Help me use this screen", "Explain portable copies, backups, and ways to recover files.", func() -> void: studio._learning.help_window("Backup and restore", dialog)))
	form.custom_minimum_size.x = 460
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var apply: Callable = make.call(form, dialog)
	var error := UI.wrapped("", 13, UI.DANGER)
	form.add_child(error)
	dialog.confirmed.connect(func() -> void:
		catalog.issue = ""
		if apply.call():
			dialog.hide()
			dialog.queue_free()
		else:
			error.text = catalog.issue if not catalog.issue.is_empty() else "Check the choices and try again."
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	studio.add_child(dialog)
	dialog.popup_centered_clamped()
	return dialog


func _export_form(prefill := {}) -> void:
	var chosen := selected_rows()
	if chosen.is_empty():
		if not view.scope.is_empty() or not view.project.is_empty():
			var ids := catalog.collection_items(view.scope) if not view.scope.is_empty() else catalog.project_items(view.project)
			for id in ids:
				if catalog.items.has(id) and not catalog.items[id].archived:
					chosen.append(catalog.items[id])
	if chosen.is_empty():
		view.status("Select artwork, a collection, or a project to export.", true)
		return
	var group := catalog.group(view.project, true)
	var defaults := prefill
	if defaults.is_empty():
		defaults = Export.defaults("game")
		for saved in catalog.profiles:
			if saved.id == group.get("profile"):
				defaults = Export.normalize(saved.mode, saved.options)
				break
	if export_folder.is_empty():
		export_folder = studio._folder
	_form("Prepare artwork for export", "Preview the files", func(body: Node, form: Window) -> Callable:
		_label(body, "%d source items · Your editable originals stay available." % chosen.size())
		var stock := Catalog.PROFILE_STARTERS.keys()
		var names := Catalog.PROFILE_STARTERS.values()
		var modes := stock.duplicate()
		var setups: Array = []
		for key in stock:
			setups.append(Export.defaults(key))
		for saved in catalog.profiles:
			names.append(saved.name)
			modes.append(saved.mode)
			setups.append(Export.normalize(saved.mode, saved.options))
		var profile := _pick(body, "Profile", names, stock.find(defaults.profile))
		var action := _pick(body, "What to save", ["Finished pictures", "Editable artwork", "Separate transparent layers", "Animation pictures", "Sheets and collections", "Animated PNG", "Recommended for profile"], Export.OUT_MODES.find(defaults.action))
		var format := _pick(body, "Picture format", ["PNG", "JPEG", "WebP"], Export.IMAGE_FORMATS.find(defaults.format))
		_label(body, "PNG preserves clear areas. JPEG fills them with your background. WebP offers a smaller file or a lossless copy. Animation pictures and sheets use PNG.")
		var dimensions := _text(body, "Finished sizes", defaults.sizes, 100)
		dimensions.placeholder_text = "Blank keeps original · for example 32x48 64x96"
		var quality := _text(body, "Quality out of 100", str(defaults.quality), 4)
		var lossless := _toggle(body, "Lossless WebP", defaults.lossless)
		var opaque := _toggle(body, "Fill clear areas in finished pictures", defaults.opaque)
		var backing := _text(body, "Background color", defaults.background, 12)
		var naming := _text(body, "File names", defaults.names)
		naming.tooltip_text = "Use {name}, {index}, {type}, or {project} where you want the studio to fill in a name."
		var place := _text(body, "Export subfolder", defaults.folder)
		_label(body, "Destination · " + export_folder)
		var collision := _pick(body, "When names already exist", ["Keep both", "Skip existing artwork groups", "Review which files to replace"], Export.CONFLICTS.find(defaults.conflict))
		var metadata := _toggle(body, "Include optional descriptions", defaults.metadata)
		var movement := _text(body, "Only this movement", defaults.movement)
		var direction := _text(body, "Only this direction", defaults.direction)
		var columns := _text(body, "Pictures across", str(defaults.columns), 4)
		var rows := _text(body, "Rows on one sheet", str(defaults.rows), 4)
		var padding := _text(body, "Outside margin", str(defaults.padding), 4)
		var spacing := _text(body, "Space between pictures", str(defaults.spacing), 4)
		var playback_modes := ["authored", "repeat", "once"]
		var playback := _pick(body, "Movement playback", ["Keep each movement's playback", "Repeat all movements continuously", "Play each movement once"], playback_modes.find(defaults.playback))
		var include_disabled := _toggle(body, "Include pictures turned off in the timeline", defaults.include_disabled)
		var read := func() -> Dictionary:
			return Export.normalize(modes[profile.selected], {"action": Export.OUT_MODES[action.selected], "format": Export.IMAGE_FORMATS[format.selected],
				"sizes": dimensions.text, "quality": int(quality.text), "lossless": lossless.button_pressed, "opaque": opaque.button_pressed, "background": backing.text,
				"names": naming.text, "folder": place.text, "conflict": Export.CONFLICTS[collision.selected], "metadata": metadata.button_pressed,
				"movement": movement.text, "direction": direction.text, "columns": int(columns.text), "rows": int(rows.text),
				"padding": int(padding.text), "spacing": int(spacing.text), "playback": playback_modes[playback.selected], "include_disabled": include_disabled.button_pressed})
		profile.item_selected.connect(func(index: int) -> void:
			var data: Dictionary = setups[index]
			action.select(Export.OUT_MODES.find(data.action))
			format.select(Export.IMAGE_FORMATS.find(data.format))
			dimensions.text = data.sizes
			quality.text = str(data.quality)
			lossless.button_pressed = data.lossless
			opaque.button_pressed = data.opaque
			backing.text = data.background
			naming.text = data.names
			place.text = data.folder
			collision.select(Export.CONFLICTS.find(data.conflict))
			metadata.button_pressed = data.metadata
			movement.text = data.movement
			direction.text = data.direction
			columns.text = str(data.columns)
			rows.text = str(data.rows)
			padding.text = str(data.padding)
			spacing.text = str(data.spacing)
			playback.select(playback_modes.find(data.playback))
			include_disabled.button_pressed = data.include_disabled
		)
		body.add_child(UI.button("Choose another destination", "Choose a folder for the planned export.", func() -> void:
			var state: Dictionary = read.call()
			form.hide()
			form.queue_free()
			_folder.call_deferred("Choose a folder for finished artwork", func(folder: String) -> void:
				export_folder = folder
				_export_form(state)
			)
		))
		body.add_child(UI.button("Save or duplicate this profile", "Keep these choices under a name for later.", func() -> void:
			var state: Dictionary = read.call()
			var id: String = catalog.profiles[profile.selected - stock.size()].id if profile.selected >= stock.size() else ""
			form.hide()
			form.queue_free()
			_save_profile.call_deferred(state, id)
		))
		return func() -> bool:
			var state: Dictionary = read.call()
			var originals: Array = []
			for item: Dictionary in catalog.items.values():
				originals.append(item.path)
				originals.append_array(item.get("companions", []))
				for version in item.revisions:
					originals.append(version.path)
			_run("Checking output names and required files…", func(_progress: Task) -> Dictionary:
				return Export.plan(chosen, export_folder, state, originals, group.get("name", ""), group.get("settings", {}))
			, _preview_export)
			return true
	, 512)


func _save_profile(settings: Dictionary, identity: String) -> void:
	var found := catalog.profiles.find_custom(func(row: Dictionary) -> bool: return row.id == identity)
	var current: Dictionary = catalog.profiles[found] if found >= 0 else {}
	_form("Keep these export choices", "Save profile", func(body: Node, _window: Window) -> Callable:
		var name := _text(body, "Profile name", current.get("name", ""), 100)
		var duplicate := _toggle(body, "Make an independent profile", false) if not current.is_empty() else null
		return func() -> bool:
			var id := catalog.save_profile(name.text, settings.profile, settings, "" if duplicate and duplicate.button_pressed else identity)
			if id.is_empty():
				return false
			view.status("Saved this export profile.")
			_export_form.call_deferred(settings)
			return true
	, 150)


func _preview_export(plan: Dictionary) -> void:
	if plan.has("error"):
		view.status(plan.error, true)
		return
	_form("Review planned export", "Write these files" if plan.conflicts.is_empty() else "Confirm replacing listed files", func(body: Node, _window: Window) -> Callable:
		_label(body, "%d files planned · %d artwork groups skipped" % [plan.total, plan.skipped.size()])
		_label(body, plan.root)
		for job in plan.jobs:
			var detail := "%s · %s" % [job.row.name, job.kind.capitalize()]
			if job.get("size", Vector2i.ZERO) != Vector2i.ZERO:
				detail += " · %d × %d px" % [job.size.x, job.size.y]
			if job.has("count"):
				detail += " · %d pictures" % job.count
			if job.has("pages"):
				detail += " · %d sheet pages" % job.pages.size()
			_label(body, detail)
		if not plan.conflicts.is_empty():
			_label(body, "These existing files will be replaced if you confirm.\n" + "\n".join(plan.conflicts.slice(0, 160)))
		if not plan.warnings.is_empty():
			_label(body, "Check these details\n" + "\n".join(plan.warnings.slice(0, 120)))
		var list := ItemList.new()
		list.custom_minimum_size.y = 230
		for path in plan.lines:
			list.add_item(path)
		body.add_child(list)
		return func() -> bool:
			if plan.total < 1:
				catalog.issue = "There are no writable outputs. Review the file choices above."
				return false
			_run("Saving the finished artwork…", func(task: Task) -> Dictionary: return Export.write(plan, task), _exported)
			return true
	, 492)


func _exported(result: Dictionary) -> void:
	if not result.history.is_empty():
		catalog.log_exports(result.history)
	var message := "Saved %d files." % result.files.size()
	if result.cancelled:
		message += " The export was cancelled. Finished files stay in the destination folder."
	if not result.skipped.is_empty():
		message += " Skipped %d artwork groups with existing files." % result.skipped.size()
	if not result.issues.is_empty():
		message += " " + " ".join(result.issues)
	view.status(message, not result.issues.is_empty())
	_selection()


func _prepare_package(backup: bool) -> void:
	var chosen := _selected_ids()
	if not backup:
		if not view.scope.is_empty():
			chosen = catalog.collection_items(view.scope)
		elif not view.project.is_empty():
			chosen = catalog.project_items(view.project)
	_form("Back up this artwork library" if backup else "Move artwork to another computer", "Choose where to save", func(body: Node, _window: Window) -> Callable:
		_label(body, "This copy stores editable artwork and organizing information. Installed models and account information stay on this computer. A local backup verifies every file.")
		var history := _toggle(body, "Include named revisions", backup)
		var amount := _label_value(body)
		var refresh_size := func(_include: bool) -> void:
			var candidate := Pack.prepare(catalog.snapshot(), chosen, view.project, view.scope, backup, history.button_pressed)
			amount.text = candidate.error if candidate.has("error") else "%d files · about %s before the package description" % [candidate.entries.size(), _bytes(candidate.bytes)]
		history.toggled.connect(refresh_size)
		refresh_size.call(history.button_pressed)
		return func() -> bool:
			var plan := Pack.prepare(catalog.snapshot(), chosen, view.project, view.scope, backup, history.button_pressed)
			if plan.has("error"):
				catalog.issue = plan.error + " " + str(plan.get("name", ""))
				return false
			var name := "artwork-backup-" + Time.get_date_string_from_system() + ".pixelbackup" if backup else Source_name() + ".pixelpack"
			studio._choose_file.call_deferred("Save a portable artwork package", Pack.FILTER, FileDialog.FILE_MODE_SAVE_FILE, func(path: String) -> void:
				_run("Writing the portable artwork…", func(task: Task) -> Dictionary: return Pack.save(plan, path, task), func(result: Dictionary) -> void:
					if result.has("verified"):
						view.status("Verified %d packed files · %s." % [result.entries, _bytes(result.bytes)])
					else:
						_report_task(result)
				)
			, name)
			return true
	, 195)


func Source_name() -> String:
	return Files.slug(catalog.group(view.project, true).get("name", "portable-artwork"))


func _label_value(body: Node) -> Label:
	var label := UI.wrapped("", 14, UI.ACCENT)
	body.add_child(label)
	return label


func _check_package(path: String, backup: bool) -> void:
	_run("Checking the portable artwork files…", func(task: Task) -> Dictionary: return Pack.read(path, task), func(result: Dictionary) -> void:
		if not result.has("manifest"):
			_report_task(result)
			return
		_restore_preview(result, backup)
	)


func _restore_preview(result: Dictionary, backup: bool) -> void:
	var plan: Dictionary = result.manifest
	_form("Review artwork to restore" if backup else "Review artwork to import", "Import independent copies", func(body: Node, _window: Window) -> Callable:
		_label(body, "%s · %d artwork items · %d projects · %d collections · %s" % [plan.date, plan.records.size(), plan.projects.size(), plan.collections.size(), _bytes(result.bytes)])
		var selection := _pick(body, "Destination", ["Restore to a separate library", "Add copies to this library"], 0)
		_label(body, "Each choice keeps the currently saved artwork intact. Artwork with a matching identity is added under a new library entry.")
		var list := ItemList.new()
		list.custom_minimum_size.y = 192
		for row in plan.records:
			list.add_item(str(row.get("name", "Artwork")) + " · %d revisions" % row.revisions.size())
		body.add_child(list)
		return func() -> bool:
			var target := Catalog.new(catalog.directory)
			if selection.selected == 0:
				target = Catalog.new(catalog.directory.path_join("restored-" + Details.new_id().left(8)))
			var destination := target
			_run("Restoring editable artwork and projects…", func(task: Task) -> Dictionary: return Pack.restore(result, destination, task), func(restored: Dictionary) -> void:
				if not restored.has("library"):
					_report_task(restored)
					return
				_use_library(restored.library)
				if not restored.projects.is_empty():
					view.project = restored.projects[0]
				refresh()
				view.status("Restored %d artworks and %d projects into %s." % [restored.items.size(), restored.projects.size(), catalog.directory])
			)
			return true
	, 350)


func _report_task(result: Dictionary) -> void:
	view.status("Cancelled. Saved artwork remains available." if result.get("cancelled", false) else result.get("error", "The operation could not finish."), not result.get("cancelled", false))


func _change_library(path: String) -> void:
	_use_library(Catalog.new(path))
	refresh()
	view.status("Opened the artwork library at " + path if catalog.healthy else catalog.issue, not catalog.healthy)


func _use_library(next: Catalog) -> void:
	catalog = next
	view.catalog = next
	thumbs.clear()
	view.project = ""
	view.scope = ""
	view.page = 0
	view.focus_ids = {}
	view.focus_id = ""
	view.search.text = ""
	view.advanced = {}


func _storage() -> void:
	var data := catalog.storage()
	var cache := catalog.directory.path_join("thumbnails")
	var history = studio._assisted.store
	var models = studio._assisted.offline_install
	_form("Artwork storage", "Done", func(body: Node, dialog: Window) -> Callable:
		_label(body, "%s linked editable artwork and pictures\n%s recorded finished exports\n%s named revisions\n%s AI creation history\n%s thumbnail cache\n%s offline model packages\n%s checked backup files in the working folder" % [
			_bytes(data.artwork), _bytes(data.exports), _bytes(data.revisions), _bytes(history.bytes_used()), _bytes(_folder_bytes(cache, ["png"])),
			_bytes(_folder_bytes(models.directory.path_join("models"), ["gguf", "safetensors"], 3)), _bytes(_folder_bytes(studio._folder, ["pixelbackup"]))])
		body.add_child(UI.button("Clear cached thumbnails…", "The studio can rebuild them from your saved artwork.", func() -> void:
			dialog.hide()
			dialog.queue_free()
			_confirm.call_deferred("Clear the artwork thumbnail cache?", "Only previews are removed. Your saved artwork stays available.", func() -> void:
				for filename in DirAccess.get_files_at(cache):
					if filename.get_extension() == "png":
						DirAccess.remove_absolute(cache.path_join(filename))
				thumbs.clear()
				refresh()
				view.status("Cleared thumbnails. They rebuild as you browse.")
			)
		))
		body.add_child(UI.button("Manage AI picture history", "Review and remove individual saved results.", func() -> void:
			dialog.hide()
			dialog.queue_free()
			studio._show_workspace("Create Artwork")
			studio._assisted._open_history.call_deferred()
		))
		body.add_child(UI.button("Remove selected missing links…", "Remove missing entries from the library. This does not delete your artwork.", func() -> void:
			var ids := _selected_ids()
			dialog.hide()
			dialog.queue_free()
			_confirm.call_deferred("Remove missing artwork links?", "Only missing files from the selected library entries will be unlisted. Any file you have moved remains on disk.", func() -> void:
				_result(catalog.forget_missing(ids), "Missing links removed.")
			)
		))
		body.add_child(UI.button("Start with a clean artwork index…", "Back up and reset the library's links, projects, and collections.", func() -> void:
			dialog.hide()
			dialog.queue_free()
			_confirm.call_deferred("Back up and clear artwork indexing?", "Clear links, projects, and collections in this library after saving a backup index. Artwork files, AI history, models, credentials, and learning progress remain available.", func() -> void:
				var archive := catalog.reset_index()
				_result(not archive.is_empty(), "Index cleared. Backup saved at " + archive)
			)
		))
		return func() -> bool: return true
	, 270)


static func _folder_bytes(path: String, extensions: Array, depth := 0) -> int:
	if not DirAccess.dir_exists_absolute(path):
		return 0
	var total := 0
	for name in DirAccess.get_files_at(path):
		if name.get_extension().to_lower() in extensions:
			var file := FileAccess.open(path.path_join(name), FileAccess.READ)
			if file:
				total += file.get_length()
	if depth > 0:
		for name in DirAccess.get_directories_at(path):
			total += _folder_bytes(path.path_join(name), extensions, depth - 1)
	return total


static func _bytes(amount: int) -> String:
	if amount >= 1024 * 1024 * 1024:
		return "%.2f GiB" % (amount / 1073741824.0)
	if amount >= 1024 * 1024:
		return "%.1f MiB" % (amount / 1048576.0)
	if amount >= 1024:
		return "%.1f KiB" % (amount / 1024.0)
	return "%d bytes" % amount


func _label(body: Node, desc: String) -> void:
	body.add_child(UI.wrapped(desc, 13, UI.MUTED))


func _text(body: Node, caption: String, initial: String, limit := 300) -> LineEdit:
	var row := UI.row(body, 7)
	var hint := UI.label(caption, 13, UI.MUTED)
	hint.custom_minimum_size.x = 137
	row.add_child(hint)
	var value := LineEdit.new()
	value.name = caption.replace(" ", "")
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.max_length = limit
	value.text = initial
	row.add_child(value)
	return value


func _pick(body: Node, label: String, options: Array, chosen := 0) -> OptionButton:
	var row := UI.row(body, 7)
	var hint := UI.label(label, 13, UI.MUTED)
	hint.custom_minimum_size.x = 137
	row.add_child(hint)
	var field := OptionButton.new()
	field.name = label.replace(" ", "")
	field.fit_to_longest_item = false
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for title in options:
		field.add_item(title)
	field.select(clampi(chosen, 0, options.size() - 1))
	row.add_child(field)
	return field


func _toggle(body: Node, caption: String, initial: bool) -> CheckButton:
	var check := CheckButton.new()
	check.name = caption.replace(" ", "")
	check.text = caption
	check.button_pressed = initial
	body.add_child(check)
	return check


func _result(okay: bool, message: String) -> bool:
	if okay:
		refresh()
		view.status(message)
	else:
		view.status(catalog.issue if not catalog.issue.is_empty() else "That change could not be made.", true)
	return okay


func _project_form(edit: bool) -> void:
	var row := catalog.group(view.project, true) if edit else {}
	if edit and row.is_empty():
		view.status("Choose a project to see its preferences.", true)
		return
	_form("Project preferences" if edit else "Start an artwork project", "Keep project", func(body: Node, _window: Window) -> Callable:
		var label := _text(body, "Project name", row.get("name", ""), 100)
		var desc := _text(body, "Description", row.get("description", ""), 500)
		_label(body, "Leave any preference blank. The studio shows differences when relevant and keeps your artwork editable.")
		var values := {}
		var stored: Dictionary = row.get("settings", {})
		var captions := ["Shared palette", "Viewing perspective", "Light direction", "Character size", "Tile size", "Intended physical scale", "Directions", "Animation timing", "Transparency", "Naming suggestions", "Project notes"]
		for index in Catalog.SETTINGS.size():
			var key: String = Catalog.SETTINGS[index]
			values[key] = _text(body, captions[index], stored.get(key, ""), 400)
		var cover := _toggle(body, "Use selected artwork as project cover", false)
		var reference := _toggle(body, "Use selected artwork as shared style references", false)
		var photograph_ids := _selected_ids()
		var profiles := [""]
		var titles := ["Choose when exporting"]
		for profile in catalog.profiles:
			profiles.append(profile.id)
			titles.append(profile.name)
		var style := _pick(body, "Export profile", titles, maxi(0, profiles.find(row.get("profile", ""))))
		return func() -> bool:
			var settings := {}
			for key in values:
				settings[key] = values[key].text
			var cover_id: String = view.focus_id if cover.button_pressed else row.get("cover", "")
			var project_id := view.project
			if edit:
				if not catalog.update_project(project_id, {"name": label.text, "description": desc.text, "settings": settings, "cover": cover_id, "profile": profiles[style.selected], "style_refs": photograph_ids if reference.button_pressed else row.get("style_refs", [])}):
					return false
			else:
				project_id = catalog.make_project(label.text, desc.text, settings, cover_id, profiles[style.selected])
				if project_id.is_empty():
					return false
				if reference.button_pressed:
					catalog.update_project(project_id, {"style_refs": photograph_ids})
			view.project = project_id
			view.scope = ""
			return _result(true, "Saved the project preferences.")
	)


func _collection_form(action_name: String) -> void:
	var existing := catalog.group(view.scope, false)
	var editing := action_name == "collection_edit"
	var copying := action_name == "collection_copy"
	var nested := action_name == "nested"
	if (editing or copying or nested) and existing.is_empty():
		view.status("Choose a collection first.", true)
		return
	_form("Name your collection", "Keep collection", func(body: Node, _window: Window) -> Callable:
		var prefix: String = existing.get("name", "") if editing or copying else ""
		var title := _text(body, "Collection name", prefix + (" copy" if copying else ""), 100)
		var desc := _text(body, "Description", existing.get("description", "") if editing or copying else "", 500)
		if copying:
			_label(body, "The arrangement uses the same saved artwork. You can make an independent variation of any item.")
		return func() -> bool:
			if editing:
				return _result(catalog.rename_collection(existing.id, title.text, desc.text), "Collection details updated.")
			var owner: String = existing.get("project", view.project) if copying or nested else view.project
			var parent: String = existing.id if nested else (existing.parent if copying else "")
			var id := catalog.make_collection(title.text, owner, parent, desc.text, existing.items if copying else [])
			if id.is_empty():
				return false
			view.scope = id
			return _result(true, "Collection created. Select artwork and use Add selected artwork here.")
	, 155)


func _organize(keep: bool) -> void:
	var selected := _selected_ids()
	if selected.is_empty():
		view.status("Select the pieces you want to organize.", true)
		return
	_result(catalog.arrange(view.project if view.scope.is_empty() else view.scope, view.scope.is_empty(), selected, keep),
		"Added selected artwork to this group." if keep else "Removed the selected links. Your saved files are intact.")


func _pick_group() -> void:
	var ids := []
	var labels := []
	for row in catalog.projects:
		ids.append({"id": row.id, "project": true})
		labels.append("Project · " + str(row.name))
	for row in catalog.collections:
		ids.append({"id": row.id, "project": false})
		labels.append("Collection · " + str(row.name))
	if ids.is_empty():
		view.status("Create a project or collection first.", true)
		return
	var chosen := _selected_ids()
	_form("Add artwork to a group", "Add selected artwork", func(body: Node, _window: Window) -> Callable:
		var group := _pick(body, "Add to", labels)
		return func() -> bool:
			var which: Dictionary = ids[group.selected]
			return _result(catalog.arrange(which.id, which.project, chosen, true), "Artwork added.")
	, 110)


func _filters() -> void:
	_form("Narrow the artwork search", "Apply filters", func(body: Node, _window: Window) -> Callable:
		var options: Array = ["Any type"]
		var types := {}
		for row: Dictionary in catalog.items.values():
			types[row.type] = true
		var kind_names := types.keys()
		kind_names.sort()
		options.append_array(kind_names)
		var type := _pick(body, "Artwork type", options, maxi(0, options.find(view.advanced.get("type", ""))))
		var controls := {}
		for entry in [["category", "Category"], ["tag", "Tag"], ["direction", "Viewing direction"], ["use", "Intended use"], ["source", "Creation source"],
				["min_side", "Largest side at least"], ["max_side", "Largest side at most"], ["added_after", "Added since YYYY-MM-DD"], ["modified_after", "Edited since YYYY-MM-DD"]]:
			var initial := str(view.advanced.get(entry[0], ""))
			if entry[0].ends_with("after") and initial.is_valid_int():
				initial = Time.get_date_string_from_unix_time(int(initial))
			controls[entry[0]] = _text(body, entry[1], initial, 100)
		return func() -> bool:
			var filters := {}
			if type.selected > 0:
				filters.type = options[type.selected]
			for key in controls:
				var value: String = controls[key].text.strip_edges()
				if value.is_empty():
					continue
				if key.ends_with("after"):
					var parts := value.split("-")
					if parts.size() != 3 or not Array(parts).all(func(part: String) -> bool: return part.is_valid_int()) or int(parts[1]) < 1 or int(parts[1]) > 12 or int(parts[2]) < 1 or int(parts[2]) > 31:
						catalog.issue = "Use YYYY-MM-DD for a date, such as 2026-12-01."
						return false
					filters[key] = int(Time.get_unix_time_from_datetime_string(value + "T00:00:00"))
				elif key.ends_with("side"):
					if not value.is_valid_int() or int(value) < 1 or int(value) > 4096:
						catalog.issue = "Use a pixel size between 1 and 4,096."
						return false
					filters[key] = int(value)
				else:
					filters[key] = value
			view.advanced = filters
			view._filter()
			return true
	)


func _item_action(action_name: String) -> void:
	var row := _selected()
	if row.is_empty():
		return
	match action_name:
		"favorite": _result(catalog.edit(row.id, {"favorite": not row.favorite}), "Updated the favorite.")
		"archive": _result(catalog.edit(row.id, {"archived": not row.archived}), "Moved the item between the current and archived views.")
		"add_to": _pick_group()
		"details": _details(row)
		"variation":
			_form("Make an independent variation", "Make separate copy", func(body: Node, _window: Window) -> Callable:
				var label := _text(body, "New name", str(row.name) + " copy", 100)
				return func() -> bool:
					var id := catalog.variation(row.id, label.text, view.project)
					if id.is_empty():
						return false
					if not view.scope.is_empty():
						catalog.arrange(view.scope, false, [id], true)
					_show_item(id)
					view.status("Made an independently editable copy.")
					return true
			, 120)
		"revision":
			_form("Keep a named revision", "Keep revision", func(body: Node, _window: Window) -> Callable:
				var label := _text(body, "Revision name", "", 100)
				var approved := _toggle(body, "Mark this revision approved", false)
				_label(body, "This creates a copy of the saved file. Save changes from the drawing editor first.")
				return func() -> bool: return _result(catalog.save_revision(row.id, label.text, approved.button_pressed), "Saved this named revision.")
			, 162)
		"history": _history(row)
		"locate":
			studio._choose_file("Find the moved artwork file", Files.FILTER, FileDialog.FILE_MODE_OPEN_FILE, _locate.bind(row.id))


func _details(row: Dictionary) -> void:
	_form("Edit artwork details", "Save details", func(body: Node, _window: Window) -> Callable:
		var fields := {}
		var labels := [["name", "Name"], ["description", "Description"], ["category", "Category"], ["use", "Intended use"], ["source", "Creation source"], ["viewpoint", "Viewing direction"]]
		for entry in labels:
			fields[entry[0]] = _text(body, entry[1], row.get(entry[0], ""), 500 if entry[0] == "description" else 100)
		var tags := _text(body, "Tags separated by commas", ", ".join(row.tags), 450)
		var history := PackedStringArray()
		for exported in row.exports.slice(0, 6):
			history.append("%s · %s" % [Time.get_date_string_from_unix_time(exported.date), ", ".join(exported.files)])
		if not history.is_empty():
			_label(body, "Recent exports\n" + "\n".join(history))
		return func() -> bool:
			var values := {}
			for key in fields:
				values[key] = fields[key].text
			values.tags = Array(tags.text.split(",", false))
			return _result(catalog.edit(row.id, values), "Artwork details updated.")
	, 405)


func _locate(path: String, id: String) -> void:
	var found := Files.describe(path)
	var original: Dictionary = catalog.items.get(id, {})
	if original.is_empty() or found.is_empty() or Files.extension(original.path) != Files.extension(path) or not catalog.identified(path).is_empty():
		view.status("Choose another file of the same kind that has not already been added.", true)
		return
	var before := catalog.snapshot()
	original.path = path
	catalog._index()
	var registered := catalog.register(path, {}, false)
	_result(not registered.is_empty() and catalog.persist(before), "Found the artwork file again.")


func _history(row: Dictionary) -> void:
	if row.revisions.is_empty():
		view.status("Keep a named revision first to compare it with the current file.")
		return
	_form("Artwork revisions", "Restore as new copy…", func(body: Node, form: Window) -> Callable:
		var names := []
		for revision in row.revisions:
			names.append(("%s · Approved" % revision.name) if revision.approved else revision.name)
		var choose := _pick(body, "Previous version", names)
		var pair: Preview = Preview.new()
		pair.custom_minimum_size.y = 252
		body.add_child(pair)
		var current := Preview.texture_for(Files.thumbnail(row.path, 230))
		var preview := func(index: int) -> void:
			pair.update_view("pair", {"texture": current, "next": Preview.texture_for(Files.thumbnail(row.revisions[index].path, 230)), "left_label": "Current", "right_label": "Saved revision"})
		choose.item_selected.connect(preview)
		preview.call(0)
		body.add_child(UI.button("Remove selected revision…", "Review removal. Current artwork stays in the library.", func() -> void:
			var selected := choose.selected
			form.hide()
			form.queue_free()
			_confirm.call_deferred("Remove this named revision?", "Your current artwork and comparisons stay available. This removes the saved historical copy from the library.", func() -> void:
				_result(catalog.drop_revision(row.id, selected, true), "Removed the named revision.")
			)
		))
		return func() -> bool:
			var selected := choose.selected
			_confirm.call_deferred("Restore this artwork as a new copy?", "The earlier pixels will be available as an independent saved version. Your current original stays intact.", func() -> void:
				var id := catalog.restore_revision(row.id, selected)
				if not id.is_empty():
					_show_item(id)
				_result(not id.is_empty(), "Restored the named revision as a new copy.")
			)
			return true
	, 340)


func _open_item(mode: String) -> void:
	var row := _selected()
	if row.is_empty():
		return
	if not FileAccess.file_exists(row.path):
		view.status("Locate the artwork file before opening it.", true)
		return
	if mode == "open":
		catalog.opened(row.id, view.project)
		if Files.extension(row.path) in ["png", "jpg", "jpeg"]:
			studio._protect_changes(_open_picture.bind(row.path, row.name))
		else:
			studio._open_saved_path(row.path)
		return
	if mode == "reuse" and Files.extension(row.path) in ["pixelstudio", "pixelpiece", "pixelassembly", "pixelbuild", "pixelcharacter"]:
		studio._protect_changes(func() -> void:
			var loaded := Files.open_artwork(row.path)
			if not loaded.has("document"):
				view.status("Could not open the editable layers.", true)
				return
			studio._install_document(loaded.document)
			studio._request("save_piece")
		)
		return
	var image := Files.image(Files.open_artwork(row.path))
	if not image:
		view.status("Could not read a picture from this artwork.", true)
		return
	if mode == "reference":
		studio._show_workspace("Draw Artwork")
		studio.document.set_reference({"image": image, "title": row.name, "position": Vector2i.ZERO, "beside": true, "opacity": 0.75, "visible": true})
		studio._editor._refresh_layers()
		studio._editor.set_notice("Opened a saved picture as an independent drawing reference.")
	else:
		studio._protect_changes(func() -> void:
			_open_picture(row.path, row.name)
			studio._request("save_piece")
		)


func _open_picture(path: String, title: String) -> void:
	var loaded := Files.open_artwork(path)
	var image := Files.image(loaded)
	if not image:
		view.status("Could not read a picture from the artwork.", true)
		return
	var document := Artwork.new(image.get_size())
	document.title = title
	document.protected_path = path
	document.layers[0] = Artwork.make_layer("Saved artwork copy", image)
	studio._install_document(document)


func _compare() -> void:
	var chosen := selected_rows()
	if chosen.size() == 1 and chosen[0].type == "Animation":
		var row: Dictionary = chosen[0]
		chosen = []
		for index in mini(6, int(row.movements[0].count)):
			var next := row.duplicate()
			next.name = "Picture %d" % (index + 1)
			next.frame = index
			chosen.append(next)
	if chosen.size() < 2 or chosen.size() > 6:
		view.status("Choose two to six items, or one animation with several pictures.", true)
		return
	_form("Compare your artwork", "Done", func(body: Node, _window: Window) -> Callable:
		var scale := _pick(body, "View size", ["Common displayed size", "Actual pixels", "Intended scale"])
		var backdrop := _pick(body, "Background", ["Clear", "Light", "Dark"])
		var line := _toggle(body, "Show baseline", true)
		var grid := _toggle(body, "Show guides", false)
		var standards: Dictionary = catalog.group(view.project, true).get("settings", {})
		_label(body, "Shared palette and viewing notes · " + str(standards.get("palette", "Any colors")) + " · " + str(standards.get("viewpoint", "Any view")))
		var cards := GridContainer.new()
		cards.columns = 3 if chosen.size() > 2 else 2
		cards.add_theme_constant_override("h_separation", 8)
		cards.add_theme_constant_override("v_separation", 8)
		body.add_child(cards)
		var pictures: Array = []
		var largest_physical := 1.0
		var unit := ""
		for item in chosen:
			var size: Dictionary = item.get("physical", {})
			if not size.is_empty() and unit.is_empty():
				unit = size.unit
			if not size.is_empty() and size.unit == unit:
				largest_physical = maxf(largest_physical, maxf(size.width, size.height))
			var card := UI.column(cards, 3)
			card.custom_minimum_size.x = 150
			var label := UI.wrapped(item.name, 13, UI.TEXT)
			card.add_child(label)
			var canvas := TextureRect.new()
			canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			canvas.custom_minimum_size = Vector2(135, 104)
			canvas.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			canvas.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			card.add_child(canvas)
			var art := Files.image(Files.open_artwork(item.path), 150, item.get("frame", 0))
			pictures.append({"canvas": canvas, "art": art, "info": item})
			card.add_child(UI.wrapped("%d × %d · %s" % [Details.pair(item.size).x, Details.pair(item.size).y, ", ".join(item.directions) if not item.directions.is_empty() else item.get("viewpoint", "")], 12))
		var draw := func(_anything: Variant) -> void:
			for picture in pictures:
				var art: Image = picture.art
				if not art:
					continue
				var info: Dictionary = picture.info
				var extent := Vector2i(135, 104)
				var area := Artwork.blank(extent)
				if backdrop.selected > 0:
					area.fill(Color("#ded7c8") if backdrop.selected == 1 else Color("#27242c"))
				if grid.button_pressed:
					for x in range(0, extent.x, 8):
						area.fill_rect(Rect2i(x, 0, 1, extent.y), Color("#575d68"))
					for y in range(0, extent.y, 8):
						area.fill_rect(Rect2i(0, y, extent.x, 1), Color("#575d68"))
				var image := art.duplicate()
				var side := 95
				var size := Details.pair(info.size)
				if scale.selected == 1:
					side = mini(side, maxi(size.x, size.y))
				if scale.selected == 2 and not info.physical.is_empty() and info.physical.unit == unit:
					side = maxi(1, roundi(side * maxf(info.physical.width, info.physical.height) / largest_physical))
				var dimensions := Vector2i((Vector2(image.get_size()) * side / maxi(image.get_width(), image.get_height())).round()).max(Vector2i.ONE)
				image.resize(dimensions.x, dimensions.y, Image.INTERPOLATE_NEAREST)
				area.blend_rect(image, Rect2i(Vector2i.ZERO, dimensions), Vector2i((extent.x - dimensions.x) / 2, extent.y - dimensions.y - 6))
				if line.button_pressed:
					area.fill_rect(Rect2i(0, extent.y - 6, extent.x, 1), UI.ACCENT)
				picture.canvas.texture = ImageTexture.create_from_image(area)
		scale.item_selected.connect(draw)
		backdrop.item_selected.connect(draw)
		line.toggled.connect(draw)
		grid.toggled.connect(draw)
		draw.call(0)
		return func() -> bool: return true
	, 500)


func _confirm(title: String, body: String, work: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = title
	var note := UI.wrapped(body, 14)
	note.custom_minimum_size.x = 440
	dialog.add_child(note)
	dialog.confirmed.connect(func() -> void:
		dialog.hide()
		dialog.queue_free()
		work.call_deferred()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	studio.add_child(dialog)
	dialog.popup_centered_clamped()
