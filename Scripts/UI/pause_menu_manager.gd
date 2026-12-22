extends Node
## Global Esc pause-menu manager.
## Lets Esc open and close the Main Menu overlay during gameplay while pausing
## the world cleanly, without interfering with the startup MainMenu scene.

const MAIN_MENU_SCENE_PATH := "res://Scenes/UI/MainMenu.tscn"

var _pause_layer: CanvasLayer = null
var _pause_menu: Control = null
var saved_player_state: Dictionary = {}
var pending_boss_start: bool = false


func set_pending_boss_start(enabled: bool) -> void:
	pending_boss_start = enabled


func consume_pending_boss_start() -> bool:
	var val: bool = pending_boss_start
	pending_boss_start = false
	return val


func save_player_progress(player: Node) -> void:
	if player == null:
		return
	var saved_keys: Array = []
	var raw_keys = player.get("collected_key_ids")
	if raw_keys is Array:
		saved_keys = raw_keys.duplicate()
	saved_player_state = {
		"active": true,
		"health": int(player.get("health")) if player.get("health") != null else 100,
		"max_health": int(player.get("max_health")) if player.get("max_health") != null else 100,
		"coins": int(player.get("coins")) if player.get("coins") != null else 0,
		"key_count": int(player.get("key_count")) if player.get("key_count") != null else 0,
		"collected_key_ids": saved_keys,
		"sprint_energy": float(player.get("sprint_energy")) if player.get("sprint_energy") != null else 100.0,
	}


func restore_player_progress(player: Node) -> bool:
	if player == null or not saved_player_state.get("active", false):
		return false
	var restored_coins: int = int(saved_player_state.get("coins", 0))
	var restored_keys: int = int(saved_player_state.get("key_count", 0))
	var restored_ids: Array[String] = []
	for kid in saved_player_state.get("collected_key_ids", []):
		restored_ids.append(str(kid))
	var max_hp: int = int(player.get("max_health")) if player.get("max_health") != null else 100
	var restored_hp: int = clampi(int(saved_player_state.get("health", max_hp)), 1, max_hp)
	var max_sp: float = float(player.get("max_sprint")) if player.get("max_sprint") != null else 100.0
	var restored_sp: float = clampf(float(saved_player_state.get("sprint_energy", max_sp)), 0.0, max_sp)

	player.set("coins", restored_coins)
	player.set("key_count", restored_keys)
	player.set("collected_key_ids", restored_ids)
	player.set("health", restored_hp)
	var hc = player.get("health_component")
	if hc != null:
		hc.set("max_health", max_hp)
		hc.set("health", restored_hp)
		hc.set("is_dead", false)
	player.set("sprint_energy", restored_sp)
	player.set("_sprint_exhausted", restored_sp <= 0.0)

	if player.has_signal("health_changed"):
		player.emit_signal("health_changed", restored_hp, max_hp)
	if player.has_signal("coins_changed"):
		player.emit_signal("coins_changed", restored_coins)
	if player.has_signal("sprint_changed"):
		player.emit_signal("sprint_changed", restored_sp, max_sp)

	saved_player_state["active"] = false
	return true


func clear_player_progress() -> void:
	saved_player_state.clear()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo or key_event.keycode != KEY_ESCAPE:
		return

	if _pause_menu != null and _pause_menu.has_method("is_listening_for_key") and _pause_menu.is_listening_for_key():
		return

	if is_pause_menu_open():
		if _pause_menu != null and _pause_menu.has_method("handle_escape") and _pause_menu.handle_escape():
			get_viewport().set_input_as_handled()
			return
		close_pause_menu()
		get_viewport().set_input_as_handled()
		return

	if _is_on_startup_main_menu():
		var cur := get_tree().current_scene
		if cur != null and cur.has_method("handle_escape") and cur.handle_escape():
			get_viewport().set_input_as_handled()
		return

	open_pause_menu()
	get_viewport().set_input_as_handled()


func is_pause_menu_open() -> bool:
	return _pause_layer != null and is_instance_valid(_pause_layer) and _pause_layer.visible


func open_pause_menu() -> void:
	if _is_on_startup_main_menu():
		return
	_ensure_pause_menu_created()
	if _pause_layer == null or _pause_menu == null:
		return
	if _pause_menu.has_method("open_as_pause_overlay"):
		_pause_menu.open_as_pause_overlay()
	_pause_layer.visible = true
	get_tree().paused = true


func close_pause_menu() -> void:
	if _pause_menu != null and is_instance_valid(_pause_menu):
		if _pause_menu.has_method("set_menu_buttons_interactive"):
			_pause_menu.set_menu_buttons_interactive(false)
		if _pause_menu.has_method("release_menu_focus"):
			_pause_menu.release_menu_focus()
		if _pause_menu.has_method("reset_panels"):
			_pause_menu.reset_panels()
	if _pause_layer != null and is_instance_valid(_pause_layer):
		_pause_layer.visible = false
	get_tree().paused = false


func _is_on_startup_main_menu() -> bool:
	var cur := get_tree().current_scene
	if cur == null:
		return false
	if cur == _pause_menu:
		return false
	return cur.scene_file_path == MAIN_MENU_SCENE_PATH


func _ensure_pause_menu_created() -> void:
	if _pause_layer != null and is_instance_valid(_pause_layer) and _pause_menu != null and is_instance_valid(_pause_menu):
		return

	_pause_layer = CanvasLayer.new()
	_pause_layer.name = "PauseMenuLayer"
	_pause_layer.layer = 100
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_layer.visible = false
	add_child(_pause_layer)

	var packed := load(MAIN_MENU_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("PauseMenuManager: Could not load %s" % MAIN_MENU_SCENE_PATH)
		return
	_pause_menu = packed.instantiate() as Control
	if _pause_menu == null:
		push_error("PauseMenuManager: Instantiated scene is not a Control")
		return
	_pause_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	if _pause_menu.has_method("set_pause_overlay_mode"):
		_pause_menu.set_pause_overlay_mode(true)
	if _pause_menu.has_signal("resume_requested"):
		_pause_menu.resume_requested.connect(close_pause_menu)
	_pause_layer.add_child(_pause_menu)
