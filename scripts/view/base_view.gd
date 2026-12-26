extends Node2D

# draws the base in the middle: the yard, the sandbag wall that crumbles as it takes damage,
# and the flash when it is hit. the gun is drawn by gun_view.gd

const YARD := preload("res://assets/art/base/yard.png")
const WALLS: Array[Texture2D] = [
	preload("res://assets/art/base/wall_0.png"),
	preload("res://assets/art/base/wall_1.png"),
	preload("res://assets/art/base/wall_2.png"),
]
const PIXEL: Vector2 = Vector2(2, 2)

var _wall: Sprite2D
var _state: int = 0
var _shield: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var yard := Sprite2D.new()
	yard.texture = YARD
	yard.scale = PIXEL
	add_child(yard)
	_wall = Sprite2D.new()
	_wall.texture = WALLS[0]
	_wall.scale = PIXEL
	add_child(_wall)


static func wall_state(fraction: float) -> int:
	if fraction > 0.6:
		return 0
	return 1 if fraction > 0.3 else 2


func set_wall(fraction: float) -> void:
	var state := wall_state(fraction)
	if state != _state:
		_state = state
		_wall.texture = WALLS[state]


func hit() -> void:
	if not SettingsState.reduce_flashing:
		_wall.self_modulate = Color(1.9, 1.1, 1.0)
		create_tween().tween_property(_wall, "self_modulate", Color.WHITE, 0.25)
	_wall.scale = PIXEL * 0.965
	create_tween().tween_property(_wall, "scale", PIXEL, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# blue ring while an emergency crate halves the damage
func set_shield(on: bool) -> void:
	_shield = 1.0 if on else 0.0
	queue_redraw()


func _draw() -> void:
	if _shield > 0.0:
		draw_circle(Vector2.ZERO, 134.0, Color(0.45, 0.8, 1.0, 0.16))
		draw_arc(Vector2.ZERO, 134.0, 0.0, TAU, 96, Color(0.6, 0.9, 1.0, 0.9), 4.0)
