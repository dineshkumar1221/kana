class_name GroundEnemyL2
extends "res://Scripts/Enemies/enemy_base.gd"
## Shared ground patrol, ledge safety, line-of-sight attack, and cooldown base
## for Level 2 ground enemies (Wolf, Golem, Spider).

enum State {
	PATROL,
	IDLE_PAUSE,
	CHASE,
	ATTACK,
	HURT,
	DEAD,
}

@export var attack_range: float = 78.0
@export var attack_hit_margin: float = 22.0
@export var attack_vertical_reach: float = 90.0
@export var attack_hit_frame: int = 2
@export var idle_pause_duration: float = 0.45
@export var hurt_knockback_speed: float = 140.0
@export var ledge_lookahead_x: float = 28.0
@export var body_half_height: float = 36.0

var state: State = State.PATROL
var patrol_direction: float = 1.0
var _idle_timer: float = 0.0
var _attack_dealt_damage: bool = false
var _cached_player: Node2D = null
var _sleep_check_timer: float = 0.0


func _on_enemy_ready() -> void:
	animated_sprite.play("walk")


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

	_sleep_check_timer -= delta
	if _sleep_check_timer <= 0.0:
		_sleep_check_timer = 0.25
		if _is_player_far() and (state == State.PATROL or state == State.IDLE_PAUSE):
			velocity = Vector2.ZERO
			return
	elif _is_player_far() and (state == State.PATROL or state == State.IDLE_PAUSE):
		return

	if not is_on_floor():
		velocity.y += gravity * delta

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
		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)

	move_and_slide()


func _can_deal_contact_damage() -> bool:
	return false


func _on_enemy_hurt(source_x: float) -> void:
	state = State.HURT
	var push_dir: float = -1.0 if global_position.x < source_x else 1.0
	velocity.x = push_dir * hurt_knockback_speed
	animated_sprite.play("hurt")


func _on_enemy_defeated() -> void:
	state = State.DEAD


func _has_floor_ahead(dir_sign: float) -> bool:
	if not is_on_floor() or get_world_2d() == null:
		return true
	var from := global_position + Vector2(dir_sign * ledge_lookahead_x, -12.0)
	var to := from + Vector2(0.0, 44.0)
	var query := PhysicsRayQueryParameters2D.create(from, to, 9)
	query.exclude = [get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return not hit.is_empty()


func _has_line_of_sight(target: Node2D) -> bool:
	if target == null or get_world_2d() == null:
		return false
	var from := global_position + Vector2(0.0, -body_half_height)
	var to := target.global_position + Vector2(0.0, -36.0)
	var query := PhysicsRayQueryParameters2D.create(from, to, 1)
	query.exclude = [get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	return hit.is_empty()


func _face_target(dx: float) -> void:
	if absf(dx) > 4.0:
		animated_sprite.flip_h = dx < 0.0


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
	var missing_floor: bool = is_on_floor() and not _has_floor_ahead(patrol_direction)
	if hit_right_limit or hit_left_limit or is_on_wall() or missing_floor:
		patrol_direction *= -1.0
		state = State.IDLE_PAUSE
		_idle_timer = idle_pause_duration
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
	_face_target(dx)

	if dist_x <= attack_range and dy < attack_vertical_reach and _attack_cooldown_timer <= 0.0:
		if _has_line_of_sight(target_player):
			state = State.ATTACK
			_attack_dealt_damage = false
			velocity.x = 0.0
			animated_sprite.play("attack")
			return

	var move_dir: float = signf(dx)
	if dist_x > 26.0 and _has_floor_ahead(move_dir):
		velocity.x = move_dir * chase_speed
		if animated_sprite.animation != "walk":
			animated_sprite.play("walk")
	else:
		velocity.x = 0.0
		if animated_sprite.animation != "idle":
			animated_sprite.play("idle")


func _process_attack() -> void:
	velocity.x = 0.0
	if not _attack_dealt_damage and animated_sprite.animation == "attack" and animated_sprite.frame >= attack_hit_frame:
		if is_instance_valid(target_player):
			_face_target(target_player.global_position.x - global_position.x)
			var dist_x: float = absf(target_player.global_position.x - global_position.x)
			var dist_y: float = absf(target_player.global_position.y - global_position.y)
			if dist_x <= attack_range + attack_hit_margin and dist_y < attack_vertical_reach and _has_line_of_sight(target_player):
				_try_damage_player(target_player, contact_damage)
				_attack_dealt_damage = true


func _on_enemy_animation_finished() -> void:
	if state == State.ATTACK:
		_attack_cooldown_timer = attack_cooldown
		state = State.CHASE if is_instance_valid(target_player) else State.PATROL
	elif state == State.HURT:
		state = State.CHASE if is_instance_valid(target_player) else State.PATROL
