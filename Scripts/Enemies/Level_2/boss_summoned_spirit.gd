extends CharacterBody2D
## Summoned magical forest spirit from Level 2 Boss (Spirit Summon).
## Drifts smoothly toward Kana with limited health and a timed lifetime.

signal minion_removed

@export var max_health: int = 15
@export var move_speed: float = 135.0
@export var contact_damage: int = 10
@export var attack_cooldown: float = 0.95
@export var lifetime: float = 9.0
@export var arena_left_x: float = 50030.0
@export var arena_right_x: float = 53800.0
@export_enum("small", "medium", "large", "mini_boss", "level_2_boss") var xp_category: String = "small"

var health: int = 15
var is_dead: bool = false
var _life_timer: float = 0.0
var _hover_time: float = 0.0
var _attack_timer: float = 0.0
var _hurt_flash: float = 0.0
var _player: Node2D = null
var _fade_tween: Tween = null

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var damage_area: Area2D = $DamageArea


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss_summons")
	health = max_health
	collision_layer = 4
	collision_mask = 0
	if damage_area != null and not damage_area.body_entered.is_connected(_on_damage_area_body_entered):
		damage_area.body_entered.connect(_on_damage_area_body_entered)
	if animated_sprite != null:
		animated_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("float"):
			animated_sprite.play("float")
	_player = get_tree().get_first_node_in_group("player") as Node2D


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	_life_timer += delta
	_hover_time += delta
	if _life_timer >= lifetime:
		dismiss_by_boss()
		return

	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
	if _hurt_flash > 0.0:
		_hurt_flash = maxf(0.0, _hurt_flash - delta)
		if animated_sprite != null:
			animated_sprite.modulate = Color(1.6, 0.45, 0.45, 1.0) if _hurt_flash > 0.0 else Color.WHITE

	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D

	if is_instance_valid(_player) and _player.get("is_dead") != true:
		var target_pos: Vector2 = _player.global_position + Vector2(0.0, -48.0)
		var to_target: Vector2 = target_pos - global_position
		if to_target.length() > 8.0:
			var dir: Vector2 = to_target.normalized()
			velocity = dir * move_speed + Vector2(0.0, sin(_hover_time * 4.5) * 32.0)
		else:
			velocity = Vector2(0.0, sin(_hover_time * 4.5) * 24.0)
		if animated_sprite != null and absf(to_target.x) > 6.0:
			animated_sprite.flip_h = to_target.x < 0.0
	else:
		velocity = Vector2(0.0, sin(_hover_time * 3.5) * 24.0)

	move_and_slide()
	global_position.x = clampf(global_position.x, arena_left_x + 40.0, arena_right_x - 40.0)

	if _attack_timer <= 0.0 and damage_area != null:
		for body in damage_area.get_overlapping_bodies():
			if _try_damage_player(body):
				break


func take_damage(amount: int, _source_x: float = NAN) -> void:
	if is_dead or amount <= 0:
		return
	health = maxi(0, health - amount)
	_hurt_flash = 0.14
	if health <= 0:
		var mgr := get_node_or_null("/root/ProgressionManager")
		if mgr != null and mgr.has_method("award_enemy_xp"):
			mgr.award_enemy_xp(self, xp_category)
		dismiss_by_boss()


func dismiss_by_boss() -> void:
	if is_dead:
		return
	is_dead = true
	set_physics_process(false)
	collision_layer = 0
	if damage_area != null:
		damage_area.set_deferred("monitoring", false)
	minion_removed.emit()
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	if animated_sprite != null:
		_fade_tween.tween_property(animated_sprite, "modulate:a", 0.0, 0.25)
	_fade_tween.tween_callback(queue_free)


func _on_damage_area_body_entered(body: Node2D) -> void:
	if not is_dead and _attack_timer <= 0.0:
		_try_damage_player(body)


func _try_damage_player(body: Node) -> bool:
	if is_dead or _attack_timer > 0.0 or body == null:
		return false
	if body.is_in_group("player") and body.has_method("take_damage"):
		if body.get("is_dead") == true:
			return false
		_attack_timer = attack_cooldown
		body.take_damage(contact_damage, global_position.x)
		return true
	return false
