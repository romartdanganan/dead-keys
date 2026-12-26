class_name CombatHud
extends CanvasLayer

# everything on screen during a mission that is not in the world itself.
# the mission and the systems tell it what changed, it never reads the game on its own

signal pause_pressed
signal supply_pressed(slot: int)

const HEART := preload("res://assets/ui/life_icon.png")
const AbilityCatalog := preload("res://scripts/resources/ability_catalog.gd")
const SupplyTextures := preload("res://scripts/resources/supply_textures.gd")

var wall_bar: ProgressBar
var wall_panel: PanelContainer
var ability_panel: PanelContainer
var ammo_panel: PanelContainer
var supply_call_label: Label

var _root: Control
var _title: Label
var _wave: Label
var _wall_text: Label
var _hearts: HBoxContainer
var _ammo: AmmoPips
var _ammo_text: Label
var _mistakes: Label
var _ability_icon: TextureRect
var _ability_name: Label
var _ability_hint: Label
var _ability_bar: ProgressBar
var _supplies: HBoxContainer
var _supply_buttons: Array[Button] = []
var _corner: VBoxContainer


# the magazine drawn as bullets, spent ones stay as dark outlines
class AmmoPips extends Control:
	var current: int = 0
	var maximum: int = 8

	func set_ammo(now: int, most: int) -> void:
		current = now
		maximum = most
		custom_minimum_size = Vector2(minf(most, 10) * 15.0, 32.0 if most <= 10 else 62.0)
		queue_redraw()

	func _draw() -> void:
		for i in maximum:
			var at := Vector2((i % 10) * 15.0, 30.0 * int(i / 10.0))
			var loaded := i < current
			draw_rect(Rect2(at + Vector2(0, 6), Vector2(11, 20)), Color(0.07, 0.05, 0.08))
			draw_rect(Rect2(at + Vector2(3, 2), Vector2(5, 5)), Color(0.07, 0.05, 0.08))
			if loaded:
				draw_rect(Rect2(at + Vector2(2, 12), Vector2(7, 12)), Color(0.92, 0.66, 0.2))
				draw_rect(Rect2(at + Vector2(2, 12), Vector2(3, 12)), Color(1.0, 0.86, 0.45))
				draw_rect(Rect2(at + Vector2(2, 6), Vector2(7, 5)), Color(0.86, 0.46, 0.3))


func _ready() -> void:
	layer = 2
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_top()
	_build_bottom()
	supply_call_label = UiKit.label("", 26, UiKit.GOLD, true)
	supply_call_label.add_theme_constant_override("outline_size", 8)
	supply_call_label.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.12))
	_root.add_child(supply_call_label)
	Device.layout_changed.connect(_lay_out)
	_lay_out()


func _build_top() -> void:
	# left: where you are
	_corner = VBoxContainer.new()
	_corner.add_theme_constant_override("separation", -4)
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = UiKit.label("", 30)
	_wave = UiKit.label("", 28, UiKit.GOLD)
	for node: Label in [_title, _wave]:
		node.add_theme_constant_override("outline_size", 8)
		node.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.12))
		_corner.add_child(node)
	_root.add_child(_corner)

	# middle: the wall
	wall_panel = UiKit.panel("HudPanel")
	wall_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.box(false, 10)
	wall_panel.add_child(row)
	row.add_child(UiKit.icon(preload("res://assets/art/icons/fortified_wall.png"), 34))
	wall_bar = ProgressBar.new()
	wall_bar.show_percentage = false
	wall_bar.custom_minimum_size = Vector2(230, 26)
	wall_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wall_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(wall_bar)
	_wall_text = UiKit.label("100", 28)
	_wall_text.custom_minimum_size = Vector2(44, 0)
	row.add_child(_wall_text)
	_hearts = HBoxContainer.new()
	_hearts.add_theme_constant_override("separation", 2)
	row.add_child(_hearts)
	_root.add_child(wall_panel)

	var pause := UiKit.button("II", func() -> void: pause_pressed.emit(), "Quiet", 26)
	pause.name = "PauseButton"
	pause.focus_mode = Control.FOCUS_NONE
	pause.custom_minimum_size = Vector2(56, 54)
	_root.add_child(pause)

	var fill := FullScreenButton.new()
	fill.icon_only = true
	fill.theme_type_variation = "QuietButton"
	fill.focus_mode = Control.FOCUS_NONE
	fill.custom_minimum_size = Vector2(56, 54)
	_root.add_child(fill)


func _build_bottom() -> void:
	ammo_panel = UiKit.panel("HudPanel")
	ammo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stack := UiKit.box(true, 0)
	ammo_panel.add_child(stack)
	_ammo = AmmoPips.new()
	_ammo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_ammo)
	_ammo_text = UiKit.label("", 26)
	stack.add_child(_ammo_text)
	_mistakes = UiKit.label("", 24, UiKit.SOFT)
	stack.add_child(_mistakes)
	_root.add_child(ammo_panel)

	ability_panel = UiKit.panel("HudPanel")
	ability_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiKit.box(false, 10)
	ability_panel.add_child(row)
	_ability_icon = UiKit.icon(null, 50)
	row.add_child(_ability_icon)
	var side := UiKit.box(true, 0)
	row.add_child(side)
	_ability_name = UiKit.label("", 28, UiKit.GOLD)
	side.add_child(_ability_name)
	_ability_bar = ProgressBar.new()
	_ability_bar.show_percentage = false
	_ability_bar.custom_minimum_size = Vector2(170, 16)
	side.add_child(_ability_bar)
	_ability_hint = UiKit.label("", 24, UiKit.SOFT)
	side.add_child(_ability_hint)
	_root.add_child(ability_panel)

	_supplies = HBoxContainer.new()
	_supplies.add_theme_constant_override("separation", 8)
	_root.add_child(_supplies)
	for i in 3:
		var slot := UiKit.button("", func() -> void: supply_pressed.emit(i), "Quiet", 22)
		slot.focus_mode = Control.FOCUS_NONE
		slot.custom_minimum_size = Vector2(72, 72)
		slot.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.expand_icon = true
		slot.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_supplies.add_child(slot)
		_supply_buttons.append(slot)


func _lay_out() -> void:
	if _root == null or not is_inside_tree():
		return
	var tall := Device.portrait
	var floor_gap := Device.keyboard_height + 14.0
	wall_bar.custom_minimum_size.x = 150.0 if tall else 230.0
	_pin(wall_panel, Vector2(0.0 if tall else 0.5, 0), Vector2(12 if tall else 0, 60 if tall else 10))
	_pin(_corner, Vector2.ZERO, Vector2(16, 6))
	_pin(_root.get_node("PauseButton"), Vector2(1, 0), Vector2(-14, 10))
	_pin(_root.get_node("FullScreenButton"), Vector2(1, 0), Vector2(-78, 10))
	_pin(ammo_panel, Vector2(0, 1), Vector2(14, -floor_gap))
	_pin(ability_panel, Vector2(1, 1), Vector2(-14, -floor_gap))
	_pin(_supplies, Vector2(1, 0) if tall else Vector2(0.5, 1), Vector2(-14, 76) if tall else Vector2(0, -floor_gap))
	_pin(supply_call_label, Vector2(0.5, 0), Vector2(0, 216 if tall else 134))


# anchors a control to a point of the screen and lets it grow inwards from there
func _pin(node: Control, corner: Vector2, offset: Vector2) -> void:
	node.set_anchor_and_offset(SIDE_LEFT, corner.x, offset.x, true)
	node.set_anchor_and_offset(SIDE_RIGHT, corner.x, offset.x, true)
	node.set_anchor_and_offset(SIDE_TOP, corner.y, offset.y, true)
	node.set_anchor_and_offset(SIDE_BOTTOM, corner.y, offset.y, true)
	var grow := {0.0: Control.GROW_DIRECTION_END, 0.5: Control.GROW_DIRECTION_BOTH, 1.0: Control.GROW_DIRECTION_BEGIN}
	node.grow_horizontal = grow[corner.x]
	node.grow_vertical = grow[corner.y]


func set_title(text: String, detail: String = "") -> void:
	_title.text = text
	if not detail.is_empty():
		_wave.text = detail


static func wave_text(wave_number: int, total_waves: int) -> String:
	if total_waves <= 0:
		return "WAVE %d" % wave_number
	return "WAVE %d / %d" % [wave_number, total_waves]


func set_wave(text: String) -> void:
	_wave.text = text


func set_wall(value: float, maximum: float) -> void:
	wall_bar.max_value = maximum
	create_tween().tween_property(wall_bar, "value", value, 0.18)
	_wall_text.text = str(ceili(value))


func set_lives(remaining: int, starting: int) -> void:
	while _hearts.get_child_count() < starting:
		_hearts.add_child(UiKit.icon(HEART, 32))
	for i in _hearts.get_child_count():
		_hearts.get_child(i).modulate = Color.WHITE if i < remaining else Color(0.15, 0.12, 0.16)


func set_ammo(current: int, maximum: int) -> void:
	_ammo.set_ammo(current, maximum)
	_ammo_text.text = "AMMO %d / %d" % [current, maximum]


func set_mistakes(count: int) -> void:
	_mistakes.add_theme_color_override("font_color", UiKit.RED if count > 0 else UiKit.SOFT)
	_mistakes.text = "MISTAKES %d / 3" % count


func set_jammed(jammed: bool) -> void:
	if jammed:
		_mistakes.add_theme_color_override("font_color", UiKit.RED)
		_mistakes.text = "JAMMED"
	else:
		set_mistakes(0)


func set_ability(ability_id: String) -> void:
	_ability_icon.texture = AbilityCatalog.get_icon(ability_id)
	_ability_name.text = AbilityCatalog.get_ability(ability_id).get("display_name", "")


func set_combo(combo: int, most: int, ready_hint: String) -> void:
	_ability_bar.max_value = most
	create_tween().tween_property(_ability_bar, "value", combo, 0.12)
	var ready := combo >= most
	_ability_hint.text = ready_hint if ready else "COMBO %d / %d" % [combo, most]
	_ability_hint.add_theme_color_override("font_color", UiKit.GREEN if ready else UiKit.SOFT)


func set_supply(slot: int, supply_id: String, used: bool) -> void:
	var button := _supply_buttons[slot]
	# empty slots stay on screen, faint, so players know crates can be brought along
	var empty := supply_id.is_empty()
	button.icon = SupplyTextures.get_texture(supply_id)
	button.disabled = used or empty
	button.text = str(slot + 1)
	button.modulate.a = 0.6 if used or empty else 1.0
