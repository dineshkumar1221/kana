extends Node
## Global XP Milestone and Character Power Progression Manager (Autoload).
## Tracks persistent XP, unlocks a new power every exact 100 XP milestone
## (100..1000 and expandable 1100+ tiers), saves/loads progress across scenes
## and sessions, and prevents duplicate XP awards or duplicate milestone unlocks.

signal xp_changed(total_xp: int, amount_gained: int, source_category: String)
signal power_unlocked(power_info: Dictionary)
signal progression_loaded
signal progression_reset

const DEFAULT_SAVE_PATH := "user://kana_progression.json"
const MILESTONE_STEP: int = 100

const CATEGORY_XP_REWARDS := {
	"small": 5,
	"medium": 10,
	"large": 15,
	"mini_boss": 25,
	"level_2_boss": 50,
}

const DEFAULT_ABILITY_INPUTS := {
	"power_energy_blast": KEY_K,
	"power_magic_shield": KEY_L,
	"power_ultimate_forest": KEY_U,
}

const POWER_CONFIGS := [
	{
		"milestone_xp": 100,
		"id": "energy_blast",
		"name": "Energy Blast",
		"action": "power_energy_blast",
		"implemented": true,
		"category": "active",
		"damage": 15,
		"cooldown": 3.0,
		"description": "Fires a green-cyan magical energy blast forward (15 DMG, 3s CD).",
	},
	{
		"milestone_xp": 200,
		"id": "magic_shield",
		"name": "Magic Shield",
		"action": "power_magic_shield",
		"implemented": true,
		"category": "active",
		"duration": 5.0,
		"cooldown": 15.0,
		"damage_reduction": 0.5,
		"description": "Surrounds Kana in a barrier reducing enemy damage by 50% for 5s (15s CD).",
	},
	{
		"milestone_xp": 300,
		"id": "power_sword",
		"name": "Power Sword",
		"action": "attack",
		"implemented": true,
		"category": "passive",
		"damage_multiplier": 1.25,
		"description": "Permanently increases sword damage by 25% with emerald slash trails.",
	},
	{
		"milestone_xp": 400,
		"id": "enhanced_energy_blast",
		"name": "Enhanced Energy Blast",
		"action": "power_energy_blast",
		"implemented": true,
		"category": "upgrade",
		"damage": 25,
		"upgrades_power": "energy_blast",
		"description": "Upgrades Energy Blast damage from 15 to 25 with larger blast & impact FX.",
	},
	{
		"milestone_xp": 500,
		"id": "ultimate_forest_power",
		"name": "Ultimate Forest Power",
		"action": "power_ultimate_forest",
		"implemented": true,
		"category": "active",
		"damage": 35,
		"radius": 230.0,
		"cooldown": 15.0,
		"description": "Telegraphs & unleashes a 35 DMG forest energy shockwave around Kana (15s CD).",
	},
	{
		"milestone_xp": 600,
		"id": "advanced_magic_shield",
		"name": "Advanced Magic Shield",
		"action": "power_magic_shield",
		"implemented": false,
		"category": "future_config",
		"upgrades_power": "magic_shield",
		"description": "Configured Tier 6 shield upgrade for future elemental chapters.",
	},
	{
		"milestone_xp": 700,
		"id": "advanced_sword_power",
		"name": "Advanced Sword Power",
		"action": "attack",
		"implemented": false,
		"category": "future_config",
		"upgrades_power": "power_sword",
		"description": "Configured Tier 7 sword upgrade for future elemental chapters.",
	},
	{
		"milestone_xp": 800,
		"id": "ultimate_energy_blast",
		"name": "Ultimate Energy Blast",
		"action": "power_energy_blast",
		"implemented": false,
		"category": "future_config",
		"upgrades_power": "energy_blast",
		"description": "Configured Tier 8 blast upgrade for future elemental chapters.",
	},
	{
		"milestone_xp": 900,
		"id": "elemental_protection",
		"name": "Elemental Protection",
		"action": "passive",
		"implemented": false,
		"category": "future_config",
		"description": "Configured Tier 9 elemental barrier aura for future elemental chapters.",
	},
	{
		"milestone_xp": 1000,
		"id": "legendary_power",
		"name": "Legendary Power",
		"action": "passive",
		"implemented": false,
		"category": "future_config",
		"description": "Configured Tier 10 legendary resonance for future elemental chapters.",
	},
]

var save_file_path: String = DEFAULT_SAVE_PATH
var total_xp: int = 0
var unlocked_powers: Array[String] = []
var unlocked_milestones: Array[int] = []
var power_upgrade_levels: Dictionary = {}
var _extra_power_configs: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_ability_input_actions()
	load_progression()


func _ensure_ability_input_actions() -> void:
	for action_name in DEFAULT_ABILITY_INPUTS.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		if InputMap.action_get_events(action_name).is_empty():
			var ev := InputEventKey.new()
			ev.keycode = int(DEFAULT_ABILITY_INPUTS[action_name]) as Key
			InputMap.action_add_event(action_name, ev)


func get_xp_for_category(category_name: String) -> int:
	var key: String = category_name.strip_edges().to_lower()
	return int(CATEGORY_XP_REWARDS.get(key, 10))


## Reusable XP reward entrypoint called by every enemy script/scene on defeat.
func award_enemy_xp(enemy: Node, category_override: String = "", custom_xp: int = -1) -> int:
	if enemy == null or not is_instance_valid(enemy):
		return 0
	if enemy.has_meta("_xp_awarded") and bool(enemy.get_meta("_xp_awarded")):
		return 0
	enemy.set_meta("_xp_awarded", true)

	var category: String = category_override
	if category.is_empty():
		var raw_cat = enemy.get("xp_category")
		if raw_cat != null:
			category = str(raw_cat)
	if category.is_empty():
		category = "medium"

	var amount: int = custom_xp if custom_xp > 0 else get_xp_for_category(category)
	if amount <= 0:
		return 0
	var updated_xp: int = add_xp(amount, category)
	_spawn_xp_popup(enemy, amount)
	return updated_xp


func _spawn_xp_popup(enemy: Node, amount: int) -> void:
	if not (enemy is Node2D) or not is_inside_tree():
		return
	var host: Node = get_tree().current_scene
	if host == null:
		return
	var popup := Label.new()
	popup.z_index = 25
	popup.text = "+%d XP" % amount
	popup.add_theme_color_override("font_color", Color(0.45, 1.0, 0.68, 1.0))
	popup.add_theme_color_override("font_outline_color", Color(0.03, 0.08, 0.05, 1.0))
	popup.add_theme_constant_override("outline_size", 3)
	popup.add_theme_font_size_override("font_size", 16)
	popup.global_position = (enemy as Node2D).global_position + Vector2(-24.0, -76.0)
	host.add_child(popup)

	var tw := popup.create_tween()
	tw.set_parallel(true)
	tw.tween_property(popup, "position:y", popup.position.y - 36.0, 0.72).set_ease(Tween.EASE_OUT)
	tw.tween_property(popup, "modulate:a", 0.0, 0.72).set_delay(0.15)
	tw.chain().tween_callback(popup.queue_free)


## Shared helper to apply player ability damage cleanly to normal enemies and bosses.
func apply_ability_damage(target: Node, amount: int, source_x: float) -> bool:
	if target == null or not is_instance_valid(target) or amount <= 0:
		return false
	if target.is_in_group("player"):
		return false
	if not target.is_in_group("enemies") or target.get("is_dead") == true:
		return false
	if not target.has_method("take_damage"):
		return false
	if target.is_in_group("dragon_boss") or target.is_in_group("level_2_boss"):
		target.take_damage(amount, source_x, true)
	else:
		target.take_damage(amount, source_x)
	return true


func add_xp(amount: int, source_category: String = "") -> int:
	if amount <= 0:
		return total_xp

	var previous_xp: int = total_xp
	total_xp += amount

	var newly_unlocked: Array = _unlock_crossed_milestones(previous_xp, total_xp)
	save_progression()

	xp_changed.emit(total_xp, amount, source_category)
	for power_info in newly_unlocked:
		power_unlocked.emit(power_info)

	return total_xp


func _unlock_crossed_milestones(_from_xp: int, to_xp: int) -> Array:
	var unlocked_now: Array = []
	var max_milestone: int = int(to_xp / MILESTONE_STEP) * MILESTONE_STEP
	var milestone: int = MILESTONE_STEP
	while milestone <= max_milestone:
		if not (milestone in unlocked_milestones):
			unlocked_milestones.append(milestone)
			var info: Dictionary = get_power_for_milestone(milestone)
			var power_id: String = str(info.get("id", "tier_%d" % milestone))
			if not (power_id in unlocked_powers):
				unlocked_powers.append(power_id)
			var prev_lvl: int = int(power_upgrade_levels.get(power_id, 0))
			power_upgrade_levels[power_id] = prev_lvl + 1

			var base_power_id: String = str(info.get("upgrades_power", ""))
			if not base_power_id.is_empty():
				var base_lvl: int = int(power_upgrade_levels.get(base_power_id, 1))
				power_upgrade_levels[base_power_id] = base_lvl + 1

			unlocked_now.append(info)
		milestone += MILESTONE_STEP
	return unlocked_now


func register_power_config(config: Dictionary) -> void:
	var milestone: int = int(config.get("milestone_xp", 0))
	if milestone <= 0 or milestone % MILESTONE_STEP != 0:
		push_warning("ProgressionManager: Milestone XP must be a positive multiple of %d (got %d)." % [MILESTONE_STEP, milestone])
		return
	_extra_power_configs[milestone] = config.duplicate(true)


func get_power_for_milestone(milestone_xp: int) -> Dictionary:
	if _extra_power_configs.has(milestone_xp):
		return (_extra_power_configs[milestone_xp] as Dictionary).duplicate(true)
	for entry in POWER_CONFIGS:
		if int(entry.get("milestone_xp", 0)) == milestone_xp:
			return entry.duplicate(true)
	var tier_num: int = maxi(1, int(milestone_xp / MILESTONE_STEP))
	return {
		"milestone_xp": milestone_xp,
		"id": "elemental_power_tier_%d" % tier_num,
		"name": "Elemental Power Tier %d" % tier_num,
		"action": "passive",
		"implemented": false,
		"category": "future_config",
		"description": "Expandable milestone %d XP slot for future levels." % milestone_xp,
	}


func get_all_configured_powers() -> Array:
	var result: Array = []
	for entry in POWER_CONFIGS:
		result.append(entry.duplicate(true))
	var extra_keys := _extra_power_configs.keys()
	extra_keys.sort()
	for k in extra_keys:
		result.append((_extra_power_configs[k] as Dictionary).duplicate(true))
	return result


func is_power_unlocked(power_id: String) -> bool:
	return power_id in unlocked_powers


func is_milestone_unlocked(milestone_xp: int) -> bool:
	return milestone_xp in unlocked_milestones


func get_power_upgrade_level(power_id: String) -> int:
	return int(power_upgrade_levels.get(power_id, 0))


func get_next_milestone_xp() -> int:
	return (int(total_xp / MILESTONE_STEP) + 1) * MILESTONE_STEP


func get_current_bracket_start_xp() -> int:
	return int(total_xp / MILESTONE_STEP) * MILESTONE_STEP


func get_next_power_info() -> Dictionary:
	return get_power_for_milestone(get_next_milestone_xp())


func get_action_key_text(action_name: String) -> String:
	if action_name.is_empty() or action_name == "passive":
		return "PASSIVE"
	if not InputMap.has_action(action_name):
		return "?"
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var kev := ev as InputEventKey
			var code: Key = kev.keycode if kev.keycode != KEY_NONE else kev.physical_keycode
			var text: String = OS.get_keycode_string(code)
			if not text.is_empty():
				return text
	return "?"


func save_progression() -> bool:
	var payload := {
		"version": 1,
		"total_xp": total_xp,
		"unlocked_powers": unlocked_powers.duplicate(),
		"unlocked_milestones": unlocked_milestones.duplicate(),
		"power_upgrade_levels": power_upgrade_levels.duplicate(true),
	}
	var file := FileAccess.open(save_file_path, FileAccess.WRITE)
	if file == null:
		push_warning("ProgressionManager: Failed to open '%s' for saving." % save_file_path)
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	return true


func load_progression() -> bool:
	total_xp = 0
	unlocked_powers.clear()
	unlocked_milestones.clear()
	power_upgrade_levels.clear()

	if not FileAccess.file_exists(save_file_path):
		progression_loaded.emit()
		return false

	var file := FileAccess.open(save_file_path, FileAccess.READ)
	if file == null:
		progression_loaded.emit()
		return false
	var raw_text: String = file.get_as_text()
	file.close()

	var parsed = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		progression_loaded.emit()
		return false

	var data: Dictionary = parsed as Dictionary
	total_xp = maxi(0, int(data.get("total_xp", 0)))

	for p in data.get("unlocked_powers", []):
		var pid: String = str(p)
		if not pid.is_empty() and not (pid in unlocked_powers):
			unlocked_powers.append(pid)

	for m in data.get("unlocked_milestones", []):
		var mval: int = int(m)
		if mval > 0 and not (mval in unlocked_milestones):
			unlocked_milestones.append(mval)

	var saved_levels = data.get("power_upgrade_levels", {})
	if saved_levels is Dictionary:
		for k in (saved_levels as Dictionary).keys():
			power_upgrade_levels[str(k)] = int(saved_levels[k])

	# Ensure any milestone <= total_xp is synchronized silently without re-triggering popups.
	_unlock_crossed_milestones(0, total_xp)
	progression_loaded.emit()
	xp_changed.emit(total_xp, 0, "load")
	return true


func reset_progression(delete_save: bool = true) -> void:
	total_xp = 0
	unlocked_powers.clear()
	unlocked_milestones.clear()
	power_upgrade_levels.clear()
	if delete_save and FileAccess.file_exists(save_file_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file_path))
	else:
		save_progression()
	progression_reset.emit()
	xp_changed.emit(0, 0, "reset")
