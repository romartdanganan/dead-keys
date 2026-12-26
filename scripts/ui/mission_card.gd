class_name MissionCard
extends Button

@export var mission_id: int = 1
@export var mission_name: String = "THE SUBURBS"
@export_multiline var mission_description: String = ""
@export var mission_image: Texture2D
@export var best_medal: String = "NONE"
@export var locked: bool = false

@onready var mission_image_rect: TextureRect = (
	$CardMargin/CardContent/MissionImage
)
@onready var mission_name_label: Label = (
	$CardMargin/CardContent/MissionNameLabel
)
# the styles from the scene, put back when another card is picked
var _plain: Dictionary = {}

@onready var medal_rect: TextureRect = $Medal
@onready var lock_overlay: ColorRect = $LockOverlay


func _ready() -> void:
	_update_card()


func _update_card() -> void:
	mission_name_label.text = "%d. %s" % [mission_id, mission_name]

	if mission_image != null:
		mission_image_rect.texture = mission_image

	lock_overlay.visible = locked
	disabled = locked

# a gold frame marks the mission shown on the right
func set_selected(value: bool) -> void:
	var frame: StyleBoxFlat = null
	if value:
		frame = get_theme_stylebox("normal").duplicate()
		frame.border_color = UiKit.GOLD
		frame.set_border_width_all(5)
	for state: String in ["normal", "hover", "pressed"]:
		_frame_for(state, frame)


func _frame_for(state: String, frame: StyleBoxFlat) -> void:
	if not _plain.has(state):
		_plain[state] = get_theme_stylebox(state)
	add_theme_stylebox_override(state, frame if frame != null else _plain[state])


func set_medal(texture: Texture2D) -> void:
	medal_rect.texture = texture


func set_locked(value: bool) -> void:
	locked = value
	_update_card()
	
