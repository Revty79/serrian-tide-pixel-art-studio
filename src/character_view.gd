extends VBoxContainer

const Artwork = preload("res://src/artwork.gd")
const Demo = preload("res://src/demo_art.gd")
const UI = preload("res://src/studio_style.gd")

const DEFAULTS := {"skin": 0, "hair": 0, "cloth": 0, "hairstyle": 1, "outfit": 0, "armor": 1, "weapon": 1}

var selections := DEFAULTS.duplicate()
var visibility := {"Body": true, "Clothing": true, "Armor": true, "Hair": true, "Weapon": true}
var _preview: TextureRect


func _ready() -> void:
	add_theme_constant_override("separation", 9)
	var header := UI.panel(UI.HEADER)
	add_child(header)
	var title := UI.column(UI.margin(header, 13, 8, 13, 8), 1)
	title.add_child(UI.label("Character Builder", 21, UI.TEXT, "heading"))
	title.add_child(UI.label("Demonstration · Mix and match temporary fantasy artwork.", 13, UI.MUTED))

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	var stage := UI.panel(UI.INSET)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(stage)
	var stage_contents := UI.column(UI.margin(stage, 16, 13, 16, 12), 7)
	stage_contents.add_child(UI.label("Live character preview", 15, UI.TEXT, "heading"))
	var backdrop := UI.panel(Color("#202333"), 9)
	backdrop.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_contents.add_child(backdrop)
	_preview = UI.art_preview(Artwork.blank(Demo.FIGURE), Vector2(220, 250))
	UI.margin(backdrop, 28, 18, 28, 18).add_child(_preview)
	stage_contents.add_child(UI.label("Each part is a separate transparent image.", 13, UI.MUTED))

	var panel := UI.panel()
	panel.custom_minimum_size.x = 336
	split.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var scroll_margin := UI.margin(scroll, 14, 12, 14, 12)
	scroll_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var controls := UI.column(scroll_margin, 9)
	controls.add_child(UI.label("Appearance", 17, UI.TEXT, "heading"))
	_add_colors(controls, "Skin color", "skin", Demo.SKIN, ["Peach", "Warm brown", "Copper brown", "Deep brown"])
	_add_options(controls, "Hairstyle", "hairstyle", Demo.HAIRSTYLES)
	_add_colors(controls, "Hair color", "hair", Demo.HAIR, ["Dark plum", "Chestnut", "Wheat", "Silver"])
	controls.add_child(HSeparator.new())
	controls.add_child(UI.label("Clothing and equipment", 17, UI.TEXT, "heading"))
	_add_options(controls, "Clothing", "outfit", Demo.OUTFITS)
	_add_colors(controls, "Clothing color", "cloth", Demo.CLOTH, ["Blue teal", "Berry", "Olive", "Violet"])
	_add_options(controls, "Armor", "armor", Demo.ARMORS)
	_add_options(controls, "Weapon", "weapon", Demo.WEAPONS)
	controls.add_child(HSeparator.new())
	controls.add_child(UI.label("Visible parts", 17, UI.TEXT, "heading"))
	for part in visibility:
		var toggle := CheckBox.new()
		toggle.text = part
		toggle.button_pressed = true
		toggle.tooltip_text = "Show or hide the %s in the preview." % part.to_lower()
		toggle.toggled.connect(_toggle_part.bind(part))
		controls.add_child(toggle)
	_update_preview()


func _add_options(parent: Node, caption: String, key: String, items: Array) -> void:
	var row := UI.row(parent)
	var label := UI.label(caption, 13, UI.MUTED)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var options := OptionButton.new()
	options.name = "Options_" + key
	options.custom_minimum_size = Vector2(144, 32)
	options.tooltip_text = "Choose which %s appears on the character." % caption.to_lower()
	for item in items:
		options.add_item(item)
	options.select(selections[key])
	options.item_selected.connect(_choose.bind(key))
	row.add_child(options)


func _add_colors(parent: Node, caption: String, key: String, colors: Array, names: Array) -> void:
	var row := UI.row(parent, 5)
	var label := UI.label(caption, 13, UI.MUTED)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var group := ButtonGroup.new()
	for index in range(colors.size()):
		var swatch := UI.button("", "%s · %s" % [caption, names[index]], _choose.bind(index, key))
		swatch.name = "Color_%s_%d" % [key, index]
		swatch.custom_minimum_size = Vector2(31, 29)
		swatch.toggle_mode = true
		swatch.button_group = group
		swatch.button_pressed = selections[key] == index
		var color := Color(colors[index])
		swatch.add_theme_stylebox_override("normal", UI.style(color, UI.LINE, 5, 1))
		swatch.add_theme_stylebox_override("hover", UI.style(color, UI.TEXT, 5, 1))
		var selected := UI.style(color, UI.ACCENT, 5, 1)
		selected.set_border_width_all(3)
		swatch.add_theme_stylebox_override("pressed", selected)
		row.add_child(swatch)


func _choose(index: int, key: String) -> void:
	selections[key] = index
	_update_preview()


func _toggle_part(visible: bool, part: String) -> void:
	visibility[part] = visible
	_update_preview()


func preview_image() -> Image:
	var parts := Demo.character(selections)
	var result := Artwork.blank(Demo.FIGURE)
	var bounds := Rect2i(Vector2i.ZERO, Demo.FIGURE)
	for part in parts:
		if visibility[part]:
			result.blend_rect(parts[part], bounds, Vector2i.ZERO)
	return result


func _update_preview() -> void:
	_preview.texture = ImageTexture.create_from_image(preview_image())
