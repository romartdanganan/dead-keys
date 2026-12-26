extends Control

@onready var selected_mission_image: TextureRect = (
	$MainMargin/MainLayout/HubContent/MissionDetailsPanel
	/MissionDetailsMargin/MissionDetails/SelectedMissionImage
)

@onready var mission_title_label: Label = (
	$MainMargin/MainLayout/HubContent/MissionDetailsPanel
	/MissionDetailsMargin/MissionDetails/MissionTitleLabel
)

@onready var mission_description_label: Label = (
	$MainMargin/MainLayout/HubContent/MissionDetailsPanel
	/MissionDetailsMargin/MissionDetails/MissionDescriptionLabel
)

@onready var best_medal_label: Label = (
	$MainMargin/MainLayout/HubContent/MissionDetailsPanel
	/MissionDetailsMargin/MissionDetails/BestMedalLabel
)

@onready var best_medal_icon: TextureRect = (
	$MainMargin/MainLayout/HubContent/MissionDetailsPanel
	/MissionDetailsMargin/MissionDetails/BestMedalIcon
)

@onready var mission_1_card: MissionCard = (
	$MainMargin/MainLayout/HubContent/MissionArea
	/MissionTable/MissionGrid/Mission1Card
)

@onready var mission_grid: GridContainer = $MainMargin/MainLayout/HubContent/MissionArea/MissionTable/MissionGrid

@onready var enemy_row: HFlowContainer = (
	$MainMargin/MainLayout/HubContent/MissionDetailsPanel
	/MissionDetailsMargin/MissionDetails/EnemyRow
)

@onready var launch_button: Button = (
	$MainMargin/MainLayout/HubContent/MissionDetailsPanel
	/MissionDetailsMargin/MissionDetails/LaunchMissionButton
)

const SETTINGS_MENU_SCENE := preload("res://scenes/ui/settings_menu.tscn")
var settings_menu: Node = null

const MissionRating := preload("res://scripts/missions/mission_rating.gd")

const MissionCatalog := preload("res://scripts/resources/mission_catalog.gd")
var selected_card: MissionCard


func _ready() -> void:
	Audio.switch_music("main_music")
	_show_mission_details(mission_1_card)
	ProgressionManager.gold_changed.connect(_on_gold_changed)
	_on_gold_changed(ProgressionManager.get_gold())
	
	for card in mission_grid.get_children():
		card.set_medal(MissionRating.get_medal_texture(ProgressionManager.get_best_medal(card.mission_id)))
		card.set_locked(not ProgressionManager.is_mission_unlocked(card.mission_id))
		if card != mission_1_card:
				card.pressed.connect(_show_mission_details.bind(card))

	Device.layout_changed.connect(_lay_out)
	_lay_out()


# an upright phone has no room for three columns, so they stack: rooms, missions, details
func _lay_out() -> void:
	var tall := Device.portrait
	var fill: FullScreenButton = $MainMargin/MainLayout/TopBar/FullScreenButton
	fill.icon_only = tall
	fill.custom_minimum_size.x = 64.0 if tall else 170.0
	var hub: BoxContainer = $MainMargin/MainLayout/HubContent
	hub.vertical = tall
	hub.add_theme_constant_override("separation", 14 if tall else 80)
	var rooms: BoxContainer = $MainMargin/MainLayout/HubContent/LeftColumn/LeftPanel
	rooms.vertical = not tall
	for room: Control in rooms.get_children():
		room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		room.custom_minimum_size.x = 150.0 if tall else 0.0
		for label: Node in room.find_children("*", "Label"):
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if tall else TextServer.AUTOWRAP_OFF
	var logo: Control = $MainMargin/MainLayout/HubContent/LeftColumn/HubLogoContainer
	logo.custom_minimum_size.y = 120.0 if tall else 150.0
	# shorter phones need that space for the launch button
	logo.visible = not tall or get_viewport_rect().size.y > 1180.0
	$MainMargin/MainLayout/HubContent/MissionArea/MissionAreaSpacer.visible = not tall
	selected_mission_image.visible = not tall


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if get_viewport().gui_get_hovered_control() is Button:
			Audio.play("click")

func _on_main_menu_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _on_settings_button_pressed() -> void:
	if settings_menu != null:
		return
	settings_menu = SETTINGS_MENU_SCENE.instantiate()
	add_child(settings_menu)
	settings_menu.closed.connect(_on_settings_menu_closed)


func _on_settings_menu_closed() -> void:
	settings_menu.queue_free()
	settings_menu = null


func _on_mission_1_card_pressed() -> void:
	_show_mission_details(mission_1_card)


func _show_mission_details(card: MissionCard) -> void:
	if selected_card != null:
		selected_card.set_selected(false)
	selected_card = card
	card.set_selected(true)
	_show_enemies(card.mission_id)
	launch_button.disabled = (
	not ProgressionManager.is_mission_unlocked(card.mission_id)
	or not MissionCatalog.has_mission(card.mission_id)
	)
	mission_title_label.text = "%d. %s" % [
		card.mission_id,
		card.mission_name
	]
	mission_description_label.text = card.mission_description
	# best medal comes from the save now instead of the card's placeholder
	var best_medal := ProgressionManager.get_best_medal(card.mission_id)
	best_medal_label.text = best_medal
	best_medal_icon.texture = MissionRating.get_medal_texture(best_medal)
	best_medal_icon.visible = best_medal_icon.texture != null
	# the sprite replaces the medal name, the label only stays for NONE
	best_medal_label.visible = not best_medal_icon.visible

	if card.mission_image != null:
		selected_mission_image.texture = card.mission_image


func _show_enemies(mission_id: int) -> void:
	UiKit.clear(enemy_row)
	for portrait in MissionCatalog.get_enemy_portraits(mission_id):
		enemy_row.add_child(UiKit.icon(portrait, 58))


func _on_launch_mission_button_pressed() -> void:
	var path := MissionCatalog.get_scene_path(selected_card.mission_id)
	if path.is_empty():
		return
	get_tree().change_scene_to_file(path)


func _on_upgrades_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/upgrade_shop.tscn")


func _on_supplies_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/mission_supplies.tscn")


func _on_ability_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/ability_select.tscn")
	
	
func _on_gold_changed(new_gold: int) -> void:
	$MainMargin/MainLayout/TopBar/GoldPanel/GoldMargin/GoldContent/GoldLabel.text = "Gold: %d" % new_gold

#Progression Manger Debug Keys
func _unhandled_input(event: InputEvent) -> void:
	# debug keys only work when running from the editor, never in exported builds
	if not OS.is_debug_build():
		return
	#Add gold
	if event is InputEventKey and event.pressed and event.keycode == KEY_G:
		ProgressionManager.add_gold(50)
	#Check if spending gold
	if event is InputEventKey and event.pressed and event.keycode == KEY_H:
		var success := ProgressionManager.spend_gold(10000)
		print("Spend success: ", success)
	#Manual save check
	if event is InputEventKey and event.pressed and event.keycode == KEY_S:
		ProgressionManager.save_progression()
		print("Saved.")
	#Reset save check
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		ProgressionManager.reset_progression()
		# debug reset also brings back every tutorial callout
		TutorialState.reset()
		print("Progression reset.")
		get_tree().reload_current_scene() 
	# press U to unlock the next mission 
	if event is InputEventKey and event.pressed and event.keycode == KEY_U:
		
		ProgressionManager.unlock_next_mission(ProgressionManager.highest_unlocked)
		ProgressionManager.save_progression()
		get_tree().reload_current_scene()
