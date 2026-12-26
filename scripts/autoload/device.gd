extends Node

# works out what kind of screen the game is on: wide or tall, mouse and keyboard or touch,
# and how much of the bottom the on-screen keyboard covers

signal layout_changed

const WIDE := Vector2i(1280, 720)
# a phone held upright, narrow enough that words stay readable
const TALL := Vector2i(620, 1000)

var portrait: bool = false
var touch: bool = false
# set by the touch keyboard while it is up, in game units
var keyboard_height: float = 0.0:
	set(value):
		if is_equal_approx(keyboard_height, value):
			return
		keyboard_height = value
		layout_changed.emit()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch = OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")
	get_window().size_changed.connect(_refresh)
	_refresh()


# tablets and touch laptops only count as touch once someone really touches or types
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not touch:
		touch = true
		layout_changed.emit()
	elif event is InputEventKey and event.pressed and touch and event.unicode != 0:
		touch = false
		layout_changed.emit()


func _refresh() -> void:
	var window := get_window()
	portrait = window.size.y > window.size.x * 1.05
	window.content_scale_size = TALL if portrait else WIDE
	layout_changed.emit()


# a phone on its side has no room for both the arena and a keyboard
func should_turn_upright() -> bool:
	if not touch or portrait:
		return false
	var window := get_window()
	return window.size.x > window.size.y * 1.6


func is_web() -> bool:
	return OS.has_feature("web")
