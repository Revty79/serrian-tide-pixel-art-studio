extends AcceptDialog

const UI = preload("res://src/studio_style.gd")
const Cloud = preload("res://src/web_image_provider.gd")
const Comfy = preload("res://src/comfy_image_provider.gd")
const Dialogs = preload("res://src/assisted_dialogs.gd")
const Artwork = preload("res://src/artwork.gd")
const LINKS := {
	"openai": ["https://platform.openai.com/api-keys", "https://platform.openai.com/usage", "https://developers.openai.com/api/docs/guides/image-generation"],
	"gemini": ["https://aistudio.google.com/api-keys", "https://aistudio.google.com/usage", "https://ai.google.dev/gemini-api/docs/image-generation"],
	"stability": ["https://platform.stability.ai/account/keys", "https://platform.stability.ai/account/credits", "https://platform.stability.ai/pricing"],
	"flux": ["https://dashboard.bfl.ai/", "https://dashboard.bfl.ai/", "https://docs.bfl.ai/quick_start/pricing"],
	"comfyui": ["", "", "https://docs.comfy.org/development/comfyui-server/comms_routes"],
}

var assist: Control
var _providers: OptionButton
var _section: VBoxContainer
var _notice: Label
var _workflow := {}
var _workflow_hint: Label


func _ready() -> void:
	title = "Manage AI Providers"
	var panel := UI.column(self, 7)
	panel.custom_minimum_size = Vector2(628, 420)
	var row := UI.row(panel, 6)
	_providers = OptionButton.new()
	_providers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in assist._providers:
		_providers.add_item(item.provider_title)
	row.add_child(_providers)
	_providers.item_selected.connect(_show)
	row.add_child(UI.button("Use for this request", "Choose the selected provider without sending artwork.", func() -> void: assist._pick_provider(_providers.selected)))
	row.add_child(UI.button("Set preferred", "Use the selected provider when the studio opens.", _prefer))
	var scrolling := ScrollContainer.new()
	scrolling.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scrolling.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scrolling)
	_section = UI.column(scrolling, 7)
	_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notice = UI.wrapped("", 13, UI.ACCENT)
	panel.add_child(_notice)
	_providers.select(assist._provider_menu.selected)
	_show(_providers.selected)
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)


func _prefer() -> void:
	var item = assist._providers[_providers.selected]
	assist.provider_preferences.set_value("general", "preferred", item.provider_id)
	assist.save_providers()
	_notice.text = item.provider_title + " will be selected when the studio opens."


func _show(index: int) -> void:
	for child in _section.get_children():
		_section.remove_child(child)
		child.queue_free()
	_notice.text = ""
	var item = assist._providers[index]
	var id: String = item.provider_id
	var info := PackedStringArray(["Create a still picture"])
	if item.supports_references:
		info.append("Use up to %d reference picture(s)" % item.max_references)
	if item.supports_selection:
		info.append("Change a marked area")
	if item.supports_transparency:
		info.append("Request transparency")
	if item.supports_animation:
		info.append("Request a complete GIF where account access permits")
	_section.add_child(UI.wrapped(" · ".join(info), 14))
	if id not in LINKS:
		_section.add_child(UI.wrapped("Uses the installed local model and runtime. Keeps generated artwork on this computer.", 13))
		_section.add_child(UI.button("Install, test, or manage offline models", "Open local model management.", assist._open_offline_setup))
		return
	for pair in [[0, "Get credentials"], [1, "Provider account and usage"], [2, "Official instructions"]]:
		var url: String = LINKS[id][pair[0]]
		if not url.is_empty():
			_section.add_child(UI.button(pair[1], "Open the official provider page.", func() -> void: OS.shell_open(url)))
	if id == "gemini":
		_section.add_child(UI.wrapped("Google limits this developer service to eligible adult professional or business use and available regions. Read its terms before connecting.", 13))
		_section.add_child(UI.button("Gemini API terms", "Read Google's usage and account requirements.", func() -> void: OS.shell_open("https://ai.google.dev/gemini-api/terms")))
	if item is Comfy and not assist.practice_only:
		_comfy(item)
	elif item is Cloud and not item is Comfy:
		var model := OptionButton.new()
		for name: String in item.models:
			model.add_item(name)
		model.select(item.model_index)
		model.item_selected.connect(func(chosen: int) -> void:
			item.pick_model(chosen)
			assist.provider_preferences.set_value(id, "model", item.model_index)
			assist.save_providers()
			assist._pick_provider(assist._provider_menu.selected)
			_show(index)
		)
		_section.add_child(model)
	if id == "openai":
		_section.add_child(UI.button("OpenAI account and model settings", "Open the existing OpenAI setup and spending controls.", assist._open_setup))
	if assist.practice_only:
		_section.add_child(UI.wrapped("Practice shows the controls and provider features. Connect accounts and check servers in your ordinary artwork workspace.", 13))
		return
	if not item is Comfy or item.online:
		_credentials(item, index)
	if item.online:
		_section.add_child(UI.wrapped("Estimated or reserved this month " + Dialogs.money(assist.store.monthly_estimate(id)) + ". Check the provider's account for actual billing.", 13))
		var allowance := SpinBox.new()
		allowance.max_value = 10000
		allowance.step = 0.01
		allowance.value = assist.store.allowance_for(id) / 1000000.0
		_section.add_child(UI.label("Monthly allowance in US dollars", 13))
		_section.add_child(allowance)
		_section.add_child(UI.button("Save allowance", "This setting belongs to this provider only.", func() -> void:
			_notice.text = "Allowance saved." if assist.store.set_provider_allowance(id, roundi(allowance.value * 1000000.0)) else "The allowance could not be saved."
		))


func _credentials(item, index: int) -> void:
	var vault = assist.provider_vault(item)
	var state := "Credentials entered locally. Verification requires an approved request." if item.ready_to_create() and not item is Comfy else "Credentials are optional for the configured server." if item is Comfy else "No credentials entered."
	if item is Cloud and item.verified:
		state = "Verified by this session's successful provider response."
	_section.add_child(UI.wrapped(state, 13))
	var key := LineEdit.new()
	key.secret = true
	key.placeholder_text = "Paste your provider key"
	_section.add_child(key)
	var row := HFlowContainer.new()
	_section.add_child(row)
	row.add_child(UI.button("Connect for this session", "Credentials remain in memory for this session.", func() -> void:
		if item.connect_key(key.text):
			key.clear()
			_show(index)
		else:
			_notice.text = "Check the key and wait for any active request to finish."
	))
	row.add_child(UI.button("Connect and remember", "Store this key using Windows protection for your account.", func() -> void:
		if item.connect_key(key.text):
			var saved: bool = vault.keep(key.text)
			key.clear()
			_show(index)
			_notice.text = "Key remembered on this Windows account." if saved else "Connected for this session. Windows could not remember the key."
		else:
			_notice.text = "Check the key and wait for any active request to finish."
	))
	row.add_child(UI.button("Disconnect", "Stop this session's access.", func() -> void: item.disconnect_key(); _show(index)))
	row.add_child(UI.button("Forget saved key", "Remove the saved copy and disconnect.", func() -> void:
		if item.busy:
			_notice.text = "Finish this provider's active request first."
		else:
			item.disconnect_key()
			var forgotten: bool = vault.forget()
			_show(index)
			_notice.text = "Saved key forgotten." if forgotten else "Windows could not remove the saved key."
	))


func _comfy(item: Comfy) -> void:
	_section.add_child(UI.wrapped(item.status, 13))
	_section.add_child(UI.wrapped("Use an API-format JSON workflow with built-in image nodes. Local addresses use this computer. A remote address sends the chosen artwork. Run only a server you trust.", 13))
	var address := LineEdit.new()
	address.text = item.endpoint
	address.placeholder_text = "http://127.0.0.1:8188 or remote HTTPS address"
	_section.add_child(address)
	var text_node := LineEdit.new()
	text_node.text = item.prompt_node
	text_node.placeholder_text = "Positive prompt node number"
	_section.add_child(text_node)
	_workflow = item.graph
	_workflow_hint = UI.label("Saved workflow selected" if not _workflow.is_empty() else "Choose an API workflow JSON file.", 13)
	_section.add_child(_workflow_hint)
	var row := UI.row(_section, 6)
	row.add_child(UI.button("Choose workflow file", "Open an API workflow you exported from ComfyUI.", _choose_workflow.bind(text_node)))
	row.add_child(UI.button("Save connection", "Save the reviewed address and workflow.", func() -> void:
		var issue := item.configure(address.text.strip_edges().trim_suffix("/"), _workflow, text_node.text.strip_edges())
		_notice.text = issue
		if issue.is_empty():
			assist.provider_preferences.set_value("comfyui", "endpoint", item.endpoint)
			assist.provider_preferences.set_value("comfyui", "workflow", item.graph)
			assist.provider_preferences.set_value("comfyui", "text_node", item.prompt_node)
			assist.save_providers()
			assist._pick_provider(assist._provider_menu.selected)
			_show(_providers.selected)
			_notice.text = "Connection saved locally. Check the server before making a picture."
	))
	row.add_child(UI.button("Check server", "Read server status without generating artwork.", func() -> void:
		if item.endpoint.is_empty():
			_notice.text = "Save a server and workflow first."
			return
		if item.busy:
			_notice.text = "Wait for the current server operation."
			return
		item.checked.connect(func(message: String) -> void: _notice.text = message, CONNECT_ONE_SHOT)
		item.test_connection()
	))


func _choose_workflow(text_node: LineEdit) -> void:
	var picker := FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.json ; ComfyUI API workflow"])
	add_child(picker)
	picker.file_selected.connect(func(path: String) -> void:
		var input := Artwork.read_local(path, Comfy.MAX_WORKFLOW)
		var decoded: Variant = JSON.parse_string(input.bytes.get_string_from_utf8()) if input.has("bytes") else null
		if not decoded is Dictionary:
			_notice.text = "Choose a readable API workflow JSON under 1 MiB."
		else:
			_workflow = decoded
			_workflow_hint.text = "Selected " + path.get_file()
			for id in decoded:
				if decoded[id] is Dictionary and decoded[id].get("class_type") == "CLIPTextEncode":
					text_node.text = id
					break
		picker.queue_free()
	)
	picker.canceled.connect(picker.queue_free)
	picker.popup_centered_clamped(Vector2i(620, 430))
