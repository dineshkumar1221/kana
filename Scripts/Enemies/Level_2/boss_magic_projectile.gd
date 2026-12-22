extends Area2D
## Green magical projectile fired by Level 2 Boss (Magic Attack).
## Auto-cleans up on hit, lifetime timeout, max distance, or leaving the arena.

@export var speed: float = 415.0
@export var damage: int = 16
@export var max_distance: float = 1650.0
@export var max_lifetime: float = 4.0
@export var arena_left_x: float = 49950.0
@export var arena_right_x: float = 53860.0

var direction: Vector2 = Vector2.LEFT
var _traveled: float = 0.0
var _life_timer: float = 0.0
var _active: bool = true

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 3
	monitoring = true
	monitorable = false
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if animated_sprite != null:
		animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		animated_sprite.flip_h = false
		animated_sprite.rotation = direction.angle()
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("fly"):
			animated_sprite.play("fly")


func setup(p_direction: Vector2, p_speed: float = 415.0, p_damage: int = 16) -> void:
	direction = p_direction.normalized() if p_direction.length_squared() > 0.001 else Vector2.LEFT
	speed = p_speed
	damage = p_damage
	if animated_sprite != null:
		animated_sprite.flip_h = false
		animated_sprite.rotation = direction.angle()


func _physics_process(delta: float) -> void:
	if not _active:
		return
	_life_timer += delta
	if _life_timer >= max_lifetime:
		despawn_quietly()
		return
	var step: Vector2 = direction * speed * delta
	position += step
	_traveled += step.length()
	if _traveled >= max_distance or global_position.x < arena_left_x - 80.0 or global_position.x > arena_right_x + 80.0:
		despawn_quietly()


func despawn_quietly() -> void:
	if not _active:
		return
	_active = false
	set_physics_process(false)
	set_deferred("monitoring", false)
	queue_free()


func _on_body_entered(body: Node) -> void:
	if not _active or body == null:
		return
	if body.is_in_group("level_2_boss") or body.is_in_group("enemies"):
		return
	if body.is_in_group("player"):
		if body.get("is_dead") != true and body.has_method("take_damage"):
			body.take_damage(damage, global_position.x)
		despawn_quietly()
		return
	despawn_quietly()
