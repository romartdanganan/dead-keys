extends Node

# plays every sound by name. all of them are made by tools/make_sounds.py

const SFX: Dictionary = {
	"click": preload("res://assets/audio/sfx/click.wav"),
	"purchase": preload("res://assets/audio/sfx/purchase.wav"),
	"pause": preload("res://assets/audio/sfx/pause.wav"),
	"resume": preload("res://assets/audio/sfx/resume.wav"),
	"count": preload("res://assets/audio/sfx/count.wav"),
	"success": preload("res://assets/audio/sfx/success.wav"),
	"game_over": preload("res://assets/audio/sfx/game_over.wav"),

	"correct_keystroke": preload("res://assets/audio/sfx/key.wav"),
	"wrong_keystroke": preload("res://assets/audio/sfx/key_wrong.wav"),
	"word_done": preload("res://assets/audio/sfx/word_done.wav"),
	"add_ammo": preload("res://assets/audio/sfx/reload.wav"),
	"no_ammo": preload("res://assets/audio/sfx/no_ammo.wav"),
	"jammed": preload("res://assets/audio/sfx/jammed.wav"),
	"unjammed": preload("res://assets/audio/sfx/unjam.wav"),

	"shoot": preload("res://assets/audio/sfx/shoot.wav"),
	"hit_zombie": preload("res://assets/audio/sfx/hit.wav"),
	"kill_zombie": preload("res://assets/audio/sfx/kill.wav"),
	"groan": preload("res://assets/audio/sfx/groan.wav"),
	"roar": preload("res://assets/audio/sfx/roar.wav"),
	"boss_down": preload("res://assets/audio/sfx/boss_down.wav"),
	"wall_damage": preload("res://assets/audio/sfx/wall_hit.wav"),
	"life_lost": preload("res://assets/audio/sfx/life_lost.wav"),

	"ability_unlock": preload("res://assets/audio/sfx/ability_ready.wav"),
	"spread_shot": preload("res://assets/audio/sfx/spread.wav"),
	"ricochet": preload("res://assets/audio/sfx/ricochet.wav"),
	"freeze_round": preload("res://assets/audio/sfx/shoot.wav"),
	"freeze": preload("res://assets/audio/sfx/freeze.wav"),
	"piercing_shot": preload("res://assets/audio/sfx/pierce.wav"),
	"explosive_round": preload("res://assets/audio/sfx/heavy.wav"),
	"explosion": preload("res://assets/audio/sfx/explosion.wav"),
	"heavy_round": preload("res://assets/audio/sfx/heavy.wav"),
	"homing_shot": preload("res://assets/audio/sfx/homing.wav"),
	"shockwave_round": preload("res://assets/audio/sfx/shoot.wav"),
	"shockwave": preload("res://assets/audio/sfx/shockwave.wav"),

	"supply_call": preload("res://assets/audio/sfx/supply_call.wav"),
	"supply_claim": preload("res://assets/audio/sfx/supply_claim.wav"),
	"supply_expired": preload("res://assets/audio/sfx/supply_expired.wav"),

	"play_music": preload("res://assets/audio/music/fight.ogg"),
	"main_music": preload("res://assets/audio/music/menu.ogg"),
}

const MUSIC: Array[String] = ["play_music", "main_music"]
const MUSIC_DB: float = -11.0
# anything not listed plays at -8
const VOLUMES: Dictionary = {
	"correct_keystroke": -11.0,
	"shoot": -13.0,
	"hit_zombie": -13.0,
	"kill_zombie": -9.0,
	"word_done": -15.0,
	"add_ammo": -16.0,
	"groan": -17.0,
	"count": -18.0,
	"click": -9.0,
	"wrong_keystroke": -7.0,
	"success": -5.0,
	"game_over": -5.0,
	"roar": -4.0,
	"boss_down": -3.0,
	"explosion": -5.0,
}
# repeated sounds get a slightly different pitch each time so they never drone
const VARIED: Array[String] = ["shoot", "hit_zombie", "kill_zombie", "groan", "wall_damage"]
const MAX_SAME_SOUND: int = 5

var _active: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer = null


func _ready() -> void:
	# autoloads default to PROCESS_MODE_PAUSABLE, meaning Audio (and any sound
	# player added under it) would go silent the instant get_tree().paused
	# becomes true. Without this, the "pause" sound cuts off immediately since
	# it plays right before the pause flag flips.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()


# Settings menu (#46) needs independent Music/SFX volume control. Only the
# default Master bus exists otherwise, so these are created here rather
# than through a project-level bus layout resource.
func _setup_buses() -> void:
	for bus: String in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")


# Settings menu (#46) volume sliders call these. linear_value is 0 to 1,
# matching an HSlider, converted to the decibels AudioServer expects.
func set_bus_volume(bus_name: String, linear_value: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index == -1:
		return
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(clampf(linear_value, 0.0, 1.0)))


func get_bus_volume(bus_name: String) -> float:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index == -1:
		return 1.0
	return db_to_linear(AudioServer.get_bus_volume_db(bus_index))


func play(audio_name: String, pitch: float = 1.0) -> void:
	var sound: AudioStream = SFX.get(audio_name) as AudioStream
	if sound == null:
		return
	if audio_name in MUSIC:
		_play_music(sound)
		return
	if _count_playing(sound) >= MAX_SAME_SOUND:
		return

	var player := AudioStreamPlayer.new()
	player.stream = sound
	player.volume_db = VOLUMES.get(audio_name, -8.0)
	player.pitch_scale = pitch * (randf_range(0.92, 1.08) if audio_name in VARIED else 1.0)
	player.bus = "SFX"
	add_child(player)
	_active.append(player)
	player.finished.connect(_on_player_finished.bind(player))
	player.play()


func _play_music(sound: AudioStream) -> void:
	if _music_player and is_instance_valid(_music_player):
		return
	# set here because the per-file loop checkbox lives in the import settings
	if sound is AudioStreamOggVorbis:
		sound.loop = true
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = sound
	_music_player.volume_db = MUSIC_DB
	_music_player.bus = "Music"
	add_child(_music_player)
	_music_player.play()


func _count_playing(sound: AudioStream) -> int:
	var count := 0
	for player in _active:
		if is_instance_valid(player) and player.stream == sound:
			count += 1
	return count


func _on_player_finished(player: AudioStreamPlayer) -> void:
	_active.erase(player)
	player.queue_free()


func clear_sounds() -> void:
	for player in _active:
		if is_instance_valid(player):
			player.stop()
			player.queue_free()
	_active.clear()


func clear_music() -> void:
	if _music_player and is_instance_valid(_music_player):
		_music_player.stop()
		_music_player.queue_free()
		_music_player = null


# returns true if the named track is the one currently playing
func is_playing(audio_name: String) -> bool:
	if not (_music_player and is_instance_valid(_music_player)):
		return false
	var stream := SFX.get(audio_name) as AudioStream
	return stream != null and _music_player.stream == stream


# menus want the calm track and missions the fast one, whatever was playing before
func switch_music(audio_name: String) -> void:
	if is_playing(audio_name):
		return
	clear_music()
	play(audio_name)
