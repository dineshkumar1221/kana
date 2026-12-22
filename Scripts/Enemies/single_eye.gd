extends EnemyBase
## Floating Single Eye enemy controller for Level 1.
## Hovers above the ground with a smooth sine bob, patrols a bounded area,
## detects and follows Kana, performs close-range attacks, and drops when defeated.

enum State {
	PATROL,
	IDLE_PAUSE,
	CHASE,
	ATTACK,
	HURT,
	DEAD,
}

@export var attack_range: float = 75.0
@export var hover_amplitude: float = 10.0
@export var hover_frequency: float = 3.2

var state: State = State.PATROL
var patrol_direction: float = 1.0
var _hover_time: float = 0.0
var _idle_timer: float = 0.0
var _attack_dealt_damage: bool = false


func _init() -> void:
	max_health = 50
	patrol_speed = 80.0
	chase_speed = 135.0
	patrol_distance = 70.0
	contact_damage = 5
	attack_cooldown = 0.75
	xp_category = "small"


func _on_enemy_ready() -> void:
	animated_sprite.play("float")


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		if not is_on_floor():
			velocity.y += gravity * delta
		velocity.x = 0.0
		move_and_slide()
		return

	_hover_time += delta
	_tick_shared_timers(delta)
	if state != State.HURT:
		_process_contact_damage()

	match state:
		State.PATROL:
			_process_patrol()
		State.IDLE_PAUSE:
			_process_idle_pause(delta)
		State.CHASE:
			_process_chase()
		State.ATTACK:
			_process_attack()
		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			velocity.y = move_toward(velocity.y, 0.0, 420.0 * delta)

	move_and_slide()


func _can_deal_contact_damage() -> bool:
	return state != State.HURT


func _on_enemy_hurt(source_x: float) -> void:
	state = State.HURT
	var push_dir: float = -1.0 if global_position.x < source_x else 1.0
	velocity = Vector2(push_dir * 150.0, -40.0)
	animated_sprite.play("hurt")


func _on_enemy_defeated() -> void:
	state = State.DEAD


func _hover_velocity_y(base_y: float) -> float:
	var desired_y: float = base_y + sin(_hover_time * hover_frequency) * hover_amplitude
	return (desired_y - global_position.y) * 6.0


func _process_patrol() -> void:
	if is_instance_valid(target_player):
		state = State.CHASE
		return

	velocity.x = patrol_direction * patrol_speed
	velocity.y = _hover_velocity_y(spawn_position.y)
	animated_sprite.flip_h = patrol_direction < 0.0
	if animated_sprite.animation != "float":
		animated_sprite.play("float")

	var hit_right_limit: bool = patrol_direction > 0.0 and global_position.x >= spawn_position.x + patrol_distance
	var hit_left_limit: bool = patrol_direction < 0.0 and global_position.x <= spawn_position.x - patrol_distance
	if hit_right_limit or hit_left_limit or is_on_wall():
		patrol_direction *= -1.0
		state = State.IDLE_PAUSE
		_idle_timer = 0.45
		velocity.x = 0.0
		animated_sprite.play("idle")


func _process_idle_pause(delta: float) -> void:
	if is_instance_valid(target_player):
		state = State.CHASE
		return

	velocity.x = 0.0
	velocity.y = _hover_velocity_y(spawn_position.y)
	_idle_timer -= delta
	if _idle_timer <= 0.0:
		state = State.PATROL
		animated_sprite.play("float")


func _process_chase() -> void:
	if not is_instance_valid(target_player):
		state = State.PATROL
		return

	var target_pos: Vector2 = target_player.global_position + Vector2(0.0, -54.0)
	var to_target: Vector2 = target_pos - global_position
	var dist: float = to_target.length()

	if absf(to_target.x) > 4.0:
		animated_sprite.flip_h = to_target.x < 0.0

	if dist <= attack_range and _attack_cooldown_timer <= 0.0:
		state = State.ATTACK
		_attack_dealt_damage = false
		velocity = Vector2.ZERO
		animated_sprite.play("attack")
		return

	if dist > 24.0:
		var dir: Vector2 = to_target.normalized()
		velocity.x = dir.x * chase_speed
		velocity.y = dir.y * (chase_speed * 0.8) + sin(_hover_time * hover_frequency) * 20.0
		if animated_sprite.animation != "float":
			animated_sprite.play("float")
	else:
		velocity.x = 0.0
		velocity.y = _hover_velocity_y(target_pos.y)
		if animated_sprite.animation != "idle":
			animated_sprite.play("idle")


func _process_attack() -> void:
	velocity = Vector2(0.0, _hover_velocity_y(global_position.y))
	if not _attack_dealt_damage and animated_sprite.animation == "attack" and animated_sprite.frame >= 2 and animated_sprite.frame <= 4:
		if is_instance_valid(target_player):
			var target_pos: Vector2 = target_player.global_position + Vector2(0.0, -54.0)
			if global_position.distance_to(target_pos) <= attack_range + 22.0:
				_try_damage_player(target_player, contact_damage)
				_attack_dealt_damage = true


func _on_enemy_animation_finished() -> void:
	if state == State.ATTACK:
		_attack_cooldown_timer = attack_cooldown
		state = State.CHASE if is_instance_valid(target_player) else State.PATROL
	elif state == State.HURT:
		state = State.CHASE if is_instance_valid(target_player) else State.PATROL
