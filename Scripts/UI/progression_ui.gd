extends CanvasLayer
## Player Progression HUD & Power Unlock Notification overlay.
## Displays live XP counter + smoothly animated 100-XP progress bar + Next Power label
## below Sprint_UI, ability slots with dynamic keybinds & cooldowns at bottom-left,
## and a centered pixel-art Power Unlock banner with chime.

@export var player_path: NodePath

@onready var xp_label: Label = $XPAnchor/PanelContainer/MarginContainer/VBoxContainer/HeaderRow/XPLabel
@onready var tier_label: Label = $XPAnchor/PanelContainer/MarginContainer/VBoxContainer/HeaderRow/TierLabel
@onready var xp_bar: ProgressBar = $XPAnchor/PanelContainer/MarginContainer/VBoxContainer/XPBar
@onready var next_power_label: Label = $XPAnchor/PanelContainer/MarginContainer/VBoxContainer/NextPowerLabel

@onready var blast_slot: PanelContainer = $AbilityAnchor/AbilityHBox/BlastSlot
@onready var blast_title: Label = $AbilityAnchor/AbilityHBox/BlastSlot/Margin/VBox/TitleRow/NameLabel
@onready var blast_key: Label = $AbilityAnchor/AbilityHBox/BlastSlot/Margin/VBox/TitleRow/KeyLabel
@onready var blast_status: Label = $AbilityAnchor/AbilityHBox/BlastSlot/Margin/VBox/StatusLabel

@onready var shield_slot: PanelContainer = $AbilityAnchor/AbilityHBox/ShieldSlot
@onready var shield_title: Label = $AbilityAnchor/AbilityHBox/ShieldSlot/Margin/VBox/TitleRow/NameLabel
@onready var shield_key: Label = $AbilityAnchor/AbilityHBox/ShieldSlot/Margin/VBox/TitleRow/KeyLabel
@onready var shield_status: Label = $AbilityAnchor/AbilityHBox/ShieldSlot/Margin/VBox/StatusLabel

@onready var sword_slot: PanelContainer = $AbilityAnchor/AbilityHBox/SwordSlot
@onready var sword_title: Label = $AbilityAnchor/AbilityHBox/SwordSlot/Margin/VBox/TitleRow/NameLabel
@onready var sword_key: Label = $AbilityAnchor/AbilityHBox/SwordSlot/Margin/VBox/TitleRow/KeyLabel
@onready var sword_status: Label = $AbilityAnchor/AbilityHBox/SwordSlot/Margin/VBox/StatusLabel

@onready var ultimate_slot: PanelContainer = $AbilityAnchor/AbilityHBox/UltimateSlot
@onready var ultimate_title: Label = $AbilityAnchor/AbilityHBox/UltimateSlot/Margin/VBox/TitleRow/NameLabel
@onready var ultimate_key: Label = $AbilityAnchor/AbilityHBox/UltimateSlot/Margin/VBox/TitleRow/KeyLabel
@onready var ultimate_status: Label = $AbilityAnchor/AbilityHBox/UltimateSlot/Margin/VBox/StatusLabel

@onready var unlock_center: Control = $UnlockCenter
@onready var unlock_panel: PanelContainer = $UnlockCenter/UnlockPanel
@onready var unlock_power_name_label: Label = $UnlockCenter/UnlockPanel/Margin/VBox/PowerNameLabel
@onready var unlock_desc_label: Label = $UnlockCenter/UnlockPanel/Margin/VBox/DescLabel

var _bound_player: Node = null
var _xp_tween: Tween = null
var _unlock_tween: Tween = null
var _unlock_queue: Array = []
var _is_showing_unlock: bool = false
var _just_unlocked_flash_timer: float = 0.0
var _just_unlocked_text: String = ""
var _hud_refresh_timer: float = 0.0
var _audio_player: AudioStreamPlayer = null


func _ready() -> void:
	add_to_group("progression_ui")
	process_mode = Node.PROCESS_MODE_ALWAYS
	if unlock_center != null:
		unlock_center.visible = false
	_setup_audio_player()
	_connect_progression_manager()
	call_deferred("_auto_bind_player")
	_refresh_xp_display(false)
	_refresh_ability_slots()


func _exit_tree() -> void:
	var mgr := get_node_or_null("/root/ProgressionManager")
	if mgr != null:
		if mgr.has_signal("xp_changed") and mgr.xp_changed.is_connected(_on_xp_changed):
			mgr.xp_changed.disconnect(_on_xp_changed)
		if mgr.has_signal("power_unlocked") and mgr.power_unlocked.is_connected(_on_power_unlocked):
			mgr.power_unlocked.disconnect(_on_power_unlocked)
		if mgr.has_signal("progression_loaded") and mgr.progression_loaded.is_connected(_on_progression_synced):
			mgr.progression_loaded.disconnect(_on_progression_synced)
		if mgr.has_signal("progression_reset") and mgr.progression_reset.is_connected(_on_progression_synced):
			mgr.progression_reset.disconnect(_on_progression_synced)
	if is_instance_valid(_bound_player) and _bound_player.has_signal("ability_state_changed"):
		if _bound_player.ability_state_changed.is_connected(_on_ability_state_changed):
			_bound_player.ability_state_changed.disconnect(_on_ability_state_changed)


func _setup_audio_player() -> void:
	_audio_player = AudioStreamPlayer.new()
	_audio_player.name = "UnlockSfxPlayer"
	_audio_player.bus = "Master"
	_audio_player.volume_db = -8.0
	add_child(_audio_player)


func _connect_progression_manager() -> void:
	var mgr := get_node_or_null("/root/ProgressionManager")
	if mgr == null:
		return
	if mgr.has_signal("xp_changed") and not mgr.xp_changed.is_connected(_on_xp_changed):
		mgr.xp_changed.connect(_on_xp_changed)
	if mgr.has_signal("power_unlocked") and not mgr.power_unlocked.is_connected(_on_power_unlocked):
		mgr.power_unlocked.connect(_on_power_unlocked)
	if mgr.has_signal("progression_loaded") and not mgr.progression_loaded.is_connected(_on_progression_synced):
		mgr.progression_loaded.connect(_on_progression_synced)
	if mgr.has_signal("progression_reset") and not mgr.progression_reset.is_connected(_on_progression_synced):
		mgr.progression_reset.connect(_on_progression_synced)


func _auto_bind_player() -> void:
	var player: Node = null
	if not player_path.is_empty():
		player = get_node_or_null(player_path)
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if player != null:
		bind_player(player)


func bind_player(player: Node) -> void:
	if _bound_player == player:
		return
	if _bound_player != null and _bound_player.has_signal("ability_state_changed"):
		if _bound_player.ability_state_changed.is_connected(_on_ability_state_changed):
			_bound_player.ability_state_changed.disconnect(_on_ability_state_changed)
	_bound_player = player
	if player != null and player.has_signal("ability_state_changed"):
		player.ability_state_changed.connect(_on_ability_state_changed)
	_refresh_ability_slots()


func _process(delta: float) -> void:
	if _just_unlocked_flash_timer > 0.0:
		_just_unlocked_flash_timer = maxf(0.0, _just_unlocked_flash_timer - delta)
		if _just_unlocked_flash_timer <= 0.0:
			_just_unlocked_text = ""
			_refresh_xp_display(false)

	_hud_refresh_timer -= delta
	if _hud_refresh_timer <= 0.0:
		_hud_refresh_timer = 0.1
		if not is_instance_valid(_bound_player):
			_auto_bind_player()
		_refresh_ability_slots()


func _on_progression_synced() -> void:
	_unlock_queue.clear()
	_is_showing_unlock = false
	if unlock_center != null:
		unlock_center.visible = false
	_just_unlocked_flash_timer = 0.0
	_refresh_xp_display(false)
	_refresh_ability_slots()


func _on_xp_changed(_total_xp: int, gained: int, _cat: String) -> void:
	if gained > 0:
		_just_unlocked_text = "+%d XP" % gained
		_just_unlocked_flash_timer = 1.4
	_refresh_xp_display(true)
	_refresh_ability_slots()


func _on_ability_state_changed() -> void:
	_refresh_ability_slots()


func _on_power_unlocked(power_info: Dictionary) -> void:
	_refresh_xp_display(true)
	_refresh_ability_slots()

	_unlock_queue.append(power_info)
	if not _is_showing_unlock:
		_show_next_unlock_banner()


func _refresh_xp_display(animate_bar: bool) -> void:
	var mgr := get_node_or_null("/root/ProgressionManager")
	if mgr == null:
		return
	var total_xp: int = int(mgr.get("total_xp"))
	var next_milestone: int = mgr.get_next_milestone_xp()
	var bracket_progress: int = total_xp % 100
	var next_info: Dictionary = mgr.get_next_power_info()
	var next_name: String = str(next_info.get("name", "Next Power"))
	var unlocked_count: int = (mgr.get("unlocked_milestones") as Array).size()

	if xp_label != null:
		if _just_unlocked_flash_timer > 0.0 and not _just_unlocked_text.is_empty():
			xp_label.text = "XP: %d / %d (%s)" % [total_xp, next_milestone, _just_unlocked_text]
		else:
			xp_label.text = "XP: %d / %d" % [total_xp, next_milestone]

	if tier_label != null:
		tier_label.text = "POWERS: %d" % unlocked_count

	if next_power_label != null:
		next_power_label.text = "Next Power: %s" % next_name

	if xp_bar != null:
		xp_bar.max_value = 100.0
		var target_val: float = float(bracket_progress)
		if animate_bar:
			if _xp_tween != null and _xp_tween.is_valid():
				_xp_tween.kill()
			_xp_tween = create_tween()
			_xp_tween.tween_property(xp_bar, "value", target_val, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			xp_bar.value = target_val


func _refresh_ability_slots() -> void:
	var mgr := get_node_or_null("/root/ProgressionManager")
	if mgr == null:
		return

	var state: Dictionary = {}
	if is_instance_valid(_bound_player) and _bound_player.has_method("get_ability_hud_state"):
		state = _bound_player.get_ability_hud_state()

	var blast_unlocked: bool = bool(state.get("blast_unlocked", mgr.is_power_unlocked("energy_blast")))
	var blast_enhanced: bool = bool(state.get("blast_enhanced", mgr.is_power_unlocked("enhanced_energy_blast")))
	var blast_cd: float = float(state.get("blast_cd", 0.0))
	if blast_key != null:
		blast_key.text = "[%s]" % mgr.get_action_key_text("power_energy_blast")
	if blast_title != null:
		blast_title.text = "Enhanced Blast" if blast_enhanced else "Energy Blast"
	if blast_status != null:
		if not blast_unlocked:
			blast_status.text = "LOCKED (100 XP)"
		elif blast_cd > 0.05:
			blast_status.text = "CD: %.1fs" % blast_cd
		else:
			blast_status.text = "READY (%d DMG)" % (25 if blast_enhanced else 15)
	_apply_slot_tint(blast_slot, blast_unlocked, blast_cd <= 0.05, false)

	var shield_unlocked: bool = bool(state.get("shield_unlocked", mgr.is_power_unlocked("magic_shield")))
	var shield_active: bool = bool(state.get("shield_active", false))
	var shield_rem: float = float(state.get("shield_remaining", 0.0))
	var shield_cd: float = float(state.get("shield_cd", 0.0))
	if shield_key != null:
		shield_key.text = "[%s]" % mgr.get_action_key_text("power_magic_shield")
	if shield_title != null:
		shield_title.text = "Magic Shield"
	if shield_status != null:
		if not shield_unlocked:
			shield_status.text = "LOCKED (200 XP)"
		elif shield_active:
			shield_status.text = "ACTIVE: %.1fs" % shield_rem
		elif shield_cd > 0.05:
			shield_status.text = "CD: %.1fs" % shield_cd
		else:
			shield_status.text = "READY (-50%)"
	_apply_slot_tint(shield_slot, shield_unlocked, shield_cd <= 0.05, shield_active)

	var sword_unlocked: bool = bool(state.get("sword_unlocked", mgr.is_power_unlocked("power_sword")))
	if sword_key != null:
		sword_key.text = "[%s]" % mgr.get_action_key_text("attack")
	if sword_title != null:
		sword_title.text = "Power Sword"
	if sword_status != null:
		sword_status.text = "ACTIVE (+25%)" if sword_unlocked else "LOCKED (300 XP)"
	_apply_slot_tint(sword_slot, sword_unlocked, true, sword_unlocked)

	var ult_unlocked: bool = bool(state.get("ultimate_unlocked", mgr.is_power_unlocked("ultimate_forest_power")))
	var ult_cd: float = float(state.get("ultimate_cd", 0.0))
	if ultimate_key != null:
		ultimate_key.text = "[%s]" % mgr.get_action_key_text("power_ultimate_forest")
	if ultimate_title != null:
		ultimate_title.text = "Ultimate Forest"
	if ultimate_status != null:
		if not ult_unlocked:
			ultimate_status.text = "LOCKED (500 XP)"
		elif ult_cd > 0.05:
			ultimate_status.text = "CD: %.1fs" % ult_cd
		else:
			ultimate_status.text = "READY (35 DMG)"
	_apply_slot_tint(ultimate_slot, ult_unlocked, ult_cd <= 0.05, false)


func _apply_slot_tint(slot: Control, unlocked: bool, ready: bool, highlighted: bool) -> void:
	if slot == null:
		return
	if not unlocked:
		slot.modulate = Color(0.62, 0.65, 0.72, 0.80)
	elif highlighted:
		slot.modulate = Color(0.90, 1.15, 0.95, 1.0)
	elif ready:
		slot.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		slot.modulate = Color(0.84, 0.88, 0.95, 0.92)


func _show_next_unlock_banner() -> void:
	if _unlock_queue.is_empty():
		_is_showing_unlock = false
		return

	_is_showing_unlock = true
	var info: Dictionary = _unlock_queue.pop_front()
	var mgr := get_node_or_null("/root/ProgressionManager")

	if unlock_power_name_label != null:
		unlock_power_name_label.text = str(info.get("name", "NEW POWER")).to_upper()
	if unlock_desc_label != null:
		var action_name: String = str(info.get("action", "passive"))
		var desc: String = str(info.get("description", "New ability available!"))
		if action_name.begins_with("power_") and mgr != null:
			var key_txt: String = mgr.get_action_key_text(action_name)
			unlock_desc_label.text = "NEW ABILITY AVAILABLE!  [Press %s]\n%s" % [key_txt, desc]
		else:
			unlock_desc_label.text = "NEW ABILITY AVAILABLE!\n%s" % desc

	if unlock_center != null:
		unlock_center.visible = true
	if unlock_panel != null:
		unlock_panel.pivot_offset = unlock_panel.size * 0.5
		unlock_panel.scale = Vector2(0.75, 0.75)
		unlock_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)

	_play_unlock_chime()

	if _unlock_tween != null and _unlock_tween.is_valid():
		_unlock_tween.kill()
	_unlock_tween = create_tween()
	_unlock_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if unlock_panel != null:
		_unlock_tween.set_parallel(true)
		_unlock_tween.tween_property(unlock_panel, "scale", Vector2(1.0, 1.0), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_unlock_tween.tween_property(unlock_panel, "modulate:a", 1.0, 0.22)
		_unlock_tween.chain()
	_unlock_tween.tween_interval(2.2)
	if unlock_panel != null:
		_unlock_tween.tween_property(unlock_panel, "modulate:a", 0.0, 0.35)
	_unlock_tween.tween_callback(_on_unlock_banner_finished)


func _on_unlock_banner_finished() -> void:
	if unlock_center != null:
		unlock_center.visible = false
	_is_showing_unlock = false
	if not _unlock_queue.is_empty():
		_show_next_unlock_banner()


func _play_unlock_chime() -> void:
	if _audio_player == null or not is_inside_tree():
		return
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.65
	_audio_player.stream = gen
	_audio_player.play()
	var pb := _audio_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return

	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.50] # C5, E5, G5, C6
	var samples_per_note: int = int(22050.0 * 0.11)
	var frames_avail: int = pb.get_frames_available()
	var total_needed: int = mini(frames_avail, notes.size() * samples_per_note)
	for idx in range(total_needed):
		var note_idx: int = mini(notes.size() - 1, int(idx / samples_per_note))
		var local_i: int = idx % samples_per_note
		var env: float = clampf(1.0 - (float(local_i) / float(samples_per_note)), 0.0, 1.0)
		var freq: float = notes[note_idx]
		var t: float = float(idx) / 22050.0
		# Soft square/triangle blend for pixel-art fantasy chime
		var s: float = (sin(TAU * freq * t) * 0.65 + (0.25 if fmod(freq * t, 1.0) < 0.5 else -0.25)) * env * 0.35
		pb.push_frame(Vector2(s, s))
