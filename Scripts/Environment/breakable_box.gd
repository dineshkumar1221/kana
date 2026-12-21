class_name BreakableBox
extends StaticBody2D
## Breakable wooden box obstacle placed across Level 1.
## Stays solid on contact, breaks in one sword strike (one box per swing),
## and drops a heart, 1-5 random coins, or nothing.

enum RewardType {
	AUTO,
	HEART,
	COINS,
	NONE,
}

@export var max_health: int = 25
@export var reward_type: RewardType = RewardType.AUTO
@export_range(0.0, 1.0, 0.05) var heart_chance: float = 0.30
@export_range(0.0, 1.0, 0.05) var coin_chance: float = 0.45
@export var min_coins: int = 1
@export var max_coins: int = 5
@export var heart_scene: PackedScene = preload("res://Scenes/Environment/HeartPickup.tscn")
@export var coin_scene: PackedScene = preload("res://Scenes/Environment/Coin.tscn")
@export var reward_spawn_offset: Vector2 = Vector2(0.0, -38.0)

var health: int = 25
var _is_breaking: bool = false
var _reward_spawned: bool = false
var _last_hit_source_x: float = 0.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	add_to_group("breakables")
	collision_layer = 33
	collision_mask = 0
	health = max_health
	if animated_sprite != null:
		animated_sprite.play("idle")
		if not animated_sprite.animation_finished.is_connected(_on_animation_finished):
			animated_sprite.animation_finished.connect(_on_animation_finished)


func take_damage(amount: int, source_x: float = global_position.x) -> void:
	if _is_breaking or amount <= 0:
		return
	_last_hit_source_x = source_x
	health = 0
	_start_break()


func _start_break() -> void:
	if _is_breaking:
		return
	_is_breaking = true
	collision_layer = 0
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	_spawn_reward()
	if animated_sprite != null and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation("break"):
		animated_sprite.play("break")
	else:
		queue_free()


func _pick_reward_type() -> RewardType:
	if reward_type != RewardType.AUTO:
		return reward_type
	var roll: float = randf()
	if roll < heart_chance:
		return RewardType.HEART
	if roll < heart_chance + coin_chance:
		return RewardType.COINS
	return RewardType.NONE


func _get_reward_parent() -> Node:
	var p: Node = get_parent()
	if p != null and p.name == "Boxes" and p.get_parent() != null:
		return p.get_parent()
	if p != null:
		return p
	return get_tree().current_scene


func _spawn_reward() -> void:
	if _reward_spawned:
		return
	_reward_spawned = true

	var chosen: RewardType = _pick_reward_type()
	if chosen == RewardType.NONE:
		return

	var target_parent := _get_reward_parent()
	if target_parent == null:
		return
	var spawn_pos := global_position + reward_spawn_offset

	if chosen == RewardType.HEART:
		if heart_scene == null:
			return
		var heart := heart_scene.instantiate() as Node2D
		if heart == null:
			return
		if "pop_direction" in heart:
			heart.pop_direction = 1.0 if global_position.x >= _last_hit_source_x else -1.0
		heart.position = target_parent.to_local(spawn_pos) if target_parent is Node2D else spawn_pos
		target_parent.call_deferred("add_child", heart)
	elif chosen == RewardType.COINS:
		if coin_scene == null:
			return
		var low: int = clampi(min_coins, 1, 5)
		var high: int = clampi(maxi(low, max_coins), low, 5)
		var count: int = randi_range(low, high)
		for i in range(count):
			var coin := coin_scene.instantiate() as Node2D
			if coin == null:
				continue
			var spread_t: float = 0.0 if count == 1 else (float(i) / float(count - 1)) * 2.0 - 1.0
			var vx: float = spread_t * 115.0 + randf_range(-20.0, 20.0)
			var vy: float = randf_range(-340.0, -250.0)
			if coin.has_method("launch_drop"):
				coin.launch_drop(Vector2(vx, vy))
			coin.position = (target_parent.to_local(spawn_pos) if target_parent is Node2D else spawn_pos) + Vector2(spread_t * 8.0, 0.0)
			target_parent.call_deferred("add_child", coin)


func _on_animation_finished() -> void:
	if _is_breaking and animated_sprite != null and animated_sprite.animation == "break":
		queue_free()
