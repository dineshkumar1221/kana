extends CharacterBody2D
## Level 2 Boss: Forest Summon Boss.
## Features a 9-state AI (IDLE, CHASE, PREPARE_ATTACK, SUMMON, MAGIC_ATTACK,
## SPECIAL_ATTACK, RECOVERY, HURT, DEFEATED), 6 distinct telegraphed attacks,
## strict summon caps & watchdog guards, and 200 starting HP.

signal health_changed(new_health: int, max_health: int)
signal boss_defeated
signal attack_started(attack_name: String)

enum State {
	IDLE,
	CHASE,
	PREPARE_ATTACK,
	SUMMON,
	MAGIC_ATTACK,
	SPECIAL_ATTACK,
	RECOVERY,
	HURT,
	DEFEATED,
}

enum AttackType {
	SPIRIT_SUMMON,
	WOLF_SUMMON,
	SPIDER_SUMMON,
	GOLEM_SUMMON,
	MAGIC_ATTACK,
	SPECIAL_ATTACK,
}

@export var max_health: int = 200
@export var move_speed: float = 195.0
@export var jump_velocity: float = -610.0
@export var arena_left_x: float = 50030.0
@export var arena_right_x: float = 53800.0
@export var arena_floor_y: float = 571.0
@export var engage_min_x: float = 0.0
@export var engagement_distance: float = 1650.0
@export var preferred_min_dist: float = 95.0
@export var preferred_max_dist: float = 230.0
@export var global_attack_cooldown: float = 1.1
@export var hurt_stagger_interval: float = 3.2
@export var regen_interval: float = 10.0
@export var regen_amount: int = 5
@export var max_damage_per_hit: int = 10
@export_enum("small", "medium", "large", "mini_boss", "level_2_boss") var xp_category: String = "level_2_boss"
@export var max_active_spirits: int = 2
@export var max_active_wolves: int = 2
@export var max_active_spiders: int = 2
@export var max_active_golems: int = 1
@export var max_total_summons: int = 3
@export var max_active_projectiles: int = 4

@export var spirit_scene: PackedScene
@export var wolf_scene: PackedScene
@export var spider_scene: PackedScene
@export var golem_scene: PackedScene
@export var magic_projectile_scene: PackedScene
@export var special_eruption_scene: PackedScene

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var health: int = 200
var is_defeated: bool = false
var is_dead: bool:
	get:
		return is_defeated

var state: State = State.IDLE
var _current_attack: AttackType = AttackType.MAGIC_ATTACK
var _last_attack: int = -1
var _attack_cycle_index: int = 0

var _target_player: Node2D = null
var _facing_dir: float = -1.0
var _global_cd_timer: float = 0.85
var _prepare_timer: float = 0.0
var _prepare_duration: float = 0.65
var _recovery_timer: float = 0.0
var _hurt_timer: float = 0.0
var _hurt_flash_timer: float = 0.0
var _hurt_stagger_cd: float = 0.0
var _regen_timer: float = 0.0
var _heal_flash_timer: float = 0.0
var _state_watchdog_timer: float = 0.0
var _player_scan_timer: float = 0.0
var _prune_timer: float = 0.0
var _telegraph_redraw_timer: float = 0.0
var _spawn_x: float = 0.0
var _patrol_dir: float = -1.0
var _patrol_pause_timer: float = 0.0
var _roam_dir: float = -1.0
var _roam_timer: float = 1.5
var _jump_cooldown_timer: float = 0.0
var _stuck_check_timer: float = 0.0
var _last_check_x: float = 0.0

var _is_executing_action: bool = false
var _attack_triggered_in_anim: bool = false
var _planned_aim_target: Vector2 = Vector2.ZERO
var _planned_summon_positions: Array[Vector2] = []
var _planned_special_x: float = 0.0

var _cooldowns: Dictionary = {
	AttackType.SPIRIT_SUMMON: 2.0,
	AttackType.WOLF_SUMMON: 3.5,
	AttackType.SPIDER_SUMMON: 3.5,
	AttackType.GOLEM_SUMMON: 6.5,
	AttackType.MAGIC_ATTACK: 0.5,
	AttackType.SPECIAL_ATTACK: 9.0,
}

var _active_spirits: Array[Node] = []
var _active_wolves: Array[Node] = []
var _active_spiders: Array[Node] = []
var _active_golems: Array[Node] = []
var _active_projectiles: Array[Node] = []
var _active_special_node: Node = null
var _connected_player_respawn: Node = null

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var arena_detection_area: Area2D = $ArenaDetectionArea
@onready var telegraph_visual: Node2D = $TelegraphVisual


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("level_2_boss")
	health = max_health
	collision_layer = 4
	collision_mask = 1
	_spawn_x = global_position.x
	_last_check_x = global_position.x

	_load_default_scenes_if_needed()

	if arena_detection_area != null:
		if not arena_detection_area.body_entered.is_connected(_on_arena_body_entered):
			arena_detection_area.body_entered.connect(_on_arena_body_entered)
		if not arena_detection_area.body_exited.is_connected(_on_arena_body_exited):
			arena_detection_area.body_exited.connect(_on_arena_body_exited)
	if animated_sprite != null:
		animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		animated_sprite.flip_h = _facing_dir < 0.0
		if not animated_sprite.animation_finished.is_connected(_on_animation_finished):
			animated_sprite.animation_finished.connect(_on_animation_finished)
		if not animated_sprite.frame_changed.is_connected(_on_frame_changed):
			animated_sprite.frame_changed.connect(_on_frame_changed)
		animated_sprite.play("idle")
	if telegraph_visual != null:
		telegraph_visual.visible = false
		if not telegraph_visual.draw.is_connected(_draw_telegraph_overlay):
			telegraph_visual.draw.connect(_draw_telegraph_overlay)

	health_changed.emit(health, max_health)


func _load_default_scenes_if_needed() -> void:
	if spirit_scene == null:
		spirit_scene = load("res://Scenes/Enemies/Level_2/BossSpiritMinion.tscn") as PackedScene
	if wolf_scene == null:
		wolf_scene = load("res://Scenes/Enemies/Level_2/BossSummonedWolf.tscn") as PackedScene
	if spider_scene == null:
		spider_scene = load("res://Scenes/Enemies/Level_2/BossSummonedSpider.tscn") as PackedScene
	if golem_scene == null:
		golem_scene = load("res://Scenes/Enemies/Level_2/BossSummonedGolem.tscn") as PackedScene
	if magic_projectile_scene == null:
		magic_projectile_scene = load("res://Scenes/Enemies/Level_2/BossMagicProjectile.tscn") as PackedScene
	if special_eruption_scene == null:
		special_eruption_scene = load("res://Scenes/Enemies/Level_2/BossSpecialEruption.tscn") as PackedScene


func _physics_process(delta: float) -> void:
	if state == State.DEFEATED:
		if not is_on_floor():
			velocity.y += gravity * delta
			velocity.x = 0.0
			move_and_slide()
		else:
			set_physics_process(false)
		return

	if not is_on_floor():
		velocity.y += gravity * delta

	_prune_timer -= delta
	if _prune_timer <= 0.0:
		_prune_timer = 0.25
		_prune_minion_lists_in_place()

	_tick_timers(delta)
	_check_player_in_arena(delta)

	match state:
		State.IDLE:
			_process_idle(delta)
		State.CHASE:
			_process_chase(delta)
		State.PREPARE_ATTACK:
			_process_prepare_attack(delta)
		State.SUMMON, State.MAGIC_ATTACK, State.SPECIAL_ATTACK:
			velocity.x = 0.0
			_state_watchdog_timer -= delta
			if _state_watchdog_timer <= 0.0:
				_finish_current_attack_to_recovery()
		State.RECOVERY:
			_process_recovery(delta)
		State.HURT:
			_process_hurt(delta)

	move_and_slide()
	global_position.x = clampf(global_position.x, arena_left_x + 70.0, arena_right_x - 70.0)


func _tick_timers(delta: float) -> void:
	if _global_cd_timer > 0.0:
		_global_cd_timer = maxf(0.0, _global_cd_timer - delta)
	if _hurt_stagger_cd > 0.0:
		_hurt_stagger_cd = maxf(0.0, _hurt_stagger_cd - delta)
	if _jump_cooldown_timer > 0.0:
		_jump_cooldown_timer = maxf(0.0, _jump_cooldown_timer - delta)
	for key in _cooldowns.keys():
		if _cooldowns[key] > 0.0:
			_cooldowns[key] = maxf(0.0, float(_cooldowns[key]) - delta)

	if not is_defeated and state != State.DEFEATED and health > 0 and health < max_health and regen_interval > 0.0 and regen_amount > 0:
		_regen_timer += delta
		if _regen_timer >= regen_interval:
			_regen_timer -= regen_interval
			var prev_hp: int = health
			health = mini(max_health, health + regen_amount)
			if health > prev_hp:
				_heal_flash_timer = 0.24
				health_changed.emit(health, max_health)
	else:
		_regen_timer = 0.0

	if _hurt_flash_timer > 0.0:
		_hurt_flash_timer = maxf(0.0, _hurt_flash_timer - delta)
	if _heal_flash_timer > 0.0:
		_heal_flash_timer = maxf(0.0, _heal_flash_timer - delta)

	if animated_sprite != null:
		if _hurt_flash_timer > 0.0:
			animated_sprite.modulate = Color(1.6, 0.45, 0.45, 1.0)
		elif _heal_flash_timer > 0.0:
			animated_sprite.modulate = Color(0.65, 1.55, 0.82, 1.0)
		elif state != State.PREPARE_ATTACK and animated_sprite.modulate != Color.WHITE:
			animated_sprite.modulate = Color.WHITE


func _check_player_in_arena(delta: float) -> void:
	_player_scan_timer -= delta
	if not is_instance_valid(_target_player):
		if _player_scan_timer > 0.0:
			return
		_player_scan_timer = 0.15
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if is_instance_valid(player):
			_bind_player_respawn(player)
			if _is_player_inside_arena(player):
				_target_player = player
	elif not _is_player_inside_arena(_target_player):
		if state == State.CHASE or state == State.IDLE:
			_target_player = null


func _bind_player_respawn(player: Node) -> void:
	if _connected_player_respawn == player:
		return
	_connected_player_respawn = player
	if player.has_signal("respawned") and not player.respawned.is_connected(_on_player_respawned):
		player.respawned.connect(_on_player_respawned)


func _on_player_respawned(_pos: Vector2) -> void:
	if is_defeated:
		return
	_is_executing_action = false
	_attack_triggered_in_anim = false
	_hide_telegraph()
	_cleanup_active_attacks_and_summons()
	if animated_sprite != null:
		animated_sprite.modulate = Color.WHITE
	state = State.IDLE
	_global_cd_timer = 1.0
	_regen_timer = 0.0
	_hurt_stagger_cd = 0.0
	_play_anim("idle")


func _is_player_inside_arena(player: Node2D) -> bool:
	if player == null or player.get("is_dead") == true:
		return false
	var in_bounds: bool = (
		player.global_position.x >= arena_left_x - 40.0
		and player.global_position.x <= arena_right_x + 30.0
		and player.global_position.y >= -900.0
		and player.global_position.y <= 900.0
	)
	if not in_bounds:
		return false
	if state == State.IDLE and health >= max_health:
		if engage_min_x > 0.0 and player.global_position.x < engage_min_x:
			return false
		return absf(player.global_position.x - global_position.x) <= engagement_distance
	return true


func _set_facing_dir(dir_sign: float) -> void:
	if absf(dir_sign) <= 0.01:
		return
	_facing_dir = 1.0 if dir_sign > 0.0 else -1.0
	if animated_sprite != null:
		animated_sprite.flip_h = _facing_dir < 0.0


func _arena_roam_bounds() -> Vector2:
	return Vector2(arena_left_x + 135.0, arena_right_x - 175.0)


func _should_jump_step(move_dir: float) -> bool:
	if not is_on_floor() or _jump_cooldown_timer > 0.0:
		return false
	var b: Vector2 = _arena_roam_bounds()
	if (move_dir < 0.0 and global_position.x <= b.x + 28.0) or (move_dir > 0.0 and global_position.x >= b.y - 28.0):
		return false
	if is_on_wall():
		return true
	if get_world_2d() == null:
		return false
	var space := get_world_2d().direct_space_state
	var shin_start := Vector2(global_position.x, global_position.y - 36.0)
	var shin_end := Vector2(global_position.x + move_dir * 52.0, global_position.y - 36.0)
	var shin_hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(shin_start, shin_end, 1))
	if shin_hit.is_empty():
		return false
	var head_start := Vector2(global_position.x, global_position.y - 148.0)
	var head_end := Vector2(global_position.x + move_dir * 56.0, global_position.y - 148.0)
	var head_hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(head_start, head_end, 1))
	return head_hit.is_empty()


func _drive_horizontal_movement(dir: float, speed: float, delta: float) -> bool:
	var b: Vector2 = _arena_roam_bounds()
	if (dir < 0.0 and global_position.x <= b.x) or (dir > 0.0 and global_position.x >= b.y):
		return true
	_set_facing_dir(dir)
	velocity.x = dir * speed
	_play_anim("run")
	if _should_jump_step(dir):
		velocity.y = jump_velocity
		_jump_cooldown_timer = 0.48
	_stuck_check_timer += delta
	if _stuck_check_timer >= 0.45:
		_stuck_check_timer = 0.0
		var moved: float = absf(global_position.x - _last_check_x)
		_last_check_x = global_position.x
		if moved < 10.0:
			if is_on_floor() and _jump_cooldown_timer <= 0.0:
				velocity.y = jump_velocity
				_jump_cooldown_timer = 0.48
			else:
				return true
	return false


func _face_player() -> void:
	if not is_instance_valid(_target_player):
		return
	var dx: float = _target_player.global_position.x - global_position.x
	if absf(dx) > 6.0:
		_set_facing_dir(dx)


func _play_anim(anim_name: String) -> void:
	if animated_sprite != null and animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation(anim_name):
		if animated_sprite.animation != anim_name:
			animated_sprite.play(anim_name)


func _process_idle(delta: float) -> void:
	if is_instance_valid(_target_player):
		state = State.CHASE
		_roam_timer = 1.5
		_stuck_check_timer = 0.0
		_last_check_x = global_position.x
		return

	var b: Vector2 = _arena_roam_bounds()
	var min_p: float = maxf(b.x, _spawn_x - 650.0)
	var max_p: float = minf(b.y, _spawn_x + 650.0)

	if _patrol_pause_timer > 0.0:
		_patrol_pause_timer -= delta
		velocity.x = 0.0
		_play_anim("idle")
		return

	if (global_position.x <= min_p and _patrol_dir < 0.0) or (global_position.x >= max_p and _patrol_dir > 0.0):
		_patrol_dir *= -1.0
		_patrol_pause_timer = 0.45
		velocity.x = 0.0
		_play_anim("idle")
		return

	if _drive_horizontal_movement(_patrol_dir, move_speed * 0.62, delta):
		_patrol_dir *= -1.0
		_patrol_pause_timer = 0.4
		velocity.x = 0.0
		_play_anim("idle")


func _process_chase(delta: float) -> void:
	if not is_instance_valid(_target_player) or _target_player.get("is_dead") == true:
		state = State.IDLE
		velocity.x = 0.0
		_play_anim("idle")
		return

	var dx: float = _target_player.global_position.x - global_position.x
	var dist_x: float = absf(dx)

	if _global_cd_timer <= 0.0 and not _is_executing_action:
		var chosen: int = _choose_next_attack(dist_x)
		if chosen >= 0:
			_begin_prepare_attack(chosen as AttackType)
			return

	var b: Vector2 = _arena_roam_bounds()
	_roam_timer -= delta
	if _roam_timer <= 0.0:
		_roam_timer = randf_range(1.3, 2.2)
		var space_left: float = global_position.x - b.x
		var space_right: float = b.y - global_position.x
		if space_left < 360.0:
			_roam_dir = 1.0
		elif space_right < 360.0:
			_roam_dir = -1.0
		else:
			_roam_dir *= -1.0

	var desired_dir: float = _roam_dir
	var desired_speed: float = move_speed * 0.9

	if dist_x > preferred_max_dist:
		desired_dir = 1.0 if dx >= 0.0 else -1.0
		desired_speed = move_speed
	elif dist_x < preferred_min_dist:
		var away_dir: float = -1.0 if dx >= 0.0 else 1.0
		if (away_dir < 0.0 and global_position.x <= b.x + 190.0) or (away_dir > 0.0 and global_position.x >= b.y - 190.0):
			desired_dir = -away_dir
			if is_on_floor() and _jump_cooldown_timer <= 0.0:
				velocity.y = jump_velocity
				_jump_cooldown_timer = 0.55
		else:
			desired_dir = away_dir
		desired_speed = move_speed * 0.92

	if _drive_horizontal_movement(desired_dir, desired_speed, delta):
		_roam_dir = 1.0 if global_position.x <= (b.x + b.y) * 0.5 else -1.0
		_roam_timer = randf_range(1.4, 2.2)


func _choose_next_attack(dist_x: float) -> int:
	_prune_minion_lists_in_place()
	var total_summons: int = _get_total_active_summons()
	var candidates: Array[AttackType] = []

	var magic_ready: bool = float(_cooldowns[AttackType.MAGIC_ATTACK]) <= 0.0 and _active_projectiles.size() < max_active_projectiles
	var spirit_ready: bool = float(_cooldowns[AttackType.SPIRIT_SUMMON]) <= 0.0 and _active_spirits.size() < max_active_spirits and total_summons < max_total_summons
	var wolf_ready: bool = float(_cooldowns[AttackType.WOLF_SUMMON]) <= 0.0 and _active_wolves.size() < max_active_wolves and total_summons < max_total_summons
	var spider_ready: bool = float(_cooldowns[AttackType.SPIDER_SUMMON]) <= 0.0 and _active_spiders.size() < max_active_spiders and total_summons < max_total_summons
	var golem_ready: bool = float(_cooldowns[AttackType.GOLEM_SUMMON]) <= 0.0 and _active_golems.size() < max_active_golems and total_summons < max_total_summons
	var special_ready: bool = float(_cooldowns[AttackType.SPECIAL_ATTACK]) <= 0.0 and not is_instance_valid(_active_special_node)

	if special_ready and (_attack_cycle_index % 3 == 2 or health <= max_health / 2):
		if _last_attack != AttackType.SPECIAL_ATTACK:
			return AttackType.SPECIAL_ATTACK

	if dist_x >= 380.0 and magic_ready and _last_attack != AttackType.MAGIC_ATTACK:
		candidates.append(AttackType.MAGIC_ATTACK)
	if spirit_ready:
		candidates.append(AttackType.SPIRIT_SUMMON)
	if wolf_ready:
		candidates.append(AttackType.WOLF_SUMMON)
	if spider_ready:
		candidates.append(AttackType.SPIDER_SUMMON)
	if golem_ready:
		candidates.append(AttackType.GOLEM_SUMMON)
	if magic_ready and not (AttackType.MAGIC_ATTACK in candidates):
		candidates.append(AttackType.MAGIC_ATTACK)
	if special_ready:
		candidates.append(AttackType.SPECIAL_ATTACK)

	if candidates.is_empty():
		return -1

	var filtered: Array[AttackType] = []
	for atk in candidates:
		if int(atk) != _last_attack:
			filtered.append(atk)
	var pool: Array[AttackType] = filtered if not filtered.is_empty() else candidates
	var pick_idx: int = (_attack_cycle_index * 5 + pool.size() - 1) % pool.size()
	return int(pool[pick_idx])


func _begin_prepare_attack(atk: AttackType) -> void:
	if _is_executing_action or is_defeated:
		return
	_is_executing_action = true
	_current_attack = atk
	_last_attack = int(atk)
	_attack_cycle_index += 1
	_attack_triggered_in_anim = false
	velocity.x = 0.0
	_face_player()
	state = State.PREPARE_ATTACK

	match atk:
		AttackType.MAGIC_ATTACK:
			_prepare_duration = 0.58
			if is_instance_valid(_target_player):
				_planned_aim_target = _target_player.global_position + Vector2(0.0, -44.0)
			else:
				_planned_aim_target = global_position + Vector2(_facing_dir * 450.0, -44.0)
			_play_anim("idle")
		AttackType.SPECIAL_ATTACK:
			_prepare_duration = 0.85
			var px: float = _target_player.global_position.x if is_instance_valid(_target_player) else global_position.x
			_planned_special_x = clampf(px, arena_left_x + 420.0, arena_right_x - 420.0)
			_play_anim("idle")
			_spawn_special_eruption_warning()
		AttackType.SPIRIT_SUMMON:
			_prepare_duration = 0.60
			_planned_summon_positions = [
				Vector2(clampf(global_position.x - 135.0, arena_left_x + 150.0, arena_right_x - 150.0), global_position.y - 90.0),
				Vector2(clampf(global_position.x + 135.0, arena_left_x + 150.0, arena_right_x - 150.0), global_position.y - 90.0),
			]
			_play_anim("idle")
		AttackType.WOLF_SUMMON, AttackType.SPIDER_SUMMON, AttackType.GOLEM_SUMMON:
			_prepare_duration = 0.65
			var offset_a: float = clampf(global_position.x + _facing_dir * 135.0, arena_left_x + 150.0, arena_right_x - 150.0)
			var offset_b: float = clampf(global_position.x - _facing_dir * 145.0, arena_left_x + 150.0, arena_right_x - 150.0)
			_planned_summon_positions = [
				Vector2(offset_a, _resolve_floor_y_at_x(offset_a)),
				Vector2(offset_b, _resolve_floor_y_at_x(offset_b)),
			]
			_play_anim("idle")

	_prepare_timer = _prepare_duration
	_state_watchdog_timer = _prepare_duration + 0.8
	_telegraph_redraw_timer = 0.0
	if animated_sprite != null:
		animated_sprite.modulate = Color(0.85, 1.38, 0.92, 1.0)
	if telegraph_visual != null:
		telegraph_visual.visible = true
		telegraph_visual.queue_redraw()
	attack_started.emit(AttackType.keys()[int(atk)])


func _process_prepare_attack(delta: float) -> void:
	velocity.x = 0.0
	_prepare_timer -= delta
	_state_watchdog_timer -= delta
	if _current_attack == AttackType.MAGIC_ATTACK and is_instance_valid(_target_player) and _prepare_timer > 0.18:
		_planned_aim_target = _target_player.global_position + Vector2(0.0, -44.0)
	_telegraph_redraw_timer -= delta
	if telegraph_visual != null and _telegraph_redraw_timer <= 0.0:
		_telegraph_redraw_timer = 0.065
		telegraph_visual.queue_redraw()
	if _prepare_timer <= 0.0 or _state_watchdog_timer <= 0.0:
		if animated_sprite != null and _hurt_flash_timer <= 0.0:
			animated_sprite.modulate = Color.WHITE
		_hide_telegraph()
		_enter_attack_execution()


func _enter_attack_execution() -> void:
	_face_player()
	_attack_triggered_in_anim = false
	_state_watchdog_timer = 1.85
	match _current_attack:
		AttackType.SPIRIT_SUMMON:
			state = State.SUMMON
			_cooldowns[AttackType.SPIRIT_SUMMON] = 7.5
			_play_anim("summon_spirit")
		AttackType.WOLF_SUMMON:
			state = State.SUMMON
			_cooldowns[AttackType.WOLF_SUMMON] = 8.5
			_play_anim("summon_wolf")
		AttackType.SPIDER_SUMMON:
			state = State.SUMMON
			_cooldowns[AttackType.SPIDER_SUMMON] = 8.5
			_play_anim("summon_spider")
		AttackType.GOLEM_SUMMON:
			state = State.SUMMON
			_cooldowns[AttackType.GOLEM_SUMMON] = 12.5
			_play_anim("summon_golem")
		AttackType.MAGIC_ATTACK:
			state = State.MAGIC_ATTACK
			_cooldowns[AttackType.MAGIC_ATTACK] = 2.6
			_play_anim("magic_attack")
		AttackType.SPECIAL_ATTACK:
			state = State.SPECIAL_ATTACK
			_cooldowns[AttackType.SPECIAL_ATTACK] = 13.5
			_play_anim("special_attack")


func _on_frame_changed() -> void:
	if animated_sprite == null or state == State.DEFEATED or _attack_triggered_in_anim:
		return
	var anim: String = animated_sprite.animation
	var f: int = animated_sprite.frame
	if state == State.MAGIC_ATTACK and anim == "magic_attack" and f >= 2:
		_attack_triggered_in_anim = true
		_fire_magic_projectile()
	elif state == State.SUMMON and f >= 2:
		if anim == "summon_spirit":
			_attack_triggered_in_anim = true
			_spawn_spirits()
		elif anim == "summon_wolf":
			_attack_triggered_in_anim = true
			_spawn_wolves()
		elif anim == "summon_spider":
			_attack_triggered_in_anim = true
			_spawn_spiders()
		elif anim == "summon_golem":
			_attack_triggered_in_anim = true
			_spawn_golem()


func _on_animation_finished() -> void:
	if state == State.DEFEATED:
		return
	var anim: String = animated_sprite.animation
	if state == State.HURT and anim == "hurt":
		_is_executing_action = false
		state = State.CHASE
		_play_anim("idle")
		return

	if state == State.SUMMON or state == State.MAGIC_ATTACK or state == State.SPECIAL_ATTACK:
		_finish_current_attack_to_recovery()


func _finish_current_attack_to_recovery() -> void:
	if is_defeated or state == State.DEFEATED:
		return
	if not _attack_triggered_in_anim:
		if state == State.MAGIC_ATTACK:
			_fire_magic_projectile()
		elif _current_attack == AttackType.SPIRIT_SUMMON:
			_spawn_spirits()
		elif _current_attack == AttackType.WOLF_SUMMON:
			_spawn_wolves()
		elif _current_attack == AttackType.SPIDER_SUMMON:
			_spawn_spiders()
		elif _current_attack == AttackType.GOLEM_SUMMON:
			_spawn_golem()
		_attack_triggered_in_anim = true

	state = State.RECOVERY
	_recovery_timer = 0.55 if _current_attack == AttackType.SPECIAL_ATTACK else 0.45
	_global_cd_timer = global_attack_cooldown
	_is_executing_action = false
	_play_anim("idle")


func _process_recovery(delta: float) -> void:
	velocity.x = 0.0
	_play_anim("idle")
	_recovery_timer -= delta
	if _recovery_timer <= 0.0:
		state = State.CHASE


func _process_hurt(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
	_hurt_timer -= delta
	if _hurt_timer <= 0.0:
		_is_executing_action = false
		state = State.CHASE
		_play_anim("idle")


func _fire_magic_projectile() -> void:
	_prune_list_in_place(_active_projectiles)
	if magic_projectile_scene == null or get_parent() == null or _active_projectiles.size() >= max_active_projectiles:
		return
	var proj := magic_projectile_scene.instantiate()
	var origin: Vector2 = global_position + Vector2(_facing_dir * 46.0, -70.0)
	var aim_dir: Vector2 = (_planned_aim_target - origin).normalized()
	if aim_dir.length_squared() < 0.01:
		aim_dir = Vector2(_facing_dir, 0.0)
	get_parent().add_child(proj)
	proj.global_position = origin
	proj.set("arena_left_x", arena_left_x)
	proj.set("arena_right_x", arena_right_x)
	if proj.has_method("setup"):
		proj.setup(aim_dir, 415.0, 16)
	_active_projectiles.append(proj)


func _spawn_special_eruption_warning() -> void:
	if special_eruption_scene == null or get_parent() == null:
		return
	if is_instance_valid(_active_special_node) and _active_special_node.has_method("cancel_attack"):
		_active_special_node.cancel_attack()
	var zone := special_eruption_scene.instantiate()
	var floor_y: float = _resolve_floor_y_at_x(_planned_special_x)
	get_parent().add_child(zone)
	zone.global_position = Vector2(_planned_special_x, floor_y)
	_active_special_node = zone


func _spawn_spirits() -> void:
	_prune_minion_lists_in_place()
	if spirit_scene == null or get_parent() == null:
		return
	var room: int = maxi(0, max_active_spirits - _active_spirits.size())
	var count: int = mini(room, _planned_summon_positions.size())
	for i in range(count):
		if _get_total_active_summons() >= max_total_summons:
			break
		var s := spirit_scene.instantiate()
		get_parent().add_child(s)
		s.global_position = _planned_summon_positions[i]
		s.set("arena_left_x", arena_left_x)
		s.set("arena_right_x", arena_right_x)
		_active_spirits.append(s)


func _spawn_wolves() -> void:
	_spawn_ground_summon(wolf_scene, _active_wolves, max_active_wolves, 1 if health > max_health / 2 else 2)


func _spawn_spiders() -> void:
	_spawn_ground_summon(spider_scene, _active_spiders, max_active_spiders, 1 if health > max_health / 2 else 2)


func _spawn_golem() -> void:
	_spawn_ground_summon(golem_scene, _active_golems, max_active_golems, 1)


func _spawn_ground_summon(scene_res: PackedScene, list_ref: Array[Node], cap: int, desired: int) -> void:
	_prune_minion_lists_in_place()
	if scene_res == null or get_parent() == null:
		return
	var room: int = maxi(0, cap - list_ref.size())
	var count: int = mini(desired, room)
	for i in range(count):
		if _get_total_active_summons() >= max_total_summons:
			break
		var m := scene_res.instantiate()
		var pos: Vector2 = _planned_summon_positions[i % _planned_summon_positions.size()]
		var spawn_y: float = _resolve_floor_y_at_x(pos.x)
		get_parent().add_child(m)
		m.global_position = Vector2(pos.x, spawn_y)
		m.set("arena_left_x", arena_left_x)
		m.set("arena_right_x", arena_right_x)
		list_ref.append(m)


func _resolve_floor_y_at_x(x_pos: float) -> float:
	if get_world_2d() == null:
		return arena_floor_y
	var query := PhysicsRayQueryParameters2D.create(Vector2(x_pos, 490.0), Vector2(x_pos, 840.0), 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		return hit.position.y
	return arena_floor_y


func _prune_list_in_place(list_ref: Array[Node], check_dead: bool = false) -> void:
	for i in range(list_ref.size() - 1, -1, -1):
		var n: Node = list_ref[i]
		if not is_instance_valid(n) or (check_dead and bool(n.get("is_dead"))):
			list_ref.remove_at(i)


func _prune_minion_lists_in_place() -> void:
	_prune_list_in_place(_active_spirits, true)
	_prune_list_in_place(_active_wolves, true)
	_prune_list_in_place(_active_spiders, true)
	_prune_list_in_place(_active_golems, true)
	_prune_list_in_place(_active_projectiles, false)


func _get_total_active_summons() -> int:
	return _active_spirits.size() + _active_wolves.size() + _active_spiders.size() + _active_golems.size()


func take_damage(amount: int, source_x: float = NAN, from_ability: bool = false) -> void:
	if is_defeated or state == State.DEFEATED or amount <= 0:
		return
	var eff_source_x: float = global_position.x if is_nan(source_x) else source_x
	var applied_damage: int = amount
	if not from_ability and max_damage_per_hit > 0:
		var hit_cap: int = max_damage_per_hit
		var mgr := get_node_or_null("/root/ProgressionManager")
		if mgr != null and mgr.has_method("is_power_unlocked") and mgr.is_power_unlocked("power_sword"):
			hit_cap = int(round(float(hit_cap) * 1.25))
		applied_damage = mini(amount, hit_cap)
	health = maxi(0, health - applied_damage)
	_hurt_flash_timer = 0.16
	health_changed.emit(health, max_health)

	if health <= 0:
		_trigger_defeat()
		return

	if not is_instance_valid(_target_player):
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if is_instance_valid(player):
			_bind_player_respawn(player)
			_target_player = player

	# Never stun-lock or cancel active attacks / recovery when Kana attacks repeatedly
	if (state == State.IDLE or state == State.CHASE) and _hurt_stagger_cd <= 0.0:
		_hurt_stagger_cd = hurt_stagger_interval
		state = State.HURT
		_hurt_timer = 0.22
		var push_dir: float = -1.0 if global_position.x < eff_source_x else 1.0
		velocity.x = push_dir * 95.0
		_play_anim("hurt")
	elif state == State.IDLE:
		state = State.CHASE


func _trigger_defeat() -> void:
	if is_defeated:
		return
	is_defeated = true
	state = State.DEFEATED
	_is_executing_action = false
	velocity = Vector2.ZERO
	collision_layer = 0
	_hurt_flash_timer = 0.0
	_hide_telegraph()

	if animated_sprite != null:
		animated_sprite.modulate = Color.WHITE
	if arena_detection_area != null:
		arena_detection_area.set_deferred("monitoring", false)

	_cleanup_active_attacks_and_summons()

	if animated_sprite != null and animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("die"):
		animated_sprite.play("die")

	var mgr := get_node_or_null("/root/ProgressionManager")
	if mgr != null and mgr.has_method("award_enemy_xp"):
		mgr.award_enemy_xp(self, xp_category)

	boss_defeated.emit()


func _cleanup_active_attacks_and_summons() -> void:
	if is_instance_valid(_active_special_node) and _active_special_node.has_method("cancel_attack"):
		_active_special_node.cancel_attack()
	_active_special_node = null

	for proj in _active_projectiles:
		if is_instance_valid(proj) and proj.has_method("despawn_quietly"):
			proj.despawn_quietly()
	_active_projectiles.clear()

	for lst in [_active_spirits, _active_wolves, _active_spiders, _active_golems]:
		for minion in lst:
			if is_instance_valid(minion) and minion.has_method("dismiss_by_boss"):
				minion.dismiss_by_boss()
		lst.clear()

	if is_inside_tree():
		get_tree().call_group("boss_summons", "dismiss_by_boss")


func _hide_telegraph() -> void:
	if telegraph_visual != null:
		telegraph_visual.visible = false
		telegraph_visual.queue_redraw()


func _draw_telegraph_overlay() -> void:
	if telegraph_visual == null or state != State.PREPARE_ATTACK:
		return
	var ratio: float = clampf(1.0 - (_prepare_timer / maxf(_prepare_duration, 0.01)), 0.0, 1.0)
	if _current_attack == AttackType.MAGIC_ATTACK:
		var origin_local: Vector2 = Vector2(_facing_dir * 46.0, -70.0)
		var target_local: Vector2 = telegraph_visual.to_local(_planned_aim_target)
		var dir: Vector2 = (target_local - origin_local).normalized()
		if dir.length_squared() > 0.01:
			var col := Color(0.35, 1.0, 0.55, 0.35 + 0.5 * ratio)
			telegraph_visual.draw_line(origin_local, origin_local + dir * 720.0, col, 3.0)
			telegraph_visual.draw_circle(origin_local, 10.0 + ratio * 8.0, Color(0.45, 1.0, 0.65, 0.55))
	elif _current_attack != AttackType.SPECIAL_ATTACK:
		for pos in _planned_summon_positions:
			var local_p: Vector2 = telegraph_visual.to_local(pos)
			var col := Color(0.28, 0.98, 0.72, 0.45 + 0.45 * ratio)
			telegraph_visual.draw_arc(local_p, 26.0 + (1.0 - ratio) * 14.0, 0.0, TAU, 24, col, 3.0)


func _on_arena_body_entered(body: Node2D) -> void:
	if not is_defeated and body != null and body.is_in_group("player"):
		_target_player = body


func _on_arena_body_exited(body: Node2D) -> void:
	if body == _target_player and (state == State.IDLE or state == State.CHASE):
		if not _is_player_inside_arena(body):
			_target_player = null
