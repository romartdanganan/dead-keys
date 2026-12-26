class_name FullScreenButton
extends Button

# fills the screen when the game runs in a browser. browsers only allow it after a click,
# so it has to be a button. it hides itself where the browser cannot do it, like on an iPhone

# just the corners, for the crowded screen of a mission
@export var icon_only: bool = false:
	set(value):
		icon_only = value
		if is_node_ready():
			_refresh()


func _ready() -> void:
	name = "FullScreenButton"
	pressed.connect(_on_pressed)
	Device.layout_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = Device.can_fill_screen()
	if icon_only:
		text = ""
		tooltip_text = "Leave full screen" if Device.fills_screen() else "Full screen"
	else:
		tooltip_text = ""
		text = "EXIT FULL SCREEN" if Device.fills_screen() else "FULL SCREEN"
	queue_redraw()


func _on_pressed() -> void:
	Device.fill_screen(not Device.fills_screen())


# four corner marks, pointing out to grow and in to shrink
func _draw() -> void:
	if not icon_only:
		return
	var arm := 8.0
	var reach := 5.0 if Device.fills_screen() else 13.0
	var turn := 1.0 if Device.fills_screen() else -1.0
	for side: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var corner := size / 2.0 + side * reach
		var points := PackedVector2Array([corner + Vector2(side.x * arm * turn, 0), corner, corner + Vector2(0, side.y * arm * turn)])
		draw_polyline(points, UiKit.CREAM, 4.0)
