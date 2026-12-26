extends RefCounted

# mission id to scene path, only missions that actually have a scene go here
const MISSION_SCENES: Dictionary = {
	1: "res://scenes/missions/mission_1.tscn",
	2: "res://scenes/missions/mission_2.tscn",
	3: "res://scenes/missions/mission_3.tscn",
}

# who turns up, in the order the player meets them
const ENEMIES: Dictionary = {
	1: ["walker", "runner"],
	2: ["walker", "runner", "medic", "brute"],
	3: ["walker", "runner", "medic", "brute", "commander", "tank"],
}


# the first walking frame of every zombie in a mission
static func get_enemy_portraits(mission_id: int) -> Array[Texture2D]:
	var portraits: Array[Texture2D] = []
	for enemy_id: String in ENEMIES.get(mission_id, []):
		var type: EnemyTypeDef = load("res://resources/enemies/%s.tres" % enemy_id)
		var portrait := AtlasTexture.new()
		portrait.atlas = type.sheet
		portrait.region = Rect2(0, 0, type.sheet.get_height(), type.sheet.get_height())
		portraits.append(portrait)
	return portraits


# empty string when that mission hasn't been built yet
static func get_scene_path(mission_id: int) -> String:
	return MISSION_SCENES.get(mission_id, "")


static func has_mission(mission_id: int) -> bool:
	return MISSION_SCENES.has(mission_id)
