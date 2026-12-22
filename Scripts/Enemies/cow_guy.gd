extends EnemyBase
## Cow Guy enemy controller for Level 1.
## Patrols a bounded area, pauses at turns, detects and chases Kana,
## performs melee sword swings, and plays idle, walk, attack, hurt, and dead animations.

enum State {
	PATROL,
	IDLE_PAUSE,
	CHASE,
	ATTACK,
	HURT,
	DEAD,
}

@export var attack_range: float = 85.0

var state: State = State.PATROL
var patrol_direction: float = 1.0
var _idle_timer: float = 0.0
var _attack_dealt_damage: bool = false


func _init() -> void:
	max_health = 75
	patrol_speed = 75.0
	chase_speed = 125.0
	patrol_distance = 110.0
	contact_damage = 8
	attack_cooldown = 0.8
	xp_category = "medium"


func _on_enemy_ready() -> void:
	animated_sprite.play("walk")


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta

	if state == State.DEAD:
		velocity.x = 0.0
		move_and_slide()
		return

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
			velocity.x = move_toward(velocity.x, 0.0, 450.0 * delta)

	move_and_slide()


func _can_deal_contact_damage() -> bool:
	return false


func _on_enemy_hurt(source_x: float) -> void:
	state = State.HURT
	var push_dir: float = -1.0 if global_position.x < source_x else 1.0
	velocity.x = push_dir * 140.0
	animated_sprite.play("hurt")


func _on_enemy_defeated() -> void:
	state = State.DEAD


func _process_patrol() -> void:
	if is_instance_valid(target_player):
		state = State.CHASE
		return

	velocity.x = patrol_direction * patrol_speed
	animated_sprite.flip_h = patrol_direction < 0.0
	if animated_sprite.animation != "walk":
		animated_sprite.play("walk")

	var hit_right_limit: bool = patrol_direction > 0.0 and global_position.x >= spawn_position.x + patrol_distance
	var hit_left_limit: bool = patrol_direction < 0.0 and global_position.x <= spawn_position.x - patrol_distance
	if hit_right_limit or hit_left_limit or is_on_wall():
		patrol_direction *= -1.0
		state = State.IDLE_PAUSE
		_idle_timer = 0.55
		velocity.x = 0.0
		animated_sprite.play("idle")


func _process_idle_pause(delta: float) -> void:
	if is_instance_valid(target_player):
		state = State.CHASE
		return

	velocity.x = 0.0
	_idle_timer -= delta
	if _idle_timer <= 0.0:
		state = State.PATROL
		animated_sprite.play("walk")


func _process_chase() -> void:
	if not is_instance_valid(target_player):
		state = State.PATROL
		return

	var dx: float = target_player.global_position.x - global_position.x
	var dy: float = absf(target_player.global_position.y - global_position.y)
	var dist_x: float = absf(dx)

	if dist_x > 4.0:
		animated_sprite.flip_h = dx < 0.0

	if dist_x <= attack_range and dy < 95.0 and _attack_cooldown_timer <= 0.0:
		state = State.ATTACK
		_attack_dealt_damage = false
		velocity.x = 0.0
		animated_sprite.play("attack")
		return

	if dist_x > 26.0:
		velocity.x = signf(dx) * chase_speed
		if animated_sprite.animation != "walk":
			animated_sprite.play("walk")
	else:
		velocity.x = 0.0
		if animated_sprite.animation != "idle":
			animated_sprite.play("idle")


func _process_attack() -> void:
	velocity.x = 0.0
	if not _attack_dealt_damage and animated_sprite.animation == "attack" and animated_sprite.frame >= 2 and animated_sprite.frame <= 3:
		if is_instance_valid(target_player):
			var dist_x: float = absf(target_player.global_position.x - global_position.x)
			var dist_y: float = absf(target_player.global_position.y - global_position.y)
			if dist_x <= attack_range + 20.0 and dist_y < 95.0:
				_try_damage_player(target_player, contact_damage)
				_attack_dealt_damage = true


func _on_enemy_animation_finished() -> void:
	if state == State.ATTACK:
		_attack_cooldown_timer = attack_cooldown
		state = State.CHASE if is_instance_valid(target_player) else State.PATROL
	elif state == State.HURT:
		state = State.CHASE if is_instance_valid(target_player) else State.PATROL
