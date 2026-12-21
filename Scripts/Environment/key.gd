class_name CollectibleKey
extends Node2D
## Reusable collectible key node.
## Floats at its placed position without gravity and disappears when touched by the player.

signal collected(key_node: CollectibleKey)

@export var key_id: String = ""
@export var bob_amplitude: float = 4.0
@export var bob_speed: float = 2.6

var _collected: bool = false
var _time: float = 0.0
var _sprite_base_pos: Vector2 = Vector2.ZERO

@onready var sprite: Sprite2D = $Sprite2D
@onready var area: Area2D = $Area2D


func _ready() -> void:
	add_to_group("keys")
	if sprite != null:
		_sprite_base_pos = sprite.position
	if area != null:
		area.collision_layer = 0
		area.collision_mask = 2
		area.monitoring = true
		if not area.body_entered.is_connected(_on_area_body_entered):
			area.body_entered.connect(_on_area_body_entered)


func _process(delta: float) -> void:
	if _collected or sprite == null or bob_amplitude <= 0.0:
		return
	_time += delta
	sprite.position.y = _sprite_base_pos.y + sin(_time * bob_speed) * bob_amplitude


func _on_area_body_entered(body: Node2D) -> void:
	if _collected:
		return
	if body.is_in_group("player"):
		_collect(body)


func _collect(collector: Node = null) -> void:
	if _collected:
		return
	_collected = true
	if area != null:
		area.set_deferred("monitoring", false)
	if collector != null and collector.has_method("collect_key"):
		collector.collect_key(key_id)
	else:
		get_tree().call_group("doors", "on_player_key_acquired", collector, key_id)
	collected.emit(self)
	queue_free()
