class_name CollectibleCoin
extends Area2D
## Reusable collectible coin node.
## Plays the spinning coin animation from coins.png and awards +1 coin on player touch.

signal collected(coin_node: CollectibleCoin)

const COIN_FRAMES: Array[Rect2] = [
	Rect2(112, 57, 157, 151),
	Rect2(483, 59, 142, 155),
	Rect2(850, 59, 136, 153),
	Rect2(1224, 61, 108, 152),
	Rect2(152, 296, 132, 151),
	Rect2(506, 296, 109, 152),
	Rect2(869, 297, 109, 152),
	Rect2(1217, 284, 132, 165),
	Rect2(105, 529, 140, 166),
	Rect2(480, 542, 130, 158),
	Rect2(834, 541, 149, 157),
	Rect2(1196, 543, 183, 155),
	Rect2(130, 779, 137, 156),
	Rect2(495, 783, 129, 152),
	Rect2(867, 785, 125, 152),
	Rect2(1229, 786, 118, 152),
]

@export var coin_value: int = 1
@export var spin_fps: float = 14.0
@export var bob_amplitude: float = 3.0
@export var bob_speed: float = 3.0
@export var drop_physics_enabled: bool = false

var _drop_gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

var _collected: bool = false
var _anim_time: float = 0.0
var _frame_index: int = 0
var _sprite_base_pos: Vector2 = Vector2.ZERO
var _drop_velocity: Vector2 = Vector2.ZERO
var _pickup_grace_timer: float = 0.0
var _bounces_remaining: int = 2
var _bounce_velocities: Array[float] = [-180.0, -95.0]
var _resting_on_floor: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func launch_drop(initial_velocity: Vector2, grace: float = 0.25) -> void:
	drop_physics_enabled = true
	_drop_velocity = initial_velocity
	_pickup_grace_timer = grace
	_bounces_remaining = 2
	_resting_on_floor = false


func _ready() -> void:
	add_to_group("coins")
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	if sprite != null:
		_sprite_base_pos = sprite.position
		_anim_time = fmod(absf(global_position.x) * 0.017, 1.0)
		_frame_index = int(floor(_anim_time * COIN_FRAMES.size())) % COIN_FRAMES.size()
		sprite.region_enabled = true
		sprite.region_rect = COIN_FRAMES[_frame_index]
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if _collected or sprite == null:
		return
	_anim_time += delta
	var next_frame: int = int(floor(_anim_time * spin_fps)) % COIN_FRAMES.size()
	if next_frame != _frame_index:
		_frame_index = next_frame
		sprite.region_rect = COIN_FRAMES[_frame_index]
	if bob_amplitude > 0.0 and (not drop_physics_enabled or _resting_on_floor):
		sprite.position.y = _sprite_base_pos.y + sin(_anim_time * bob_speed) * bob_amplitude


func _physics_process(delta: float) -> void:
	if _collected or not drop_physics_enabled:
		return

	if _pickup_grace_timer > 0.0:
		_pickup_grace_timer = maxf(0.0, _pickup_grace_timer - delta)

	if not _resting_on_floor:
		_drop_velocity.y += _drop_gravity * delta
		var step: Vector2 = _drop_velocity * delta
		var space_state := get_world_2d().direct_space_state

		if absf(step.x) > 0.001:
			var wall_dir: float = signf(step.x)
			var wall_query := PhysicsRayQueryParameters2D.create(
				global_position,
				global_position + Vector2(step.x + wall_dir * 14.0, 0.0),
				1
			)
			var wall_hit := space_state.intersect_ray(wall_query)
			if not wall_hit.is_empty():
				_drop_velocity.x = -_drop_velocity.x * 0.5
				step.x = 0.0

		global_position.x += step.x

		if _drop_velocity.y > 0.0:
			var floor_query := PhysicsRayQueryParameters2D.create(
				global_position,
				global_position + Vector2(0.0, step.y + 15.0),
				9
			)
			var floor_hit := space_state.intersect_ray(floor_query)
			if not floor_hit.is_empty():
				global_position.y = floor_hit["position"].y - 15.0
				if _bounces_remaining > 0:
					var idx: int = _bounce_velocities.size() - _bounces_remaining
					_drop_velocity.y = _bounce_velocities[clampi(idx, 0, _bounce_velocities.size() - 1)]
					_drop_velocity.x *= 0.65
					_bounces_remaining -= 1
				else:
					_drop_velocity = Vector2.ZERO
					_resting_on_floor = true
			else:
				global_position.y += step.y
		else:
			global_position.y += step.y

	if _pickup_grace_timer <= 0.0:
		for body in get_overlapping_bodies():
			if body != null and body.is_in_group("player"):
				_collect(body)
				return


func _on_body_entered(body: Node2D) -> void:
	if _collected or _pickup_grace_timer > 0.0:
		return
	if body != null and body.is_in_group("player"):
		_collect(body)


func _collect(collector: Node = null) -> void:
	if _collected:
		return
	_collected = true
	set_deferred("monitoring", false)
	if collector != null and collector.has_method("add_coins"):
		collector.add_coins(coin_value)
	collected.emit(self)
	queue_free()
