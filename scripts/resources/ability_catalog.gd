class_name AbilityCatalog
extends RefCounted

# ability data table (GDD §2.2.3). "implemented" gates whether it can be
# selected this sprint, #24 scope is Spread Shot only, rest are backlog.

const ICONS: Dictionary = {
	"spread_shot": preload("res://assets/art/icons/spread_shot.png"),
	"ricochet": preload("res://assets/art/icons/ricochet.png"),
	"freeze_round": preload("res://assets/art/icons/freeze_round.png"),
	"piercing_shot": preload("res://assets/art/icons/piercing_shot.png"),
	"explosive_round": preload("res://assets/art/icons/explosive_round.png"),
	"heavy_round": preload("res://assets/art/icons/heavy_round.png"),
	"homing_shot": preload("res://assets/art/icons/homing_shot.png"),
	"shockwave_round": preload("res://assets/art/icons/shockwave_round.png"),
}

const ABILITIES: Array[Dictionary] = [
	{
		"id": "spread_shot",
		"display_name": "Spread Shot",
		"description": "Fires three bullets in a cone.",
		"implemented": true,
		"cost": 0,
	},
	{
		"id": "ricochet",
		"display_name": "Ricochet",
		"description": "Bounces from the first zombie to two more.",
		"implemented": true,
		"cost": 200,
	},
	{
		"id": "freeze_round",
		"display_name": "Freeze Round",
		"description": "Freezes a zombie and everything near it for a few seconds.",
		"implemented": true,
		"cost": 200,
	},
	{
		"id": "piercing_shot",
		"display_name": "Piercing Shot",
		"description": "Goes straight through every zombie in its path.",
		"implemented": true,
		"cost": 200,
	},
	# replaces the four locked placeholder slots
	{
		"id": "explosive_round",
		"display_name": "Explosive Round",
		"description": "Explodes and hurts every zombie nearby.",
		"implemented": true,
		"cost": 200,
	},
	{
		"id": "heavy_round",
		"display_name": "Heavy Round",
		"description": "One huge hit for five times the damage.",
		"implemented": true,
		"cost": 200,
	},
	{
		"id": "homing_shot",
		"display_name": "Homing Shot",
		"description": "Chases down the nearest zombie.",
		"implemented": true,
		"cost": 200,
	},
	{
		"id": "shockwave_round",
		"display_name": "Shockwave Round",
		"description": "Knocks a group of zombies away from the wall.",
		"implemented": true,
		"cost": 200,
	},
]


static func get_ability(ability_id: String) -> Dictionary:
	for ability: Dictionary in ABILITIES:
		if ability.id == ability_id:
			return ability
	return {}


static func get_icon(ability_id: String) -> Texture2D:
	return ICONS.get(ability_id)
