class_name TouchKeyboard
extends CanvasLayer

# the game's own keyboard for phones and tablets. the phone's built-in one would cover the
# arena, autocorrect the words and slide away between them

signal letter_pressed(letter: String)
signal erase_pressed

const FONT := preload("res://assets/fonts/Jersey10-Regular.ttf")
const ROWS: Array[String] = ["qwertyuiop", "asdfghjkl", "zxcvbnm<"]
const GAP: float = 5.0

var ability_ready: bool = false:
	set(value):
		ability_ready = value
		if not value:
			ability_armed = false
		_board.queue_redraw()

# pressed and waiting for a tap in the arena to say where it goes
var ability_armed: bool = false:
	set(value):
		ability_armed = value
		_board.queue_redraw()

var _board: Control
# key name to its rectangle on the board
var _keys: Dictionary = {}
# finger index to the key it is holding, so several fingers can type at once
var _held: Dictionary = {}


func _ready() -> void:
	layer = 5
	_board = Control.new()
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	add_child(_board)
	Device.layout_changed.connect(_lay_out)
	_lay_out()


func _exit_tree() -> void:
	# deferred, the rest of the scene is still being taken apart
	Device.set_deferred("keyboard_height", 0.0)


func _lay_out() -> void:
	if not is_inside_tree():
		return
	visible = Device.touch
	if not visible:
		Device.keyboard_height = 0.0
		return
	var screen := _board.get_viewport_rect().size
	var row_height := 80.0 if Device.portrait else 62.0
	var bar_height := 66.0 if Device.portrait else 56.0
	# room for the home bar at the bottom of newer phones
	var bottom := 26.0 if Device.portrait else 10.0
	var height := row_height * 3.0 + bar_height + bottom + 10.0
	_board.position = Vector2(0, screen.y - height)
	_board.size = Vector2(screen.x, height)
	_keys.clear()
	var width := minf(screen.x, 1100.0) - 10.0
	var left := (screen.x - width) / 2.0
	var key_width := width / 10.0
	for r in ROWS.size():
		var row := ROWS[r]
		var start := left + (width - key_width * row.length()) / 2.0
		for i in row.length():
			var wide := key_width
			var x := start + i * key_width
			if row[i] == "<":
				wide = left + width - x
			_keys[row[i]] = Rect2(x, 8.0 + r * row_height, wide, row_height)
	_keys["ability"] = Rect2(left, 8.0 + 3 * row_height, width, bar_height)
	_board.queue_redraw()
	Device.keyboard_height = height


# touches land on the closest key, so a thumb between two keys still counts
func _key_at(point: Vector2) -> String:
	if point.y < -6.0:
		return ""
	var best := ""
	var best_distance := 40.0
	for key: String in _keys:
		var rect: Rect2 = _keys[key]
		if rect.has_point(point):
			return key
		var distance := point.distance_to(point.clamp(rect.position, rect.end))
		if distance < best_distance:
			best_distance = distance
			best = key
	return best


func _input(event: InputEvent) -> void:
	if not visible or get_tree().paused or not event is InputEventScreenTouch:
		return
	if not event.pressed:
		_held.erase(event.index)
		_board.queue_redraw()
		return
	var key := _key_at(event.position - _board.position)
	if key.is_empty():
		return
	get_viewport().set_input_as_handled()
	_held[event.index] = key
	_board.queue_redraw()
	if key == "ability":
		ability_armed = ability_ready and not ability_armed
	elif key == "<":
		erase_pressed.emit()
	else:
		letter_pressed.emit(key)


func _draw_board() -> void:
	_board.draw_rect(Rect2(Vector2.ZERO, _board.size), Color(0.13, 0.1, 0.15))
	_board.draw_rect(Rect2(0, 0, _board.size.x, 4), Color(0.48, 0.32, 0.2))
	for key: String in _keys:
		var rect: Rect2 = (_keys[key] as Rect2).grow(-GAP / 2.0 - 1.0)
		var held := key in _held.values()
		var face := Color(0.93, 0.92, 0.9)
		var text_colour := Color(0.16, 0.13, 0.18)
		var text := key.to_upper()
		if key == "<":
			face = Color(0.5, 0.45, 0.48)
			text = "DEL"
			text_colour = Color.WHITE
		elif key == "ability":
			face = Color(0.38, 0.62, 0.28) if ability_ready else Color(0.29, 0.24, 0.27)
			text = "NOW TAP A ZOMBIE" if ability_armed else "USE ABILITY" if ability_ready else "TYPE WORDS TO CHARGE"
			text_colour = Color.WHITE if ability_ready else Color(0.62, 0.56, 0.58)
		var drop := 1.0 if held else 6.0
		_board.draw_rect(rect, face.darkened(0.45))
		var top := Rect2(rect.position + Vector2(0, 6.0 - drop), rect.size - Vector2(0, 6))
		_board.draw_rect(top, face.lightened(0.0) if not held else Color(0.98, 0.78, 0.26))
		var font_size := 40 if text.length() == 1 else 28
		var wide := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_board.draw_string(FONT, top.get_center() + Vector2(-wide / 2.0, font_size * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_colour)
