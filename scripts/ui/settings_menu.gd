class_name SettingsMenu
extends Overlay

# every option in one list. SettingsState saves each change the moment it is made

signal closed

# the action waiting for a new key or button, empty when not rebinding
var _listening: String = ""
var _bind_buttons: Dictionary = {}

# order shown to the player and the matching place in ZOMBIE_SPEED_MULTIPLIERS
const PACE_NAMES: Array[String] = ["VERY SLOW", "SLOW", "RELAXED", "NORMAL", "FAST", "VERY FAST"]
const PACE_INDEXES: Array[int] = [3, 2, 1, 0, 4, 5]


func _ready() -> void:
	build(760, "SETTINGS")
	_heading("PLAYING")
	_choice("Zombie speed", "Pick what suits your typing. It never affects medals.", PACE_NAMES, PACE_INDEXES.find(SettingsState.zombie_speed_index), func(i: int) -> void: SettingsState.set_zombie_speed_index(PACE_INDEXES[i]))
	_toggle("Mistake penalties", "Wrong letters cost bullets and can jam the gun.", SettingsState.mistake_system_enabled, SettingsState.set_mistake_system_enabled)
	_heading("SOUND")
	_slider("Everything", SettingsState.master_volume, SettingsState.set_master_volume)
	_slider("Music", SettingsState.music_volume, SettingsState.set_music_volume)
	_slider("Effects", SettingsState.sfx_volume, SettingsState.set_sfx_volume)
	_heading("COMFORT")
	_toggle("Large words", "", SettingsState.large_word_text, SettingsState.set_large_word_text)
	_toggle("Less flashing", "", SettingsState.reduce_flashing, SettingsState.set_reduce_flashing)
	_toggle("Less screen shake", "", SettingsState.reduce_screen_shake, SettingsState.set_reduce_screen_shake)
	_toggle("Longer crate timer", "Supply crates wait 12 seconds instead of 8.", SettingsState.longer_crate_timer, SettingsState.set_longer_crate_timer)
	if not Device.touch:
		_heading("CONTROLS")
		_toggle("Hold to fire", "Keep the button down to keep shooting.", SettingsState.hold_to_fire, SettingsState.set_hold_to_fire)
		_bind("Fire", "fire")
		_bind("Ability", "use_ability")
		for i in 3:
			_bind("Supply %d" % (i + 1), SettingsState.SUPPLY_ACTIONS[i])
	# a browser tab sizes the game itself
	if not Device.is_web():
		_heading("WINDOW")
		_toggle("Fullscreen", "", SettingsState.fullscreen, SettingsState.set_fullscreen)
		var sizes: Array[String] = []
		for size in SettingsState.RESOLUTIONS:
			sizes.append("%d x %d" % [size.x, size.y])
		_choice("Window size", "", sizes, SettingsState.resolution_index, SettingsState.set_resolution_index)
	var back := UiKit.button("DONE", func() -> void: closed.emit(), "Go")
	add_footer(back)


func _heading(text: String) -> void:
	content.add_child(UiKit.label(text, 30, UiKit.GOLD))


# name and hint on the left, the control on the right
func _row(title: String, hint: String, control: Control) -> void:
	var row := UiKit.box(false, 16)
	var words := UiKit.box(true, 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_child(UiKit.paragraph(title, 28, UiKit.CREAM))
	if not hint.is_empty():
		words.add_child(UiKit.paragraph(hint, 22))
	row.add_child(words)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	content.add_child(row)


func _toggle(title: String, hint: String, value: bool, changed: Callable) -> void:
	var button := Button.new()
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(110, 0)
	var show_state := func(on: bool) -> void:
		button.text = "ON" if on else "OFF"
		button.theme_type_variation = "GoButton" if on else "QuietButton"
	button.button_pressed = value
	show_state.call(value)
	button.toggled.connect(func(on: bool) -> void:
		Audio.play("click")
		show_state.call(on)
		changed.call(on))
	_row(title, hint, button)


func _choice(title: String, hint: String, names: Array[String], selected: int, changed: Callable) -> void:
	var options := OptionButton.new()
	for text in names:
		options.add_item(text)
	options.select(maxi(selected, 0))
	options.item_selected.connect(func(index: int) -> void:
		Audio.play("click")
		changed.call(index))
	_row(title, hint, options)


func _slider(title: String, value: float, changed: Callable) -> void:
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(230, 44)
	slider.value_changed.connect(changed)
	_row(title, "", slider)


func _bind(title: String, action: String) -> void:
	var button := UiKit.button(SettingsState.get_binding_label(action).to_upper(), func() -> void: _listen(action), "Quiet", 26)
	button.custom_minimum_size = Vector2(230, 0)
	_bind_buttons[action] = button
	_row(title, "", button)


func _listen(action: String) -> void:
	_stop_listening()
	_listening = action
	_bind_buttons[action].text = "PRESS A KEY"
	_bind_buttons[action].release_focus()


func _stop_listening() -> void:
	_listening = ""
	for action: String in _bind_buttons:
		_bind_buttons[action].text = SettingsState.get_binding_label(action).to_upper()


# rebind capture lives in _input since it runs before the buttons see the click
func _input(event: InputEvent) -> void:
	if _listening.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			_stop_listening()
		elif event.physical_keycode >= KEY_A and event.physical_keycode <= KEY_Z:
			# letters are for typing
			_bind_buttons[_listening].text = "NOT A LETTER"
		else:
			_finish_binding(SettingsState._bind_key(_listening, event.physical_keycode))
	elif event is InputEventMouseButton and event.pressed:
		if _listening in SettingsState.POINTER_ACTIONS:
			_finish_binding(SettingsState._bind_mouse(_listening, event.button_index))
		else:
			_bind_buttons[_listening].text = "KEYS ONLY"
	get_viewport().set_input_as_handled()


func _finish_binding(worked: bool) -> void:
	if worked:
		_stop_listening()
	else:
		_bind_buttons[_listening].text = "ALREADY USED"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		closed.emit()
		get_viewport().set_input_as_handled()
