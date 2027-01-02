extends Control

const SETTINGS_MENU_SCENE := preload("res://scenes/ui/settings_menu.tscn")
var settings_menu: Node = null

const HOW_TO_PLAY_SCENE := preload("res://scenes/ui/how_to_play.tscn")
var how_to_play_overlay: Node = null

const ENDLESS_SCENE_PATH := "res://scenes/missions/endless.tscn"

# the size the background was drawn at, the hands are placed on that picture
const PICTURE_SIZE := Vector2(1280, 720)

# the browser version is one of the projects on this site, so it needs a way back there
const PROJECTS_URL := "https://www.romartdanganan.com/#projects"

@onready var _hands: Array[TextureRect] = [$ZombieHand1, $ZombieHand2, $ZombieHand3]
@onready var _left_menu: VBoxContainer = $MainMargin/MainLayout/LeftMenu
@onready var _quit_button: Button = $MainMargin/MainLayout/LeftMenu/ButtonPanel/ButtonMargin/ButtonList/QuitButton
# only made in a browser
var _way_back: Button = null
# where each hand sits on the picture, read from the scene before anything moves
var _hand_spots: Array[Rect2] = []


var _time: float = 0.0


func _ready() -> void:
	Audio.switch_music("main_music")
	if Device.is_web():
		_add_way_back()
	for hand in _hands:
		_hand_spots.append(Rect2(PICTURE_SIZE + Vector2(hand.offset_left, hand.offset_top), Vector2(hand.offset_right - hand.offset_left, hand.offset_bottom - hand.offset_top)))
	Device.layout_changed.connect(_lay_out)
	resized.connect(_lay_out)
	_lay_out()


func _lay_out() -> void:
	# the picture grows to cover the window, so the hands move with it and stay clear of the fence
	var zoom := maxf(size.x / PICTURE_SIZE.x, size.y / PICTURE_SIZE.y)
	var corner := (size - PICTURE_SIZE * zoom) / 2.0
	for i in _hands.size():
		_hands[i].set_anchors_preset(Control.PRESET_TOP_LEFT)
		_hands[i].position = corner + _hand_spots[i].position * zoom
		_hands[i].size = _hand_spots[i].size * zoom
		# they sway from the wrist, where they come out of the ground
		_hands[i].pivot_offset = _hands[i].size * Vector2(0.5, 1.0)
	# upright phones get the same menu across the whole width
	_left_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL if Device.portrait else Control.SIZE_FILL
	$MainMargin/MainLayout/RightSpacer.visible = not Device.portrait
	$MainMargin.add_theme_constant_override("margin_left", 60 if Device.portrait else 20)
	# a wide menu is full from top to bottom, but its sky is empty. an upright one is the other way round
	if _way_back != null:
		_way_back.visible = not Device.portrait
		_quit_button.visible = Device.portrait


# a browser tab has nothing to quit to, so the same place in the menu leads back to the site
func _add_way_back() -> void:
	_quit_button.text = "ROMART'S PROJECTS"
	_way_back = UiKit.button("ROMART'S PROJECTS", _on_quit_button_pressed, "Quiet", 24)
	add_child(_way_back)
	_way_back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	_way_back.grow_horizontal = Control.GROW_DIRECTION_BEGIN


# each hand sways at its own pace
func _process(delta: float) -> void:
	_time += delta
	for i in _hands.size():
		_hands[i].rotation = sin(_time * (1.3 + 0.35 * i) + i * 2.0) * 0.09


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if get_viewport().gui_get_hovered_control() is Button:
			Audio.play("click")

func _on_start_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/home_base.tscn")


func _on_endless_button_pressed() -> void:
	get_tree().change_scene_to_file(ENDLESS_SCENE_PATH)


func _on_quit_button_pressed() -> void:
	if Device.is_web():
		JavaScriptBridge.get_interface("location").assign(PROJECTS_URL)
	else:
		get_tree().quit()


func _on_settings_button_pressed() -> void:
	if settings_menu != null:
		return
	settings_menu = SETTINGS_MENU_SCENE.instantiate()
	add_child(settings_menu)
	settings_menu.closed.connect(_on_settings_menu_closed)


func _on_settings_menu_closed() -> void:
	settings_menu.queue_free()
	settings_menu = null


func _on_how_to_play_pressed() -> void:
	if how_to_play_overlay != null:
		return
	how_to_play_overlay = HOW_TO_PLAY_SCENE.instantiate()
	add_child(how_to_play_overlay)
	how_to_play_overlay.closed.connect(_on_how_to_play_overlay_closed)

func _on_how_to_play_overlay_closed() -> void:
	how_to_play_overlay.queue_free()
	how_to_play_overlay = null
