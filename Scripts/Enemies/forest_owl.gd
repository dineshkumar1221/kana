extends "res://Scripts/Enemies/enemy_base.gd"
## Level 2 Forest Owl: aerial creature that flies between two patrol points,
## swoops toward Kana on detection, strikes cleanly with LOS checks, and returns to patrol.

enum State {
	PATROL,
	IDLE_PAUSE,
	CHASE,
	ATTACK,
	RETURN,
	HURT,
	DEAD,
}

@export var attack_range: float = 72.0
@export var hover_amplitude: float = 10.0
@export var hover_frequency: float = 3.0

var state: State = State.PATROL
var patrol_direction: float = 1.0
var _flight_time: float = 0.0
var _idle_timer: float = 0.0
var _attack_dealt_damage: bool = false
var _cached_player: Node2D = null


func _init() -> void:
	max_health = 30
	patrol_speed = 95.0
	chase_speed = 160.0
	patrol_distance = 150.0
	contact_damage = 9
	attack_cooldown = 0.95
	xp_category = "small"


func _on_enemy_ready() -> void:
	animated_sprite.play("fly")


func _is_player_far() -> bool:
	if is_instance_valid(target_player):
		return false
	if not is_instance_valid(_cached_player):
		_cached_player = get_tree().get_first_node_in_group("player") as Node2D
	if not is_instance_valid(_cached_player):
		return false
	return absf(_cached_player.global_position.x - global_position.x) > 2200.0


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		if not is_on_floor():
			velocity.y += gravity * delta
			velocity.x = 0.0
			move_and_slide()
		else:
			set_physics_process(false)
		return

	if _is_player_far() and (state == State.PATROL or state == State.IDLE_PAUSE):
		velocity = Vector2.ZERO
		return

	_flight_time += delta
	_tick_shared_timers(delta)

	match state:
		State.PATROL:
			_process_patrol()
		State.IDLE_PAUSE:
			_process_idle_pause(delta)
		State.CHASE:
			_process_chase()
		State.ATTACK:
			_process_attack()
		State.RETURN:
			_process_return()
		State.HURT:
			velocity = velocity.move_toward(Vector2.ZERO, 440.0 * delta)

	move_and_slide()


func _can_deal_contact_damage() -> bool:
	return false


func _on_enemy_hurt(source_x: float) -> void:
	state = State.HURT
	var push_dir: float = -1.0 if global_position.x < source_x else 1.0
	velocity = Vector2(push_dir * 140.0, -35.0)
	animated_sprite.play("hurt")


func _on_enemy_defeated() -> void:
	state = State.DEAD


func _has_line_of_sight(target: Node2D) -> bool:
	if target == null or get_world_2d() == null:
		return false
	var to := target.global_position + Vector2(0.0, -36.0)
	var query := PhysicsRayQueryParameters2D.create(global_position, to, 1)
	query.exclude = [get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return hit.is_empty()


func _hover_vel_y() -> float:
	var target_y: float = spawn_position.y + sin(_flight_time * hover_frequency) * hover_amplitude
	return clampf((target_y - global_position.y) * 5.0, -140.0, 140.0)


func _process_patrol() -> void:
	if is_instance_valid(target_player):
		state = State.CHASE
		return

	velocity.x = patrol_direction * patrol_speed
	velocity.y = _hover_vel_y()
	animated_sprite.flip_h = patrol_direction < 0.0
	if animated_sprite.animation != "fly":
		animated_sprite.play("fly")

	var hit_right: bool = patrol_direction > 0.0 and global_position.x >= spawn_position.x + patrol_distance
	var hit_left: bool = patrol_direction < 0.0 and global_position.x <= spawn_position.x - patrol_distance
	if hit_right or hit_left or is_on_wall():
		patrol_direction *= -1.0
		state = State.IDLE_PAUSE
		_idle_timer = 0.4
		velocity = Vector2.ZERO
		animated_sprite.play("idle")


func _process_idle_pause(delta: float) -> void:
	if is_instance_valid(target_player):
		state = State.CHASE
		return

	velocity = Vector2(0.0, _hover_vel_y() * 0.4)
	_idle_timer -= delta
	if _idle_timer <= 0.0:
		state = State.PATROL
		animated_sprite.play("fly")


func _process_chase() -> void:
	if not is_instance_valid(target_player):
		state = State.RETURN
		return

	var target_point: Vector2 = target_player.global_position + Vector2(0.0, -44.0)
	var to_target: Vector2 = target_point - global_position
	var dist: float = to_target.length()
	if absf(to_target.x) > 4.0:
		animated_sprite.flip_h = to_target.x < 0.0

	if dist <= attack_range and _attack_cooldown_timer <= 0.0 and _has_line_of_sight(target_player):
		state = State.ATTACK
		_attack_dealt_damage = false
		velocity = Vector2.ZERO
		animated_sprite.play("attack")
		return

	if dist > 26.0:
		velocity = to_target.normalized() * chase_speed
		if animated_sprite.animation != "fly":
			animated_sprite.play("fly")
	else:
		velocity = Vector2.ZERO
		if animated_sprite.animation != "idle":
			animated_sprite.play("idle")


func _process_return() -> void:
	if is_instance_valid(target_player):
		state = State.CHASE
		return

	var home: Vector2 = spawn_position
	var to_home: Vector2 = home - global_position
	if absf(to_home.x) > 4.0:
		animated_sprite.flip_h = to_home.x < 0.0
	if animated_sprite.animation != "fly":
		animated_sprite.play("fly")

	if to_home.length() <= 20.0:
		global_position = home
		velocity = Vector2.ZERO
		state = State.PATROL
		return
	velocity = to_home.normalized() * patrol_speed


func _process_attack() -> void:
	velocity = Vector2.ZERO
	if not _attack_dealt_damage and animated_sprite.animation == "attack" and animated_sprite.frame >= 2 and animated_sprite.frame <= 3:
		if is_instance_valid(target_player):
			var target_point: Vector2 = target_player.global_position + Vector2(0.0, -44.0)
			animated_sprite.flip_h = target_point.x < global_position.x
			if global_position.distance_to(target_point) <= attack_range + 24.0 and _has_line_of_sight(target_player):
				_try_damage_player(target_player, contact_damage)
				_attack_dealt_damage = true


func _on_enemy_animation_finished() -> void:
	if state == State.ATTACK:
		_attack_cooldown_timer = attack_cooldown
		state = State.CHASE if is_instance_valid(target_player) else State.RETURN
	elif state == State.HURT:
		state = State.CHASE if is_instance_valid(target_player) else State.RETURN
