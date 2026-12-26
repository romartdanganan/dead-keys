class_name Overlay
extends CanvasLayer

# the shared frame for pause, settings, how to play and result screens:
# a dimmed game behind a panel that fits the screen and scrolls if it has to

var content: BoxContainer
var panel: PanelContainer
var _scroll: ScrollContainer
var _width: float = 520.0


func build(width: float, title: String) -> void:
	_width = width
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.05, 0.09, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	panel = UiKit.panel()
	centre.add_child(panel)
	var frame := UiKit.margin(14)
	panel.add_child(frame)
	var column := UiKit.box(true, 14)
	frame.add_child(column)
	if not title.is_empty():
		column.add_child(UiKit.label(title, 44, UiKit.GOLD, true))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	column.add_child(_scroll)
	content = UiKit.box(true, 14)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)
	content.minimum_size_changed.connect(_fit)
	Device.layout_changed.connect(_fit)
	_fit.call_deferred()


# buttons that stay in view under the scrolling part
func add_footer(node: Control) -> void:
	_scroll.get_parent().add_child(node)


func _fit() -> void:
	if not is_inside_tree():
		return
	var screen := panel.get_viewport_rect().size
	var width := minf(_width, screen.x - 84.0)
	var most := screen.y - (250.0 if _scroll.get_parent().get_child_count() > 2 else 160.0)
	_scroll.custom_minimum_size = Vector2(width, minf(content.get_combined_minimum_size().y, most))


# the panel drops in with a little bounce
func pop_in() -> void:
	panel.modulate.a = 0.0
	await get_tree().process_frame
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2.ONE * 0.9
	var tween := create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate:a", 1.0, 0.15)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# waits a moment, or the last keys of a word would press the button straight away
func focus_later(button: Button) -> void:
	await button.get_tree().create_timer(0.7).timeout
	if is_instance_valid(button) and button.is_inside_tree() and not Device.touch:
		button.grab_focus()
