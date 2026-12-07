extends AcceptDialog

signal description_built(text: String)

const UI = preload("res://src/studio_style.gd")
const QUESTIONS := [
	["What would you like to create?", "Name the main thing you want to see. It can be anything you can describe.", ["A greenhouse with plants", "A moonlit coastline", "A robot carrying flowers"]],
	["What should it look like?", "Details like the material, age, shape, or a surprising feature make the idea your own.", ["Little signs of wear", "Rounded, playful shapes", "Fine, intricate details"]],
	["How should we view it?", "A close view shows more detail. A distant view leaves more room for the setting.", ["Close up", "From above", "Wide view at eye level"]],
	["What colors or mood fit your idea?", "Light and color help the same subject feel cheerful, quiet, or dramatic.", ["Warm daylight", "Soft blue and purple", "Strong light and deep shadows"]],
	["Where will you use it?", "Tell the studio about the picture's job. A game sprite can need clear space around it. A scene can fill the page.", ["A game sprite", "A website illustration", "A tabletop map"]],
]
const MOOD_COLORS := [Color("#f6bc71"), Color("#837abb"), Color("#495166")]

var _page := 0
var _answers: Array[String] = ["", "", "", "", ""]
var _question: Label
var _hint: Label
var _answer: TextEdit
var _examples: HBoxContainer
var _back: Button
var _skip: Button


func _ready() -> void:
	title = "Help me describe my artwork"
	dialog_hide_on_ok = false
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(530, 247)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var column := UI.column(scroll, 10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_question = UI.label("", 21, UI.TEXT, "heading")
	column.add_child(_question)
	_hint = UI.wrapped("")
	column.add_child(_hint)
	_answer = TextEdit.new()
	_answer.name = "GuideAnswer"
	_answer.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_answer.custom_minimum_size.y = 95
	column.add_child(_answer)
	_examples = UI.row(column, 5)
	var options := UI.row(column, 6)
	_back = UI.button("Back", "Return to the last question.", _move.bind(-1))
	_skip = UI.button("Skip this question", "Leave this answer blank and continue.", _skip_question, "ghost")
	options.add_child(_back)
	options.add_child(_skip)
	add_cancel_button("Close guide")
	canceled.connect(queue_free)
	confirmed.connect(_advance)
	_show_page()


func set_idea(text: String) -> void:
	_answers[0] = text
	if is_node_ready():
		_show_page()


func _advance() -> void:
	if _page == QUESTIONS.size():
		description_built.emit(_answer.text.strip_edges().left(4000))
		queue_free()
	else:
		_move(1)


func _move(offset: int) -> void:
	if _page < QUESTIONS.size():
		_answers[_page] = _answer.text.strip_edges().left(800)
	_page += offset
	_show_page()


func _skip_question() -> void:
	_answer.text = ""
	_move(1)


func _show_page() -> void:
	for button in _examples.get_children():
		_examples.remove_child(button)
		button.queue_free()
	_back.disabled = _page == 0
	_skip.visible = _page < QUESTIONS.size()
	if _page == QUESTIONS.size():
		_question.text = "Review your description"
		_hint.text = "Change anything you like before using it. You can keep editing it in the workspace."
		_answer.text = build_description(_answers)
		ok_button_text = "Use this description"
	else:
		var step: Array = QUESTIONS[_page]
		_question.text = step[0]
		_hint.text = step[1]
		_answer.placeholder_text = "Write your own answer or choose a suggestion below"
		_answer.text = _answers[_page]
		for index in range(step[2].size()):
			var sample: String = step[2][index]
			var option := UI.button(sample, "Use this example or change it to make it your own.", _use_example.bind(sample))
			if _page == 3:
				var swatch := Image.create_empty(15, 15, false, Image.FORMAT_RGBA8)
				swatch.fill(MOOD_COLORS[index])
				option.icon = ImageTexture.create_from_image(swatch)
			_examples.add_child(option)
		ok_button_text = "Next question" if _page < QUESTIONS.size() - 1 else "Review description"


func _use_example(sample: String) -> void:
	_answer.text = sample


static func build_description(answers: Array[String]) -> String:
	var result := PackedStringArray()
	var labels := ["", "Appearance", "View", "Colors and mood", "Intended use"]
	for index in range(answers.size()):
		var answer := answers[index].strip_edges()
		if not answer.is_empty():
			result.append(answer if index == 0 else "%s — %s" % [labels[index], answer])
	return "\n".join(result)
