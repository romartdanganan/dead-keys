extends GutTest

# the whole game stays inside the window, whatever its shape

const SCREENS: Array[String] = ["res://scenes/ui/main_menu.tscn", "res://scenes/ui/home_base.tscn"]

var _saved_portrait: bool


func before_each() -> void:
	_saved_portrait = Device.portrait


func after_each() -> void:
	Device.portrait = _saved_portrait
	Device.layout_changed.emit()


func test_a_wide_window_shows_the_whole_game_with_bars() -> void:
	Device._refresh()
	assert_false(Device.portrait)
	assert_eq(get_window().content_scale_aspect, Window.CONTENT_SCALE_ASPECT_KEEP)
	assert_eq(get_window().content_scale_size, Device.WIDE)


# the full screen button only shows in a browser and quit only outside one, so they swap here
func test_every_button_is_on_the_screen() -> void:
	for tall: bool in [false, true]:
		Device.portrait = tall
		var room := Rect2(Vector2.ZERO, Device.TALL if tall else Device.WIDE)
		for path in SCREENS:
			var frame := Control.new()
			frame.size = room.size
			add_child_autofree(frame)
			var screen: Control = load(path).instantiate()
			frame.add_child(screen)
			screen.find_child("FullScreenButton").visible = true
			var quit := screen.find_child("QuitButton")
			if quit != null:
				quit.visible = false
			await wait_process_frames(3)
			for button: Control in screen.find_children("*", "BaseButton", true, false):
				if button.is_visible_in_tree():
					assert_true(room.encloses(button.get_global_rect()), "%s in %s at %s, tall: %s" % [button.name, path, button.get_global_rect(), tall])
