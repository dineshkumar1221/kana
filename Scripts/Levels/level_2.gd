extends Node2D
## Level 2 controller: built using Level 1 ground and tree tilesets.
## Extended Forest World with interconnected Underground Caverns, Upper Mountain/Sky Paths,
## Obstacles, Key Trials -> Grand Sacred Forest Sword Altar.

@export var camera_limit_left: int = 0
@export var camera_limit_right: int = 56286
@export var camera_limit_top: int = -2000
@export var camera_limit_bottom: int = 1680

@onready var ground_tilemap: TileMap = $GroundTileMap
@onready var sword_sprite: Sprite2D = $ForestSwordShrine/SwordSprite
@onready var sword_glow_sprite: Sprite2D = $ForestSwordShrine/GlowSprite
@onready var pedestal_sprite: Sprite2D = $ForestSwordShrine/PedestalSprite
@onready var shrine_area: Area2D = $ForestSwordShrine/SwordDestinationArea
@onready var shrine_prompt_label: Label = $ForestSwordShrine/PromptLabel
@onready var objective_label: Label = $Level2BannerUI/TopMargin/PanelContainer/MarginContainer/TitleLabel
@onready var fade_in_rect: ColorRect = $Level2BannerUI/FadeInRect
@onready var kana: CharacterBody2D = $Kana
@onready var level2_boss: Node = get_node_or_null("Enemies/level 2 boss")
@onready var sword_room_door: Node = get_node_or_null("Obstacles/SwordRoomDoor")
@onready var sword_door_lock_trigger: Area2D = get_node_or_null("Obstacles/SwordDoorLockTrigger") as Area2D

const BOSS_ARENA_SPAWN := Vector2(51861.0, 680.0)

var _bob_time: float = 0.0
var _sword_base_y: float = -88.0
var _sword_collected: bool = false
var _player_near_shrine: bool = false
var _boss_defeated: bool = false


func _ready() -> void:
	_build_forest_sword_textures()
	var started_at_boss: bool = false
	var pause_mgr := get_node_or_null("/root/PauseMenuManager")
	if pause_mgr != null and pause_mgr.has_method("consume_pending_boss_start") and pause_mgr.consume_pending_boss_start():
		started_at_boss = true
		if kana != null:
			kana.global_position = BOSS_ARENA_SPAWN
	call_deferred("_configure_camera")

	if objective_label != null:
		objective_label.text = "OBJECTIVE: Defeat the Forest Guardian (LEVEL 2 BOSS)" if started_at_boss else "OBJECTIVE: Find the Forest Sword"
	if shrine_prompt_label != null:
		shrine_prompt_label.text = "Ancient Stone Altar — Press Attack (J) to claim the Forest Sword"
		shrine_prompt_label.visible = false
	if shrine_area != null:
		shrine_area.body_entered.connect(_on_shrine_area_body_entered)
		shrine_area.body_exited.connect(_on_shrine_area_body_exited)
	if sword_door_lock_trigger != null:
		sword_door_lock_trigger.body_entered.connect(_on_sword_door_lock_entered)
		sword_door_lock_trigger.body_exited.connect(_on_sword_door_lock_exited)
	if level2_boss != null and level2_boss.has_signal("boss_defeated"):
		level2_boss.boss_defeated.connect(_on_level2_boss_defeated)

	_play_arrival_fade_in()


func _process(delta: float) -> void:
	_bob_time += delta
	if sword_sprite != null and not _sword_collected:
		sword_sprite.position.y = _sword_base_y + sin(_bob_time * 2.8) * 5.5
	if sword_glow_sprite != null and not _sword_collected:
		sword_glow_sprite.position.y = _sword_base_y + sin(_bob_time * 2.8) * 5.5
		var pulse: float = 1.0 + sin(_bob_time * 3.8) * 0.14
		sword_glow_sprite.scale = Vector2(2.2 * pulse, 2.2 * pulse)
		sword_glow_sprite.modulate = Color(0.55, 1.0, 0.86, 0.62 + 0.22 * sin(_bob_time * 3.8))
	if _player_near_shrine and not _sword_collected and Input.is_action_just_pressed("attack"):
		_claim_forest_sword()


func _claim_forest_sword() -> void:
	_sword_collected = true
	if objective_label != null:
		objective_label.text = "FOREST SWORD CLAIMED — LEVEL 2 COMPLETE!"
	if shrine_prompt_label != null:
		shrine_prompt_label.text = "Forest Sword Awakened! Press Esc for Menu."
		shrine_prompt_label.visible = true
	if sword_sprite != null:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sword_sprite, "position:y", _sword_base_y - 38.0, 0.45).set_ease(Tween.EASE_OUT)
		tw.tween_property(sword_sprite, "modulate:a", 0.0, 0.45)
	if sword_glow_sprite != null:
		var tw2 := create_tween()
		tw2.tween_property(sword_glow_sprite, "scale", Vector2(3.6, 3.6), 0.35)
		tw2.tween_property(sword_glow_sprite, "modulate:a", 0.0, 0.35)


func get_floor_respawn_position(death_pos: Vector2) -> Vector2:
	if death_pos.y > 900.0:
		# Underground checkpoints by cavern zone
		if death_pos.x < 6800.0:
			return Vector2(3600.0, 1250.0)
		if death_pos.x < 12600.0:
			return Vector2(8900.0, 1365.0)
		if death_pos.x < 22000.0:
			return Vector2(15400.0, 1365.0)
		if death_pos.x < 28200.0:
			return Vector2(24360.0, 1365.0)
		if death_pos.x < 35000.0:
			return Vector2(29600.0, 1365.0)
		if death_pos.x < 43500.0:
			return Vector2(35577.0, 1365.0)
		return Vector2(44663.0, 1365.0)
	if death_pos.y < -50.0:
		# Upper mountain & cloud-top checkpoints
		if death_pos.x < 7500.0:
			return Vector2(2890.0, 224.0)
		if death_pos.x < 14000.0:
			return Vector2(10500.0, -118.0)
		if death_pos.x < 22000.0:
			return Vector2(17460.0, -118.0)
		if death_pos.x < 28200.0:
			return Vector2(24850.0, -118.0)
		if death_pos.x < 34400.0:
			return Vector2(29900.0, -346.0)
		if death_pos.x < 40500.0:
			return Vector2(36226.0, -3.0)
		if death_pos.x < 42800.0:
			return Vector2(40769.0, -118.0)
		return Vector2(43011.0, -232.0)
	# Surface checkpoints
	if death_pos.x < 6300.0:
		return Vector2(315.0, 568.0)
	if death_pos.x < 12200.0:
		return Vector2(7960.0, 568.0)
	if death_pos.x < 19500.0:
		return Vector2(14220.0, 568.0)
	if death_pos.x < 22200.0:
		return Vector2(20120.0, 568.0)
	if death_pos.x < 28200.0:
		return Vector2(22600.0, 568.0)
	if death_pos.x < 34220.0:
		return Vector2(31950.0, 568.0)
	if death_pos.x < 40500.0:
		return Vector2(34279.0, 568.0)
	if death_pos.x < 46700.0:
		return Vector2(43129.0, 568.0)
	if death_pos.x < 49800.0:
		return Vector2(47023.0, 568.0)
	return Vector2(49973.0, 568.0)


func _on_sword_door_lock_entered(body: Node2D) -> void:
	if body != null and body.is_in_group("player") and not _boss_defeated:
		if objective_label != null and not _sword_collected:
			objective_label.text = "Defeat the Forest Guardian to unlock the door."


func _on_sword_door_lock_exited(body: Node2D) -> void:
	if body != null and body.is_in_group("player") and not _boss_defeated:
		if objective_label != null and not _sword_collected:
			objective_label.text = "OBJECTIVE: Find the Forest Sword"


func _on_level2_boss_defeated() -> void:
	_boss_defeated = true
	if sword_room_door != null and sword_room_door.has_method("open"):
		sword_room_door.open()
	if objective_label != null and not _sword_collected:
		objective_label.text = "The Forest Sword room is now open!"


func _configure_camera() -> void:
	var player := kana if kana != null else get_tree().get_first_node_in_group("player") as CharacterBody2D
	if player == null:
		return
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	cam.limit_left = camera_limit_left
	cam.limit_right = camera_limit_right
	cam.limit_top = camera_limit_top
	cam.limit_bottom = camera_limit_bottom
	cam.limit_smoothed = true
	cam.zoom = Vector2(1.0, 1.0)
	cam.make_current()
	cam.reset_smoothing()


func _play_arrival_fade_in() -> void:
	if fade_in_rect == null:
		return
	fade_in_rect.visible = true
	fade_in_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	var tween := create_tween()
	tween.tween_property(fade_in_rect, "color:a", 0.0, 0.65).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: fade_in_rect.visible = false)


func _on_shrine_area_body_entered(body: Node2D) -> void:
	if body != null and body.is_in_group("player"):
		_player_near_shrine = true
		if shrine_prompt_label != null:
			shrine_prompt_label.visible = true


func _on_shrine_area_body_exited(body: Node2D) -> void:
	if body != null and body.is_in_group("player"):
		_player_near_shrine = false
		if shrine_prompt_label != null and not _sword_collected:
			shrine_prompt_label.visible = false


func _build_forest_sword_textures() -> void:
	if pedestal_sprite != null:
		var pw := 52
		var ph := 30
		var p_img := Image.create(pw, ph, false, Image.FORMAT_RGBA8)
		p_img.fill(Color(0, 0, 0, 0))
		var stone_dark := Color(0.18, 0.22, 0.23, 1.0)
		var stone_mid := Color(0.36, 0.42, 0.41, 1.0)
		var stone_light := Color(0.54, 0.62, 0.59, 1.0)
		var moss := Color(0.22, 0.72, 0.34, 1.0)
		var moss_bright := Color(0.45, 0.94, 0.48, 1.0)
		var rune_cyan := Color(0.26, 0.96, 0.88, 1.0)
		for y in range(ph):
			var margin := 0 if y >= 22 else (4 if y >= 10 else 8)
			for x in range(margin, pw - margin):
				var is_border := (y == 0 or y == ph - 1 or x == margin or x == pw - margin - 1)
				var col := stone_dark if is_border else stone_mid
				if y == 1 or y == 11 or ((x + y) % 9 == 0 and not is_border):
					col = stone_light
				if y <= 5 and (x + y) % 3 != 0:
					col = moss_bright if y <= 2 else moss
				if y >= 14 and y <= 18 and absf(float(x) - 25.5) <= 2.5:
					col = rune_cyan
				p_img.set_pixel(x, y, col)
		pedestal_sprite.texture = ImageTexture.create_from_image(p_img)

	if sword_glow_sprite != null:
		var gw := 40
		var gh := 56
		var g_img := Image.create(gw, gh, false, Image.FORMAT_RGBA8)
		g_img.fill(Color(0, 0, 0, 0))
		for y in range(gh):
			for x in range(gw):
				var nx := (float(x) - 19.5) / 18.0
				var ny := (float(y) - 27.5) / 26.0
				var d := Vector2(nx, ny).length()
				if d <= 1.0:
					var alpha: float = pow(1.0 - d, 1.6) * 0.72
					var col := Color(0.32, 0.98, 0.78, alpha) if d < 0.55 else Color(0.24, 0.88, 0.46, alpha)
					g_img.set_pixel(x, y, col)
		sword_glow_sprite.texture = ImageTexture.create_from_image(g_img)

	if sword_sprite != null:
		var sw := 26
		var sh := 50
		var s_img := Image.create(sw, sh, false, Image.FORMAT_RGBA8)
		s_img.fill(Color(0, 0, 0, 0))
		var outline := Color(0.06, 0.14, 0.12, 1.0)
		var blade_dark := Color(0.14, 0.68, 0.42, 1.0)
		var blade_bright := Color(0.38, 0.98, 0.66, 1.0)
		var blade_cyan := Color(0.55, 1.0, 0.92, 1.0)
		var blade_core := Color(0.9, 1.0, 0.95, 1.0)
		var gold := Color(0.96, 0.80, 0.28, 1.0)
		var gold_dark := Color(0.65, 0.44, 0.12, 1.0)
		var grip := Color(0.38, 0.22, 0.14, 1.0)

		for y in range(sh):
			for x in range(sw):
				var dx := absf(float(x) - 12.5)
				if y >= 2 and y <= 33:
					var half_w := 3.2 if y >= 9 else maxf(0.5, (float(y) - 1.5) * 0.46)
					if dx <= half_w + 1.0:
						if dx > half_w or y == 2:
							s_img.set_pixel(x, y, outline)
						elif dx <= 0.7:
							s_img.set_pixel(x, y, blade_core)
						elif y % 5 == 0 and dx <= 1.8:
							s_img.set_pixel(x, y, blade_cyan)
						elif x < 13:
							s_img.set_pixel(x, y, blade_bright)
						else:
							s_img.set_pixel(x, y, blade_dark)
				elif y >= 34 and y <= 37:
					if dx <= 8.5:
						var is_tip := dx >= 7.5 or y == 37
						s_img.set_pixel(x, y, gold_dark if is_tip else gold)
				elif y >= 38 and y <= 44:
					if dx <= 1.7:
						s_img.set_pixel(x, y, outline if dx > 1.1 else grip)
				elif y >= 45 and y <= 47:
					if dx <= 2.6:
						s_img.set_pixel(x, y, gold_dark if y == 47 else gold)
		sword_sprite.texture = ImageTexture.create_from_image(s_img)
