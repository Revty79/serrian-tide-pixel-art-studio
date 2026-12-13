extends Node

const Store = preload("res://src/recovery_store.gd")
const Artwork = preload("res://src/artwork.gd")
const Details = preload("res://src/component_details.gd")
const Motion = preload("res://src/animation_project.gd")
const Collection = preload("res://src/specialty_project.gd")
const Original = preload("res://src/character_construction.gd")
const Fashion = preload("res://src/character_profile.gd")
const UI = preload("res://src/studio_style.gd")
const Anatomy = preload("res://src/anatomy_project.gd")
const FlatRig = preload("res://src/anatomy_flat_rig.gd")
const QUIET_MS := 4000
const SAVE_INTERVAL_MS := 20000
const POLL_MS := 750
const LABELS := {"drawing": "Drawing or assembly", "frame": "Animation frame drawing", "animation": "Animation",
	"original": "Original character", "fashion": "Fashion character", "collection": "Artwork collection",
	"anatomy": "3D character", "flat_rig": "Movable drawing", "captured_motion": "Captured animation"}

var studio
var store: Store
var button: Button
var _active := {}
var _next_poll := 0
var _working: Thread
var _saving := {}
var _last_problem := ""
var _notice: ConfirmationDialog


func configure(folder: String, trigger: Button) -> void:
	store = Store.new(folder)
	button = trigger
	if not folder.is_empty():
		store.remove_orphans()
	_update_button()
	if button.visible:
		offer.call_deferred()


func _process(_delta: float) -> void:
	if not store or store.root.is_empty():
		return
	_finish_write()
	var now := Time.get_ticks_msec()
	if now >= _next_poll:
		_next_poll = now + POLL_MS
		checkpoint()


func _objects() -> Dictionary:
	var drawing: Artwork = studio.document if not studio._animation.draft else studio._animation._original_drawing
	return {"drawing": drawing, "frame": studio._animation.draft, "animation": studio._animation.view.project,
		"original": studio.construction, "fashion": studio.character, "collection": studio._specialty.project,
		"anatomy": studio._anatomy.project, "flat_rig": studio._anatomy.flat,
		"captured_motion": studio._anatomy.take if studio._anatomy.take != studio._animation.view.project else null}


func _state(kind: String, value: RefCounted) -> Dictionary:
	match kind:
		"drawing", "frame":
			return {"changed": value.is_dirty(), "stamp": value.revision_number(), "title": value.title}
		"animation", "captured_motion":
			return {"changed": value.dirty(), "stamp": value.revision, "title": value.name}
		"collection":
			return {"changed": value.is_dirty(), "stamp": value.revision, "title": value.name}
		_:
			return {"changed": value.dirty(), "stamp": value.state.hash(), "title": value.title()}


func checkpoint(force := false) -> bool:
	if not store or store.root.is_empty() or _working or not studio._editor.canvas._gesture.is_empty():
		return false
	var now := Time.get_ticks_msec()
	var candidates: Array[Dictionary] = []
	var objects := _objects()
	for kind in objects:
		var value: RefCounted = objects[kind]
		var id := value.get_instance_id() if value else 0
		var active: Dictionary = _active.get(kind, {})
		if not active.is_empty() and active.object != id:
			_drop(kind)
			active = {}
		if not value:
			continue
		# Keep one recovery slot for this character. Snapshot accepted guide
		# changes only, never a mask, tentative copy or temporary test pose.
		if kind=="flat_rig":
			var guide = studio._anatomy.guide
			if is_instance_valid(guide) and guide.original==value and guide.rig.dirty():
				value=guide.rig
		var state := _state(kind, value)
		if not state.changed:
			if not active.is_empty():
				_drop(kind)
			continue
		if active.is_empty():
			active = {"object": id, "id": Details.new_id(), "stamp": state.stamp, "changed_at": now, "last_saved": -SAVE_INTERVAL_MS, "saved": -2, "entry": {}}
			_active[kind] = active
		elif active.stamp != state.stamp:
			active.changed_at = now
			active.stamp = state.stamp
		if active.saved != active.stamp and (force or (now - active.changed_at >= QUIET_MS and now - active.last_saved >= SAVE_INTERVAL_MS)):
			candidates.append({"kind": kind, "value": value, "state": state, "active": active})
	if candidates.is_empty():
		return false
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.active.last_saved) < int(b.active.last_saved))
	var first := candidates[0]
	return _begin_write(first.kind, first.value, first.state.title, first.active, now)


func _begin_write(kind: String, value: RefCounted, title: String, active: Dictionary, now: int) -> bool:
	active.last_saved = now
	var work := _snapshot(kind, value)
	if not work.is_valid():
		_problem("This drawing needs more memory to keep an automatic copy. Save it manually when you can.")
		return false
	var original = studio._anatomy.flat if kind=="flat_rig" else value
	var source: String = original.path if not original.path.is_empty() else original.protected_path
	_working = Thread.new()
	_saving = {"kind": kind, "id": active.id, "stamp": active.stamp}
	if _working.start(store.write.bind(active.id, kind, title, source, work)) != OK:
		_working = null
		_saving.clear()
		_problem("The studio could not start an automatic save. Your editable artwork is still open.")
		return false
	return true


func _snapshot(kind: String, value: RefCounted) -> Callable:
	match kind:
		"drawing", "frame":
			var copy: Artwork = value.copy_for_variation(true)
			return (func(path: String) -> Error: return copy.save_project(path)) if copy else Callable()
		"animation", "captured_motion", "collection":
			var copy: RefCounted = value.variation()
			copy.name = value.name
			return func(path: String) -> Error: return copy.save(path)
		"original":
			var copy: Original = value.copy_for_variation()
			copy.state = value.state.duplicate(true)
			return _save_original.bind(copy)
		"fashion":
			var state: PackedByteArray = value.serialize()
			return func(path: String) -> Error: return Artwork.write_local(path, state)
		"anatomy", "flat_rig":
			var copy: RefCounted = value.copy()
			return func(path: String) -> Error: return copy.save(path)
	return Callable()


static func _save_original(path: String, copy: Original) -> Error:
	var drawing := copy.to_artwork()
	return drawing.save_project(path, {"version": Original.VERSION, "state": copy.state}) if drawing else ERR_OUT_OF_MEMORY


func _finish_write(wait := false) -> void:
	if not _working or (_working.is_alive() and not wait):
		return
	var answer: Dictionary = _working.wait_to_finish()
	_working = null
	var record := _saving
	_saving = {}
	if not answer.has("entry"):
		_problem(answer.get("error", "The automatic copy could not be saved."))
		return
	var active: Dictionary = _active.get(record.kind, {})
	if active.get("id") == record.id:
		active.entry = answer.entry
		active.saved = record.stamp
	_last_problem = ""
	_update_button()


func _drop(kind: String) -> void:
	var entry: Dictionary = _active[kind].entry
	_active.erase(kind)
	if not entry.is_empty():
		store.discard(entry)
		_update_button()


func finish_session() -> void:
	if not store or store.root.is_empty():
		return
	_finish_write(true)
	for kind in _active.keys():
		_drop(kind)


func _exit_tree() -> void:
	# A forced exit keeps completed recovery data. Discarding only happens
	# through the ordinary close flow after its save prompts.
	if _working:
		_working.wait_to_finish()


func _problem(message: String) -> void:
	if _last_problem == message:
		return
	_last_problem = message
	if studio._drawing_workspace():
		studio._editor.set_notice(message)
	button.tooltip_text = message


func _update_button() -> void:
	var count := store.entries().size()
	button.visible = count > 0
	button.text = "Recover artwork" if count == 0 else "Recover artwork (%d)" % count
	button.tooltip_text = "Review automatic copies or open an earlier saved file."


func offer() -> void:
	if not store or is_instance_valid(_notice):
		return
	var rows := store.entries()
	if rows.is_empty():
		return
	var dialog := ConfirmationDialog.new()
	_notice = dialog
	dialog.title = "Recover artwork"
	dialog.dialog_hide_on_ok = false
	dialog.ok_button_text = "Open recovered copy"
	dialog.cancel_button_text = "Decide later"
	var saved_button := dialog.add_button("Open last saved", true, "saved")
	dialog.add_button("Discard copy…", true, "discard")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(520, 242)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	dialog.add_child(scroll)
	var content := UI.column(scroll, 8)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(UI.wrapped("The studio kept these automatic copies. Pick one to continue editing. Your normally saved file stays available.", 14))
	var list := ItemList.new()
	list.name = "RecoveryCopies"
	list.custom_minimum_size.y = 150
	content.add_child(list)
	var zone_minutes := int(Time.get_time_zone_from_system().get("bias", 0))
	for row in rows:
		var date := Time.get_datetime_string_from_unix_time(int(row.date) + zone_minutes * 60, true).left(16)
		list.add_item("%s · %s · %s" % [date, LABELS[row.kind], str(row.title).left(70)])
		list.set_item_tooltip(list.get_item_count() - 1, row.title)
	list.select(0)
	var explanation := UI.wrapped("", 13)
	content.add_child(explanation)
	var pick := func(index: int) -> void:
		var row := rows[index]
		explanation.text = ("Last saved file · " + row.source.get_file()) if not row.source.is_empty() and FileAccess.file_exists(row.source) else "This artwork has no available saved file yet."
		if not row.readable:
			explanation.text += " The automatic copy is incomplete."
		dialog.get_ok_button().disabled = not row.readable
		saved_button.disabled = row.source.is_empty() or not FileAccess.file_exists(row.source)
	list.item_selected.connect(pick)
	dialog.confirmed.connect(func() -> void:
		var row := rows[list.get_selected_items()[0]]
		_dismiss(dialog)
		recover.call_deferred(row)
	)
	dialog.custom_action.connect(func(action: StringName) -> void:
		var row := rows[list.get_selected_items()[0]]
		_dismiss(dialog)
		if action == &"saved":
			studio._open_saved_path.call_deferred(row.source)
		else:
			_confirm_discard.call_deferred(row)
	)
	dialog.canceled.connect(_dismiss.bind(dialog))
	dialog.close_requested.connect(_dismiss.bind(dialog))
	studio.add_child(dialog)
	pick.call(0)
	dialog.popup_centered_clamped(Vector2i(560, 308))


func _dismiss(dialog: Window) -> void:
	dialog.hide()
	dialog.queue_free()


func _confirm_discard(row: Dictionary) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Discard this automatic copy?"
	dialog.dialog_text = "This removes only the recovery copy of “%s”." % str(row.title).left(65)
	dialog.ok_button_text = "Discard copy"
	dialog.confirmed.connect(func() -> void:
		for kind in _active.keys():
			if _active[kind].id == row.id:
				_active[kind].entry = {}
		store.discard(row)
		_update_button()
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	studio.add_child(dialog)
	dialog.popup_centered_clamped(Vector2i(480, 138))


func recover(row: Dictionary) -> void:
	var path := store.data_path(row)
	if path.is_empty():
		return
	var kind: String = row.kind
	match kind:
		"drawing", "frame":
			if studio._animation.draft:
				studio._report_problem("Finish the open animation frame", "Keep or close the current frame before opening a recovered drawing.")
				return
			studio._protect_changes(_restore.bind(row, path))
		"animation", "captured_motion": studio._animation.protect(_restore.bind(row, path))
		"collection": studio._specialty.protect(_restore.bind(row, path))
		"original": studio._protect_original(_restore.bind(row, path))
		"fashion": studio._protect_character(_restore.bind(row, path))
		"anatomy": studio._anatomy._protect_model(_restore.bind(row, path))
		"flat_rig": studio._anatomy._protect_flat(_restore.bind(row, path))


func _restore(row: Dictionary, path: String) -> void:
	var kind: String = row.kind
	var value: RefCounted
	match kind:
		"drawing", "frame", "original":
			var opened := Artwork.load_project(path)
			if opened.has("document"):
				if kind == "original":
					value = Original.load_source(opened.get("construction"))
					if value and value.dimensions() == opened.document.dimensions:
						value._saved = {}
						value.protected_path = row.source
						studio._install_original(value)
					else:
						value = null
				else:
					value = opened.document
					value.mark_recovered(row.title, row.source)
					studio._install_document(value)
					studio._editor.set_notice("Recovered an editable copy. Choose Save to give it a separate name.")
		"fashion":
			var opened := Fashion.load_character(path)
			if opened.has("character"):
				value = opened.character
				value._saved = {}
				value.path = ""
				value.protected_path = row.source
				studio._show_demo_fashion()
				studio._install_character(value)
		"animation", "captured_motion":
			var opened := Motion.load_file(path)
			if opened.has("project"):
				value = opened.project
				value.path = ""
				value.saved_revision = -1
				value.protected_path = row.source
				studio._animation._show_project(value)
				studio._animation.view.notice("Recovered a separate editable animation. Choose a new name to save it.")
		"collection":
			var opened := Collection.read(path)
			if opened.has("project"):
				value = opened.project
				value.path = ""
				value.saved_revision = -1
				value.protected_path = row.source
				studio._specialty._swap(value)
				studio._show_workspace("Tileset Studio" if not value.entries("tile").is_empty() else "Connected Sections")
				studio._specialty.notify("Recovered a separate collection. Choose a new name to save it.")
		"anatomy", "flat_rig":
			var opened := Anatomy.read(path, "character") if kind == "anatomy" else FlatRig.read(path)
			value = opened.get("project" if kind == "anatomy" else "rig")
			if value:
				value._saved = {}
				value.path = ""
				value.protected_path = row.source
				if kind == "anatomy":
					studio._anatomy.install_model(value)
				else:
					studio._anatomy.install_flat(value)
				studio._anatomy.notice("Recovered an editable copy. Choose a separate name when saving.")
	if not value:
		studio._report_problem("Could not recover this copy", "The automatic file is incomplete or damaged. Open the last saved file or choose another recovery copy.")
		return
	var track := "drawing" if kind == "frame" else ("animation" if kind == "captured_motion" else kind)
	if _active.has(track) and _active[track].id != row.id:
		_drop(track)
	var state := _state(track, value)
	_active[track] = {"object": value.get_instance_id(), "id": row.id, "stamp": state.stamp, "saved": state.stamp,
		"changed_at": Time.get_ticks_msec(), "last_saved": Time.get_ticks_msec(), "entry": row}
	_update_button()
