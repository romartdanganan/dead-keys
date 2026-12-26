extends CanvasLayer

# one line hint banner above the typing panel, queues messages so they never overlap

const FADE_SECONDS: float = 0.3
const HOLD_SECONDS: float = 3.5

@onready var panel: PanelContainer = $Root/Panel
@onready var label: Label = $Root/Panel/Margin/Label

var _queue: Array[String] = []
var _showing: bool = false


func _ready() -> void:
	panel.modulate.a = 0.0
	Device.layout_changed.connect(_lay_out)
	_lay_out()


# sits above the bottom panels, and above the keyboard on a phone
func _lay_out() -> void:
	if not is_inside_tree():
		return
	var half := minf(340.0, panel.get_viewport_rect().size.x / 2.0 - 12.0)
	panel.offset_left = -half
	panel.offset_right = half
	panel.offset_bottom = -Device.keyboard_height - 100.0
	panel.offset_top = panel.offset_bottom


func show_callout(text: String) -> void:
	_queue.append(text)
	if not _showing:
		_show_next()


func is_showing() -> bool:
	return _showing


func _show_next() -> void:
	if _queue.is_empty():
		_showing = false
		return
	_showing = true
	label.text = _queue.pop_front()
	var tween := create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, FADE_SECONDS)
	tween.tween_interval(HOLD_SECONDS)
	tween.tween_property(panel, "modulate:a", 0.0, FADE_SECONDS)
	tween.finished.connect(_show_next)
