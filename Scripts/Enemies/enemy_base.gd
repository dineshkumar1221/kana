class_name EnemyBase
extends CharacterBody2D
## Base class for Level 1 enemies sharing HealthComponent, player detection,
## contact damage, hurt feedback, and safe removal after defeat.

signal health_changed(new_health: int, max_health: int)
signal died

@export var max_health: int = 50
@export var patrol_speed: float = 80.0
@export var chase_speed: float = 130.0
@export var patrol_distance: float = 100.0
@export var contact_damage: int = 15
@export var attack_cooldown: float = 0.8
@export_enum("small", "medium", "large", "mini_boss", "level_2_boss") var xp_category: String = "medium"
@export var xp_reward_override: int = -1

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var health: int = 50
var is_dead: bool = false
var spawn_position: Vector2
var target_player: Node2D = null

var _hurt_flash_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _removal_started: bool = false

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var detection_area: Area2D = $DetectionArea
@onready var damage_area: Area2D = $DamageArea
var health_component: HealthComponent


func _ready() -> void:
	add_to_group("enemies")
	spawn_position = global_position
	_ensure_health_component()
	detection_area.body_entered.connect(_on_detection_area_body_entered)
	detection_area.body_exited.connect(_on_detection_area_body_exited)
	damage_area.body_entered.connect(_on_damage_area_body_entered)
	animated_sprite.animation_finished.connect(_on_base_animation_finished)
	_on_enemy_ready()


func _ensure_health_component() -> void:
	health_component = get_node_or_null("HealthComponent") as HealthComponent
	if health_component == null:
		health_component = HealthComponent.new()
		health_component.name = "HealthComponent"
		add_child(health_component)
	health_component.setup(max_health, 0.0)
	health = health_component.health
	if not health_component.health_changed.is_connected(_on_health_component_changed):
		health_component.health_changed.connect(_on_health_component_changed)
	if not health_component.defeated.is_connected(_on_health_component_defeated):
		health_component.defeated.connect(_on_health_component_defeated)


func _tick_shared_timers(delta: float) -> void:
	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer = maxf(0.0, _attack_cooldown_timer - delta)
	if _hurt_flash_timer > 0.0:
		_hurt_flash_timer = maxf(0.0, _hurt_flash_timer - delta)
		animated_sprite.modulate = Color(1.6, 0.45, 0.45, 1.0) if _hurt_flash_timer > 0.0 else Color.WHITE


func _process_contact_damage() -> void:
	if is_dead or not _can_deal_contact_damage():
		return
	for body in damage_area.get_overlapping_bodies():
		_try_damage_player(body, contact_damage)


func take_damage(amount: int, source_x: float = global_position.x, _from_ability: bool = false) -> void:
	if is_dead or health_component == null:
		return
	if not health_component.take_damage(amount, source_x):
		return
	if not is_dead:
		_on_enemy_hurt(source_x)


func _disable_combat_areas() -> void:
	collision_layer = 0
	damage_area.set_deferred("monitoring", false)
	detection_area.set_deferred("monitoring", false)
	var fire_area := get_node_or_null("FireBreathArea") as Area2D
	if fire_area != null:
		fire_area.set_deferred("monitoring", false)


func _try_damage_player(body: Node, dmg: int) -> bool:
	if is_dead or dmg <= 0:
		return false
	if body.is_in_group("player") and body.has_method("take_damage"):
		if body.get("is_dead") == true:
			return false
		body.take_damage(dmg, global_position.x)
		return true
	return false


func _on_health_component_changed(new_health: int, p_max_health: int) -> void:
	health = new_health
	health_changed.emit(new_health, p_max_health)


func _on_health_component_defeated() -> void:
	if is_dead:
		return
	is_dead = true
	velocity.x = 0.0
	_hurt_flash_timer = 0.0
	animated_sprite.modulate = Color.WHITE
	_disable_combat_areas()
	_on_enemy_defeated()
	grant_defeat_xp()
	died.emit()

	if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("dead"):
		animated_sprite.play("dead")
	else:
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("idle"):
			animated_sprite.play("idle")
		_start_safe_removal()


func _start_safe_removal() -> void:
	if _removal_started:
		return
	_removal_started = true
	var tween := create_tween()
	tween.tween_property(animated_sprite, "modulate:a", 0.0, 0.35)
	tween.tween_callback(queue_free)


func _on_detection_area_body_entered(body: Node2D) -> void:
	if not is_dead and body.is_in_group("player"):
		target_player = body


func _on_detection_area_body_exited(body: Node2D) -> void:
	if body == target_player:
		target_player = null


func _on_damage_area_body_entered(body: Node2D) -> void:
	if not is_dead and _can_deal_contact_damage():
		_try_damage_player(body, contact_damage)


func _on_base_animation_finished() -> void:
	if is_dead and animated_sprite.animation == "dead":
		_start_safe_removal()
		return
	_on_enemy_animation_finished()


func grant_defeat_xp() -> int:
	if has_meta("_xp_awarded") and bool(get_meta("_xp_awarded")):
		return 0
	var mgr := get_node_or_null("/root/ProgressionManager")
	if mgr != null and mgr.has_method("award_enemy_xp"):
		return mgr.award_enemy_xp(self, xp_category, xp_reward_override)
	return 0


# Virtual hooks overridden by subclasses.
func _on_enemy_ready() -> void:
	pass


func _can_deal_contact_damage() -> bool:
	return true


func _on_enemy_hurt(_source_x: float) -> void:
	pass


func _on_enemy_defeated() -> void:
	pass


func _on_enemy_animation_finished() -> void:
	pass
