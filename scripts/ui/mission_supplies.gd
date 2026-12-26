extends Control

const SupplySlotRow := preload("res://scripts/ui/supply_slot_row.gd")
const SupplyCardRow := preload("res://scripts/ui/supply_card_row.gd")

@onready var gold_label: Label = $MainMargin/MainLayout/TopBar/GoldPanel/GoldMargin/GoldContent/GoldLabel
@onready var slots_container: BoxContainer = $MainMargin/MainLayout/HubContent/SlotsPanel/SlotsMargin/SlotsContent/SlotsList
@onready var cards_container: GridContainer = $MainMargin/MainLayout/HubContent/CardsArea/CardsContainer

var slot_rows: Array[SupplySlotRow] = []
var card_rows: Array[SupplyCardRow] = []

# which slot a BUY press will purchase into
var selected_slot: int = -1


func _ready() -> void:
	ProgressionManager.gold_changed.connect(_on_gold_changed)
	_on_gold_changed(ProgressionManager.get_gold())

	for child in slots_container.get_children():
		if child is SupplySlotRow:
			slot_rows.append(child)
			child.slot_pressed.connect(_on_slot_pressed)

	for child in cards_container.get_children():
		if child is SupplyCardRow:
			card_rows.append(child)
			child.buy_pressed.connect(_on_buy_pressed)

	selected_slot = SupplyState.first_empty_slot()
	if selected_slot == -1:
		selected_slot = 0

	_refresh_slots()
	_refresh_cards()

	Device.layout_changed.connect(_lay_out)
	_lay_out()


# on an upright phone the three slots sit in a row above the crates
func _lay_out() -> void:
	var tall := Device.portrait
	$MainMargin/MainLayout/HubContent.vertical = tall
	slots_container.vertical = not tall
	for row in slot_rows:
		row.custom_minimum_size.x = 170.0 if tall else 210.0
	if Device.touch:
		$MainMargin/MainLayout/FooterLabel.text = "Tap a crate button during a mission to call it"


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if get_viewport().gui_get_hovered_control() is Button:
			Audio.play("click")

func _on_gold_changed(new_gold: int) -> void:
	$MainMargin/MainLayout/TopBar/GoldPanel/GoldMargin/GoldContent/GoldLabel.text = "GOLD: %d" % new_gold


func _on_slot_pressed(slot_index: int) -> void:
	# clicking an occupied slot sells it back for a refund, this is the only
	# way to change what's equipped, prevents a BUY from silently overwriting
	# it and losing both the gold and the previous supply
	if not SupplyState.get_slot(slot_index).is_empty():
		SupplyState.sell_slot(slot_index)

	selected_slot = slot_index
	_refresh_slots()
	_refresh_cards()


func _on_buy_pressed(supply_id: String) -> void:
	var target_slot := selected_slot
	if target_slot == -1:
		target_slot = SupplyState.first_empty_slot()
		if target_slot == -1:
			return

	if SupplyState.purchase_into_slot(target_slot, supply_id):
		# jump to the next empty slot so repeat buys don't overwrite
		var next_empty := SupplyState.first_empty_slot()
		selected_slot = next_empty if next_empty != -1 else target_slot

	_refresh_slots()
	_refresh_cards()


func _refresh_slots() -> void:
	for row in slot_rows:
		row.refresh(row.slot_index == selected_slot)


func _refresh_cards() -> void:
	var occupied := selected_slot != -1 and not SupplyState.get_slot(selected_slot).is_empty()
	for row in card_rows:
		row.refresh(occupied)


func _on_back_button_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/home_base.tscn")
