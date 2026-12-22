extends Node2D
## Level 1 controller: configures Camera2D map limits so the camera follows Kana
## across the full extended world without showing outside the playable bounds.

@export var camera_limit_left: int = 0
@export var camera_limit_right: int = 15220
@export var camera_limit_top: int = -10000000
@export var camera_limit_bottom: int = 1254
@export var dragon_room_left: int = 13075
@export var dragon_room_right: int = 15220
@export var dragon_room_top: int = -460
@export var dragon_room_bottom: int = 806
@export var dragon_room_enter_x: float = 13110.0
@export var dragon_room_exit_x: float = 13050.0
@export var dragon_room_min_y: float = -250.0
@export var dragon_room_max_y: float = 700.0
@export var default_camera_zoom: Vector2 = Vector2(1.0, 1.0)
@export var zoom_lerp_speed: float = 4.0

const COW_GUY_SCENE: PackedScene = preload("res://Scenes/Enemies/Cow_Guy/Cow_Guy.tscn")
const WOLF_SCENE: PackedScene = preload("res://Scenes/Enemies/Wolf/Wolf.tscn")
const SINGLE_EYE_SCENE: PackedScene = preload("res://Scenes/Enemies/Single_Eye/Single_Eye.tscn")
const DEFAULT_ENEMY_LAYOUT := [
	# Underground floor (4)
	{"name": "Wolf_Underground1", "type": "wolf", "pos": Vector2(3980, 1026), "patrol": 70.0},
	{"name": "Single_Eye_Underground2", "type": "eye", "pos": Vector2(4340, 940), "patrol": 75.0},
	{"name": "Cow_Guy_Underground3", "type": "cow", "pos": Vector2(4700, 1026), "patrol": 75.0},
	{"name": "Wolf_Underground4", "type": "wolf", "pos": Vector2(5060, 1026), "patrol": 70.0},
	# Ground floor (5 normal + 1 Dragon_1 = 6 total)
	{"name": "Cow_Guy_StartRoad", "type": "cow", "pos": Vector2(1060, 570), "patrol": 75.0},
	{"name": "Wolf_WestRoad", "type": "wolf", "pos": Vector2(3180, 570), "patrol": 110.0},
	{"name": "Cow_Guy_Forest", "type": "cow", "pos": Vector2(6220, 570), "patrol": 100.0},
	{"name": "Wolf_Woods", "type": "wolf", "pos": Vector2(8820, 570), "patrol": 130.0},
	{"name": "Single_Eye_BorderGate", "type": "eye", "pos": Vector2(12700, 485), "patrol": 100.0},
	# Middle ledges floor (5)
	{"name": "Single_Eye_Foothills", "type": "eye", "pos": Vector2(3100, 140), "patrol": 110.0},
	{"name": "Cow_Guy_MidLedge", "type": "cow", "pos": Vector2(4440, 0), "patrol": 100.0},
	{"name": "Wolf_MidLedge", "type": "wolf", "pos": Vector2(6180, 228), "patrol": 130.0},
	{"name": "Single_Eye_EastLedge", "type": "eye", "pos": Vector2(8680, 28), "patrol": 110.0},
	{"name": "Cow_Guy_Highland", "type": "cow", "pos": Vector2(11200, 114), "patrol": 110.0},
	# Upper mountain & pyramids floor (5)
	{"name": "Wolf_UpperWest", "type": "wolf", "pos": Vector2(3950, -456), "patrol": 130.0},
	{"name": "Single_Eye_Pyramid1", "type": "eye", "pos": Vector2(6350, -1228), "patrol": 90.0},
	{"name": "Cow_Guy_UpperValley", "type": "cow", "pos": Vector2(8140, -456), "patrol": 140.0},
	{"name": "Single_Eye_Pyramid2", "type": "eye", "pos": Vector2(10550, -1228), "patrol": 90.0},
	{"name": "Wolf_UpperEast", "type": "wolf", "pos": Vector2(12100, -456), "patrol": 120.0},
	# Sky bridges floor (4)
	{"name": "Wolf_SkyBridge1", "type": "wolf", "pos": Vector2(2680, -2508), "patrol": 120.0},
	{"name": "Cow_Guy_SkyBridge2", "type": "cow", "pos": Vector2(3830, -2280), "patrol": 110.0},
	{"name": "Single_Eye_SkyBridge3", "type": "eye", "pos": Vector2(6980, -2368), "patrol": 100.0},
	{"name": "Wolf_SkyBridge4", "type": "wolf", "pos": Vector2(10260, -2280), "patrol": 120.0},
	# High mountain & plateau floor (5)
	{"name": "Single_Eye_Plateau", "type": "eye", "pos": Vector2(2240, -4420), "patrol": 100.0},
	{"name": "Wolf_HighWest", "type": "wolf", "pos": Vector2(2950, -3306), "patrol": 130.0},
	{"name": "Cow_Guy_HighPeak", "type": "cow", "pos": Vector2(4950, -3306), "patrol": 120.0},
	{"name": "Single_Eye_HighValley", "type": "eye", "pos": Vector2(8370, -3394), "patrol": 110.0},
	{"name": "Wolf_HighEast", "type": "wolf", "pos": Vector2(11650, -3306), "patrol": 130.0},
	# Upper sky floor (4)
	{"name": "Cow_Guy_SkyUpper1", "type": "cow", "pos": Vector2(880, -5358), "patrol": 90.0},
	{"name": "Wolf_SkyUpper2", "type": "wolf", "pos": Vector2(3830, -5358), "patrol": 120.0},
	{"name": "Single_Eye_SkyUpper3", "type": "eye", "pos": Vector2(6310, -5446), "patrol": 110.0},
	{"name": "Wolf_SkyUpper4", "type": "wolf", "pos": Vector2(10200, -5358), "patrol": 120.0},
	# Sky top floor (4)
	{"name": "Cow_Guy_SkyTop1", "type": "cow", "pos": Vector2(1800, -7980), "patrol": 120.0},
	{"name": "Single_Eye_SkyTop2", "type": "eye", "pos": Vector2(5200, -8068), "patrol": 110.0},
	{"name": "Wolf_SkyTop3", "type": "wolf", "pos": Vector2(8800, -7980), "patrol": 130.0},
	{"name": "Cow_Guy_SkyTop4", "type": "cow", "pos": Vector2(12200, -7980), "patrol": 120.0},
]

const COIN_SCENE: PackedScene = preload("res://Scenes/Environment/Coin.tscn")
const FLOOR_CHECKPOINTS := [
	{"name": "Underground", "min_y": 680.0, "max_y": 100000.0, "spawn": Vector2(3870.0, 1024.0)},
	{"name": "Ground", "min_y": 320.0, "max_y": 680.0, "spawn": Vector2(180.0, 568.0)},
	{"name": "Middle_Ledges", "min_y": -200.0, "max_y": 320.0, "spawn": Vector2(1900.0, 226.0)},
	{"name": "Upper_Mountain", "min_y": -1700.0, "max_y": -200.0, "spawn": Vector2(2260.0, -458.0)},
	{"name": "Sky_Bridges", "min_y": -2900.0, "max_y": -1700.0, "spawn": Vector2(1200.0, -2282.0)},
	{"name": "High_Mountain", "min_y": -4900.0, "max_y": -2900.0, "spawn": Vector2(360.0, -3308.0)},
	{"name": "Upper_Sky", "min_y": -7000.0, "max_y": -4900.0, "spawn": Vector2(220.0, -5360.0)},
	{"name": "Sky_Top", "min_y": -100000.0, "max_y": -7000.0, "spawn": Vector2(220.0, -7982.0)},
]
const DEFAULT_COIN_LAYOUT := [
	{"name": "Coin_Start_1", "pos": Vector2(480, 532)},
	{"name": "Coin_Start_2", "pos": Vector2(780, 532)},
	{"name": "Coin_Start_Plateau", "pos": Vector2(1473, 418)},
	{"name": "Coin_Start_Road1", "pos": Vector2(1900, 532)},
	{"name": "Coin_Start_Road2", "pos": Vector2(2820, 532)},
	{"name": "Coin_Mid_Village1", "pos": Vector2(5920, 532)},
	{"name": "Coin_Mid_Village2", "pos": Vector2(6380, 532)},
	{"name": "Coin_Mid_Woods1", "pos": Vector2(7440, 532)},
	{"name": "Coin_Mid_Woods2", "pos": Vector2(8550, 532)},
	{"name": "Coin_Mid_Woods3", "pos": Vector2(9620, 532)},
	{"name": "Coin_East_Road1", "pos": Vector2(10650, 532)},
	{"name": "Coin_East_Road2", "pos": Vector2(12120, 532)},
	{"name": "Coin_East_Approach", "pos": Vector2(12680, 532)},
	{"name": "Coin_Underground_1", "pos": Vector2(3960, 988)},
	{"name": "Coin_Underground_2", "pos": Vector2(4240, 988)},
	{"name": "Coin_Underground_3", "pos": Vector2(4520, 988)},
	{"name": "Coin_Underground_4", "pos": Vector2(4840, 988)},
	{"name": "Coin_Underground_5", "pos": Vector2(5120, 988)},
	{"name": "Coin_Foothill_West1", "pos": Vector2(2780, 190)},
	{"name": "Coin_Foothill_West2", "pos": Vector2(3300, 190)},
	{"name": "Coin_Foothill_Step", "pos": Vector2(4420, -38)},
	{"name": "Coin_MidLedge_1", "pos": Vector2(5920, 190)},
	{"name": "Coin_MidLedge_2", "pos": Vector2(6520, 190)},
	{"name": "Coin_MidLedge_3", "pos": Vector2(7250, 76)},
	{"name": "Coin_MidLedge_4", "pos": Vector2(7960, -38)},
	{"name": "Coin_MidLedge_5", "pos": Vector2(8670, 76)},
	{"name": "Coin_MidLedge_6", "pos": Vector2(9340, 190)},
	{"name": "Coin_EastLedge_1", "pos": Vector2(10500, -38)},
	{"name": "Coin_EastLedge_2", "pos": Vector2(11200, 76)},
	{"name": "Coin_EastLedge_3", "pos": Vector2(12090, 76)},
	{"name": "Coin_Upper_West1", "pos": Vector2(3480, -494)},
	{"name": "Coin_Upper_West2", "pos": Vector2(4180, -494)},
	{"name": "Coin_Pyramid_1A", "pos": Vector2(5750, -1178)},
	{"name": "Coin_Pyramid_1B", "pos": Vector2(6250, -1178)},
	{"name": "Coin_Upper_Valley1", "pos": Vector2(7650, -494)},
	{"name": "Coin_Upper_Valley2", "pos": Vector2(8450, -494)},
	{"name": "Coin_Pyramid_2A", "pos": Vector2(10050, -1178)},
	{"name": "Coin_Pyramid_2B", "pos": Vector2(10550, -1178)},
	{"name": "Coin_Upper_East", "pos": Vector2(12050, -494)},
	{"name": "Coin_SkyBridge_1", "pos": Vector2(2150, -2546)},
	{"name": "Coin_SkyBridge_2", "pos": Vector2(3820, -2318)},
	{"name": "Coin_SkyBridge_3", "pos": Vector2(6600, -2318)},
	{"name": "Coin_SkyBridge_4", "pos": Vector2(7850, -2318)},
	{"name": "Coin_SkyBridge_5", "pos": Vector2(10250, -2318)},
	{"name": "Coin_High_1", "pos": Vector2(2650, -3344)},
	{"name": "Coin_High_2", "pos": Vector2(4850, -3344)},
	{"name": "Coin_High_3", "pos": Vector2(8350, -3344)},
	{"name": "Coin_High_4", "pos": Vector2(11550, -3344)},
	{"name": "Coin_Explore_Plateau1", "pos": Vector2(650, -4370)},
	{"name": "Coin_Explore_Plateau2", "pos": Vector2(2240, -4370)},
	{"name": "Coin_SkyUpper_1", "pos": Vector2(3750, -5396)},
	{"name": "Coin_SkyUpper_2", "pos": Vector2(6300, -5396)},
	{"name": "Coin_SkyUpper_3", "pos": Vector2(8200, -5396)},
	{"name": "Coin_SkyUpper_4", "pos": Vector2(10200, -5396)},
	{"name": "Coin_SkyTop_1", "pos": Vector2(2800, -8018)},
	{"name": "Coin_SkyTop_2", "pos": Vector2(7600, -8018)},
	{"name": "Coin_SkyTop_3", "pos": Vector2(12200, -8018)},
]

const BOSS_ROOM_SPAWN := Vector2(13275.0, 568.0)

var _player: Node2D = null
var _player_camera: Camera2D = null
var _in_dragon_room: bool = false


func _ready() -> void:
	var stray_menu := find_child("MainMenu", true, false)
	while stray_menu != null:
		if stray_menu is CanvasItem:
			(stray_menu as CanvasItem).visible = false
		stray_menu.get_parent().remove_child(stray_menu)
		stray_menu.queue_free()
		stray_menu = find_child("MainMenu", true, false)
	var trap := get_node_or_null("RollingRockTrap") as Node2D
	if trap != null and trap.position.y > -2500.0:
		trap.position = Vector2(110.0, -2844.0)
	var pause_mgr := get_node_or_null("/root/PauseMenuManager")
	if pause_mgr != null and pause_mgr.has_method("consume_pending_boss_start") and pause_mgr.consume_pending_boss_start():
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player == null:
			player = get_node_or_null("Kana") as Node2D
		if player != null:
			player.global_position = BOSS_ROOM_SPAWN
	_ensure_coins_present()
	_ensure_enemies_present()
	call_deferred("_configure_player_camera")


func get_floor_respawn_position(death_pos: Vector2) -> Vector2:
	for floor_info in FLOOR_CHECKPOINTS:
		if death_pos.y >= float(floor_info["min_y"]) and death_pos.y < float(floor_info["max_y"]):
			return floor_info["spawn"] as Vector2
	return Vector2(180.0, 568.0)


func _ensure_enemies_present() -> void:
	var normal_count: int = 0
	for child in get_children():
		if child.name.begins_with("Cow_Guy") or child.name.begins_with("Wolf") or child.name.begins_with("Single_Eye"):
			normal_count += 1
	if normal_count > 0:
		return
	var scenes := {
		"cow": COW_GUY_SCENE,
		"wolf": WOLF_SCENE,
		"eye": SINGLE_EYE_SCENE,
	}
	for entry in DEFAULT_ENEMY_LAYOUT:
		var packed: PackedScene = scenes.get(entry["type"])
		if packed == null:
			continue
		var enemy := packed.instantiate() as Node2D
		if enemy != null:
			enemy.name = entry["name"]
			enemy.position = entry["pos"]
			enemy.set("patrol_distance", entry["patrol"])
			add_child(enemy)


func _ensure_coins_present() -> void:
	if COIN_SCENE == null:
		return
	var coins := get_node_or_null("Coins") as Node2D
	if coins != null and coins.get_child_count() > 0:
		return
	if get_tree() != null and get_tree().get_nodes_in_group("coins").size() > 0:
		return
	if coins == null:
		coins = Node2D.new()
		coins.name = "Coins"
		add_child(coins)
	for entry in DEFAULT_COIN_LAYOUT:
		var coin := COIN_SCENE.instantiate() as Node2D
		if coin != null:
			coin.name = entry["name"]
			coin.position = entry["pos"]
			coins.add_child(coin)


func _process(delta: float) -> void:
	if not is_instance_valid(_player) or not is_instance_valid(_player_camera):
		return

	var pos: Vector2 = _player.global_position
	var vertically_inside: bool = pos.y >= dragon_room_min_y and pos.y <= dragon_room_max_y
	if _in_dragon_room:
		if pos.x < dragon_room_exit_x or not vertically_inside:
			_set_dragon_room_camera(false)
	else:
		if pos.x >= dragon_room_enter_x and vertically_inside:
			_set_dragon_room_camera(true)

	var target_zoom: Vector2 = _get_dragon_room_zoom() if _in_dragon_room else default_camera_zoom
	_player_camera.zoom = _player_camera.zoom.lerp(target_zoom, clampf(delta * zoom_lerp_speed, 0.0, 1.0))


func _get_dragon_room_zoom() -> Vector2:
	var vp_width: float = float(ProjectSettings.get_setting("display/window/size/viewport_width", 1152))
	if get_viewport() != null:
		var rect_w: float = get_viewport().get_visible_rect().size.x
		if rect_w >= 320.0:
			vp_width = rect_w
	var room_width: float = float(dragon_room_right - dragon_room_left)
	var z: float = clampf(vp_width / maxf(1.0, room_width), 0.35, 1.0)
	return Vector2(z, z)


func _set_dragon_room_camera(enabled: bool) -> void:
	_in_dragon_room = enabled
	if _player_camera == null:
		return
	if enabled:
		_player_camera.limit_left = dragon_room_left
		_player_camera.limit_right = dragon_room_right
		_player_camera.limit_top = dragon_room_top
		_player_camera.limit_bottom = dragon_room_bottom
	else:
		_player_camera.limit_left = camera_limit_left
		_player_camera.limit_right = camera_limit_right
		_player_camera.limit_top = camera_limit_top
		_player_camera.limit_bottom = camera_limit_bottom


func _configure_player_camera() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	_player = player
	_player_camera = cam
	var pos: Vector2 = player.global_position
	var start_in_room: bool = pos.x >= dragon_room_enter_x and pos.y >= dragon_room_min_y and pos.y <= dragon_room_max_y
	_set_dragon_room_camera(start_in_room)
	cam.limit_smoothed = true
	cam.zoom = _get_dragon_room_zoom() if start_in_room else default_camera_zoom
	cam.make_current()
	cam.reset_smoothing()
