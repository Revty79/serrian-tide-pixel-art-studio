extends VBoxContainer

signal changed
signal reset_requested
signal sample_requested(background: bool)
signal area_requested(enabled: bool)

const UI = preload("res://src/studio_style.gd")
const Artwork = preload("res://src/artwork.gd")
const Convert = preload("res://src/picture_conversion.gd")
const Palette = preload("res://src/conversion_palette.gd")
const COUNTS := [0, 256, 128, 64, 32, 16, 8, -1, -2]
const STYLES := ["Preserve original", "Subtle pixel art", "Detailed pixel art", "Classic pixel art", "Custom conversion"]

var source_size := Vector2i.ONE
var values := Convert.defaults(Vector2i.ONE)
var detail_width: SpinBox
var detail_height: SpinBox
var keep_detail: CheckButton
var lock_ratio: CheckButton
var color_mode: OptionButton
var style_mode: OptionButton
var protect_area: CheckButton
var custom_count: SpinBox
var custom_palette := ""
var lock_colors: Array[int] = []
var area_marking := false
var _shown_palette: Array = []
var _advanced_button: Button
var _locked_notes: Label
var _summary: Label
var _chips: HFlowContainer
var _advanced: AcceptDialog
var _picked_color: ColorPickerButton
var _updating := false


func _ready() -> void:
	add_theme_constant_override("separation", 5)
	style_mode = _choice(self, "Starting style", STYLES, _pick_style)
	keep_detail = _toggle(self, "Keep original detail", true, _keep_detail)
	var row := UI.row(self, 4)
	detail_width = _number(row, "Detail width", 1, Artwork.MAX_SIDE, 1)
	detail_height = _number(row, "Detail height", 1, Artwork.MAX_SIDE, 1)
	detail_width.value_changed.connect(_detail_changed.bind(true))
	detail_height.value_changed.connect(_detail_changed.bind(false))
	lock_ratio = _toggle(self, "Link detail width and height", true, func(_enabled: bool) -> void: pass)
	color_mode = _choice(self, "Colors", ["Keep original colors", "256 colors", "128 colors", "64 colors", "32 colors", "16 colors",
		"8 colors", "Custom color count", "Use a custom palette"], _color_mode)
	custom_count = _number(self, "Custom color count", 2, Palette.MAX_COLORS, 64)
	custom_count.value_changed.connect(func(_number_value: float) -> void: _changed())
	_summary = UI.wrapped("", 12)
	add_child(_summary)
	_advanced_button = UI.button("More conversion controls", "Adjust color, sharp edges, background and protected areas.", open_advanced)
	_advanced_button.name = "AssistAdvancedConversion"
	add_child(_advanced_button)
	add_child(UI.button("Restore original settings", "Keep original detail, colors and finished dimensions. Clear optional effects.", func() -> void:
		reset(source_size)
		reset_requested.emit()
	))
	_reset_controls(values)


func reset(size: Vector2i) -> void:
	source_size = size
	values = Convert.defaults(size)
	lock_colors.clear()
	area_marking = false
	_shown_palette.clear()
	custom_palette = ""
	lock_ratio.set_pressed_no_signal(true)
	style_mode.select(0)
	if is_instance_valid(_advanced):
		_advanced.hide()
		_advanced.queue_free()
		_advanced = null
	_reset_controls(values)


func apply_history(saved: Dictionary, size: Vector2i) -> void:
	reset(size)
	if saved.is_empty():
		return
	var restored := values.duplicate()
	for key in restored:
		var value: Variant = saved.get(key)
		if value != null and typeof(value) == typeof(restored[key]):
			restored[key] = value
	values = restored
	lock_colors.assign(restored.locked)
	var hex := PackedStringArray()
	for rgb: int in restored.custom:
		hex.append("#%06x" % rgb)
	custom_palette = " ".join(hex)
	style_mode.select(4)
	_reset_controls(restored)
	if not custom_palette.is_empty():
		color_mode.select(8)
		_refresh_fields()


func settings(finished: Vector2i, fit: int, area: Rect2i) -> Dictionary:
	var picked: int = COUNTS[color_mode.selected]
	var custom: Array = []
	if picked == -2:
		var read := Palette.parse(custom_palette)
		if read.has("error"):
			return read
		if read.colors.is_empty():
			return {"error": "Add a color in More conversion controls, or choose an automatic color count."}
		custom = read.colors
	var result := values.duplicate()
	result.merge({"detail": detail_size(), "size": finished, "fit": fit,
		"colors": int(custom_count.value) if picked == -1 else (custom.size() if picked == -2 else picked),
		"custom": custom, "locked": lock_colors.duplicate(), "area": area}, true)
	return result


func detail_size() -> Vector2i:
	return source_size if keep_detail.button_pressed else Vector2i(int(detail_width.value), int(detail_height.value))


func lock_color(color: Color) -> void:
	var rgb := color.to_rgba32() >> 8
	if rgb not in lock_colors and lock_colors.size() < Palette.MAX_COLORS:
		lock_colors.append(rgb)
	if is_instance_valid(_picked_color):
		_picked_color.color = color
	_changed()


func background_color(color: Color) -> void:
	_write("background_color", color)


func show_palette(palette: Array) -> void:
	_shown_palette = palette.duplicate()
	if not is_instance_valid(_chips):
		return
	for chip in _chips.get_children():
		_chips.remove_child(chip)
		chip.queue_free()
	for rgb: int in palette.slice(0, 24):
		var block := ColorRect.new()
		block.color = Color.hex((rgb << 8) | 255)
		block.custom_minimum_size = Vector2(16, 16)
		block.tooltip_text = "#%06x" % rgb
		_chips.add_child(block)
	if palette.size() > 24:
		_chips.add_child(UI.label("+%d more" % (palette.size() - 24), 12))


func _pick_style(index: int) -> void:
	if index == 4:
		return
	var chosen := Convert.preset(index, source_size)
	for key in ["texture", "edges", "method", "accuracy"]:
		values[key] = chosen[key]
	_reset_controls(chosen)
	changed.emit()


func _reset_controls(config: Dictionary) -> void:
	_updating = true
	var detail: Vector2i = config.detail
	detail_width.set_value_no_signal(detail.x)
	detail_height.set_value_no_signal(detail.y)
	keep_detail.set_pressed_no_signal(detail == source_size)
	var index := COUNTS.find(config.colors)
	color_mode.select(index if index >= 0 else 7)
	if config.colors >= 2:
		custom_count.set_value_no_signal(config.colors)
	_updating = false
	_refresh_fields()


func _keep_detail(_enabled: bool) -> void:
	_changed()


func _detail_changed(value: float, width: bool) -> void:
	if _updating:
		return
	if lock_ratio.button_pressed:
		var side := float(source_size.y) / source_size.x if width else float(source_size.x) / source_size.y
		var other := detail_height if width else detail_width
		var field := detail_width if width else detail_height
		var paired := clampi(roundi(value * side), 1, Artwork.MAX_SIDE)
		other.set_value_no_signal(paired)
		if value * side > Artwork.MAX_SIDE:
			field.set_value_no_signal(clampi(roundi(paired / side), 1, Artwork.MAX_SIDE))
	_changed()


func _color_mode(index: int) -> void:
	if index == 8 and custom_palette.is_empty():
		open_advanced()
	_changed()


func _refresh_fields() -> void:
	for field in [detail_width, detail_height]:
		field.editable = not keep_detail.button_pressed
	detail_width.get_parent().get_parent().visible = not keep_detail.button_pressed
	lock_ratio.visible = not keep_detail.button_pressed
	lock_ratio.disabled = keep_detail.button_pressed
	custom_count.get_parent().visible = color_mode.selected == 7
	var size := detail_size()
	_summary.text = "Conversion detail · %d × %d pixels" % [size.x, size.y]
	if is_instance_valid(_locked_notes):
		var labels := PackedStringArray()
		for rgb: int in lock_colors.slice(0, 8):
			labels.append("#%06x" % rgb)
		_locked_notes.text = "No colors picked." if labels.is_empty() else "%d protected · %s" % [lock_colors.size(), "  ".join(labels)]


func _changed() -> void:
	if not _updating:
		style_mode.select(4)
		_refresh_fields()
		changed.emit()


func _write(key: String, value: Variant) -> void:
	values[key] = value
	_changed()


func open_advanced() -> void:
	if is_instance_valid(_advanced):
		return
	var dialog := AcceptDialog.new()
	_advanced = dialog
	dialog.title = "More conversion controls"
	dialog.ok_button_text = "Back to comparison"
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(535, 436)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	dialog.add_child(scroll)
	var column := UI.column(scroll, 6)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_section(column, "Keep small details", "Smooth reduction blends nearby squares. Nearest pixel copies a single square and is useful for existing pixel art.")
	_choice(column, "Method", Convert.METHODS, _write_index.bind("method")).select(values.method)
	_amount(column, "edges", "Protect edges and fine marks", 0, 100, 0, "Keep strong boundaries and small markings when making the picture smaller.")
	_amount(column, "texture", "Simplify texture", 0, 100, 0, "Blend similar neighboring pixels. Strong edges have more protection as the edge setting increases.")
	_toggle(column, "Remove isolated specks", values.cleanup, _write_toggle.bind("cleanup"))
	_section(column, "Change the color and light", "Higher color accuracy gives common shades more weight. Lower values give less common color families more room.")
	_amount(column, "accuracy", "Color accuracy", 0, 100, 75, "Changes how an automatic palette represents both common and small color regions.")
	_amount(column, "intensity", "Color intensity", 0, 200, 100, "Make colors softer or more vivid.")
	_amount(column, "brightness", "Brightness", -100, 100, 0, "Lighten or darken the picture.")
	_amount(column, "contrast", "Contrast", 0, 250, 100, "Change the difference between dark and light.")
	_toggle(column, "Mix alternating pixels (dithering)", values.dither, _write_toggle.bind("dither"))
	_section(column, "Keep the colors that matter", "A picked color gets space in the palette. Protecting a color family reserves a representative shade. A marked area keeps its colors and may add more than the chosen count.")
	_toggle(column, "Protect greens", bool(int(values.families) & 1), _family.bind(1))
	_toggle(column, "Protect browns and golds", bool(int(values.families) & 2), _family.bind(2))
	protect_area = _toggle(column, "Mark an area on the original", area_marking, func(enabled: bool) -> void:
		area_marking = enabled
		area_requested.emit(enabled)
		if enabled:
			_close_advanced()
	)
	var picked := UI.row(column, 5)
	picked.add_child(UI.button("Pick from original", "Click one color in the original picture to protect it.", func() -> void:
		_close_advanced()
		sample_requested.emit(false)
	))
	picked.add_child(UI.button("Remove last picked color", "Take the last color out of the protected colors.", func() -> void:
		if not lock_colors.is_empty():
			lock_colors.pop_back()
			_changed()
	))
	_locked_notes = UI.wrapped("", 12)
	column.add_child(_locked_notes)
	var custom := LineEdit.new()
	custom.name = "ConversionCustomPalette"
	custom.text = custom_palette
	custom.placeholder_text = "#287b54 #a96036 #efba63"
	custom.max_length = Palette.MAX_COLORS * 9
	custom.tooltip_text = "Choose Use a custom palette under Colors to apply these colors."
	custom.text_changed.connect(func(next: String) -> void:
		custom_palette = next
		_changed()
	)
	column.add_child(UI.label("Custom palette", 13))
	column.add_child(custom)
	var add := UI.row(column, 5)
	_picked_color = ColorPickerButton.new()
	_picked_color.edit_alpha = false
	_picked_color.custom_minimum_size.x = 52
	_picked_color.color = Color("#287b54")
	add.add_child(_picked_color)
	add.add_child(UI.button("Add swatch to palette", "Add the chosen color to the custom palette.", func() -> void:
		custom.text = (custom.text + " #" + _picked_color.color.to_html(false)).strip_edges()
		custom_palette = custom.text
		_changed()
	))
	_chips = HFlowContainer.new()
	column.add_child(_chips)
	show_palette(_shown_palette)
	_section(column, "Clear areas and outlines", "Clear a chosen color removes matching colors anywhere in the picture. Fill clear areas paints behind the picture.")
	_choice(column, "Background", Convert.BACKGROUNDS, _write_index.bind("background")).select(values.background)
	_swatch(column, "Background color", "background_color", false)
	column.add_child(UI.button("Pick background color from original", "Click a color in the original picture.", func() -> void:
		_close_advanced()
		sample_requested.emit(true)
	))
	_amount(column, "tolerance", "Similar background colors", 0, 100, 0, "Use with Clear a chosen color. Raise it to include nearby shades.")
	_toggle(column, "Add an outline around painted shapes", values.outline, _write_toggle.bind("outline"))
	_swatch(column, "Outline color", "outline_color", true)
	_amount(column, "thickness", "Outline thickness in pixels", 1, 8, 1, "Sets how far an outline reaches into clear pixels.", 1)
	_refresh_fields()
	dialog.confirmed.connect(_close_advanced)
	dialog.canceled.connect(_close_advanced)
	dialog.close_requested.connect(_close_advanced)
	add_child(dialog)
	dialog.popup_centered_clamped(Vector2i(570, 505))


func _close_advanced() -> void:
	if is_instance_valid(_advanced):
		_advanced.hide()
		_advanced.queue_free()
		_advanced = null


func _section(parent: Node, title: String, wording: String) -> void:
	parent.add_child(UI.label(title, 15, UI.TEXT, "heading"))
	parent.add_child(UI.wrapped(wording, 12))


func _number(parent: Node, title: String, low: int, high: int, value: int) -> SpinBox:
	var column := UI.column(parent, 2)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(UI.label(title, 12, UI.TEXT))
	var field := SpinBox.new()
	field.name = "Conversion" + title.replace(" ", "")
	field.min_value = low
	field.max_value = high
	field.value = value
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(field)
	return field


func _amount(parent: Node, key: String, title: String, low: int, high: int, reset_value: int, help: String, divisor := 100) -> void:
	var row := UI.row(parent, 5)
	var field := _number(row, title, low, high, roundi(float(values[key]) * divisor))
	field.tooltip_text = help
	field.value_changed.connect(func(value: float) -> void:
		_write(key, int(value) if divisor == 1 else value / divisor)
	)
	var reset_button := UI.button("Reset", "Reset " + title.to_lower() + ".", func() -> void: field.value = reset_value)
	row.add_child(reset_button)


func _toggle(parent: Node, caption: String, initial: bool, changed_value: Callable) -> CheckButton:
	var button := CheckButton.new()
	button.text = caption
	button.button_pressed = initial
	button.toggled.connect(changed_value)
	parent.add_child(button)
	return button


func _choice(parent: Node, caption: String, entries: Array, selected: Callable) -> OptionButton:
	parent.add_child(UI.label(caption, 12, UI.TEXT))
	var option := OptionButton.new()
	option.name = "Conversion" + caption.replace(" ", "")
	option.fit_to_longest_item = false
	for entry: String in entries:
		option.add_item(entry)
	option.item_selected.connect(selected)
	parent.add_child(option)
	return option


func _swatch(parent: Node, title: String, key: String, alpha: bool) -> void:
	var row := UI.row(parent, 5)
	row.add_child(UI.label(title, 12, UI.TEXT))
	var button := ColorPickerButton.new()
	button.edit_alpha = alpha
	button.custom_minimum_size.x = 62
	button.color = values[key]
	button.color_changed.connect(func(color: Color) -> void: _write(key, color))
	row.add_child(button)


func _write_index(value: int, key: String) -> void:
	_write(key, value)


func _write_toggle(value: bool, key: String) -> void:
	_write(key, value)


func _family(enabled: bool, mask: int) -> void:
	_write("families", int(values.families) | mask if enabled else int(values.families) & ~mask)
