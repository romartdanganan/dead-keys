extends GutTest

# MistakeSystem resolves its dependencies via relative "../..." paths, so
# this harness rebuilds the exact sibling structure it expects instead of
# mocking it. No refactor of MistakeSystem itself for testability.
#
# note: any new onready sibling-path dependency added to MistakeSystem must
# be mirrored here in before_each() or it will fail to resolve at test time

var mistake_system: MistakeSystem
var ammo_system: AmmoSystem
var typing_controller: TypingController
var weapon_controller: WeaponController

# restored after each test so the real saved setting isn't left changed
var _saved_mistake_setting: bool = true
var _saved_charged: bool = false


# builds a minimal node tree matching MistakeSystem's expected sibling
# layout (AmmoSystem, TypingController and World/WeaponController), then
# adds it so _ready() actually runs
func before_each() -> void:
	var root := Node.new()

	ammo_system = AmmoSystem.new()
	ammo_system.name = "AmmoSystem"
	ammo_system.starting_capacity = 8
	root.add_child(ammo_system)

	typing_controller = TypingController.new()
	typing_controller.name = "TypingController"
	root.add_child(typing_controller)

	var world := Node.new()
	world.name = "World"
	root.add_child(world)

	weapon_controller = WeaponController.new()
	weapon_controller.name = "WeaponController"
	var muzzle_point := Marker2D.new()
	muzzle_point.name = "MuzzlePoint"
	weapon_controller.add_child(muzzle_point)
	world.add_child(weapon_controller)

	mistake_system = MistakeSystem.new()
	mistake_system.name = "MistakeSystem"
	root.add_child(mistake_system)

	add_child_autofree(root)

	# force known baseline values regardless of whatever UpgradeState
	# currently holds globally (purchased upgrades persist across the
	# whole test run/editor session), individual tests can override further
	mistake_system.mistakes_before_ammo_loss = 1
	mistake_system.jam_cooldown = 2.0
	mistake_system.mistake_count = 0
	mistake_system.mistakes_since_ammo_loss = 0

	# a saved settings.cfg with penalties off would fail every test here,
	# set directly rather than via the setter so nothing gets saved
	_saved_mistake_setting = SettingsState.mistake_system_enabled
	SettingsState.mistake_system_enabled = true
	_saved_charged = AbilityState.is_charged
	AbilityState.is_charged = false


func after_each() -> void:
	SettingsState.mistake_system_enabled = _saved_mistake_setting
	AbilityState.is_charged = _saved_charged


func _type_words(count: int) -> void:
	for i in count:
		typing_controller.word_completed.emit("word", 1)


func test_five_typed_words_charge_the_ability() -> void:
	_type_words(4)
	assert_false(AbilityState.is_charged)
	_type_words(1)
	assert_true(AbilityState.is_charged)


func test_supply_crate_words_count_towards_the_combo() -> void:
	_type_words(4)
	typing_controller.supply_word_completed.emit(autofree(Node.new()), "crate")
	assert_true(AbilityState.is_charged)


# kills alone no longer build the combo
func test_kills_without_typing_do_not_charge_the_ability() -> void:
	for i in 5:
		typing_controller.target_unregistered.emit()
	assert_eq(mistake_system.combo, 0)
	assert_false(AbilityState.is_charged)


func test_a_mistake_resets_the_word_streak() -> void:
	ammo_system.add_ammunition(8)
	_type_words(4)
	typing_controller.typing_mistake.emit()
	_type_words(4)
	assert_false(AbilityState.is_charged)


# a stored charge doesn't stack, the streak waits until the ability is used
func test_streak_pauses_while_the_ability_is_ready() -> void:
	watch_signals(mistake_system)
	_type_words(5)
	_type_words(3)
	assert_eq(mistake_system.combo, 0)
	assert_signal_emitted_with_parameters(mistake_system, "combo_changed", [mistake_system.COMBO_MAX])


func test_using_the_ability_restarts_the_combo_display() -> void:
	_type_words(5)
	watch_signals(mistake_system)
	AbilityState.consume_charge()
	assert_signal_emitted_with_parameters(mistake_system, "combo_changed", [0])


# three typing_mistake signals in a row should flip the weapon jammed,
# but the first two alone should not
func test_three_consecutive_mistakes_trigger_a_jam() -> void:
	ammo_system.add_ammunition(8)

	typing_controller.typing_mistake.emit()
	typing_controller.typing_mistake.emit()
	assert_false(weapon_controller.set_jammed)

	typing_controller.typing_mistake.emit()
	assert_true(weapon_controller.set_jammed)


# a correct_stroke signal between mistakes should break the streak, so
# two more mistakes afterward shouldn't be enough to reach the jam threshold
func test_correct_stroke_resets_the_consecutive_mistake_count() -> void:
	ammo_system.add_ammunition(8)

	typing_controller.typing_mistake.emit()
	typing_controller.typing_mistake.emit()
	typing_controller.correct_stroke.emit()
	typing_controller.typing_mistake.emit()
	typing_controller.typing_mistake.emit()

	assert_false(weapon_controller.set_jammed)


# regression test for the #20 edge case: mistakes made while already
# jammed must not silently queue up a second jam
func test_mistake_during_an_active_jam_does_not_queue_another_jam() -> void:
	ammo_system.add_ammunition(8)

	typing_controller.typing_mistake.emit()
	typing_controller.typing_mistake.emit()
	typing_controller.typing_mistake.emit()
	assert_true(weapon_controller.set_jammed)

	# further mistakes while jammed should not build toward a second jam
	typing_controller.typing_mistake.emit()
	typing_controller.typing_mistake.emit()
	typing_controller.typing_mistake.emit()

	assert_eq(mistake_system.mistake_count, 0)


# at the base Mistake Leniency level (1), every single mistake should
# cost exactly one ammo, matching the original pre-upgrade design
func test_every_mistake_consumes_ammo_at_base_leniency() -> void:
	ammo_system.add_ammunition(8)

	typing_controller.typing_mistake.emit()

	assert_eq(ammo_system.current_ammo, 7)


# with the Mistake Leniency upgrade at level 2, ammo should only be lost
# on the second consecutive mistake, not the first
func test_mistake_leniency_delays_ammo_loss_until_the_threshold() -> void:
	ammo_system.add_ammunition(8)
	mistake_system.mistakes_before_ammo_loss = 2

	typing_controller.typing_mistake.emit()
	assert_eq(ammo_system.current_ammo, 8)

	typing_controller.typing_mistake.emit()
	assert_eq(ammo_system.current_ammo, 7)


# a mistake with zero ammo on hand should just fail quietly, not error
# or wrap around to a negative value
func test_mistake_with_zero_ammo_does_not_go_negative() -> void:
	typing_controller.typing_mistake.emit()
	assert_eq(ammo_system.current_ammo, 0)


# with mistake penalties off in Settings, mistakes cost no ammo and
# never build toward a jam
func test_mistakes_are_ignored_when_penalties_disabled() -> void:
	ammo_system.add_ammunition(8)
	SettingsState.mistake_system_enabled = false

	for i in 3:
		typing_controller.typing_mistake.emit()

	assert_eq(ammo_system.current_ammo, 8)
	assert_false(weapon_controller.set_jammed)
