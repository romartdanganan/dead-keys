extends GutTest

# the mission HUD, the wave text and the touch keyboard

const MissionScene := preload("res://scenes/missions/mission_1.tscn")

var _saved_touch: bool


func before_each() -> void:
	_saved_touch = Device.touch


func after_each() -> void:
	Device.touch = _saved_touch
	Device.keyboard_height = 0.0
	Device.layout_changed.emit()


func test_wave_text_shows_current_and_total() -> void:
	assert_eq(CombatHud.wave_text(2, 3), "WAVE 2 / 3")
	assert_eq(CombatHud.wave_text(1, 0), "WAVE 1")


func test_panels_stay_on_screen() -> void:
	var hud := CombatHud.new()
	add_child_autofree(hud)
	hud.set_ammo(4, 8)
	await wait_process_frames(2)
	var screen := Rect2(Vector2.ZERO, hud.wall_panel.get_viewport_rect().size)
	for panel: Control in [hud.wall_panel, hud.ammo_panel, hud.ability_panel]:
		assert_true(screen.encloses(panel.get_global_rect()), str(panel.get_global_rect()))


func test_keyboard_has_every_letter_and_only_shows_on_touch() -> void:
	Device.touch = true
	var board := TouchKeyboard.new()
	add_child_autofree(board)
	assert_true(board.visible)
	assert_gt(Device.keyboard_height, 0.0)
	for letter in "abcdefghijklmnopqrstuvwxyz":
		assert_true(board._keys.has(letter), letter)
		assert_eq(board._key_at(board._keys[letter].get_center()), letter)
	Device.touch = false
	Device.layout_changed.emit()
	assert_false(board.visible)
	assert_eq(Device.keyboard_height, 0.0)


# the arena shrinks to what the keyboard leaves free
func test_mission_fits_above_the_keyboard() -> void:
	Device.touch = true
	var mission = MissionScene.instantiate()
	add_child_autofree(mission)
	var screen: Vector2 = mission.get_viewport_rect().size
	assert_lt(mission.zombie_manager.arena_half_size.y * 2.0, screen.y - Device.keyboard_height)
	mission.zombie_manager.stop_mission()


# the heart of the game: words load the gun, the player does the shooting
func test_finishing_a_word_loads_bullets_but_never_fires() -> void:
	var mission = _mission_with_a_zombie()
	var word: String = mission.typing_controller.active_targets[0]["word"]
	for letter in word.to_lower():
		mission.typing_controller.check_letter(letter)
	await wait_process_frames(5)
	assert_eq(mission.ammo_system.current_ammo, TypingController.get_ammo_reward_for_word(word))
	assert_eq(mission.projectile_container.get_child_count(), 0)
	mission.zombie_manager.stop_mission()


func test_a_tap_beside_a_zombie_counts_as_on_it() -> void:
	var mission = _mission_with_a_zombie()
	var zombie: Zombie = mission.zombie_manager.active_zombies[0]
	assert_eq(mission._steady_finger(zombie.global_position + Vector2(40, 0)), zombie.global_position)
	var far := zombie.global_position + Vector2(300, 0)
	assert_eq(mission._steady_finger(far), far)
	mission.zombie_manager.stop_mission()


# on a phone the button arms the ability and the next tap says where it goes
func test_armed_ability_fires_on_the_next_tap() -> void:
	var mission = _mission_with_a_zombie()
	mission.ammo_system.add_ammunition(3)
	AbilityState.set_charged(true)
	mission.touch_keyboard.ability_armed = true
	mission._tap_to_fire(mission.zombie_manager.active_zombies[0].global_position)
	assert_false(AbilityState.is_charged)
	assert_false(mission.touch_keyboard.ability_armed)
	mission.zombie_manager.stop_mission()


func _mission_with_a_zombie() -> Node:
	var mission = MissionScene.instantiate()
	add_child_autofree(mission)
	mission.zombie_manager.spawn_extra(mission.WALKER_TYPE, mission.wall_target.global_position + Vector2(250, 0))
	mission._give_words_to_arrivals()
	return mission
