extends VBoxContainer

const UI = preload("res://src/studio_style.gd")
const Online = preload("res://src/openai_image_provider.gd")
const Plan = preload("res://src/movement_plan.gd")
const STYLES := ["Describe my own style", "Simple retro pixel art", "Classic RPG pixel art", "Detailed pixel art", "High-resolution pixel art", "Painted 2D artwork", "Realistic game artwork"]
const STYLE_WORDS := ["", "Use hard pixel edges, bold pixel clusters, a short palette and readable silhouettes.", "Use crisp RPG sprite clusters, selective outlines and a small ramp of colors per material.", "Use deliberate pixel clusters, selective outlines and textured details.", "Keep high-resolution shapes while using visibly placed pixel clusters and crisp edges.", "Use hand-painted shapes, intentional color transitions and distinct light direction.", "Use realistic materials, lighting and proportions in the requested game viewpoint."]
const DETAILS := ["Describe my own detail", "Very simple", "Simple", "Moderate", "Detailed", "Highly detailed"]
const DETAIL_WORDS := ["", "Use only broad shapes, two or three shades per surface, and the markings needed to recognize the subject.", "Use clear broad silhouettes, short color ramps and a few defining details. Avoid tiny textures.", "Keep key features and a few interior lines. Simplify small textures and gradients.", "Keep fine clothing, material and surface details with distinct outlines.", "Keep fine markings and detailed material changes that matter when viewed closely."]
const IDEAS := Plan.IDEAS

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
var keep_duration: CheckButton
var _last_count := 9
var direction: LineEdit
var reference_direction: LineEdit
var subject_turns: CheckButton
var fixed: CheckButton
var movement_name: LineEdit
var ideas: OptionButton
var character_name: LineEdit
var stages: TextEdit
var loop: CheckButton
var traveling: CheckButton
var enlarge_reference: CheckButton
var preserve: Array[CheckBox] = []
var _preset_index := 0
var _preset_stages := ""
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
	ideas = _choice(animation_panel, "Optional starting idea", IDEAS, "AssistMovementExample")
	ideas.item_selected.connect(func(index: int) -> void:
		_preset_index = index
		if index > 0:
			var template: Dictionary = Plan.Data.TEMPLATES[index]
			movement_name.text = IDEAS[index]
			count.set_value_no_signal(template.count)
			_last_count = template.count
			_preset_stages = Plan.stages(index, int(count.value))
			stages.text = _preset_stages
			loop.button_pressed = template.loop
			delay.value = template.delay
			suggestion.emit(IDEAS[index])
		elif stages.text == _preset_stages:
			stages.clear()
	)
	character_name = LineEdit.new()
	character_name.placeholder_text = "Approved character name (optional)"
	character_name.max_length = 70
	animation_panel.add_child(character_name)
	movement_name = LineEdit.new()
	movement_name.name = "AssistMovementName"
	movement_name.placeholder_text = "Movement name, for example Walk"
	movement_name.max_length = 70
	animation_panel.add_child(movement_name)
	direction = LineEdit.new()
	direction.name = "AssistMovementDirection"
	direction.placeholder_text = "Viewing direction, for example Side"
	direction.max_length = 55
	animation_panel.add_child(direction)
	reference_direction = LineEdit.new()
	reference_direction.placeholder_text = "View in the reference, if known"
	reference_direction.max_length = 55
	animation_panel.add_child(reference_direction)
	subject_turns = CheckButton.new()
	subject_turns.text = "The subject turns to a new view"
	animation_panel.add_child(subject_turns)
	var numbers := UI.row(animation_panel, 4)
	count = _number(numbers, "Pictures", 2, 16, 9, 1)
	count.name = "AssistGifFrames"
	count.value_changed.connect(func(value: float) -> void:
		if keep_duration and keep_duration.button_pressed:
			delay.value = roundf(delay.value * _last_count / value / delay.step) * delay.step
		_last_count = int(value)
		if _preset_index > 0 and stages.text == _preset_stages:
			_preset_stages = Plan.stages(_preset_index, int(value))
			stages.text = _preset_stages
	)
	delay = _number(numbers, "Time each, ms", 20, 2000, 200, 10)
	delay.name = "AssistGifDelay"
	keep_duration = CheckButton.new()
	keep_duration.text = "Keep about the same total time when changing picture count"
	keep_duration.tooltip_text = "Divides the current total time among the new pictures, rounded to the closest available time."
	animation_panel.add_child(keep_duration)
	fixed = CheckButton.new()
	fixed.text = "Keep the camera still"
	fixed.button_pressed = true
	animation_panel.add_child(fixed)
	loop = CheckButton.new()
	loop.text = "Plan a continuous loop"
	loop.button_pressed = true
	animation_panel.add_child(loop)
	traveling = CheckButton.new()
	traveling.text = "Let the subject travel across the picture"
	animation_panel.add_child(traveling)
	var edit_plan := CheckButton.new()
	edit_plan.text = "Review or edit movement stages"
	animation_panel.add_child(edit_plan)
	stages = TextEdit.new()
	stages.name = "AssistMovementStages"
	stages.placeholder_text = "Optional stages, one per line"
	stages.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	stages.custom_minimum_size.y = 138
	stages.hide()
	animation_panel.add_child(stages)
	edit_plan.toggled.connect(stages.set_visible)
	animation_panel.add_child(UI.wrapped("The stage plan guides the request. Check which movement the provider actually returned.", 12))
	var preserve_options := CheckButton.new()
	preserve_options.text = "Choose what to preserve from the character"
	animation_panel.add_child(preserve_options)
	var identity := UI.column(animation_panel, 2)
	for feature in Plan.PRESERVE:
		var item := CheckBox.new()
		item.text = feature
		item.button_pressed = true
		preserve.append(item)
		identity.add_child(item)
	enlarge_reference = CheckButton.new()
	enlarge_reference.text = "Enlarge tiny reference pixels before upload"
	enlarge_reference.tooltip_text = "Uses crisp whole pixels in the upload copy. The finished sprite size stays the same."
	identity.add_child(enlarge_reference)
	identity.hide()
	preserve_options.toggled.connect(identity.set_visible)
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


func reset_movement() -> void:
	_preset_index = 0
	_preset_stages = ""
	stages.clear()
	movement_name.clear()
	direction.clear()
	reference_direction.clear()
	character_name.clear()
	subject_turns.set_pressed_no_signal(false)
	fixed.set_pressed_no_signal(true)
	loop.set_pressed_no_signal(true)
	traveling.set_pressed_no_signal(false)
	enlarge_reference.set_pressed_no_signal(false)
	keep_duration.set_pressed_no_signal(false)
	count.set_value_no_signal(9)
	_last_count = 9
	delay.set_value_no_signal(200)
	for item in preserve:
		item.set_pressed_no_signal(true)
	ideas.select(0)


func movement_settings() -> Dictionary:
	return {"preset": IDEAS[_preset_index], "stages": stages.text.left(3400), "count": int(count.value), "delay": int(delay.value),
		"loop": loop.button_pressed, "travel": traveling.button_pressed, "fixed": fixed.button_pressed, "turn": subject_turns.button_pressed,
		"style": style.selected, "detail": detail.selected, "enlarge": enlarge_reference.button_pressed,
		"preserve": preserve.map(func(item: CheckBox) -> bool: return item.button_pressed)}


func seed_movement(movement: Dictionary) -> void:
	var previous: Dictionary = movement.get("requested", {})
	var heading: String = movement.name
	var prior_preset := IDEAS.find(previous.get("preset", heading))
	if prior_preset < 0:
		var keyword := heading.to_lower().get_slice(" ", 0)
		var suggested: String = {"walk": "Walking", "run": "Running", "jump": "Jumping", "turn": "Turning", "idle": "Idling"}.get(keyword, heading)
		prior_preset = IDEAS.find(suggested)
	_preset_index = maxi(0, prior_preset)
	ideas.select(_preset_index)
	var enabled: Array = movement.frames.filter(func(frame: Dictionary) -> bool: return frame.get("enabled", true))
	var fallback_delay: int = enabled[0].ms if not enabled.is_empty() else 200
	count.set_value_no_signal(clampi(int(previous.get("count", enabled.size())), 2, 16))
	_last_count = int(count.value)
	delay.set_value_no_signal(int(previous.get("delay", fallback_delay)))
	_preset_stages = Plan.stages(_preset_index, int(count.value))
	stages.text = str(previous.get("stages", movement.get("plan", _preset_stages)))
	loop.set_pressed_no_signal(previous.get("loop", movement.get("loop", true)) == true)
	traveling.set_pressed_no_signal(previous.get("travel", false) == true)
	fixed.set_pressed_no_signal(previous.get("fixed", true) == true)
	subject_turns.set_pressed_no_signal(previous.get("turn", false) == true)
	enlarge_reference.set_pressed_no_signal(previous.get("enlarge", false) == true)
	style.select(clampi(int(previous.get("style", style.selected)), 0, STYLES.size() - 1))
	detail.select(clampi(int(previous.get("detail", detail.selected)), 0, DETAILS.size() - 1))
	var saved: Variant = previous.get("preserve", [])
	if saved is Array:
		for index in mini(saved.size(), preserve.size()):
			preserve[index].set_pressed_no_signal(saved[index] == true)
	keep_duration.set_pressed_no_signal(true)


func prompt_instructions(has_reference := false, transparent := false) -> String:
	var parts := PackedStringArray()
	for line in [STYLE_WORDS[style.selected], DETAIL_WORDS[detail.selected]]:
		if not line.is_empty():
			parts.append(line)
	if timing:
		var selected := PackedStringArray()
		for item in preserve:
			if item.button_pressed:
				selected.append(item.text)
		return Plan.assemble({"preset": _preset_index, "style": parts, "stages": stages.text.left(3400), "reference": has_reference,
			"features": selected, "pixel": style.selected in [1, 2, 3, 4], "direction": direction.text, "source_direction": reference_direction.text,
			"loop": loop.button_pressed, "travel": traveling.button_pressed, "fixed": fixed.button_pressed, "turn": subject_turns.button_pressed,
			"count": int(count.value), "delay": int(delay.value), "transparent": transparent})
	return "\n".join(parts)
