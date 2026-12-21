class_name RollingRock
extends CharacterBody2D
## Rolling boulder obstacle for mountain slope traps.
## Uses Layer 5 (16) and masks Layer 1 (World terrain only) so it rolls down
## ground slopes while passing cleanly through MovingPlatforms (Layer 4).

signal finished

@export var roll_speed: float = 380.0
@export var roll_acceleration: float = 650.0
@export var roll_direction: float = 1.0
@export var rock_radius: float = 108.0
@export var despawn_x: float = 2160.0
@export var despawn_y: float = -250.0
@export var max_lifetime: float = 14.0
@export var contact_damage: int = 15

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var is_rolling: bool = false

var _despawning: bool = false
var _lifetime: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var hitbox: Area2D = $Hitbox


func _ready() -> void:
	collision_layer = 16
	collision_mask = 1
	floor_stop_on_slope = false
	floor_snap_length = 28.0
	floor_max_angle = deg_to_rad(65.0)
	if hitbox != null:
		hitbox.monitoring = is_rolling
		if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
			hitbox.body_entered.connect(_on_hitbox_body_entered)


func start_rolling() -> void:
	if _despawning:
		return
	is_rolling = true
	_lifetime = 0.0
	if hitbox != null:
		hitbox.monitoring = true


func _physics_process(delta: float) -> void:
	if _despawning:
		return

	if not is_on_floor():
		velocity.y += gravity * delta

	if is_rolling:
		_lifetime += delta
		velocity.x = move_toward(velocity.x, roll_direction * roll_speed, roll_acceleration * delta)
		move_and_slide()
		if sprite != null and rock_radius > 0.0:
			sprite.rotation += (velocity.x / rock_radius) * delta
		if _has_reached_bottom():
			_begin_disappear()
	else:
		velocity.x = 0.0
		move_and_slide()


func _has_reached_bottom() -> bool:
	if is_on_floor():
		if roll_direction >= 0.0 and global_position.x >= despawn_x:
			return true
		if roll_direction < 0.0 and global_position.x <= despawn_x:
			return true
	if global_position.y >= despawn_y:
		return true
	return _lifetime >= max_lifetime


func _begin_disappear() -> void:
	if _despawning:
		return
	_despawning = true
	is_rolling = false
	collision_layer = 0
	if hitbox != null:
		hitbox.set_deferred("monitoring", false)
	var tween := create_tween()
	tween.set_parallel(true)
	if sprite != null:
		tween.tween_property(sprite, "modulate:a", 0.0, 0.16)
		tween.tween_property(sprite, "scale", sprite.scale * 0.65, 0.16)
	tween.chain().tween_callback(_finish_despawn)


func _finish_despawn() -> void:
	finished.emit()
	queue_free()


func _on_hitbox_body_entered(body: Node2D) -> void:
	if not is_rolling or _despawning:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(contact_damage, global_position.x)
