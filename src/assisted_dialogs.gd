extends Control

const UI = preload("res://src/studio_style.gd")
const History = preload("res://src/assisted_history.gd")
const Online = preload("res://src/openai_image_provider.gd")


static func money(amount: int) -> String:
	if amount > 0 and amount < 10000:
		return "$%.4f" % (amount / 1000000.0)
	return "$%.2f" % (amount / 1000000.0)


func _panel(title: String, width: int, height: int, button: String, confirm := false, parent: Window = null) -> Array:
	var dialog := AcceptDialog.new()
	dialog.title = title
	dialog.theme = theme
	dialog.ok_button_text = button
	if confirm:
		dialog.add_cancel_button("Cancel")
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(dialog.queue_free)
	if parent:
		parent.add_child(dialog)
	else:
		add_child(dialog)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(width, height)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	dialog.add_child(scroll)
	var column := UI.column(scroll, 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return [dialog, column]


func confirm_online(job: Dictionary, destination: String, output: int, hold: int, store: History, send: Callable, revise := Callable()) -> void:
	var ui := _panel("Review your %s request" % destination, 690, 455, "Send to %s" % destination, true)
	var dialog: AcceptDialog = ui[0]
	var column: VBoxContainer = ui[1]
	var gif: bool = job.get("format") == "gif"
	var dimensions: String = job.get("generation_caption", "Provider chooses frame size" if job.size == Vector2i.ZERO else "%d × %d" % [job.size.x, job.size.y])
	column.add_child(UI.label(("%d GIF pictures · %s" % [job.frame_count, dimensions]) if gif else "One picture · " + dimensions, 18, UI.TEXT, "heading"))
	column.add_child(UI.wrapped(str(job.get("model", destination)) + (" · %d ms per picture requested" % job.frame_duration_ms if gif else ""), 13))
	column.add_child(UI.wrapped("Generation quality · " + str(job.get("generation_quality", "Provider default")), 13))
	column.add_child(UI.wrapped("Finished artwork %d × %d pixels" % [job.drawing_size.x, job.drawing_size.y], 13))
	if not str(job.get("movement_name", "")).is_empty() or not str(job.get("direction", "")).is_empty():
		column.add_child(UI.wrapped(" · ".join([job.get("movement_name", ""), job.get("direction", "")].filter(func(value: String) -> bool: return not value.is_empty())), 13))
	if job.has("background_note"):
		column.add_child(UI.wrapped(job.background_note, 13))
	if job.has("plan_note"):
		column.add_child(UI.wrapped(job.plan_note, 13))
	if job.images.is_empty():
		column.add_child(UI.wrapped("The description and settings will be sent to %s." % destination))
	else:
		column.add_child(UI.wrapped("%s will receive %d selected picture(s) along with the description and settings. Large pictures may be resized before sending." % [destination, job.images.size()]))
		column.add_child(UI.wrapped(", ".join(job.names), 13, UI.TEXT))
		if job.get("pixel_reference", false):
			column.add_child(UI.wrapped("A small first reference can be enlarged in whole pixels for upload. Your drawing size stays the same.", 13))
	var text_estimate := ceili(str(job.prompt).to_utf8_buffer().size() / 4.0) * 5
	var is_openai: bool = job.get("provider", "openai") == "openai"
	if gif and is_openai:
		column.add_child(UI.wrapped("Planning estimate for output %s across %d pictures. This uses a still-image estimate per picture. OpenAI does not publish an exact GIF estimate here." % [money(output), job.frame_count]))
	elif output >= 0:
		column.add_child(UI.wrapped("Estimated image output %s." % money(output)))
	else:
		column.add_child(UI.wrapped("The provider has not supplied an exact cost estimate for this request. Check your provider account for actual charges."))
	var mask: Rect2i = job.get("area", Rect2i())
	if is_openai and job.images.is_empty() and not mask.has_area():
		column.add_child(UI.wrapped("Estimated description input %s. %s total %s." % [money(text_estimate), "Planning" if gif else "Estimated", money(output + text_estimate)]))
	elif is_openai:
		column.add_child(UI.wrapped("Estimated description input %s. Picture input and the exact total are unknown until OpenAI reports usage." % money(text_estimate)))
	column.add_child(UI.wrapped("Local allowance reservation %s. This is a planning amount. Check your provider account for actual charges." % money(hold), 13))
	if (store.monthly_estimate(job.provider) + hold) >= store.allowance_for(job.provider) * 0.8:
		column.add_child(UI.wrapped("This request brings the studio close to its local monthly allowance.", 14, UI.ACCENT))
	if not job.get("simulated", false):
		column.add_child(UI.wrapped("Cancelling after sending may still result in a charge."))
	else:
		column.add_child(UI.wrapped("Simulated response. This test makes no live provider request and uses no credits.", 14, UI.ACCENT))
	var actions := HFlowContainer.new()
	column.add_child(actions)
	actions.add_child(UI.button("Read all instructions", "Open a larger, scrollable copy of the exact instructions.", read_instructions.bind("Complete request instructions", job.prompt, dialog)))
	if revise.is_valid():
		actions.add_child(UI.button("Edit these instructions", "Change the exact instructions, then review the updated request and estimate.", func() -> void:
			dialog.hide()
			dialog.queue_free()
			_edit_request_text(job.prompt, revise)
		))
	dialog.confirmed.connect(send, CONNECT_ONE_SHOT)
	dialog.popup_centered()


func read_instructions(heading: String, instructions: String, parent: Window = null) -> void:
	var ui := _panel(heading, 703, 440, "Close", false, parent)
	var dialog: AcceptDialog = ui[0]
	var column: VBoxContainer = ui[1]
	var editor := TextEdit.new()
	editor.text = instructions
	editor.editable = false
	editor.add_theme_color_override("font_readonly_color", UI.TEXT)
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.custom_minimum_size.y = 390
	column.add_child(editor)
	column.add_child(UI.button("Copy all instructions", "Copy the complete text to the clipboard.", func() -> void: DisplayServer.clipboard_set(instructions)))
	dialog.popup_centered()


func _edit_request_text(instructions: String, revise: Callable) -> void:
	var ui := _panel("Edit the instructions for this request", 548, 340, "Review updated request", true)
	var dialog: AcceptDialog = ui[0]
	var column: VBoxContainer = ui[1]
	var editor := TextEdit.new()
	editor.text = instructions
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.custom_minimum_size.y = 260
	column.add_child(editor)
	dialog.confirmed.connect(func() -> void: revise.call(editor.text), CONNECT_ONE_SHOT)
	dialog.popup_centered()


func art_options(labels: Array, values: Dictionary, mode: int, changed: Callable) -> void:
	var ui := _panel("Extra choices for your picture", 548, 430, "Use choices", true)
	var dialog: AcceptDialog = ui[0]
	var column: VBoxContainer = ui[1]
	column.add_child(UI.wrapped("Use your own words in any box. Leave a box blank to let the idea guide the result."))
	var examples := ["Hand-painted pixel art, ink drawing, or your own style", "Simple shapes or highly detailed", "From above, eye level, or another view", "Morning sun, candlelight, or soft shade", "Muted greens, bright colors, or any palette", "A quiet garden or simple clear space", "A game sprite, website border, or anything else", "For example, watermarks, borders, or objects you do not want"]
	var fields := {}
	for index in range(labels.size()):
		var row := UI.row(column, 8)
		var label := UI.label(labels[index])
		label.custom_minimum_size.x = 160
		row.add_child(label)
		var input := LineEdit.new()
		input.placeholder_text = examples[index]
		input.text = str(values.get(labels[index], ""))
		input.max_length = 300
		input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(input)
		fields[labels[index]] = input
	var row := UI.row(column, 8)
	row.add_child(UI.label("Finished background"))
	var background := OptionButton.new()
	for caption in ["Let the model choose", "Clear background", "Solid background"]:
		background.add_item(caption)
	var backgrounds := ["auto", "transparent", "opaque"]
	background.select(maxi(0, backgrounds.find(values.get("background", "auto"))))
	row.add_child(background)
	var reinterpret := CheckButton.new()
	reinterpret.text = "Let the model make bigger changes"
	reinterpret.button_pressed = values.get("reinterpret", false)
	reinterpret.visible = mode in [1, 2, 4]
	column.add_child(reinterpret)
	dialog.confirmed.connect(func() -> void:
		var edited := {"background": backgrounds[background.selected], "reinterpret": reinterpret.button_pressed}
		for label in fields:
			edited[label] = fields[label].text.strip_edges()
		changed.call(edited)
	)
	dialog.popup_centered()


func setup(provider: Online, store: History, notice: Callable, vault: RefCounted = null, help: Callable = Callable()) -> void:
	var ui := _panel("OpenAI setup", 610, 585, "Done")
	var dialog: AcceptDialog = ui[0]
	var column: VBoxContainer = ui[1]
	column.add_child(UI.wrapped("An API key lets the studio send requests to your OpenAI developer project. API billing is separate from a ChatGPT subscription. Image requests can use credits or incur charges."))
	column.add_child(UI.wrapped("On the OpenAI project, create a Restricted key with Images set to Write. This is needed for both new pictures and edits. The project also needs access to the image model and an API payment method.", 13))
	var links := HFlowContainer.new()
	column.add_child(links)
	links.add_child(UI.button("API keys", "Open your OpenAI API keys page.", func() -> void: OS.shell_open("https://platform.openai.com/api-keys"), "ghost"))
	links.add_child(UI.button("API billing", "Open OpenAI's API billing page.", func() -> void: OS.shell_open("https://platform.openai.com/settings/organization/billing/overview"), "ghost"))
	links.add_child(UI.button("Permissions guide", "Read OpenAI's project permissions instructions.", func() -> void: OS.shell_open("https://help.openai.com/en/articles/9186755-managing-projects-in-the-api-platform"), "ghost"))
	if help.is_valid():
		links.add_child(UI.button("Help me use this screen", "Review key, billing, and privacy choices.", help.bind("Online AI setup", dialog)))
	var key := LineEdit.new()
	key.name = "AssistKey"
	key.secret = true
	key.max_length = 512
	key.placeholder_text = "Paste an OpenAI API key for this session"
	column.add_child(key)
	var message := UI.wrapped("A key stays in this session unless you ask Windows to remember it. Adding a key sends no request.", 13)
	column.add_child(message)
	var remember := CheckButton.new()
	remember.name = "AssistRememberKey"
	remember.text = "Remember my key for this Windows user"
	remember.visible = vault != null and vault.available()
	column.add_child(remember)
	if vault and vault.exists():
		message.text = "Windows has a saved key for this user. You can forget it here."
	var key_row := UI.row(column, 5)
	var connect_button := UI.button("Connect or replace key", "Use the key for this session.", func() -> void:
		if provider.connect_key(key.text):
			var stored: bool = vault.keep(key.text.strip_edges()) if remember.button_pressed and vault else (vault.forget() if vault else true)
			key.clear()
			if remember.button_pressed and stored:
				message.text = "Key connected and protected by your Windows account. OpenAI checks access on the first request."
			elif not stored:
				message.text = "Key connected for this session, but Windows could not update the saved key. Use Forget saved key to try again."
			else:
				message.text = "Key ready for this session. OpenAI checks access when you send your first request."
		else:
			message.text = "Paste a valid-looking OpenAI API key and wait for any active request to finish."
	)
	connect_button.name = "AssistConnect"
	key_row.add_child(connect_button)
	key_row.add_child(UI.button("Disconnect", "Remove the session key and stop waiting for any active request.", func() -> void:
		provider.disconnect_key()
		key.clear()
		message.text = "The key has been removed from this session. A request already sent may still be charged."
	))
	if vault and vault.available():
		var forget := UI.button("Forget saved key", "Remove the Windows-protected key and disconnect this session.", func() -> void:
			provider.disconnect_key()
			key.clear()
			remember.button_pressed = false
			message.text = "Saved key removed and this session disconnected." if vault.forget() else "The studio could not remove the saved key. Check this user's access to the studio folder."
		)
		forget.name = "AssistForgetKey"
		key_row.add_child(forget)
	column.add_child(HSeparator.new())
	column.add_child(UI.label("Local monthly spending allowance", 17, UI.TEXT, "heading"))
	var spending := UI.row(column, 6)
	var amount := SpinBox.new()
	amount.name = "AssistAllowance"
	amount.prefix = "$"
	amount.step = 0.01
	amount.min_value = 0
	amount.max_value = 10000
	amount.value = store.allowance / 1000000.0
	amount.custom_minimum_size.x = 130
	spending.add_child(amount)
	var allowance_button := UI.button("Save allowance", "Update the studio's allowance for estimated monthly costs. Zero pauses online requests.", func() -> void:
		amount.apply()
		if store.set_allowance(roundi(amount.value * 1000000.0)):
			message.text = "Local allowance saved."
			notice.call("Local monthly allowance set to %s." % money(store.allowance))
		else:
			message.text = "The allowance could not be saved. Check the studio's storage."
	)
	allowance_button.name = "AssistSaveAllowance"
	spending.add_child(allowance_button)
	var last := store.last_completed_estimate()
	column.add_child(UI.wrapped("Last completed request with usage reported: %s. Estimated this month in this studio: %s of %s. Zero pauses online requests. OpenAI usage shows actual provider charges." % [money(last) if last >= 0 else "No estimate yet", money(store.monthly_estimate()), money(store.allowance)], 13))
	column.add_child(UI.button("Open OpenAI usage", "See the provider's actual billed usage in your browser.", func() -> void: OS.shell_open("https://platform.openai.com/usage"), "ghost"))
	dialog.popup_centered()


func show_history(store: History, open: Callable, compare: Callable) -> void:
	var ui := _panel("Creation history", 660, 395, "Done")
	var dialog: AcceptDialog = ui[0]
	var column: VBoxContainer = ui[1]
	var tabs := TabContainer.new()
	column.add_child(tabs)
	var artwork := UI.column(tabs, 8)
	artwork.name = "Artwork results"
	var heading := UI.wrapped("")
	artwork.add_child(heading)
	var results := ItemList.new()
	results.name = "AssistSavedResults"
	results.custom_minimum_size.y = 255
	artwork.add_child(results)
	var fill := func() -> void:
		heading.text = "%d stored results · %.1f MiB used. Delete individual results to free space. Pictures shared by several results are stored once." % [store.results.size(), store.bytes_used() / 1048576.0]
		results.clear()
		for record: Dictionary in store.results:
			var description := str(record.get("draft", "")).split("\n")[0]
			if description.is_empty():
				description = "Picture conversion"
			var title := "Simulated · " if record.get("simulated", false) else ""
			results.add_item(title + ("Animation · " if record.has("gif") else "") + description.left(64) + " · " + str(record.get("provider_label", "")) + (" · Kept" if not str(record.get("accepted", "")).is_empty() else ""))
		if results.item_count > 0:
			results.select(0)
	fill.call()
	var row := UI.row(artwork, 6)
	row.add_child(UI.button("Reopen result", "Reopen the picture and its description without running a new request.", func() -> void:
		var chosen := results.get_selected_items()
		if not chosen.is_empty():
			open.call(store.results[chosen[0]])
			dialog.queue_free()
	, "primary"))
	row.add_child(UI.button("Compare with current preview", "Show an earlier result beside your current preview.", func() -> void:
		var chosen := results.get_selected_items()
		if not chosen.is_empty():
			compare.call(store.results[chosen[0]])
			dialog.queue_free()
	))
	row.add_child(UI.button("Submitted instructions", "Read the instructions sent for the selected result.", func() -> void:
		var chosen := results.get_selected_items()
		if chosen.is_empty():
			return
		var record: Dictionary = store.results[chosen[0]]
		var review := _panel("Submitted instructions", 600, 420, "Done")
		var instructions := TextEdit.new()
		instructions.custom_minimum_size.y = 340
		instructions.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		instructions.editable = false
		instructions.text = str(record.get("instructions", "This earlier result does not have a saved copy of the full instructions."))
		review[1].add_child(instructions)
		review[0].popup_centered()
	))
	row.add_child(UI.button("Delete result", "Remove this result from local history. Saved drawings remain separate.", func() -> void:
		var chosen := results.get_selected_items()
		if chosen.is_empty():
			return
		var id: String = store.results[chosen[0]].id
		var confirmation := _panel("Delete this result?", 400, 90, "Delete result", true)
		confirmation[1].add_child(UI.wrapped("This removes the result from creation history. Drawings and exported pictures you saved separately remain available."))
		confirmation[0].confirmed.connect(func() -> void:
			if store.delete_result(id):
				fill.call()
			else:
				heading.text = "The result could not be removed. Check the studio's storage."
		)
		confirmation[0].popup_centered()
	))
	var usage := UI.column(tabs, 8)
	usage.name = "Online estimates"
	usage.add_child(UI.wrapped("See each provider's allowance in Manage AI Providers. Actual charges are available in its account dashboard."))
	var log_list := ItemList.new()
	log_list.custom_minimum_size.y = 255
	usage.add_child(log_list)
	for index in range(store.calls.size() - 1, maxi(-1, store.calls.size() - 151), -1):
		var call: Dictionary = store.calls[index]
		log_list.add_item("%s · %s · %s · %s" % [call.get("date", ""), call.get("model", call.get("provider", "")), money(int(call.get("estimate", 0))), call.get("status", "")])
	dialog.popup_centered()
