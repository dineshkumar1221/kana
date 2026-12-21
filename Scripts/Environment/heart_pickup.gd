class_name HeartPickup
extends CharacterBody2D
## Collectible red heart spawned when a BreakableBox is destroyed.
## Pops upward, bounces smoothly onto solid ground/platforms, and restores +10 HP once on touch.

@export var heal_amount: int = 10
@export var pop_velocity_y: float = -360.0
@export var pop_speed_x: float = 45.0
@export var pop_direction: float = 0.0
@export var pickup_grace: float = 0.14

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

var _bounces_remaining: int = 2
var _bounce_velocities: Array[float] = [-210.0, -110.0]
var _grace_timer: float = 0.0
var _collected: bool = false

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var pickup_area: Area2D = $PickupArea


func _ready() -> void:
	collision_layer = 0
	collision_mask = 9
	_grace_timer = pickup_grace
	var vx: float = pop_direction * pop_speed_x if pop_direction != 0.0 else randf_range(-pop_speed_x, pop_speed_x)
	velocity = Vector2(vx, pop_velocity_y)
	if animated_sprite != null:
		animated_sprite.play("spin")
	if pickup_area != null and not pickup_area.body_entered.is_connected(_on_pickup_area_body_entered):
		pickup_area.body_entered.connect(_on_pickup_area_body_entered)


func _physics_process(delta: float) -> void:
	if _collected:
		return

	if _grace_timer > 0.0:
		_grace_timer = maxf(0.0, _grace_timer - delta)

	if not is_on_floor():
		velocity.y += gravity * delta

	move_and_slide()

	if is_on_wall():
		velocity.x = -velocity.x * 0.5

	if is_on_floor():
		if _bounces_remaining > 0:
			var idx: int = _bounce_velocities.size() - _bounces_remaining
			velocity.y = _bounce_velocities[clampi(idx, 0, _bounce_velocities.size() - 1)]
			velocity.x *= 0.6
			_bounces_remaining -= 1
		else:
			velocity = Vector2.ZERO

	if _grace_timer <= 0.0 and pickup_area != null:
		for body in pickup_area.get_overlapping_bodies():
			if body.is_in_group("player"):
				_collect(body)
				return


func _on_pickup_area_body_entered(body: Node2D) -> void:
	if _collected or _grace_timer > 0.0:
		return
	if body.is_in_group("player"):
		_collect(body)


func _collect(player: Node) -> void:
	if _collected:
		return
	_collected = true
	if pickup_area != null:
		pickup_area.set_deferred("monitoring", false)
	if player.has_method("heal"):
		player.heal(heal_amount)
	queue_free()
