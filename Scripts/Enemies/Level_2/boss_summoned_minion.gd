extends CharacterBody2D
## Ground minion controller for Boss Summons (Spirit Wolf, Spirit Spider, Stone Golem).
## Tracks Kana cleanly across the boss arena, executes telegraphed close-range attacks
## with clear cooldowns, stops processing immediately on death/expiry, and never reproduces.

signal minion_removed

enum State {
	SPAWN,
	CHASE,
	PREPARE_STRIKE,
	RECOVERY,
	HURT,
	DEAD,
}

@export var max_health: int = 25
@export var move_speed: float = 190.0
@export var attack_damage: int = 12
@export var attack_range: float = 60.0
@export var attack_cooldown: float = 1.25
@export var windup_duration: float = 0.28
@export var lifetime: float = 14.0
@export var arena_left_x: float = 50030.0
@export var arena_right_x: float = 53800.0
@export_enum("small", "medium", "large", "mini_boss", "level_2_boss") var xp_category: String = "medium"

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var health: int = 25
var is_dead: bool = false
var state: State = State.SPAWN

var _spawn_timer: float = 0.35
var _windup_timer: float = 0.0
var _recovery_timer: float = 0.0
var _attack_cd_timer: float = 0.5
var _hurt_timer: float = 0.0
var _hurt_flash: float = 0.0
var _life_timer: float = 0.0
var _player: Node2D = null
var _fade_tween: Tween = null

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var damage_area: Area2D = $DamageArea


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss_summons")
	health = max_health
	collision_layer = 4
	collision_mask = 1
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if animated_sprite != null:
		animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		animated_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
		_fade_tween = create_tween()
		_fade_tween.tween_property(animated_sprite, "modulate:a", 1.0, 0.3)
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("move"):
			animated_sprite.play("move")


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		if not is_on_floor():
			velocity.y += gravity * delta
			velocity.x = 0.0
			move_and_slide()
		else:
			set_physics_process(false)
		return

	if not is_on_floor():
		velocity.y += gravity * delta

	_life_timer += delta
	if _life_timer >= lifetime:
		dismiss_by_boss()
		return

	if _attack_cd_timer > 0.0:
		_attack_cd_timer = maxf(0.0, _attack_cd_timer - delta)
	if _hurt_flash > 0.0:
		_hurt_flash = maxf(0.0, _hurt_flash - delta)
		if animated_sprite != null and state != State.PREPARE_STRIKE:
			animated_sprite.modulate = Color(1.6, 0.45, 0.45, 1.0) if _hurt_flash > 0.0 else Color.WHITE

	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	match state:
		State.SPAWN:
			velocity.x = 0.0
			_spawn_timer -= delta
			if _spawn_timer <= 0.0:
				state = State.CHASE
		State.CHASE:
			_process_chase()
		State.PREPARE_STRIKE:
			velocity.x = 0.0
			_windup_timer -= delta
			if _windup_timer <= 0.0:
				_execute_strike()
		State.RECOVERY:
			velocity.x = 0.0
			_recovery_timer -= delta
			if _recovery_timer <= 0.0:
				state = State.CHASE
		State.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
			_hurt_timer -= delta
			if _hurt_timer <= 0.0:
				state = State.CHASE

	move_and_slide()
	global_position.x = clampf(global_position.x, arena_left_x + 36.0, arena_right_x - 36.0)


func _process_chase() -> void:
	if not is_instance_valid(_player) or _player.get("is_dead") == true:
		velocity.x = 0.0
		return

	var dx: float = _player.global_position.x - global_position.x
	var dy: float = absf(_player.global_position.y - global_position.y)
	if animated_sprite != null and absf(dx) > 6.0:
		animated_sprite.flip_h = dx < 0.0
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("move") and animated_sprite.animation != "move":
			animated_sprite.play("move")

	if absf(dx) <= attack_range and dy <= 90.0 and _attack_cd_timer <= 0.0:
		state = State.PREPARE_STRIKE
		_windup_timer = windup_duration
		velocity.x = 0.0
		if animated_sprite != null:
			animated_sprite.modulate = Color(1.25, 1.45, 0.9, 1.0)
		return

	if absf(dx) > attack_range * 0.55:
		velocity.x = signf(dx) * move_speed
	else:
		velocity.x = 0.0


func _execute_strike() -> void:
	if animated_sprite != null:
		animated_sprite.modulate = Color.WHITE
	if is_instance_valid(_player):
		var lunge_dir: float = 1.0 if _player.global_position.x >= global_position.x else -1.0
		velocity.x = lunge_dir * 95.0
	if not is_dead and damage_area != null:
		for body in damage_area.get_overlapping_bodies():
			if body.is_in_group("player") and body.has_method("take_damage"):
				if body.get("is_dead") != true:
					body.take_damage(attack_damage, global_position.x)
					break
	_attack_cd_timer = attack_cooldown
	_recovery_timer = 0.35
	state = State.RECOVERY


func take_damage(amount: int, source_x: float = NAN) -> void:
	if is_dead or state == State.DEAD or amount <= 0:
		return
	var eff_source_x: float = global_position.x if is_nan(source_x) else source_x
	health = maxi(0, health - amount)
	_hurt_flash = 0.16
	if health <= 0:
		var mgr := get_node_or_null("/root/ProgressionManager")
		if mgr != null and mgr.has_method("award_enemy_xp"):
			mgr.award_enemy_xp(self, xp_category)
		dismiss_by_boss()
		return
	if state == State.CHASE or state == State.RECOVERY:
		state = State.HURT
		_hurt_timer = 0.25
		var push_dir: float = -1.0 if global_position.x < eff_source_x else 1.0
		velocity.x = push_dir * 125.0


func dismiss_by_boss() -> void:
	if is_dead or state == State.DEAD:
		return
	is_dead = true
	state = State.DEAD
	collision_layer = 0
	if damage_area != null:
		damage_area.set_deferred("monitoring", false)
	minion_removed.emit()
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	if animated_sprite != null:
		animated_sprite.modulate = Color.WHITE
		_fade_tween.tween_property(animated_sprite, "modulate:a", 0.0, 0.3)
	_fade_tween.tween_callback(queue_free)
