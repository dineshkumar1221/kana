class_name CrumblingPlatform
extends StaticBody2D
## Mossy Level 1 tile platform that shakes and falls shortly after Kana steps on it,
## then respawns automatically after a cooldown.

enum State {
	SOLID,
	SHAKING,
	FALLEN,
}

@export var shake_duration: float = 0.65
@export var respawn_delay: float = 2.2

var _state: State = State.SOLID
var _timer: float = 0.0
var _base_sprite_pos: Vector2 = Vector2.ZERO

@onready var sprite: Sprite2D = $Sprite2D
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var step_detector: Area2D = $StepDetector
@onready var dust_particles: CPUParticles2D = $DustParticles


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	if sprite != null:
		_base_sprite_pos = sprite.position
		sprite.modulate = Color(0.92, 0.96, 0.85, 1.0)
	if step_detector != null:
		step_detector.collision_layer = 0
		step_detector.collision_mask = 2
		if not step_detector.body_entered.is_connected(_on_step_detector_body_entered):
			step_detector.body_entered.connect(_on_step_detector_body_entered)


func _process(delta: float) -> void:
	match _state:
		State.SHAKING:
			_timer -= delta
			if sprite != null:
				sprite.position = _base_sprite_pos + Vector2(sin(_timer * 55.0) * 3.5, cos(_timer * 43.0) * 1.5)
				sprite.modulate = Color(1.0, 0.72, 0.48, 1.0)
			if _timer <= 0.0:
				_collapse()
		State.FALLEN:
			_timer -= delta
			if _timer <= 0.0:
				_respawn()


func _on_step_detector_body_entered(body: Node2D) -> void:
	if _state != State.SOLID or body == null or not body.is_in_group("player"):
		return
	if body.global_position.y <= global_position.y + 8.0:
		_start_shaking()


func _start_shaking() -> void:
	_state = State.SHAKING
	_timer = shake_duration
	if dust_particles != null:
		dust_particles.emitting = true


func _collapse() -> void:
	_state = State.FALLEN
	_timer = respawn_delay
	if body_shape != null:
		body_shape.set_deferred("disabled", true)
	if step_detector != null:
		step_detector.set_deferred("monitoring", false)
	if dust_particles != null:
		dust_particles.emitting = false
	if sprite != null:
		sprite.position = _base_sprite_pos
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sprite, "position:y", _base_sprite_pos.y + 26.0, 0.25)
		tw.tween_property(sprite, "modulate:a", 0.14, 0.25)


func _respawn() -> void:
	_state = State.SOLID
	if body_shape != null:
		body_shape.set_deferred("disabled", false)
	if step_detector != null:
		step_detector.set_deferred("monitoring", true)
	if sprite != null:
		sprite.position = _base_sprite_pos + Vector2(0.0, -8.0)
		sprite.modulate = Color(0.92, 0.96, 0.85, 0.0)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(sprite, "position", _base_sprite_pos, 0.22).set_ease(Tween.EASE_OUT)
		tw.tween_property(sprite, "modulate:a", 1.0, 0.22)
