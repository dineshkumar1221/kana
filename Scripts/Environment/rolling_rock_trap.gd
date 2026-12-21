class_name RollingRockTrap
extends Node2D
## Proximity-activated repeating rolling rock trap for mountain slopes.
## Maintains at most one active RollingRock at a time, respawning after it disappears at the bottom.

@export var rock_scene: PackedScene = preload("res://Scenes/Environment/RollingRock.tscn")
@export var respawn_delay: float = 1.0
@export var roll_speed: float = 380.0
@export var roll_direction: float = 1.0
@export var despawn_x: float = 2160.0
@export var despawn_y: float = -250.0
@export var use_scene_trigger_shapes: bool = false

var is_active: bool = false
var _player_in_zone: bool = false
var _active_rock: Node2D = null
var _respawn_timer: float = -1.0

@onready var proximity_trigger: Area2D = $ProximityTrigger
@onready var active_zone: Area2D = $ActiveZone


func _ready() -> void:
	if proximity_trigger != null:
		if not use_scene_trigger_shapes:
			var prox_col := proximity_trigger.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if prox_col != null:
				prox_col.position = Vector2(765.0, 919.0)
				if prox_col.shape is RectangleShape2D:
					(prox_col.shape as RectangleShape2D).size = Vector2(1750.0, 2050.0)
		proximity_trigger.body_entered.connect(_on_proximity_trigger_body_entered)
	if active_zone != null:
		if not use_scene_trigger_shapes:
			var act_col := active_zone.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if act_col != null:
				act_col.position = Vector2(1240.0, 1194.0)
				if act_col.shape is RectangleShape2D:
					(act_col.shape as RectangleShape2D).size = Vector2(2800.0, 2900.0)
		active_zone.body_entered.connect(_on_active_zone_body_entered)
		active_zone.body_exited.connect(_on_active_zone_body_exited)
	_spawn_waiting_rock()


func _physics_process(delta: float) -> void:
	if _respawn_timer > 0.0:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn_timer = -1.0
			if is_active and _active_rock == null:
				var rock := _create_rock()
				if rock != null:
					rock.start_rolling()


func activate_trap() -> void:
	is_active = true
	_respawn_timer = -1.0
	if _active_rock != null:
		if not _active_rock.is_rolling and _active_rock.has_method("start_rolling"):
			_active_rock.start_rolling()
	else:
		var rock := _create_rock()
		if rock != null:
			rock.start_rolling()


func _spawn_waiting_rock() -> void:
	if _active_rock == null:
		_create_rock()


func _create_rock() -> Node2D:
	if rock_scene == null or _active_rock != null:
		return null
	var rock := rock_scene.instantiate() as Node2D
	if rock == null:
		return null
	rock.position = Vector2.ZERO
	if "roll_speed" in rock:
		rock.roll_speed = roll_speed
	if "roll_direction" in rock:
		rock.roll_direction = roll_direction
	if "despawn_x" in rock:
		rock.despawn_x = despawn_x
	if "despawn_y" in rock:
		rock.despawn_y = despawn_y
	if rock.has_signal("finished"):
		rock.finished.connect(_on_rock_finished)
	add_child(rock)
	_active_rock = rock
	return rock


func _on_rock_finished() -> void:
	_active_rock = null
	if is_active:
		_respawn_timer = respawn_delay
	elif not _player_in_zone:
		_spawn_waiting_rock()


func _on_proximity_trigger_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_zone = true
		activate_trap()


func _on_active_zone_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_zone = true


func _on_active_zone_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_zone = false
		is_active = false
		_respawn_timer = -1.0
		if _active_rock == null:
			_spawn_waiting_rock()
