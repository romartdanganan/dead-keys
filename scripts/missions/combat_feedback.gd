extends Node2D

# hit flash, death burst, floating ammo popups and the out of ammo prompt, kept out of mission_1.gd

const HIT_FLASH_COLOUR: Color = Color(2.5, 2.5, 2.5)
const HIT_FLASH_SECONDS: float = 0.12
const POPUP_RISE: float = 40.0
const POPUP_SECONDS: float = 0.9
# room for the popup's own height above the word
const POPUP_GAP: float = 46.0
const AMMO_COLOUR: Color = Color(1.0, 0.85, 0.3)
const EMPTY_COLOUR: Color = Color(1.0, 0.35, 0.3)
const OUT_OF_AMMO_COOLDOWN: float = 1.0
const STREAK_COLOUR: Color = Color(1.0, 0.79, 0.27)
# kills this close together count as a streak
const STREAK_SECONDS: float = 1.4
const STREAK_NAMES: Array[String] = ["DOUBLE KILL", "TRIPLE KILL", "RAMPAGE"]
const DEATH_BURST_SCENE := preload("res://scenes/effects/death_burst.tscn")
const FLOATING_POPUP_SCENE := preload("res://scenes/effects/floating_popup.tscn")

var _typing_controller: TypingController
var _ammo_system: AmmoSystem
var _ammo_panel: Control
var _previous_ammo: int = 0
var _last_ammo_gain: int = 0
var _out_of_ammo_cooldown: float = 0.0
# off while the boss finale drops everyone at once
var streaks: bool = true
var _streak: int = 0
var _streak_left: float = 0.0


func _ready() -> void:
	# draw popups above zombies and their word labels
	z_index = 150


# takes the pieces it listens to rather than the whole mission so GUT can test it
func setup(typing_controller: TypingController, zombie_manager: ZombieManager, weapon_controller: WeaponController, ammo_system: AmmoSystem, ammo_panel: Control) -> void:
	_typing_controller = typing_controller
	_ammo_system = ammo_system
	_ammo_panel = ammo_panel
	_previous_ammo = ammo_system.current_ammo
	ammo_system.ammunition_changed.connect(_on_ammunition_changed)
	typing_controller.word_completed.connect(_on_word_completed)
	zombie_manager.zombie_spawned.connect(_on_zombie_spawned)
	weapon_controller.attempted_fire_without_ammunition.connect(_on_fired_without_ammo)


static func ammo_popup_text(ammo_gained: int) -> String:
	if ammo_gained <= 0:
		return "AMMO FULL"
	return "+%d AMMO" % ammo_gained


func _process(delta: float) -> void:
	_out_of_ammo_cooldown = maxf(_out_of_ammo_cooldown - delta, 0.0)
	_streak_left -= delta
	if _streak_left <= 0.0:
		_streak = 0


# pooled zombies are reused, so the guard stops a second connection stacking up
func _on_zombie_spawned(zombie: Zombie) -> void:
	if not zombie.damaged.is_connected(_on_zombie_damaged):
		zombie.damaged.connect(_on_zombie_damaged)
	if not zombie.died.is_connected(_on_zombie_died):
		zombie.died.connect(_on_zombie_died)
	# the poof waits for the death animation to finish
	if not zombie.death_finished.is_connected(_on_zombie_death_finished):
		zombie.death_finished.connect(_on_zombie_death_finished)


func _on_zombie_died(zombie: Zombie) -> void:
	_streak += 1
	_streak_left = STREAK_SECONDS
	var text := streak_text(_streak)
	if streaks and not text.is_empty():
		_spawn_popup(text, zombie.global_position + Vector2(0, -60), STREAK_COLOUR, 34)


static func streak_text(kills: int) -> String:
	return "" if kills < 2 else STREAK_NAMES[mini(kills - 2, STREAK_NAMES.size() - 1)]


# self_modulate so the flash never fights the freeze tint or type colour on modulate
func _on_zombie_damaged(zombie: Zombie) -> void:
	var sprite := zombie.zombie_sprite
	if zombie.has_meta("hit_flash_tween"):
		var old_tween: Tween = zombie.get_meta("hit_flash_tween")
		if old_tween != null and old_tween.is_valid():
			old_tween.kill()
	# the reduce flashing setting turns the hit flash off entirely
	if not SettingsState.reduce_flashing:
		sprite.self_modulate = HIT_FLASH_COLOUR
		var tween := create_tween()
		tween.tween_property(sprite, "self_modulate", Color.WHITE, HIT_FLASH_SECONDS)
		zombie.set_meta("hit_flash_tween", tween)


# the poof comes after the death animation, death_finished fires before the zombie is pooled off screen
func _on_zombie_death_finished(zombie: Zombie) -> void:
	var colour := zombie.enemy_type.silhouette_modulate if zombie.enemy_type != null else Color.WHITE
	spawn_death_burst(zombie.global_position, colour)


func spawn_death_burst(at: Vector2, colour: Color) -> CPUParticles2D:
	var burst: CPUParticles2D = DEATH_BURST_SCENE.instantiate()
	# the scene's fade ramp is white, so this tints the whole burst to the zombie's colour
	burst.color = colour
	burst.global_position = at
	add_child(burst)
	burst.finished.connect(burst.queue_free)
	burst.emitting = true
	return burst


func _on_ammunition_changed(current_ammo: int, _maximum_ammo: int) -> void:
	_last_ammo_gain = current_ammo - _previous_ammo
	_previous_ammo = current_ammo


# the mission adds the ammo before this runs, so _last_ammo_gain is what was really added
func _on_word_completed(word: String, _ammunition_reward: int) -> void:
	var target := _find_target_with_word(word)
	if target == null:
		return
	var colour := AMMO_COLOUR if _last_ammo_gain > 0 else EMPTY_COLOUR
	_spawn_popup(ammo_popup_text(_last_ammo_gain), _above_word(target), colour)
	_last_ammo_gain = 0


# clears the next word, which shows up on the same zombie straight away
static func _above_word(target: Node2D) -> Vector2:
	var half_height: float = target.get_art_size().y * 0.5 if target is Zombie else 48.0
	return target.global_position - Vector2(0, half_height + SettingsState.get_word_font_size() + POPUP_GAP)


# the finished word is still on its zombie while word_completed is being emitted
func _find_target_with_word(word: String) -> Node2D:
	for target_data in _typing_controller.active_targets:
		if target_data["word"] == word and target_data.get("kind", "zombie") == "zombie":
			var target = target_data["target"]
			if is_instance_valid(target) and target is Node2D:
				return target
	return null


func _on_fired_without_ammo() -> void:
	if _out_of_ammo_cooldown > 0.0:
		return
	_out_of_ammo_cooldown = OUT_OF_AMMO_COOLDOWN
	_spawn_popup("TYPE A WORD TO RELOAD", get_global_mouse_position() + Vector2(0, -30), EMPTY_COLOUR)
	if _ammo_panel != null and not SettingsState.reduce_flashing:
		_ammo_panel.modulate = EMPTY_COLOUR
		create_tween().tween_property(_ammo_panel, "modulate", Color.WHITE, 0.5)


func _spawn_popup(text: String, at: Vector2, colour: Color, font_size: int = 26) -> Label:
	var popup: Label = FLOATING_POPUP_SCENE.instantiate()
	popup.text = text
	popup.add_theme_color_override("font_color", colour)
	popup.add_theme_font_size_override("font_size", font_size)
	add_child(popup)
	# centre the text on the point it belongs to
	popup.position = at - Vector2(popup.get_minimum_size().x / 2.0, 0)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "position:y", popup.position.y - POPUP_RISE, POPUP_SECONDS)
	tween.tween_property(popup, "modulate:a", 0.0, POPUP_SECONDS).set_delay(POPUP_SECONDS * 0.4)
	tween.chain().tween_callback(popup.queue_free)
	return popup
