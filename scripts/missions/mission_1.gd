extends Node2D

# the base for every mission: lives, wall, waves, supplies, pause, and winning or losing.
# later missions extend this script, set their number in _init() and build their own waves

const AbilityCatalog := preload("res://scripts/resources/ability_catalog.gd")
const MissionCatalog := preload("res://scripts/resources/mission_catalog.gd")
const SupplyCatalog := preload("res://scripts/resources/supply_catalog.gd")
const MissionRating := preload("res://scripts/missions/mission_rating.gd")
const WordLabelStyle := preload("res://scripts/ui/word_label_style.gd")
const TUTORIAL_CALLOUTS_SCRIPT := preload("res://scripts/missions/tutorial_callouts.gd")
const COMBAT_FEEDBACK_SCRIPT := preload("res://scripts/missions/combat_feedback.gd")
const HUD_WARNINGS_SCRIPT := preload("res://scripts/missions/hud_warnings.gd")
const BOSS_FIGHT_SCRIPT := preload("res://scripts/missions/boss_fight.gd")
const BOSS_HEALTH_BAR_SCENE := preload("res://scenes/ui/boss_health_bar.tscn")
const SUPPLY_CRATE_SCENE := preload("res://scenes/entities/supply_crate.tscn")
const PAUSE_MENU_SCENE := preload("res://scenes/ui/pause_menu.tscn")
const SETTINGS_MENU_SCENE := preload("res://scenes/ui/settings_menu.tscn")
const HOW_TO_PLAY_SCENE := preload("res://scenes/ui/how_to_play.tscn")
const RESULT_SCENE := preload("res://scenes/ui/mission_result.tscn")
const HOME_BASE_PATH := "res://scenes/ui/home_base.tscn"
const ENDLESS_PATH := "res://scenes/missions/endless.tscn"

const WALKER_TYPE: EnemyTypeDef = preload("res://resources/enemies/walker.tres")
const RUNNER_TYPE: EnemyTypeDef = preload("res://resources/enemies/runner.tres")

# shake strengths, trauma from 0 to 1
const WALL_HIT_SHAKE: float = 0.22
const LIFE_LOST_SHAKE: float = 0.7
# zombies stop with their arms on the sandbags rather than standing in them
const WALL_REACH: float = 28.0
# how close a tap has to land to count as aimed at a zombie, for phones only
const TAP_REACH: float = 90.0
# how far past the edge a zombie can stand and already show its word
const WORD_EDGE: float = 14.0
# screen space the panels take at the top
const TOP_SPACE_WIDE: float = 70.0
const TOP_SPACE_TALL: float = 120.0

const SUPPLY_FLIGHT_SECONDS: int = 3
# Emergency Crate: less wall damage for a while plus part of a magazine
const EMERGENCY_WALL_REDUCTION_FACTOR: float = 0.5
const EMERGENCY_WALL_REDUCTION_DURATION: float = 15.0
const EMERGENCY_AMMO_REFILL_FRACTION: float = 0.5

@export var crosshair_texture: Texture2D
@export_range(90.0, 120.0, 1.0) var barrier_radius: float = 105.0

var mission_number: int = 1

@onready var ammo_system: AmmoSystem = $AmmoSystem
@onready var typing_controller: TypingController = $TypingController
@onready var weapon_controller: WeaponController = $World/WeaponController
@onready var mistake_system: MistakeSystem = $MistakeSystem
@onready var projectile_container: Node2D = $World/ProjectileContainer
@onready var wall_target: Marker2D = $World/WallAttackLine
@onready var supply_container: Node2D = $World/SupplyContainer
@onready var base_view: Node2D = $World/BaseView
@onready var word_tags: Node2D = $WordTags
@onready var hud: CombatHud = $CombatHud
@onready var touch_keyboard: TouchKeyboard = $TouchKeyboard
@onready var wave_announcement: WaveAnnouncement = $WaveAnnouncement
@onready var camera: Camera2D = $Camera

var zombie_manager: ZombieManager
var boss_fight: Node
var combat_feedback: Node
var mission_rating: MissionRating
var kill_count: int = 0
# zombies still walking into view, they get their word once the player can see them
var _unseen: Array[Zombie] = []
var wave_reached: int = 1

var pause_menu: PauseMenu = null
var settings_menu: Node = null
var how_to_play_overlay: Node = null
var result_screen: MissionResult = null
var _turn_screen: CanvasLayer = null

# the Fortified Wall and Extra Life upgrades replace these in _ready()
var wall_max_health: float = 100.0
var wall_health: float = 100.0
# the wall comes back at half strength until the last life is gone
var lives_remaining: int = 1
var _starting_lives: int = 1

var active_crate: SupplyCrate = null
var supply_call_pending: bool = false
var supply_slots_used: Array[bool] = [false, false, false]
var wall_damage_reduction_active: bool = false


func _ready() -> void:
	Audio.switch_music("play_music")
	AbilityState.reset_for_mission()
	_apply_upgrades()
	_setup_cursor()
	_setup_hud()
	_setup_typing()
	mission_rating = MissionRating.new()
	mission_rating.setup(typing_controller)
	_start_mission()
	Device.layout_changed.connect(_lay_out)
	_lay_out()


func _apply_upgrades() -> void:
	wall_max_health = ProgressionManager.get_upgrade_value("fortified_wall")
	wall_health = wall_max_health
	lives_remaining = ProgressionManager.get_upgrade_value("extra_life")
	_starting_lives = lives_remaining
	ammo_system.set_maximum_ammunition(ProgressionManager.get_upgrade_value("magazine_capacity"))
	weapon_controller.configure(ammo_system, projectile_container)
	weapon_controller.fire_cooldown = 1.0 / float(ProgressionManager.get_upgrade_value("fire_rate"))
	weapon_controller.bullet_damage = ProgressionManager.get_upgrade_value("bullet_damage")


func _setup_cursor() -> void:
	if crosshair_texture == null:
		return
	Input.set_custom_mouse_cursor(crosshair_texture, Input.CURSOR_ARROW, crosshair_texture.get_size() / 2.0)


func _setup_hud() -> void:
	ammo_system.ammunition_changed.connect(hud.set_ammo)
	hud.set_ammo(ammo_system.current_ammo, ammo_system.maximum_ammo)
	mistake_system.mistakes_changed.connect(hud.set_mistakes)
	hud.set_mistakes(0)
	mistake_system.jam_changed.connect(hud.set_jammed)
	mistake_system.combo_changed.connect(_on_combo_changed)
	hud.set_ability(AbilityState.equipped_ability_id)
	_on_combo_changed(0)
	hud.set_wall(wall_health, wall_max_health)
	hud.set_lives(lives_remaining, _starting_lives)
	for i in SupplyState.SLOT_COUNT:
		hud.set_supply(i, SupplyState.get_slot(i), false)
	hud.pause_pressed.connect(_open_pause_menu)
	hud.supply_pressed.connect(_call_supply)
	$World/WeaponController/GunView.setup(weapon_controller)


func _setup_typing() -> void:
	typing_controller.word_completed.connect(_on_typing_word_completed)
	typing_controller.supply_word_completed.connect(_on_supply_word_completed)
	touch_keyboard.letter_pressed.connect(typing_controller.check_letter)
	touch_keyboard.erase_pressed.connect(typing_controller.clear_prefix)
	AbilityState.charged_changed.connect(_on_charged_changed)
	word_tags.setup(typing_controller)


func _start_mission() -> void:
	var mission := _build_mission_config()
	zombie_manager = ZombieManager.new()
	add_child(zombie_manager)
	zombie_manager.mission_config = mission
	zombie_manager.wall_target = wall_target
	zombie_manager.wall_contact_radius = barrier_radius + WALL_REACH
	zombie_manager.max_active = _most_zombies_at_once()
	zombie_manager.all_waves_cleared.connect(_on_all_waves_cleared)
	zombie_manager.zombie_spawned.connect(_on_zombie_spawned)
	zombie_manager.wave_started.connect(_on_wave_started)
	weapon_controller.set_zombie_manager(zombie_manager)
	hud.set_title(mission.mission_name.to_upper())

	# hooked up before the waves start so the first callout isn't missed
	_add_helper(TUTORIAL_CALLOUTS_SCRIPT).setup(typing_controller, zombie_manager, weapon_controller)
	combat_feedback = _add_helper(COMBAT_FEEDBACK_SCRIPT)
	combat_feedback.setup(typing_controller, zombie_manager, weapon_controller, ammo_system, hud.ammo_panel)
	_add_helper(HUD_WARNINGS_SCRIPT).setup(hud.wall_bar, hud.wall_panel, hud.ability_panel)
	var boss_bar := BOSS_HEALTH_BAR_SCENE.instantiate()
	add_child(boss_bar)
	boss_bar.setup(zombie_manager)
	var panels: Array[Control] = [boss_bar.panel, hud.ammo_panel, hud.ability_panel, hud.wall_panel, wave_announcement.wave_label]
	word_tags.obstacles = panels
	_setup_boss_fight()
	# the arena has to be known before the first zombie picks its spot
	_lay_out()
	zombie_manager.start_mission()


func _add_helper(script: GDScript) -> Node:
	var helper: Node = script.new()
	add_child(helper)
	return helper


# entrance, phases and finale for any boss, idle in missions without one
func _setup_boss_fight() -> void:
	boss_fight = BOSS_FIGHT_SCRIPT.new()
	add_child(boss_fight)
	boss_fight.setup(zombie_manager, camera, wave_announcement)
	boss_fight.finale_started.connect(_clear_the_stage)
	# killing the boss ends the mission once its cinematic is over
	boss_fight.finale_finished.connect(_on_all_waves_cleared)


# nothing covers the boss going down
func _clear_the_stage() -> void:
	word_tags.visible = false
	hud.visible = false
	touch_keyboard.visible = false
	combat_feedback.streaks = false


func _most_zombies_at_once() -> int:
	return 6


# fits the arena into whatever the panels and the touch keyboard leave free
func _lay_out() -> void:
	if not is_inside_tree() or zombie_manager == null:
		return
	var screen := get_viewport_rect().size
	var keyboard := Device.keyboard_height
	var top := TOP_SPACE_TALL if Device.portrait else TOP_SPACE_WIDE
	var home := wall_target.global_position
	var half := screen / 2.0
	if Device.portrait or keyboard > 0.0:
		home.y += (keyboard - top) / 2.0
		half.y = (screen.y - keyboard - top) / 2.0
	camera.set_home(home)
	zombie_manager.arena_half_size = half
	word_tags.top_margin = top
	word_tags.bottom_margin = keyboard + (90.0 if Device.portrait else 8.0)
	_update_turn_screen()


# a phone on its side has no room for the arena and a keyboard, so ask for upright
func _update_turn_screen() -> void:
	var needed := Device.should_turn_upright()
	if needed == (_turn_screen != null):
		return
	if not needed:
		_turn_screen.queue_free()
		_turn_screen = null
		get_tree().paused = pause_menu != null or result_screen != null
		return
	_turn_screen = CanvasLayer.new()
	_turn_screen.layer = 20
	var cover := ColorRect.new()
	cover.color = Color(0.1, 0.08, 0.12)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_turn_screen.add_child(cover)
	var message := UiKit.label("TURN YOUR PHONE UPRIGHT", 64, UiKit.GOLD, true)
	message.set_anchors_preset(Control.PRESET_FULL_RECT)
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cover.add_child(message)
	add_child(_turn_screen)
	get_tree().paused = true


# --- input ---

func _process(_delta: float) -> void:
	_process_hold_to_fire()
	_give_words_to_arrivals()


# hold to fire keeps shooting at the weapon's fire rate
func _process_hold_to_fire() -> void:
	if not SettingsState.hold_to_fire or Device.touch or not Input.is_action_pressed("fire"):
		return
	# empty or jammed shots would spam their sounds
	if result_screen != null or ammo_system.current_ammo <= 0 or weapon_controller.set_jammed:
		return
	weapon_controller.try_fire(get_global_mouse_position())


func _unhandled_input(event: InputEvent) -> void:
	# a finger both aims and fires, so the mouse events made from touches are ignored
	if event is InputEventScreenTouch:
		if event.pressed:
			_tap_to_fire(get_canvas_transform().affine_inverse() * event.position)
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event.is_action_pressed("ui_cancel"):
		_open_pause_menu()
	elif event.is_action_pressed("fire"):
		weapon_controller.try_fire(get_global_mouse_position())
	# the charged ability waits for its own input instead of firing on the next shot
	elif event.is_action_pressed("use_ability"):
		weapon_controller.try_fire_ability(get_global_mouse_position())
	elif event.is_action_pressed("call_supply_1"):
		_call_supply(0)
	elif event.is_action_pressed("call_supply_2"):
		_call_supply(1)
	elif event.is_action_pressed("call_supply_3"):
		_call_supply(2)
	# debug keys only work when running from the editor, never in exported builds
	elif OS.has_feature("editor"):
		_handle_debug_input(event)


func _tap_to_fire(point: Vector2) -> void:
	var target := _steady_finger(point)
	if touch_keyboard.ability_armed:
		if weapon_controller.try_fire_ability(target):
			touch_keyboard.ability_armed = false
		return
	weapon_controller.try_fire(target)


# a fingertip hides what it points at, so a tap right beside a zombie counts as on it
func _steady_finger(point: Vector2) -> Vector2:
	var best := point
	var best_distance := TAP_REACH
	for zombie in zombie_manager.active_zombies:
		var distance := zombie.global_position.distance_to(point)
		if zombie.current_state != Zombie.State.DEAD and distance < best_distance:
			best_distance = distance
			best = zombie.global_position
	return best


# F1 charges the ability, F4 to F7 change ammo, for testing only
func _handle_debug_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_add_ammo"):
		ammo_system.add_ammunition(1)
	elif event.is_action_pressed("debug_use_ammo"):
		ammo_system.consume_ammunition(1)
	elif event.is_action_pressed("debug_increase_ammo_capacity"):
		ammo_system.set_maximum_ammunition(ammo_system.maximum_ammo + 4)
	elif event.is_action_pressed("debug_reset_ammo"):
		ammo_system.reset_ammunition()
	elif event.is_action_pressed("debug_charge_ability"):
		AbilityState.set_charged(true)


# --- typing and zombies ---

func _on_typing_word_completed(_word: String, ammunition_reward: int) -> void:
	ammo_system.add_ammunition(ammunition_reward)
	Audio.play("word_done")


func _on_combo_changed(combo: int) -> void:
	hud.set_combo(combo, mistake_system.COMBO_MAX, _ability_hint())


func _ability_hint() -> String:
	return "READY" if Device.touch else "READY: %s" % SettingsState.get_ability_label().to_upper()


func _on_charged_changed(is_charged: bool) -> void:
	touch_keyboard.ability_ready = is_charged


func _on_zombie_spawned(zombie: Zombie) -> void:
	_queue_word(zombie)
	# pooled zombies come back as the same node, so connect only once
	if not zombie.died.is_connected(_on_zombie_died):
		zombie.died.connect(_on_zombie_died)
	if not zombie.wall_hit.is_connected(_on_wall_hit):
		zombie.wall_hit.connect(_on_wall_hit)
	if not zombie.wall_contact.is_connected(mistake_system.combo_reset):
		zombie.wall_contact.connect(mistake_system.combo_reset)


# word_tags draws every word, so the label on the zombie itself stays invisible
func _queue_word(zombie: Zombie) -> void:
	zombie.word_label.visible = false
	if not zombie in _unseen:
		_unseen.append(zombie)


# killing things nobody has seen yet is no fun, so words wait at the edge of the screen
func _give_words_to_arrivals() -> void:
	var half := zombie_manager.get_half_size()
	for zombie: Zombie in _unseen.duplicate():
		var away := (zombie.global_position - wall_target.global_position).abs()
		if away.x < half.x + WORD_EDGE and away.y < half.y + WORD_EDGE:
			_unseen.erase(zombie)
			_give_word(zombie)


func _give_word(zombie: Zombie) -> void:
	typing_controller.register_target(zombie, zombie.word_label, "zombie", zombie.allowed_buckets)


func _on_zombie_died(zombie: Zombie) -> void:
	kill_count += 1
	_unseen.erase(zombie)
	typing_controller.unregister_target(zombie)


func _on_wave_started(wave_number: int, is_final_wave: bool) -> void:
	wave_reached = wave_number
	hud.set_wave(CombatHud.wave_text(wave_number, zombie_manager._max_display_wave_number))
	if is_final_wave:
		wave_announcement.show_text("FINAL WAVE")
	else:
		wave_announcement.show_wave(wave_number)


func _build_mission_config() -> MissionConfigDef:
	# wave 1: walkers only, slow enough to learn loading, aiming and firing
	var wave_1 := _make_wave(WALKER_TYPE, 3, 3.5, 1.0, 1)
	# wave 2: the first runner comes on its own once the walkers are down
	var wave_2a := _make_wave(WALKER_TYPE, 2, 3.0, 2.5, 2)
	var wave_2b := _make_wave(RUNNER_TYPE, 1, 2.5, 1.5, 2)
	wave_2b.allowed_buckets = [1]
	# wave 3 (final): the same mix, slightly thicker
	var wave_3a := _make_wave(WALKER_TYPE, 3, 3.0, 2.5, 3)
	var wave_3b := _make_wave(RUNNER_TYPE, 2, 2.5, 1.5, 3)
	wave_3b.allowed_buckets = [1]

	var mission := MissionConfigDef.new()
	mission.mission_id = "mission_1"
	mission.mission_name = "Defend the Suburbs"
	mission.waves = [wave_1, wave_2a, wave_2b, wave_3a, wave_3b]
	mission.base_coin_reward = 50
	return mission


func _make_wave(type: EnemyTypeDef, count: int, interval: float, delay: float, display_number: int) -> WaveEntry:
	var wave := WaveEntry.new()
	wave.enemy_type = type
	wave.count = count
	wave.spawn_interval = interval
	wave.start_delay = delay
	wave.display_wave_number = display_number
	return wave


# --- supplies ---

# one crate at a time, and each slot works once per mission
func _call_supply(slot: int) -> void:
	if active_crate != null or supply_call_pending or supply_slots_used[slot]:
		return
	var supply_id := SupplyState.get_slot(slot)
	if supply_id.is_empty():
		return
	supply_slots_used[slot] = true
	supply_call_pending = true
	hud.set_supply(slot, supply_id, true)
	Audio.play("supply_call")
	var supply_name: String = SupplyCatalog.get_supply(supply_id)["display_name"]
	for seconds_left in range(SUPPLY_FLIGHT_SECONDS, 0, -1):
		hud.supply_call_label.text = "%s lands in %d" % [supply_name, seconds_left]
		await get_tree().create_timer(1.0, false).timeout
		if not is_inside_tree():
			return
	hud.supply_call_label.text = ""
	supply_call_pending = false
	_spawn_supply_crate(supply_id)


func _spawn_supply_crate(supply_id: String) -> void:
	var crate := SUPPLY_CRATE_SCENE.instantiate() as SupplyCrate
	crate.supply_type = supply_id
	supply_container.add_child(crate)
	# off to the right of the base, wherever the edge of the screen is
	var out := minf(510.0, zombie_manager.get_half_size().x - 90.0)
	crate.global_position = wall_target.global_position + Vector2(out, 20)
	crate.claimed.connect(_on_crate_claimed)
	crate.expired.connect(_on_crate_expired)
	var word_label: RichTextLabel = crate.get_node("WordLabel")
	word_label.visible = false
	typing_controller.register_target(crate, word_label, "supply")
	active_crate = crate


func _on_supply_word_completed(crate: Node, _word: String) -> void:
	if crate is SupplyCrate:
		crate.claim()


func _on_crate_claimed(crate: SupplyCrate) -> void:
	Audio.play("supply_claim")
	active_crate = null
	_apply_supply_effect(crate.supply_type)


func _on_crate_expired(crate: SupplyCrate) -> void:
	Audio.play("supply_expired")
	active_crate = null
	typing_controller.unregister_target(crate)


func _apply_supply_effect(supply_id: String) -> void:
	match supply_id:
		"ammo_crate":
			ammo_system.add_ammunition(ammo_system.maximum_ammo)
		"medical_crate":
			_set_wall(minf(wall_health + wall_max_health * 0.5, wall_max_health))
		"combat_crate":
			weapon_controller.bullet_damage = int(weapon_controller.bullet_damage * 1.5)
		"emergency_crate":
			ammo_system.add_ammunition(int(ammo_system.maximum_ammo * EMERGENCY_AMMO_REFILL_FRACTION))
			_shield_wall()


func _shield_wall() -> void:
	wall_damage_reduction_active = true
	base_view.set_shield(true)
	await get_tree().create_timer(EMERGENCY_WALL_REDUCTION_DURATION, false).timeout
	if is_inside_tree():
		wall_damage_reduction_active = false
		base_view.set_shield(false)


# --- the wall ---

func _set_wall(value: float) -> void:
	wall_health = value
	hud.set_wall(wall_health, wall_max_health)
	base_view.set_wall(wall_health / wall_max_health)


func _on_wall_hit(damage: float) -> void:
	# the boss is already beaten or the mission is over, nothing can cost the player now
	if result_screen != null or (boss_fight != null and boss_fight.finale_playing):
		return
	var taken := damage * EMERGENCY_WALL_REDUCTION_FACTOR if wall_damage_reduction_active else damage
	_set_wall(maxf(wall_health - taken, 0.0))
	base_view.hit()
	Audio.play("wall_damage")
	if wall_health <= 0.0:
		_spend_life()
	else:
		camera.add_trauma(WALL_HIT_SHAKE)


func _spend_life() -> void:
	Audio.play("life_lost")
	# losing a life rules out a gold medal
	mission_rating.record_life_lost()
	camera.add_trauma(LIFE_LOST_SHAKE)
	lives_remaining -= 1
	hud.set_lives(lives_remaining, _starting_lives)
	if lives_remaining > 0:
		_set_wall(wall_max_health * 0.5)
		wave_announcement.show_text("LIFE LOST")
	else:
		_lose()


# --- winning and losing ---

func _on_all_waves_cleared() -> void:
	if result_screen != null:
		return
	var result := _rate_mission()
	ProgressionManager.add_gold(result["total_gold"])
	ProgressionManager.set_best_medal(mission_number, result["medal"])
	ProgressionManager.unlock_next_mission(mission_number)
	ProgressionManager.save_progression()
	Audio.clear_music()
	Audio.play("success")
	_open_result().show_win(result, _result_stats(), MissionCatalog.has_mission(mission_number + 1))


# medal, bonus gold and accuracy for the result screen
func _rate_mission() -> Dictionary:
	var base_reward: int = zombie_manager.mission_config.base_coin_reward
	var medal := mission_rating.get_medal(wall_health / wall_max_health)
	var medal_bonus := MissionRating.get_medal_bonus(medal)
	var accuracy_bonus := mission_rating.get_perfect_accuracy_bonus(base_reward)
	return {
		"medal": medal,
		"base_gold": base_reward,
		"medal_bonus": medal_bonus,
		"accuracy_bonus": accuracy_bonus,
		"total_gold": base_reward + medal_bonus + accuracy_bonus,
	}


func _lose() -> void:
	zombie_manager.stop_mission()
	Audio.clear_music()
	Audio.play("game_over")
	_open_result().show_loss(_result_stats())


func _result_stats() -> Array:
	return [
		["KILLS", kill_count],
		["ACCURACY", "%d%%" % floori(mission_rating.get_accuracy() * 100)],
		["WPM", mission_rating.get_words_per_minute()],
		["WALL", "%d%%" % ceili(wall_health / wall_max_health * 100.0)],
	]


func _open_result() -> MissionResult:
	result_screen = RESULT_SCENE.instantiate()
	add_child(result_screen)
	result_screen.replay_requested.connect(_replay)
	result_screen.return_home_requested.connect(return_to_home_base)
	result_screen.next_mission_requested.connect(_leave_for.bind(MissionCatalog.get_scene_path(mission_number + 1)))
	result_screen.endless_requested.connect(_leave_for.bind(ENDLESS_PATH))
	get_tree().paused = true
	return result_screen


func _replay() -> void:
	get_tree().paused = false
	Audio.clear_sounds()
	get_tree().reload_current_scene()


func return_to_home_base() -> void:
	_leave_for(HOME_BASE_PATH)


# supplies are bought per mission, so leaving clears whatever was packed
func _leave_for(path: String) -> void:
	get_tree().paused = false
	# stops the wave loop before the scene changes
	zombie_manager.stop_mission()
	SupplyState.clear_loadout()
	get_tree().change_scene_to_file(path)


func _exit_tree() -> void:
	Input.set_custom_mouse_cursor(null)


# --- pause ---

# pause if the player switches away mid wave. skipped inside the editor's Game tab,
# where clicking its toolbar also takes focus away
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and not Engine.is_embedded_in_editor():
		_open_pause_menu()


func _open_pause_menu() -> void:
	if pause_menu != null or result_screen != null or _turn_screen != null:
		return
	Audio.play("pause")
	pause_menu = PAUSE_MENU_SCENE.instantiate()
	add_child(pause_menu)
	pause_menu.resume_requested.connect(_close_pause_menu)
	pause_menu.return_home_requested.connect(return_to_home_base)
	pause_menu.settings_requested.connect(_open_settings)
	pause_menu.how_to_play_requested.connect(_open_how_to_play)
	get_tree().paused = true


func _close_pause_menu() -> void:
	get_tree().paused = false
	Audio.play("resume")
	pause_menu.queue_free()
	pause_menu = null


# both stack on top of the open pause menu
func _open_settings() -> void:
	if settings_menu != null:
		return
	settings_menu = SETTINGS_MENU_SCENE.instantiate()
	add_child(settings_menu)
	settings_menu.closed.connect(_close_settings)


func _close_settings() -> void:
	settings_menu.queue_free()
	settings_menu = null
	_setup_cursor()
	mistake_system.update_combo_HUD()


func _open_how_to_play() -> void:
	if how_to_play_overlay != null:
		return
	how_to_play_overlay = HOW_TO_PLAY_SCENE.instantiate()
	add_child(how_to_play_overlay)
	how_to_play_overlay.closed.connect(_close_how_to_play)


func _close_how_to_play() -> void:
	how_to_play_overlay.queue_free()
	how_to_play_overlay = null
