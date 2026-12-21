class_name MovingPlatform
extends AnimatableBody2D
## Reusable moving platform for 2D levels.
## Uses AnimatableBody2D with sync_to_physics so Kana rides cleanly with platform motion.

@export var move_offset: Vector2 = Vector2(240.0, 0.0)
@export var speed: float = 120.0
@export var pause_duration: float = 0.4
@export var smooth_ease: bool = true
@export var auto_start: bool = true
@export var one_way_collision: bool = true:
	set(value):
		one_way_collision = value
		_apply_one_way_collision()

var _start_position: Vector2
var _travel_progress: float = 0.0
var _direction: float = 1.0
var _pause_timer: float = 0.0
var _is_moving: bool = true


func _ready() -> void:
	sync_to_physics = true
	collision_layer = 8
	collision_mask = 0
	_start_position = position
	_is_moving = auto_start
	_apply_one_way_collision()


func _physics_process(delta: float) -> void:
	if not _is_moving or speed <= 0.0:
		return

	var distance: float = move_offset.length()
	if distance <= 0.001:
		return

	if _pause_timer > 0.0:
		_pause_timer = maxf(0.0, _pause_timer - delta)
		return

	var step: float = (speed / distance) * delta
	_travel_progress += _direction * step

	if _travel_progress >= 1.0:
		_travel_progress = 1.0
		_direction = -1.0
		_pause_timer = pause_duration
	elif _travel_progress <= 0.0:
		_travel_progress = 0.0
		_direction = 1.0
		_pause_timer = pause_duration

	var t: float = smoothstep(0.0, 1.0, _travel_progress) if smooth_ease else _travel_progress
	position = _start_position.lerp(_start_position + move_offset, t)


func start() -> void:
	_is_moving = true


func stop() -> void:
	_is_moving = false


func _apply_one_way_collision() -> void:
	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null:
		shape_node.one_way_collision = one_way_collision
