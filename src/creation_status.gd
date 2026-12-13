extends PanelContainer

signal stop_requested
signal show_requested

const UI = preload("res://src/studio_style.gd")
const READY := Color("#85d7b1")
const QUIET_MS := 15000

var heading: Label
var service: Label
var stage: Label
var count: Label
var timer: Label
var meter: ProgressBar
var stop: Button
var go: Button
var dismiss: Button
var details: AcceptDialog
var confirm_stop: ConfirmationDialog
var running := false
var stopping := false
var online := false
var workflow := false
var started := 0
var last_update := 0
var elapsed_ms := 0
var phase := 0
var current := 0
var total := 0
var message := ""
var outcome := ""
var _second := -1


func _ready() -> void:
	name = "CreationStatus"
	hide()
	set_process(false)
	add_theme_stylebox_override("panel", UI.style(Color("#1d2533"), UI.LINE, 0, 0))
	var row := UI.row(UI.margin(self, 16, 7, 16, 7), 14)
	var identity := UI.column(row, 0)
	identity.custom_minimum_size.x = 193
	heading = UI.label("", 15, UI.ACCENT, "heading")
	service = UI.label("", 13, UI.MUTED)
	for field in [heading, service]:
		field.clip_text = true
		field.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		identity.add_child(field)
	var middle := UI.column(row, 6)
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	var line := UI.row(middle, 10)
	stage = UI.label("", 14, UI.TEXT, "heading")
	stage.clip_text = true
	stage.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stage.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(stage)
	count = UI.label("", 13, UI.ACCENT, "heading")
	line.add_child(count)
	meter = ProgressBar.new()
	meter.name = "StageProgress"
	meter.custom_minimum_size.y = 9
	meter.show_percentage = false
	meter.add_theme_stylebox_override("background", UI.style(Color("#0c111c"), Color.TRANSPARENT, 4, 0))
	middle.add_child(meter)
	var time_box := UI.column(row, 0)
	time_box.add_child(UI.label("Elapsed", 12, UI.MUTED))
	timer = UI.label("", 15, UI.TEXT, "mono")
	time_box.add_child(timer)
	go = UI.button("Show", "Return to Create Artwork.", func(): show_requested.emit())
	row.add_child(go)
	row.add_child(UI.button("Details", "See what the studio knows about this request.", _show_details, "ghost"))
	stop = UI.button("Cancel", "", _request_stop)
	row.add_child(stop)
	dismiss = UI.button("Dismiss", "Hide this status. Your artwork stays available.", clear)
	row.add_child(dismiss)
	details = AcceptDialog.new()
	details.title = "Artwork progress"
	details.dialog_autowrap = true
	add_child(details)
	confirm_stop = ConfirmationDialog.new()
	confirm_stop.title = "Stop waiting for artwork?"
	confirm_stop.ok_button_text = "Stop waiting"
	confirm_stop.cancel_button_text = "Keep waiting"
	confirm_stop.confirmed.connect(func():
		if running and stop.visible and not stopping:
			stop_requested.emit()
	)
	add_child(confirm_stop)


func begin(kind: String, source: String, remote: bool, server := false) -> void:
	details.hide()
	confirm_stop.hide()
	running = true
	stopping = false
	online = remote
	workflow = server
	started = Time.get_ticks_msec()
	elapsed_ms = 0
	phase = 0
	_second = -1
	outcome = ""
	heading.text = kind
	service.text = source
	service.tooltip_text = source
	_color(UI.ACCENT)
	dismiss.hide()
	stop.disabled = false
	stop.text = "Stop waiting" if remote or server else "Cancel"
	stop.tooltip_text = "A submitted request may still finish and cost money." if remote else ("A running job may still finish on the server." if server else "Stop this local task. The original stays unchanged.")
	show()
	set_process(true)
	report("Getting ready", 1)


func report(text: String, part: int, done := 0, steps := 0, cancellable := true) -> void:
	if not running or (stopping and cancellable):
		return
	if phase == part and message == text and done == current and steps == total and stop.visible == cancellable:
		return
	phase = part
	message = text
	current = done
	total = steps
	last_update = Time.get_ticks_msec()
	stage.text = "%d of 3   ·   %s" % [phase, message]
	stage.tooltip_text = message
	stop.visible = cancellable
	if not stop.visible:
		stopping = false
		confirm_stop.hide()
	meter.indeterminate = steps <= 0
	meter.max_value = maxi(1, steps)
	meter.value = done
	meter.tooltip_text = "Progress for the current stage. Saving follows." if steps else "Waiting for the next update. No measured percentage is available for this part."
	_tick(last_update)


func request_stopping() -> void:
	if not running or stopping:
		return
	report("Stopping…", phase)
	stopping = true
	stop.disabled = true


func stop_failed() -> void:
	stopping = false
	stop.disabled = false
	report("Could not stop the model. Try Cancel again.", phase)


func finish(state: String, text: String) -> void:
	if not running:
		return
	running = false
	stopping = false
	confirm_stop.hide()
	outcome = state
	message = text
	set_process(false)
	stop.hide()
	dismiss.show()
	var ready := state == "Ready"
	_color(READY if ready else (UI.MUTED if state == "Stopped" else UI.DANGER))
	stage.text = state + "   ·   " + text
	stage.tooltip_text = text
	count.text = ""
	meter.indeterminate = false
	meter.max_value = 1
	meter.value = 1 if ready else 0
	meter.tooltip_text = text
	_tick(Time.get_ticks_msec())


func clear() -> void:
	if not running:
		details.hide()
		hide()


func _color(tint: Color) -> void:
	meter.add_theme_stylebox_override("fill", UI.style(tint, Color.TRANSPARENT, 4, 0))
	heading.add_theme_color_override("font_color", tint)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if (now - started) / 1000 != _second:
		_tick(now)


static func clock(ms: int) -> String:
	var seconds := maxi(0, ms / 1000)
	return "%d:%02d:%02d" % [seconds / 3600, (seconds / 60) % 60, seconds % 60] if seconds >= 3600 else "%d:%02d" % [seconds / 60, seconds % 60]


func _tick(now: int) -> void:
	elapsed_ms = now - started
	_second = elapsed_ms / 1000
	timer.text = clock(elapsed_ms)
	if running:
		count.text = "Step %d of %d  ·  %d%%" % [current, total, roundi(100.0 * current / total)] if total > 0 else ""
		if now - last_update >= QUIET_MS:
			count.text = (count.text + "   ·   " if total > 0 else "") + "No update for " + clock(now - last_update)
	if details.visible:
		_describe()


func _show_details() -> void:
	_describe()
	details.popup_centered_clamped(Vector2i(536, 288))


func _describe() -> void:
	var description := heading.text + "   ·   " + service.text + "\nElapsed " + timer.text + "\n\n"
	if running:
		description += "1. Prepare     2. Create     3. Finish and save\n\n" + stage.text + "\n"
		if total:
			description += "Step %d of %d. The percentage covers this stage. Time per step can vary." % [current, total]
		else:
			description += "The moving bar shows that the studio is waiting. This stage has no measured completion percentage."
		description += "\nLast update " + clock(elapsed_ms + started - last_update) + " ago."
	else:
		description += outcome + "\n" + message
	if online and (running or outcome == "Stopped"):
		description += "\n\nA submitted request may still finish and cost money if you stop waiting."
	details.dialog_text = description


func _request_stop() -> void:
	if not running or stopping or not stop.visible:
		return
	if online or workflow:
		confirm_stop.dialog_text = "The service may still finish and charge for a submitted request.\nThe studio will not send another request." if online else "A running job can still finish on the server."
		confirm_stop.popup_centered()
	else:
		stop_requested.emit()
