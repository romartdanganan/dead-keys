extends Camera2D

# mission camera that shakes on big moments, skipped when reduce screen shake is on
# the mission backgrounds overhang the screen by 24 px so a shake never shows their edge

const MAX_OFFSET: float = 10.0
const TRAUMA_DECAY: float = 1.6

var trauma: float = 0.0
var _zoom_tween: Tween
# where the scene places the camera, the finale zoom always returns here
@onready var _home_position: Vector2 = position


# where the view rests, moved up on phones so the base sits above the keyboard
func set_home(point: Vector2) -> void:
	_home_position = point
	position = point


func add_trauma(amount: float) -> void:
	if SettingsState.reduce_screen_shake:
		return
	trauma = minf(trauma + amount, 1.0)


# quick zoom in that eases back, used for the boss entrance
func zoom_pulse(amount: float, seconds: float) -> void:
	if SettingsState.reduce_screen_shake:
		return
	_kill_zoom_tween()
	zoom = Vector2.ONE * (1.0 + amount)
	_zoom_tween = create_tween()
	_zoom_tween.tween_property(self, "zoom", Vector2.ONE, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# glides the camera onto a point and zooms in, in real time so slow motion does not drag it out
func focus_on(point: Vector2, zoom_level: float, seconds: float) -> Tween:
	_kill_zoom_tween()
	var half_view := get_viewport_rect().size / (2.0 * zoom_level)
	var screen := get_viewport_rect().size
	# kept inside the screen so the zoomed view never shows past the background
	var room := screen / 2.0 - half_view
	var target := point.clamp(_home_position - room, _home_position + room)
	_zoom_tween = create_tween().set_ignore_time_scale(true).set_parallel(true)
	_zoom_tween.tween_property(self, "position", target, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_zoom_tween.tween_property(self, "zoom", Vector2.ONE * zoom_level, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return _zoom_tween


# glides back to the normal full screen view
func reset_focus(seconds: float) -> Tween:
	_kill_zoom_tween()
	_zoom_tween = create_tween().set_ignore_time_scale(true).set_parallel(true)
	_zoom_tween.tween_property(self, "position", _home_position, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_zoom_tween.tween_property(self, "zoom", Vector2.ONE, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return _zoom_tween


func _kill_zoom_tween() -> void:
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()


# trauma builds up from hits and fades out, the shake is trauma squared so small hits stay subtle
func _process(delta: float) -> void:
	if trauma <= 0.0:
		offset = Vector2.ZERO
		return
	trauma = maxf(trauma - TRAUMA_DECAY * delta, 0.0)
	var strength := trauma * trauma * MAX_OFFSET
	offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * strength
