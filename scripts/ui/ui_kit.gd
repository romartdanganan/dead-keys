class_name UiKit
extends RefCounted

# small builders shared by the menus, so every screen gets the same buttons, rows and spacing

const GOLD := Color(0.965, 0.788, 0.267)
const CREAM := Color(1.0, 0.957, 0.863)
const SOFT := Color(0.83, 0.75, 0.67)
const GREEN := Color(0.62, 0.86, 0.48)
const RED := Color(0.96, 0.42, 0.36)


static func label(text: String, size: int = 28, colour: Color = CREAM, centred: bool = false) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", colour)
	if centred:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return node


# a label that wraps instead of stretching its parent
static func paragraph(text: String, size: int = 24, colour: Color = SOFT) -> Label:
	var node := label(text, size, colour)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return node


# kind is "", "Go" for the main green one or "Quiet" for the least important
static func button(text: String, pressed: Callable, kind: String = "", size: int = 30) -> Button:
	var node := Button.new()
	node.text = text
	if not kind.is_empty():
		node.theme_type_variation = kind + "Button"
	node.add_theme_font_size_override("font_size", size)
	node.pressed.connect(func() -> void: Audio.play("click"))
	node.pressed.connect(pressed)
	return node


static func icon(texture: Texture2D, size: float) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.custom_minimum_size = Vector2(size, size)
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func box(vertical: bool, gap: int = 12) -> BoxContainer:
	var node := BoxContainer.new()
	node.vertical = vertical
	node.add_theme_constant_override("separation", gap)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func panel(variation: String = "") -> PanelContainer:
	var node := PanelContainer.new()
	if not variation.is_empty():
		node.theme_type_variation = variation
	return node


static func margin(all: int) -> MarginContainer:
	var node := MarginContainer.new()
	for side: String in ["left", "top", "right", "bottom"]:
		node.add_theme_constant_override("margin_" + side, all)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
