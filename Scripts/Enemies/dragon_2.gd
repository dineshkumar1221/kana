extends EnemyBase
## Dragon 2 enemy controller for Level 1.
## Agile grounded ambush drake: patrols with low hops, detects and pursues Kana,
## uses close-range bite (attack_1) and mid-range horizontal fire breath (attack_2).

enum State {
	PATROL,
	IDLE_PAUSE,
	CHASE,
	ATTACK_BITE,
	ATTACK_FIRE,
	HURT,
	DEAD,
}

@export var bite_range: float = 95.0
@export var fire_range: float = 195.0
@export var bite_damage: int = 8
@export var fire_damage: int = 10

var state: State = State.PATROL
var patrol_direction: float = -1.0
var _idle_timer: float = 0.0
var _hop_timer: float = 0.35
var _attack_dealt_damage: bool = false

@onready var fire_breath_area: Area2D = $FireBreathArea


func _init() -> void:
	max_health = 125
	patrol_speed = 95.0
	chase_speed = 155.0
	patrol_distance = 130.0
	contact_damage = 8
	attack_cooldown = 1.1
	xp_category = "mini_boss"


func _on_enemy_ready() -> void:
	fire_breath_area.body_entered.connect(_on_fire_breath_area_body_entered)
	fire_breath_area.monitoring = false
	animated_sprite.play("idle")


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
			_process_patrol(delta)
		State.IDLE_PAUSE:
			_process_idle_pause(delta)
		State.CHASE:
			_process_chase(delta)
		State.ATTACK_BITE:
			_process_bite_attack()
		State.ATTACK_FIRE:
			_process_fire_attack()
		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 450.0 * delta)

	move_and_slide()


func _can_deal_contact_damage() -> bool:
	return false


func _on_enemy_hurt(source_x: float) -> void:
	fire_breath_area.monitoring = false
	state = State.HURT
	var push_dir: float = -1.0 if global_position.x < source_x else 1.0
	velocity.x = push_dir * 135.0
	animated_sprite.play("hurt")


func _on_enemy_defeated() -> void:
	state = State.DEAD


func _process_patrol(delta: float) -> void:
	if is_instance_valid(target_player):
		state = State.CHASE
		return

	_set_facing(patrol_direction < 0.0)
	_hop_timer -= delta
	if is_on_floor() and _hop_timer <= 0.0:
		velocity.y = -210.0
		_hop_timer = 0.75
		animated_sprite.play("landing")
	elif is_on_floor() and animated_sprite.animation != "idle":
		animated_sprite.play("idle")

	velocity.x = patrol_direction * patrol_speed

	var hit_right_limit: bool = patrol_direction > 0.0 and global_position.x >= spawn_position.x + patrol_distance
	var hit_left_limit: bool = patrol_direction < 0.0 and global_position.x <= spawn_position.x - patrol_distance
	if hit_right_limit or hit_left_limit or is_on_wall():
		patrol_direction *= -1.0
		state = State.IDLE_PAUSE
		_idle_timer = 0.5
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


func _process_chase(delta: float) -> void:
	if not is_instance_valid(target_player):
		state = State.PATROL
		return

	var dx: float = target_player.global_position.x - global_position.x
	var dy: float = absf(target_player.global_position.y - global_position.y)
	var dist_x: float = absf(dx)

	if dist_x > 6.0:
		_set_facing(dx < 0.0)

	if dy < 100.0 and _attack_cooldown_timer <= 0.0:
		if dist_x <= bite_range:
			state = State.ATTACK_BITE
			_attack_dealt_damage = false
			velocity.x = 0.0
			animated_sprite.play("attack_1")
			return
		elif dist_x <= fire_range:
			state = State.ATTACK_FIRE
			_attack_dealt_damage = false
			velocity.x = 0.0
			animated_sprite.play("attack_2")
			return

	_hop_timer -= delta
	if is_on_floor() and _hop_timer <= 0.0 and dist_x > 55.0:
		velocity.y = -220.0
		_hop_timer = 0.55
		animated_sprite.play("landing")
	elif is_on_floor() and animated_sprite.animation != "idle":
		animated_sprite.play("idle")

	if dist_x > 42.0:
		velocity.x = signf(dx) * chase_speed
	else:
		velocity.x = 0.0


func _process_bite_attack() -> void:
	velocity.x = 0.0
	if not _attack_dealt_damage and animated_sprite.animation == "attack_1" and animated_sprite.frame >= 2:
		if is_instance_valid(target_player):
			var dist_x: float = absf(target_player.global_position.x - global_position.x)
			var dist_y: float = absf(target_player.global_position.y - global_position.y)
			if dist_x <= bite_range + 22.0 and dist_y < 95.0:
				_try_damage_player(target_player, bite_damage)
				_attack_dealt_damage = true


func _process_fire_attack() -> void:
	velocity.x = 0.0
	var active: bool = animated_sprite.animation == "attack_2" and animated_sprite.frame >= 3
	fire_breath_area.monitoring = active
	if active and not _attack_dealt_damage:
		for body in fire_breath_area.get_overlapping_bodies():
			if _try_damage_player(body, fire_damage):
				_attack_dealt_damage = true
				break


func _set_facing(face_left: bool) -> void:
	animated_sprite.flip_h = face_left
	fire_breath_area.position.x = -110.0 if face_left else 110.0


func _on_fire_breath_area_body_entered(body: Node2D) -> void:
	if state == State.ATTACK_FIRE and not _attack_dealt_damage:
		if _try_damage_player(body, fire_damage):
			_attack_dealt_damage = true


func _on_enemy_animation_finished() -> void:
	if state == State.ATTACK_BITE or state == State.ATTACK_FIRE:
		fire_breath_area.monitoring = false
		_attack_cooldown_timer = attack_cooldown
		state = State.CHASE if is_instance_valid(target_player) else State.PATROL
	elif state == State.HURT:
		state = State.CHASE if is_instance_valid(target_player) else State.PATROL
	elif state == State.PATROL or state == State.CHASE:
		animated_sprite.play("idle")
