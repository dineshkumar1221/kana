extends Area2D
## Magical world-travel portal spawned after the Ancient Dragon dialogue.
## Animates opening with pixel-art vortex rings and glowing particles, triggers once
## when Kana enters, fades out the screen smoothly, and loads Level 2.

signal portal_opened
signal portal_entered

const DEFAULT_TARGET_SCENE := "res://Scenes/Levels/Level_2.tscn"

@export_file("*.tscn") var target_scene_path: String = DEFAULT_TARGET_SCENE
@export var fade_duration: float = 0.7
@export var is_arrival_only: bool = false

@onready var visual_root: Node2D = $VisualRoot
@onready var arch_sprite: Sprite2D = $VisualRoot/ArchSprite
@onready var vortex_sprite: Sprite2D = $VisualRoot/VortexSprite
@onready var burst_particles: CPUParticles2D = $VisualRoot/BurstParticles
@onready var ambient_particles: CPUParticles2D = $VisualRoot/AmbientParticles
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var _is_open: bool = false
var _triggered: bool = false
var _pulse_time: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = false
	body_entered.connect(_on_body_entered)

	_build_pixel_art_textures()
	play_open_animation()


func _process(delta: float) -> void:
	if not _is_open:
		return
	_pulse_time += delta
	if vortex_sprite != null:
		vortex_sprite.scale = Vector2(
			2.0 + sin(_pulse_time * 4.5) * 0.1,
			2.0 + cos(_pulse_time * 4.5) * 0.08
		)
		vortex_sprite.modulate = Color(0.88 + 0.12 * sin(_pulse_time * 6.0), 1.0, 0.92, 0.94)


func play_open_animation() -> void:
	_is_open = false
	monitoring = false
	visual_root.scale = Vector2(0.05, 0.05)
	visual_root.modulate = Color(1.0, 1.0, 1.0, 0.0)
	ambient_particles.emitting = true
	burst_particles.restart()
	burst_particles.emitting = true

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(visual_root, "scale", Vector2(1.0, 1.0), 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual_root, "modulate:a", 1.0, 0.45).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(_on_open_finished)


func _on_open_finished() -> void:
	_is_open = true
	if is_arrival_only:
		monitoring = false
		portal_opened.emit()
		return
	if not _triggered:
		monitoring = true
		for body in get_overlapping_bodies():
			_on_body_entered(body)
	portal_opened.emit()


func _on_body_entered(body: Node2D) -> void:
	if _triggered or not _is_open or is_arrival_only:
		return
	if body == null or not body.is_in_group("player"):
		return
	if body.get("is_dead") == true:
		return

	_triggered = true
	set_deferred("monitoring", false)
	var pause_mgr := get_node_or_null("/root/PauseMenuManager")
	if pause_mgr != null and pause_mgr.has_method("save_player_progress"):
		pause_mgr.save_player_progress(body)
	if body.has_method("set_dialogue_locked"):
		body.set_dialogue_locked(true)

	portal_entered.emit()
	_fade_and_transition()


func _fade_and_transition() -> void:
	var fade_layer := CanvasLayer.new()
	fade_layer.name = "PortalFadeLayer"
	fade_layer.layer = 90
	var fade_rect := ColorRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	fade_layer.add_child(fade_rect)
	get_tree().root.add_child(fade_layer)

	var tween := fade_layer.create_tween()
	tween.tween_property(fade_rect, "color:a", 1.0, fade_duration).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(_load_target_world.bind(fade_layer))


func _load_target_world(fade_layer: CanvasLayer) -> void:
	if target_scene_path.is_empty():
		target_scene_path = DEFAULT_TARGET_SCENE
	if is_instance_valid(fade_layer):
		fade_layer.queue_free()
	var err: Error = get_tree().change_scene_to_file(target_scene_path)
	if err != OK:
		push_error("MagicalPortal: Failed to load %s (error %d)" % [target_scene_path, err])


func _build_pixel_art_textures() -> void:
	# 48x68 crisp pixel-art ancient stone/gold portal arch
	var arch_w := 48
	var arch_h := 68
	var arch_img := Image.create(arch_w, arch_h, false, Image.FORMAT_RGBA8)
	arch_img.fill(Color(0, 0, 0, 0))

	var stone_dark := Color(0.18, 0.22, 0.27, 1.0)
	var stone_mid := Color(0.32, 0.38, 0.44, 1.0)
	var stone_light := Color(0.48, 0.56, 0.62, 1.0)
	var gold_rune := Color(0.95, 0.80, 0.34, 1.0)
	var emerald_rune := Color(0.28, 0.94, 0.62, 1.0)

	var cx := arch_w * 0.5 - 0.5
	var cy := 34.0
	for y in range(arch_h):
		for x in range(arch_w):
			# Base pedestal
			if y >= 58:
				var pad := 2 if y >= 63 else 5
				if x >= pad and x < arch_w - pad:
					var c := stone_dark if (y == 67 or x == pad or x == arch_w - pad - 1) else (stone_light if y == 58 else stone_mid)
					arch_img.set_pixel(x, y, c)
				continue
			# Vertical pillars + curved arch top
			var dx := absf(float(x) - cx)
			var in_outer := false
			var in_inner := false
			if y >= 24:
				in_outer = dx <= 20.0
				in_inner = dx <= 12.0
			else:
				var r_outer := Vector2(dx / 20.0, (24.0 - float(y)) / 21.0).length()
				var r_inner := Vector2(dx / 12.0, (24.0 - float(y)) / 13.0).length()
				in_outer = r_outer <= 1.0
				in_inner = r_inner <= 1.0

			if in_outer and not in_inner:
				var is_edge := (dx >= 19.0 or dx <= 13.0) or (y == 24)
				var col := stone_dark if is_edge else stone_mid
				if (x + y) % 7 == 0 and not is_edge:
					col = stone_light
				# Magical runes along the pillars & keystone
				if (y % 9 == 4 and absf(dx - 16.0) <= 1.0) or (y <= 8 and dx <= 2.0):
					col = emerald_rune if y % 2 == 0 else gold_rune
				arch_img.set_pixel(x, y, col)

	arch_sprite.texture = ImageTexture.create_from_image(arch_img)

	# 32x48 pixel-art swirling emerald-cyan vortex core
	var vw := 32
	var vh := 48
	var v_img := Image.create(vw, vh, false, Image.FORMAT_RGBA8)
	v_img.fill(Color(0, 0, 0, 0))
	for y in range(vh):
		for x in range(vw):
			var nx := (float(x) - 15.5) / 14.0
			var ny := (float(y) - 23.5) / 22.0
			var d := Vector2(nx, ny).length()
			if d <= 1.0:
				var angle := atan2(ny, nx)
				var swirl := sin(d * 10.0 - angle * 3.0)
				if d < 0.32:
					v_img.set_pixel(x, y, Color(0.85, 1.0, 0.92, 0.98))
				elif d < 0.65:
					v_img.set_pixel(x, y, Color(0.25, 0.95, 0.68, 0.92) if swirl > 0.0 else Color(0.18, 0.78, 0.92, 0.9))
				else:
					v_img.set_pixel(x, y, Color(0.12, 0.62, 0.56, 0.75 * (1.0 - (d - 0.65) / 0.35)))
	vortex_sprite.texture = ImageTexture.create_from_image(v_img)
