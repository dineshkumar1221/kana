extends Control
## Main Menu controller for KANA – The Four Elemental Powers.
## Supports both startup menu mode and Esc in-game pause overlay mode,
## with Play/Resume, Volume Setting, Control Setting, Exit, and responsive scaling.

signal resume_requested

const LEVEL_1_SCENE_PATH := "res://Scenes/Levels/Level_1.tscn"
const LEVEL_2_SCENE_PATH := "res://Scenes/Levels/Level_2.tscn"
const LEVEL_2_BOSS_ARENA_SCENE_PATH := "res://Scenes/Levels/Level2BossArena.tscn"
const BASE_VIEWPORT_SIZE := Vector2(1147.0, 648.0)

const CONTROL_ACTIONS := [
	{"action": "move_left", "label": "Move Left", "defaults": [KEY_A, KEY_LEFT]},
	{"action": "move_right", "label": "Move Right", "defaults": [KEY_D, KEY_RIGHT]},
	{"action": "jump", "label": "Jump", "defaults": [KEY_SPACE]},
	{"action": "attack", "label": "Attack", "defaults": [KEY_J]},
	{"action": "sprint", "label": "Sprint", "defaults": [KEY_SHIFT]},
	{"action": "power_energy_blast", "label": "Energy Blast", "defaults": [KEY_K]},
	{"action": "power_magic_shield", "label": "Magic Shield", "defaults": [KEY_L]},
	{"action": "power_ultimate_forest", "label": "Ultimate Forest", "defaults": [KEY_U]},
]

@export_file("*.tscn") var level_1_scene_path: String = LEVEL_1_SCENE_PATH
@export_file("*.tscn") var level_2_scene_path: String = LEVEL_2_SCENE_PATH

@onready var background_layer: Control = $BackgroundLayer
@onready var pause_dimmer: ColorRect = $PauseDimmer
@onready var scenery_stage: Node2D = $BackgroundLayer/SceneryStage
@onready var ui_scale_root: Control = $UIScaleRoot
@onready var menu_panel: PanelContainer = $UIScaleRoot/CenterWrapper/MainVBox/MenuPanel
@onready var level_select_section: VBoxContainer = $UIScaleRoot/CenterWrapper/MainVBox/MenuPanel/MenuMargin/MenuVBox/LevelSelectSection
@onready var level_1_button: Button = $UIScaleRoot/CenterWrapper/MainVBox/MenuPanel/MenuMargin/MenuVBox/LevelSelectSection/LevelButtonsHBox/Level1Button
@onready var level_2_button: Button = $UIScaleRoot/CenterWrapper/MainVBox/MenuPanel/MenuMargin/MenuVBox/LevelSelectSection/LevelButtonsHBox/Level2Button
@onready var from_start_button: Button = $UIScaleRoot/CenterWrapper/MainVBox/MenuPanel/MenuMargin/MenuVBox/LevelSelectSection/StartModeButtonsHBox/FromStartButton
@onready var fight_boss_button: Button = $UIScaleRoot/CenterWrapper/MainVBox/MenuPanel/MenuMargin/MenuVBox/LevelSelectSection/StartModeButtonsHBox/FightBossButton
@onready var play_button: Button = $UIScaleRoot/CenterWrapper/MainVBox/MenuPanel/MenuMargin/MenuVBox/PlayButton
@onready var volume_button: Button = $UIScaleRoot/CenterWrapper/MainVBox/MenuPanel/MenuMargin/MenuVBox/VolumeButton
@onready var control_button: Button = $UIScaleRoot/CenterWrapper/MainVBox/MenuPanel/MenuMargin/MenuVBox/ControlButton
@onready var exit_button: Button = $UIScaleRoot/CenterWrapper/MainVBox/MenuPanel/MenuMargin/MenuVBox/ExitButton

@onready var volume_overlay: Control = $UIScaleRoot/VolumeOverlay
@onready var master_volume_slider: HSlider = $UIScaleRoot/VolumeOverlay/CenterContainer/VolumePanel/VolumeMargin/VolumeVBox/VolumeRow/MasterVolumeSlider
@onready var volume_value_label: Label = $UIScaleRoot/VolumeOverlay/CenterContainer/VolumePanel/VolumeMargin/VolumeVBox/VolumeRow/VolumeValueLabel
@onready var volume_back_button: Button = $UIScaleRoot/VolumeOverlay/CenterContainer/VolumePanel/VolumeMargin/VolumeVBox/VolumeBackButton

@onready var control_overlay: Control = $UIScaleRoot/ControlOverlay
@onready var control_hint_label: Label = $UIScaleRoot/ControlOverlay/CenterContainer/ControlPanel/ControlMargin/ControlVBox/HintLabel
@onready var control_rows_vbox: VBoxContainer = $UIScaleRoot/ControlOverlay/CenterContainer/ControlPanel/ControlMargin/ControlVBox/ControlRowsVBox
@onready var reset_controls_button: Button = $UIScaleRoot/ControlOverlay/CenterContainer/ControlPanel/ControlMargin/ControlVBox/ControlButtonsHBox/ResetControlsButton
@onready var control_back_button: Button = $UIScaleRoot/ControlOverlay/CenterContainer/ControlPanel/ControlMargin/ControlVBox/ControlButtonsHBox/ControlBackButton

var _master_bus_index: int = 0
var _is_pause_overlay: bool = false
var _listening_action: String = ""
var _action_buttons: Dictionary = {}
var _selected_level: int = 1
var _start_at_boss: bool = false
var _selected_btn_style: StyleBox = null
var _normal_btn_style: StyleBox = null


func _ready() -> void:
	if _is_stray_instance():
		visible = false
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
		set_menu_buttons_interactive(false)
		queue_free()
		return

	_master_bus_index = AudioServer.get_bus_index("Master")
	if _master_bus_index < 0:
		_master_bus_index = 0

	if level_1_button != null:
		_selected_btn_style = level_1_button.get_theme_stylebox("normal")
	if level_2_button != null:
		_normal_btn_style = level_2_button.get_theme_stylebox("normal")

	_apply_scenery_alpha_shader()
	_sync_volume_ui_from_bus()
	_build_control_rows()
	_refresh_control_labels()

	if level_1_button != null:
		level_1_button.pressed.connect(_on_level_1_pressed)
	if level_2_button != null:
		level_2_button.pressed.connect(_on_level_2_pressed)
	if from_start_button != null:
		from_start_button.pressed.connect(_on_from_start_pressed)
	if fight_boss_button != null:
		fight_boss_button.pressed.connect(_on_fight_boss_pressed)
	play_button.pressed.connect(_on_play_pressed)
	volume_button.pressed.connect(_on_volume_pressed)
	control_button.pressed.connect(_on_control_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

	master_volume_slider.value_changed.connect(_on_master_volume_changed)
	volume_back_button.pressed.connect(_on_volume_back_pressed)

	reset_controls_button.pressed.connect(_on_reset_controls_pressed)
	control_back_button.pressed.connect(_on_control_back_pressed)

	resized.connect(_update_responsive_layout)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_update_responsive_layout)

	_apply_overlay_visual_mode()
	select_starting_level(_selected_level)
	reset_panels()
	set_menu_buttons_interactive(true)
	_update_responsive_layout()
	if not _is_pause_overlay and is_visible_in_tree():
		play_button.grab_focus()


func _is_stray_instance() -> bool:
	if _is_pause_overlay:
		return false
	return get_tree() != null and get_parent() != get_tree().root


func _input(event: InputEvent) -> void:
	if _listening_action.is_empty():
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	get_viewport().set_input_as_handled()
	if key_event.keycode == KEY_ESCAPE:
		_stop_listening()
		return

	_rebind_action(_listening_action, key_event)
	_stop_listening()


func set_pause_overlay_mode(enabled: bool) -> void:
	_is_pause_overlay = enabled
	if is_node_ready():
		_apply_overlay_visual_mode()


func open_as_pause_overlay() -> void:
	_is_pause_overlay = true
	_apply_overlay_visual_mode()
	set_menu_buttons_interactive(true)
	_sync_volume_ui_from_bus()
	_refresh_control_labels()
	reset_panels()
	_update_responsive_layout()
	play_button.grab_focus()


func set_menu_buttons_interactive(enabled: bool) -> void:
	var mode: Control.FocusMode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	for btn in [level_1_button, level_2_button, from_start_button, fight_boss_button, play_button, volume_button, control_button, exit_button, volume_back_button, reset_controls_button, control_back_button]:
		if btn != null:
			btn.disabled = not enabled
			btn.focus_mode = mode
	if not enabled:
		release_menu_focus()


func select_starting_level(level_number: int) -> void:
	_selected_level = 2 if level_number == 2 else 1
	_update_level_selection_ui()


func select_fight_boss_mode(enabled: bool) -> void:
	_start_at_boss = enabled
	_update_level_selection_ui()


func get_selected_level() -> int:
	return _selected_level


func is_fight_boss_selected() -> bool:
	return _start_at_boss


func get_selected_level_path() -> String:
	if _selected_level == 2:
		if _start_at_boss:
			return LEVEL_2_BOSS_ARENA_SCENE_PATH
		return LEVEL_2_SCENE_PATH if level_2_scene_path.is_empty() else level_2_scene_path
	return LEVEL_1_SCENE_PATH if level_1_scene_path.is_empty() else level_1_scene_path


func _update_level_selection_ui() -> void:
	var selected_font := Color(1.0, 0.93, 0.52, 1.0)
	var normal_font := Color(0.98, 0.94, 0.82, 1.0)
	if level_1_button != null:
		var is_l1 := _selected_level == 1
		if _selected_btn_style != null and _normal_btn_style != null:
			level_1_button.add_theme_stylebox_override("normal", _selected_btn_style if is_l1 else _normal_btn_style)
		level_1_button.add_theme_color_override("font_color", selected_font if is_l1 else normal_font)
		level_1_button.text = "▶ LEVEL 1" if is_l1 else "LEVEL 1"
	if level_2_button != null:
		var is_l2 := _selected_level == 2
		if _selected_btn_style != null and _normal_btn_style != null:
			level_2_button.add_theme_stylebox_override("normal", _selected_btn_style if is_l2 else _normal_btn_style)
		level_2_button.add_theme_color_override("font_color", selected_font if is_l2 else normal_font)
		level_2_button.text = "▶ LEVEL 2" if is_l2 else "LEVEL 2"
	if from_start_button != null:
		var is_start := not _start_at_boss
		if _selected_btn_style != null and _normal_btn_style != null:
			from_start_button.add_theme_stylebox_override("normal", _selected_btn_style if is_start else _normal_btn_style)
		from_start_button.add_theme_color_override("font_color", selected_font if is_start else normal_font)
		from_start_button.text = "▶ FROM START" if is_start else "FROM START"
	if fight_boss_button != null:
		var is_boss := _start_at_boss
		if _selected_btn_style != null and _normal_btn_style != null:
			fight_boss_button.add_theme_stylebox_override("normal", _selected_btn_style if is_boss else _normal_btn_style)
		fight_boss_button.add_theme_color_override("font_color", selected_font if is_boss else normal_font)
		fight_boss_button.text = "▶ FIGHT BOSS" if is_boss else "FIGHT BOSS"
	if play_button != null:
		if _is_pause_overlay:
			play_button.text = "PLAY"
		elif _start_at_boss:
			play_button.text = "FIGHT LEVEL %d BOSS" % _selected_level
		else:
			play_button.text = "PLAY LEVEL %d" % _selected_level


func reset_panels() -> void:
	_stop_listening()
	volume_overlay.visible = false
	control_overlay.visible = false
	menu_panel.visible = true


func release_menu_focus() -> void:
	if get_viewport() == null:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and (focused == self or is_ancestor_of(focused)):
		focused.release_focus()


func is_listening_for_key() -> bool:
	return not _listening_action.is_empty()


func handle_escape() -> bool:
	if not _listening_action.is_empty():
		_stop_listening()
		return true
	if volume_overlay.visible:
		_on_volume_back_pressed()
		return true
	if control_overlay.visible:
		_on_control_back_pressed()
		return true
	return false


func _apply_overlay_visual_mode() -> void:
	if background_layer != null:
		background_layer.visible = not _is_pause_overlay
	if pause_dimmer != null:
		pause_dimmer.visible = _is_pause_overlay
	if level_select_section != null:
		level_select_section.visible = not _is_pause_overlay
	_update_level_selection_ui()


func _apply_scenery_alpha_shader() -> void:
	if scenery_stage == null:
		return
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float cmax = max(tex.r, max(tex.g, tex.b));
	float cmin = min(tex.r, min(tex.g, tex.b));
	if ((cmax - cmin) <= 0.035 && (tex.r > 0.95 || abs(tex.r - 0.80) < 0.035)) {
		tex.a = 0.0;
	}
	COLOR = tex;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader

	for group_name in ["Houses", "Trees"]:
		var group_node := scenery_stage.get_node_or_null(group_name)
		if group_node != null:
			_assign_material_recursive(group_node, mat)


func _assign_material_recursive(node: Node, mat: ShaderMaterial) -> void:
	if node is Sprite2D:
		(node as Sprite2D).material = mat
	for child in node.get_children():
		_assign_material_recursive(child, mat)


func _sync_volume_ui_from_bus() -> void:
	var volume_percent: float = 100.0
	if _master_bus_index >= 0 and _master_bus_index < AudioServer.bus_count:
		if AudioServer.is_bus_mute(_master_bus_index):
			volume_percent = 0.0
		else:
			var db: float = AudioServer.get_bus_volume_db(_master_bus_index)
			volume_percent = clampf(db_to_linear(db) * 100.0, 0.0, 100.0)
	master_volume_slider.set_value_no_signal(volume_percent)
	_update_volume_label(volume_percent)


func _update_volume_label(value: float) -> void:
	volume_value_label.text = "%d%%" % int(round(value))


func _build_control_rows() -> void:
	if control_rows_vbox == null:
		return
	for child in control_rows_vbox.get_children():
		child.queue_free()
	_action_buttons.clear()

	for entry in CONTROL_ACTIONS:
		var action_name: String = entry["action"]
		var display_name: String = entry["label"]

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)

		var lbl := Label.new()
		lbl.text = display_name
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.84, 1.0))
		lbl.add_theme_font_size_override("font_size", 18)
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180.0, 38.0)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_size_override("font_size", 17)
		btn.add_theme_color_override("font_color", Color(0.99, 0.92, 0.65, 1.0))
		btn.add_theme_stylebox_override("normal", play_button.get_theme_stylebox("normal"))
		btn.add_theme_stylebox_override("hover", play_button.get_theme_stylebox("hover"))
		btn.add_theme_stylebox_override("pressed", play_button.get_theme_stylebox("pressed"))
		btn.add_theme_stylebox_override("focus", play_button.get_theme_stylebox("focus"))
		btn.pressed.connect(_on_rebind_button_pressed.bind(action_name, display_name))
		row.add_child(btn)

		control_rows_vbox.add_child(row)
		_action_buttons[action_name] = btn


func _refresh_control_labels() -> void:
	for entry in CONTROL_ACTIONS:
		var action_name: String = entry["action"]
		var btn := _action_buttons.get(action_name) as Button
		if btn == null:
			continue
		btn.text = _format_action_keys(action_name)


func _format_action_keys(action_name: String) -> String:
	if not InputMap.has_action(action_name):
		return "Unbound"
	var parts: Array[String] = []
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventKey:
			var kev := ev as InputEventKey
			var code: Key = kev.keycode if kev.keycode != KEY_NONE else kev.physical_keycode
			var text: String = OS.get_keycode_string(code)
			if not text.is_empty() and not (text in parts):
				parts.append(text)
	return " / ".join(parts) if not parts.is_empty() else "Unbound"


func _on_rebind_button_pressed(action_name: String, display_name: String) -> void:
	_listening_action = action_name
	control_hint_label.text = "Press a new key for %s (Esc to cancel)..." % display_name
	_refresh_control_labels()
	var btn := _action_buttons.get(action_name) as Button
	if btn != null:
		btn.text = "Press key..."


func _stop_listening() -> void:
	_listening_action = ""
	if control_hint_label != null:
		control_hint_label.text = "Click a control button to change its key"
	_refresh_control_labels()


func _rebind_action(action_name: String, new_event: InputEventKey) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	InputMap.action_erase_events(action_name)
	var stored := InputEventKey.new()
	stored.keycode = new_event.keycode if new_event.keycode != KEY_NONE else new_event.physical_keycode
	InputMap.action_add_event(action_name, stored)


func _on_reset_controls_pressed() -> void:
	_stop_listening()
	for entry in CONTROL_ACTIONS:
		var action_name: String = entry["action"]
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		InputMap.action_erase_events(action_name)
		for key_code in entry["defaults"]:
			var ev := InputEventKey.new()
			ev.keycode = key_code
			InputMap.action_add_event(action_name, ev)
	_refresh_control_labels()


func _update_responsive_layout() -> void:
	var vp_size: Vector2 = size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = get_viewport_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		vp_size = BASE_VIEWPORT_SIZE

	if scenery_stage != null:
		var bg_scale: float = maxf(vp_size.x / BASE_VIEWPORT_SIZE.x, vp_size.y / BASE_VIEWPORT_SIZE.y)
		scenery_stage.position = Vector2(vp_size.x * 0.5, vp_size.y)
		scenery_stage.scale = Vector2(bg_scale, bg_scale)

	if ui_scale_root != null:
		var ui_scale: float = clampf(minf(vp_size.x / BASE_VIEWPORT_SIZE.x, vp_size.y / BASE_VIEWPORT_SIZE.y), 0.65, 2.0)
		ui_scale_root.position = Vector2.ZERO
		ui_scale_root.scale = Vector2(ui_scale, ui_scale)
		ui_scale_root.size = vp_size / ui_scale


func _on_level_1_pressed() -> void:
	select_starting_level(1)


func _on_level_2_pressed() -> void:
	select_starting_level(2)


func _on_from_start_pressed() -> void:
	select_fight_boss_mode(false)


func _on_fight_boss_pressed() -> void:
	select_fight_boss_mode(true)


func _on_play_pressed() -> void:
	if _is_pause_overlay:
		resume_requested.emit()
		return
	if _is_stray_instance():
		return
	set_menu_buttons_interactive(false)
	var pause_mgr := get_node_or_null("/root/PauseMenuManager")
	if pause_mgr != null and pause_mgr.has_method("clear_player_progress"):
		pause_mgr.clear_player_progress()
	if pause_mgr != null and pause_mgr.has_method("set_pending_boss_start"):
		pause_mgr.set_pending_boss_start(_start_at_boss)
	var target_scene_path: String = get_selected_level_path()
	var err: Error = get_tree().change_scene_to_file(target_scene_path)
	if err != OK:
		push_error("Failed to open selected level scene at %s (error %d)" % [target_scene_path, err])


func _on_volume_pressed() -> void:
	_sync_volume_ui_from_bus()
	menu_panel.visible = false
	control_overlay.visible = false
	volume_overlay.visible = true
	master_volume_slider.grab_focus()


func _on_volume_back_pressed() -> void:
	volume_overlay.visible = false
	menu_panel.visible = true
	volume_button.grab_focus()


func _on_control_pressed() -> void:
	_stop_listening()
	menu_panel.visible = false
	volume_overlay.visible = false
	control_overlay.visible = true
	control_back_button.grab_focus()


func _on_control_back_pressed() -> void:
	_stop_listening()
	control_overlay.visible = false
	menu_panel.visible = true
	control_button.grab_focus()


func _on_master_volume_changed(value: float) -> void:
	var clamped: float = clampf(value, 0.0, 100.0)
	if _master_bus_index >= 0 and _master_bus_index < AudioServer.bus_count:
		if clamped <= 0.0:
			AudioServer.set_bus_mute(_master_bus_index, true)
			AudioServer.set_bus_volume_db(_master_bus_index, -80.0)
		else:
			AudioServer.set_bus_mute(_master_bus_index, false)
			AudioServer.set_bus_volume_db(_master_bus_index, linear_to_db(clamped / 100.0))
	_update_volume_label(clamped)


func _on_exit_pressed() -> void:
	get_tree().paused = false
	get_tree().quit()
