extends Node2D

# draws the word over every zombie and crate. one script does all of them so tags can stay
# on the screen, keep clear of the panels and never sit on top of each other

const FONT := preload("res://assets/fonts/Jersey10-Regular.ttf")
const INK := Color(0.106, 0.09, 0.125)
const TYPED := Color(0.60, 0.42, 0.14)
const LOCKED_FILL := Color(1.0, 0.92, 0.66)
const PAPER := Color(1.0, 0.957, 0.863)
const PAD_X: float = 11.0
const GAP: float = 5.0
# how far off screen a zombie can be and still show its word at the edge
const PEEK: float = 70.0

var _typing: TypingController
var _spots: Dictionary = {}
var _time: float = 0.0
var _shake: float = 0.0
var _pop: Dictionary = {}
# measuring text is the slow part of drawing it, so every width is measured once
var _widths: Dictionary = {}
# margins the tags keep clear of, set by the mission for each screen shape
var top_margin: float = 70.0
var bottom_margin: float = 8.0
# panels the tags move out from behind
var obstacles: Array[Control] = []


func setup(typing: TypingController) -> void:
	_typing = typing
	typing.typing_mistake.connect(func() -> void: _shake = 1.0)
	typing.correct_stroke.connect(_on_correct)
	z_index = 120


func _on_correct() -> void:
	for data in _typing.active_targets:
		if _matches(data):
			_pop[data["target"]] = 1.0


func _matches(data: Dictionary) -> bool:
	var prefix := _typing.typed_prefix
	return not prefix.is_empty() and (data["word"] as String).to_lower().begins_with(prefix)


func _width(text: String, font_size: int) -> float:
	var key := text + str(font_size)
	if not _widths.has(key):
		_widths[key] = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return _widths[key]


func _process(delta: float) -> void:
	_time += delta
	_shake = maxf(_shake - delta * 5.0, 0.0)
	for key in _pop.keys():
		_pop[key] -= delta * 7.0
		if _pop[key] <= 0.0:
			_pop.erase(key)
	queue_redraw()


# the part of the world the player can see, panels left out
func _room() -> Rect2:
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	view.position += Vector2(8, top_margin)
	view.size -= Vector2(16, top_margin + bottom_margin)
	return view


func _panel_rects() -> Array[Rect2]:
	var to_world := get_viewport().get_canvas_transform().affine_inverse()
	var rects: Array[Rect2] = []
	for panel in obstacles:
		if is_instance_valid(panel) and panel.is_visible_in_tree() and panel.modulate.a > 0.05:
			rects.append(to_world * panel.get_global_rect())
	return rects


func _draw() -> void:
	if _typing == null:
		return
	var room := _room()
	var seen := room.grow(PEEK + top_margin)
	var font_size := SettingsState.get_word_font_size()
	var placed := _panel_rects()
	var tags: Array[Dictionary] = []
	for data in _typing.active_targets:
		var target = data["target"]
		if not is_instance_valid(target) or not target is Node2D:
			continue
		if not seen.has_point(target.global_position):
			continue
		tags.append({"data": data, "target": target, "locked": _matches(data)})
	# the closest zombies get the best spot, the rest shuffle round them
	var centre := room.get_center()
	tags.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["target"].global_position.distance_squared_to(centre) < b["target"].global_position.distance_squared_to(centre))

	for tag in tags:
		var target: Node2D = tag["target"]
		var word: String = tag["data"]["word"]
		var size := Vector2(_width(word, font_size) + PAD_X * 2.0, font_size + 8.0)
		var lift: float = target.get_art_size().y * 0.5 if target is Zombie else 44.0
		var spot := Rect2(target.global_position + Vector2(-size.x / 2.0, -lift - size.y - 2.0), size)
		spot = _keep_inside(spot, room)
		spot = _find_gap(spot, placed, room)
		placed.append(spot)
		# glide to a new spot instead of jumping
		var id := target.get_instance_id()
		if _spots.has(id):
			spot.position = (_spots[id] as Vector2).lerp(spot.position, 0.3)
		tag["id"] = id
		tag["rect"] = spot
	_spots.clear()
	for tag in tags:
		_spots[tag["id"]] = tag["rect"].position

	# locked ones last so they are on top
	for tag in tags:
		if not tag["locked"]:
			_draw_tag(tag, font_size)
	for tag in tags:
		if tag["locked"]:
			_draw_tag(tag, font_size)


func _keep_inside(rect: Rect2, room: Rect2) -> Rect2:
	rect.position.x = clampf(rect.position.x, room.position.x, maxf(room.position.x, room.end.x - rect.size.x))
	rect.position.y = clampf(rect.position.y, room.position.y, maxf(room.position.y, room.end.y - rect.size.y))
	return rect


# tries straight up first, then down, until nothing is underneath
func _find_gap(rect: Rect2, placed: Array[Rect2], room: Rect2) -> Rect2:
	for step in [0, -1, 1, -2, 2, -3, 3, -4, 4]:
		var attempt := rect
		attempt.position.y += step * (rect.size.y + GAP)
		if attempt.position.y < room.position.y or attempt.end.y > room.end.y:
			continue
		var clear := true
		for other in placed:
			if other.grow(GAP - 1.0).intersects(attempt):
				clear = false
				break
		if clear:
			return attempt
	return rect


func _draw_tag(tag: Dictionary, font_size: int) -> void:
	var rect: Rect2 = tag["rect"]
	var word: String = tag["data"]["word"]
	var locked: bool = tag["locked"]
	var target: Node2D = tag["target"]
	var typing_something := not _typing.typed_prefix.is_empty()
	var alpha := 0.62 if typing_something and not locked else 1.0
	var edge := Color(0.56, 0.88, 0.45)
	if target is Zombie and target.enemy_type != null:
		edge = target.enemy_type.word_label_border_color
	if _shake > 0.0 and (locked or not typing_something):
		rect.position.x += sin(_time * 70.0) * 5.0 * _shake
	if locked:
		var bump: float = maxf(_pop.get(target, 0.0), 0.0) * 3.0
		rect = rect.grow(bump)
		edge = Color(0.98, 0.72, 0.16)
	draw_rect(rect.grow(5), Color(INK, alpha))
	draw_rect(rect.grow(2), Color(edge, alpha))
	draw_rect(rect, Color(LOCKED_FILL if locked else INK, alpha))
	var at := Vector2(rect.position.x + PAD_X, rect.position.y + rect.size.y / 2.0 + font_size * 0.31)
	if not locked:
		draw_string(FONT, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(PAPER, alpha))
		return
	var done := word.left(_typing.typed_prefix.length())
	var rest := word.substr(done.length())
	draw_string(FONT, at, done, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(TYPED, 0.55))
	var split := _width(done, font_size)
	draw_string(FONT, at + Vector2(split, 0), rest, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
	# underline the next letter
	if not rest.is_empty():
		var wide := _width(rest.left(1), font_size)
		draw_rect(Rect2(at + Vector2(split, 4), Vector2(wide - 2.0, 3)), Color(0.85, 0.28, 0.2))
