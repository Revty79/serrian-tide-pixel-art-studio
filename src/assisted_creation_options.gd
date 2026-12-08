extends VBoxContainer

const UI = preload("res://src/studio_style.gd")
const Online = preload("res://src/openai_image_provider.gd")
const STYLES := ["Describe my own style", "Simple retro pixel art", "Classic RPG pixel art", "Detailed pixel art", "High-resolution pixel art", "Painted 2D artwork", "Realistic game artwork"]
const STYLE_WORDS := ["", "Use hard pixel edges, bold pixel clusters, a short palette and readable silhouettes.", "Use crisp RPG sprite clusters, selective outlines and a small ramp of colors per material.", "Use deliberate pixel clusters, selective outlines and textured details.", "Keep high-resolution shapes while using visibly placed pixel clusters and crisp edges.", "Use hand-painted shapes, intentional color transitions and distinct light direction.", "Use realistic materials, lighting and proportions in the requested game viewpoint."]
const DETAILS := ["Describe my own detail", "Very simple", "Simple", "Moderate", "Detailed", "Highly detailed"]
const DETAIL_WORDS := ["", "Use only broad shapes, two or three shades per surface, and the markings needed to recognize the subject.", "Use clear broad silhouettes, short color ramps and a few defining details. Avoid tiny textures.", "Keep key features and a few interior lines. Simplify small textures and gradients.", "Keep fine clothing, material and surface details with distinct outlines.", "Keep fine markings and detailed material changes that matter when viewed closely."]
const IDEAS := ["Choose a movement idea", "Standing idle", "Walking", "Running", "Jumping", "Attacking", "Casting a spell", "Flying", "Swimming", "Opening and closing", "Rotating", "Glowing"]

signal changed
signal suggestion(text: String)

var model: OptionButton
var style: OptionButton
var detail: OptionButton
var complexity: OptionButton
var width: SpinBox
var height: SpinBox
var count: SpinBox
var delay: SpinBox
var direction: LineEdit
var fixed: CheckButton
var animation_panel: VBoxContainer
var custom_panel: VBoxContainer
var advanced: VBoxContainer
var advanced_switch: CheckButton
var timing := false


func _ready() -> void:
	style = _choice(self, "Art style", STYLES, "AssistArtStyle")
	detail = _choice(self, "Artistic detail", DETAILS, "AssistArtDetail")
	add_child(UI.wrapped("Style and artistic detail guide the subject's appearance. Add your own instructions in the description.", 12))
	advanced_switch = CheckButton.new()
	advanced_switch.text = "Advanced generation options"
	add_child(advanced_switch)
	advanced = UI.column(self, 4)
	model = _choice(advanced, "OpenAI model", Online.MODEL_NAMES, "AssistImageModel")
	advanced.add_child(UI.wrapped("OpenAI describes Flare as tuned for faster iteration and lists the same token rates for both models. The number of tokens can vary.", 12))
	complexity = _choice(advanced, "AI planning effort", ["Provider default", "Low", "Medium", "High"], "AssistPlanning")
	advanced.add_child(UI.wrapped("Planning affects how much the AI prepares before rendering. Rendering quality and artistic detail have their own controls.", 12))
	advanced.hide()
	advanced_switch.toggled.connect(advanced.set_visible)
	custom_panel = UI.column(self, 4)
	var sides := UI.row(custom_panel, 4)
	width = _number(sides, "AI width", 1, 3840, 816, 1)
	height = _number(sides, "AI height", 1, 3840, 816, 1)
	custom_panel.hide()
	animation_panel = UI.column(self, 4)
	animation_panel.add_child(UI.label("Movement", 15, UI.TEXT, "heading"))
	var idea := _choice(animation_panel, "Optional starting idea", IDEAS, "AssistMovementExample")
	idea.item_selected.connect(func(index: int) -> void:
		if index > 0:
			suggestion.emit(IDEAS[index])
	)
	direction = LineEdit.new()
	direction.name = "AssistMovementDirection"
	direction.placeholder_text = "Viewing direction, for example Side"
	direction.max_length = 55
	animation_panel.add_child(direction)
	var numbers := UI.row(animation_panel, 4)
	count = _number(numbers, "Pictures", 2, 16, 9, 1)
	count.name = "AssistGifFrames"
	delay = _number(numbers, "Time each, ms", 20, 2000, 200, 10)
	delay.name = "AssistGifDelay"
	fixed = CheckButton.new()
	fixed.text = "Keep the camera still"
	fixed.button_pressed = true
	animation_panel.add_child(fixed)
	animation_panel.add_child(UI.wrapped("OpenAI GIF preview access is required. GIF pixels are solid or clear. You can clear a solid background after creation.", 12))
	animation_panel.hide()


func _choice(parent: Node, label: String, choices: Array, key: String) -> OptionButton:
	parent.add_child(UI.label(label, 12, UI.MUTED))
	var picker := OptionButton.new()
	picker.name = key
	for choice in choices:
		picker.add_item(choice)
	parent.add_child(picker)
	picker.item_selected.connect(func(_index: int) -> void: changed.emit())
	return picker


func _number(parent: Node, label: String, minimum: int, maximum: int, initial: int, step_size: int) -> SpinBox:
	var group := UI.column(parent, 2)
	group.add_child(UI.label(label, 12, UI.MUTED))
	var input := SpinBox.new()
	input.min_value = minimum
	input.max_value = maximum
	input.step = step_size
	input.value = initial
	group.add_child(input)
	input.value_changed.connect(func(_value: float) -> void: changed.emit())
	return input


func prompt_instructions() -> String:
	var parts := PackedStringArray()
	for line in [STYLE_WORDS[style.selected], DETAIL_WORDS[detail.selected]]:
		if not line.is_empty():
			parts.append(line)
	if timing:
		parts.append("Create a coherent looping animation. Keep facial features, body proportions, colors, outfit, equipment, and lighting consistent in all pictures.")
		if not direction.text.strip_edges().is_empty():
			parts.append("Keep this viewing direction: " + direction.text)
		if fixed.button_pressed:
			parts.append("Use a locked camera with constant framing and scale. Keep the ground line fixed, with room around every pose. No camera pan, zoom, or cuts.")
	return "\n".join(parts)
