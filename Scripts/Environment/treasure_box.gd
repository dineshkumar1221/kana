class_name TreasureBox
extends Node2D
## Reusable treasure box node.
## Starts closed, plays its opening animation when the player enters its area,
## awards coins once, and remains open afterwards.

signal opened(box_node: TreasureBox, coin_amount: int)

@export var coin_reward: int = 20

var is_opened: bool = false

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var detection_area: Area2D = $Area2D


func _ready() -> void:
	add_to_group("treasure_boxes")
	if animated_sprite != null:
		if not animated_sprite.animation_finished.is_connected(_on_animated_sprite_animation_finished):
			animated_sprite.animation_finished.connect(_on_animated_sprite_animation_finished)
		animated_sprite.play("closed")
	if detection_area != null:
		detection_area.collision_layer = 0
		detection_area.collision_mask = 2
		detection_area.monitoring = true
		if not detection_area.body_entered.is_connected(_on_area_body_entered):
			detection_area.body_entered.connect(_on_area_body_entered)


func _on_area_body_entered(body: Node2D) -> void:
	if is_opened:
		return
	if body != null and body.is_in_group("player"):
		_open(body)


func _open(collector: Node = null) -> void:
	if is_opened:
		return
	is_opened = true
	if detection_area != null:
		detection_area.set_deferred("monitoring", false)
	if collector != null and collector.has_method("add_coins"):
		collector.add_coins(coin_reward)
	if animated_sprite != null and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation("open"):
		animated_sprite.play("open")
	elif animated_sprite != null and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation("opened"):
		animated_sprite.play("opened")
	opened.emit(self, coin_reward)


func _on_animated_sprite_animation_finished() -> void:
	if animated_sprite == null:
		return
	if animated_sprite.animation == "open" and animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation("opened"):
		animated_sprite.play("opened")
