class_name PauseMenu
extends Overlay

# the owning mission handles unpausing, cleanup and scene changes, so this menu only
# reports what was pressed and stays reusable across missions
signal resume_requested
signal return_home_requested
signal settings_requested
signal how_to_play_requested


func _ready() -> void:
	build(380, "PAUSED")
	var resume := UiKit.button("RESUME", func() -> void: resume_requested.emit(), "Go")
	content.add_child(resume)
	content.add_child(UiKit.button("HOW TO PLAY", func() -> void: how_to_play_requested.emit()))
	content.add_child(UiKit.button("SETTINGS", func() -> void: settings_requested.emit()))
	content.add_child(FullScreenButton.new())
	content.add_child(UiKit.button("LEAVE", func() -> void: return_home_requested.emit(), "Quiet"))
	focus_later(resume)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		resume_requested.emit()
		get_viewport().set_input_as_handled()
