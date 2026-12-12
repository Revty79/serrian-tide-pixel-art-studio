extends RefCounted

const PixelPreview = preload("res://src/pixel_preview.gd")

const BACK := Color("#10131b")
const HEADER := Color("#151923")
const PANEL := Color("#191e2a")
const INSET := Color("#131721")
const LINE := Color("#2d3444")
const TEXT := Color("#edf0f6")
const MUTED := Color("#a5afc3")
const ACCENT := Color("#f2b981")
const ACCENT_INK := Color("#2b211e")
const DANGER := Color("#ffaeac")



static func style(color: Color, border := Color.TRANSPARENT, radius := 7, padding := 10) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1 if border.a > 0 else 0)
	box.set_corner_radius_all(radius)
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = padding
	box.content_margin_bottom = padding
	return box


static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = _font(["Segoe UI", "Noto Sans", "DejaVu Sans"])
	theme.default_font_size = 14
	var _heading := _font(["Segoe UI", "Noto Sans", "DejaVu Sans"], 650)
	var _mono := _font(["Cascadia Mono", "Consolas", "DejaVu Sans Mono"])
	Engine.set_meta("studio_fonts", {"heading": _heading, "mono": _mono})
	for type in ["Button", "MenuButton", "OptionButton", "CheckButton"]:
		theme.set_stylebox("normal", type, style(Color("#242a38"), LINE, 7, 7))
		theme.set_stylebox("hover", type, style(Color("#30384b"), Color("#48536b"), 7, 7))
		theme.set_stylebox("pressed", type, style(Color("#37303a"), Color("#8b6a55"), 7, 7))
		theme.set_stylebox("disabled", type, style(Color("#1d2230"), LINE, 7, 7))
		theme.set_stylebox("focus", type, _focus())
		theme.set_color("font_color", type, TEXT)
		theme.set_color("font_hover_color", type, TEXT)
		theme.set_color("font_pressed_color", type, ACCENT)
		theme.set_color("font_hover_pressed_color", type, ACCENT)
		theme.set_color("font_disabled_color", type, Color("#818ba0"))
		theme.set_constant("h_separation", type, 8)
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_color", "RichTextLabel", TEXT)
	theme.set_color("default_color", "RichTextLabel", TEXT)
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_stylebox("normal", "LineEdit", style(INSET, LINE, 6, 7))
	theme.set_stylebox("focus", "LineEdit", _focus())
	theme.set_stylebox("panel", "PopupMenu", style(PANEL, LINE, 7, 6))
	theme.set_stylebox("hover", "PopupMenu", style(Color("#34364a"), Color.TRANSPARENT, 5, 3))
	theme.set_color("font_color", "PopupMenu", TEXT)
	theme.set_constant("v_separation", "PopupMenu", 8)
	theme.set_stylebox("panel", "AcceptDialog", style(PANEL, LINE, 9, 16))
	var window_frame := style(PANEL, LINE, 8, 9)
	window_frame.expand_margin_top = 26
	theme.set_constant("title_height", "Window", 26)
	theme.set_stylebox("embedded_border", "Window", window_frame)
	theme.set_stylebox("embedded_unfocused_border", "Window", window_frame)
	theme.set_color("title_color", "Window", TEXT)
	theme.set_stylebox("panel", "Tree", style(INSET, LINE))
	theme.set_color("font_color", "Tree", TEXT)
	theme.set_stylebox("scroll", "HScrollBar", style(INSET, Color.TRANSPARENT, 3, 2))
	theme.set_stylebox("scroll", "VScrollBar", style(INSET, Color.TRANSPARENT, 3, 2))
	for type in ["HScrollBar", "VScrollBar"]:
		for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
			theme.set_stylebox(state, type, style(Color("#465069"), Color.TRANSPARENT, 3, 3))
	for type in ["HSplitContainer", "VSplitContainer"]:
		theme.set_constant("separation", type, 9)
	return theme


static func _font(names: PackedStringArray, weight := 400) -> SystemFont:
	var font := SystemFont.new()
	font.font_names = names
	font.font_weight = weight
	return font


static func _focus() -> StyleBoxFlat:
	var outline := style(Color.TRANSPARENT, ACCENT, 7, 7)
	outline.draw_center = false
	return outline


static func panel(color := PANEL, radius := 9, border := LINE, padding := 0) -> PanelContainer:
	var view := PanelContainer.new()
	view.add_theme_stylebox_override("panel", style(color, border, radius, padding))
	return view


static func margin(parent: Node, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var view := MarginContainer.new()
	view.add_theme_constant_override("margin_left", left)
	view.add_theme_constant_override("margin_top", top)
	view.add_theme_constant_override("margin_right", right)
	view.add_theme_constant_override("margin_bottom", bottom)
	parent.add_child(view)
	return view


static func column(parent: Node, separation := 8) -> VBoxContainer:
	var view := VBoxContainer.new()
	view.add_theme_constant_override("separation", separation)
	parent.add_child(view)
	return view


static func row(parent: Node, separation := 8) -> HBoxContainer:
	var view := HBoxContainer.new()
	view.add_theme_constant_override("separation", separation)
	parent.add_child(view)
	return view


static func label(value: String, size := 14, color := TEXT, kind := "") -> Label:
	var view := Label.new()
	view.text = value
	view.add_theme_font_size_override("font_size", size)
	view.add_theme_color_override("font_color", color)
	if kind in ["heading", "mono"] and Engine.has_meta("studio_fonts"):
		view.add_theme_font_override("font", Engine.get_meta("studio_fonts")[kind])
	return view


static func wrapped(value: String, size := 14, color := MUTED) -> Label:
	var view := label(value, size, color)
	view.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return view


static func spacer(parent: Node, width := 0, height := 0) -> void:
	var view := Control.new()
	view.custom_minimum_size = Vector2(width, height)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width == 0 and height == 0:
		view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(view)


static func button(caption: String, hint: String, action: Callable, variant := "", symbol := "") -> Button:
	var view := Button.new()
	view.text = caption
	view.tooltip_text = hint
	view.custom_minimum_size.y = 34
	view.pressed.connect(action)
	if not symbol.is_empty():
		view.icon = icon(symbol)
	if variant == "primary":
		view.add_theme_stylebox_override("normal", style(ACCENT, Color.TRANSPARENT, 7, 8))
		view.add_theme_stylebox_override("hover", style(Color("#ffcb9b"), Color.TRANSPARENT, 7, 8))
		view.add_theme_stylebox_override("pressed", style(Color("#dca776"), Color.TRANSPARENT, 7, 8))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			view.add_theme_color_override(state, ACCENT_INK)
	elif variant == "ghost":
		view.add_theme_stylebox_override("normal", style(Color.TRANSPARENT, Color.TRANSPARENT, 7, 7))
	return view


static func art_preview(image: Image, minimum: Vector2) -> PixelPreview:
	var preview := PixelPreview.new()
	preview.texture = ImageTexture.create_from_image(image)
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.custom_minimum_size = minimum
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return preview


static func icon(symbol: String) -> ImageTexture:
	if not Engine.has_meta("studio_icons"):
		Engine.set_meta("studio_icons", {})
	var _icons: Dictionary = Engine.get_meta("studio_icons")
	if _icons.has(symbol):
		return _icons[symbol]
	var image := Image.create_empty(18, 18, false, Image.FORMAT_RGBA8)
	var ink := "#d9deed"
	var paths: Array
	match symbol:
		"brand": paths = [[3,8,3,4,7,4,7,1,11,1,11,4,15,4,15,12,12,12,12,15,8,15,8,12,3,12,3,8], [6,7,7,7], [10,7,11,7], [7,10,10,10]]
		"pencil": paths = [[3,14,4,10,12,2,15,5,7,13,3,14], [10,4,13,7], [4,10,7,13]]
		"eraser": paths = [[2,11,10,3,15,8,9,14,5,14,2,11], [6,7,12,11], [9,14,16,14]]
		"fill": paths = [[3,8,8,3,14,9,8,15,3,10,3,8], [3,8,13,8], [6,2,9,5], [15,10,16,13,15,14,14,13,15,10]]
		"picker": paths = [[3,14,3,12,8,7,7,6,9,4,11,5,14,2,16,4,13,7,14,9,12,11,11,10,6,15,3,14]]
		"line": paths = [[3,14,14,3], [2,13,2,15,4,15], [13,2,15,2,15,4]]
		"rectangle": paths = [[2,4,15,4,15,13,2,13,2,4]]
		"pan": paths = [[8,2,8,15], [2,8,15,8], [6,4,8,2,10,4], [6,13,8,15,10,13], [4,6,2,8,4,10], [13,6,15,8,13,10]]
		"eye": paths = [[2,8,5,5,12,5,15,8,12,11,5,11,2,8], [8,7,9,7,9,9,8,9,8,7]]
		"eye_off": paths = [[2,8,5,5,12,5,15,8,12,11,5,11,2,8], [3,14,14,3]]
		"plus": paths = [[4,8,13,8], [8,4,8,13]]
		"minus": paths = [[4,8,13,8]]
		"up": paths = [[4,9,8,5,12,9], [8,5,8,14]]
		"down": paths = [[4,9,8,13,12,9], [8,4,8,13]]
		"trash": paths = [[4,5,14,5], [5,6,6,14,12,14,13,6], [7,4,7,3,11,3,11,4], [8,8,8,12], [10,8,10,12]]
		"undo": paths = [[6,4,2,8,6,12], [3,8,12,8,14,10,14,13]]
		"redo": paths = [[11,4,15,8,11,12], [14,8,5,8,3,10,3,13]]
		"grid": paths = [[3,3,14,3,14,14,3,14,3,3], [3,8,14,8], [8,3,8,14]]
		"folder": paths = [[2,5,7,5,8,7,15,7,15,13,2,13,2,5]]
		"file": paths = [[4,2,10,2,14,6,14,15,4,15,4,2], [10,2,10,6,14,6]]
		"import": paths = [[3,10,3,14,14,14,14,10], [8,2,8,11], [5,8,8,11,11,8]]
		"fit": paths = [[2,6,2,2,6,2], [11,2,15,2,15,6], [2,11,2,15,6,15], [11,15,15,15,15,11], [6,6,11,6,11,11,6,11,6,6]]
		_ : paths = [[3,3,14,3,14,14,3,14,3,3]]
	if symbol == "brand":
		ink = "#f2b981"
	for path in paths:
		for index in range(0, path.size() - 2, 2):
			_icon_line(image, Vector2(path[index], path[index + 1]), Vector2(path[index + 2], path[index + 3]), Color(ink))
	_icons[symbol] = ImageTexture.create_from_image(image)
	return _icons[symbol]


static func _icon_line(image: Image, start: Vector2, end: Vector2, ink: Color) -> void:
	var steps := ceili(start.distance_to(end))
	for step in range(steps + 1):
		var point := Vector2i(start.lerp(end, float(step) / maxi(1, steps)).round())
		image.set_pixelv(point, ink)
