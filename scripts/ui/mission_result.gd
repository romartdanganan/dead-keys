class_name MissionResult
extends Overlay

# shown when a mission ends, won or lost. the mission fills it in and acts on the signals

signal next_mission_requested
signal return_home_requested
signal replay_requested
signal endless_requested

const MissionRating := preload("res://scripts/missions/mission_rating.gd")
const COIN := preload("res://assets/sprites/coin.png")

var medal_icon: TextureRect
var _gold_label: Label


func _ready() -> void:
	build(560, "")
	medal_icon = UiKit.icon(null, 96)


# stats is a list of [name, value] pairs
func show_win(result: Dictionary, stats: Array, has_next: bool) -> void:
	content.add_child(UiKit.label("MISSION COMPLETE", 46, UiKit.GOLD, true))
	medal_icon.texture = MissionRating.get_medal_texture(result["medal"])
	content.add_child(medal_icon)
	var gold := UiKit.box(false, 8)
	gold.alignment = BoxContainer.ALIGNMENT_CENTER
	gold.add_child(UiKit.label("%s MEDAL" % result["medal"], 30))
	gold.add_child(UiKit.icon(COIN, 40))
	_gold_label = UiKit.label("+0", 34, UiKit.GOLD)
	gold.add_child(_gold_label)
	content.add_child(gold)
	content.add_child(UiKit.label(gold_text(result), 22, UiKit.SOFT, true))
	_add_stats(stats)
	if has_next:
		_add_buttons("NEXT MISSION", next_mission_requested)
	else:
		_add_buttons("TRY ENDLESS MODE", endless_requested)
	pop_in()
	_celebrate(result["total_gold"])


# where the gold came from
static func gold_text(result: Dictionary) -> String:
	var parts: Array[String] = ["Mission %d" % result["base_gold"], "Medal +%d" % result["medal_bonus"]]
	if result["accuracy_bonus"] > 0:
		parts.append("Perfect accuracy +%d" % result["accuracy_bonus"])
	return "   ".join(parts)


func show_loss(stats: Array) -> void:
	content.add_child(UiKit.label("MISSION FAILED", 46, UiKit.RED, true))
	content.add_child(UiKit.label("Zombies too quick? Slow them down in Settings.", 24, UiKit.SOFT, true))
	_add_stats(stats)
	_add_buttons("RETRY", replay_requested, false)
	pop_in()


func _add_stats(stats: Array) -> void:
	var row := UiKit.box(false, 10)
	for stat: Array in stats:
		var card := UiKit.panel("RowPanel")
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var words := UiKit.box(true, -4)
		words.add_child(UiKit.label(str(stat[1]), 38, UiKit.CREAM, true))
		words.add_child(UiKit.label(stat[0], 20, UiKit.SOFT, true))
		card.add_child(words)
		row.add_child(card)
	content.add_child(row)


func _add_buttons(main_text: String, main_signal: Signal, with_replay: bool = true) -> void:
	var main := UiKit.button(main_text, func() -> void: main_signal.emit(), "Go", 34)
	content.add_child(main)
	var row := UiKit.box(false, 10)
	var home := UiKit.button("RETURN TO BASE", func() -> void: return_home_requested.emit())
	home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(home)
	if with_replay:
		var again := UiKit.button("REPLAY", func() -> void: replay_requested.emit(), "Quiet")
		again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(again)
	content.add_child(row)
	focus_later(main)


# the medal lands, then the gold counts up
func _celebrate(gold: int) -> void:
	await get_tree().process_frame
	medal_icon.pivot_offset = medal_icon.size / 2.0
	medal_icon.scale = Vector2.ONE * 2.6
	medal_icon.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_interval(0.25)
	tween.tween_property(medal_icon, "modulate:a", 1.0, 0.12)
	tween.parallel().tween_property(medal_icon, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_method(_show_gold, 0, gold, 0.7)
	tween.tween_callback(func() -> void: Audio.play("purchase"))


func _show_gold(amount: int) -> void:
	_gold_label.text = "+%d" % amount
