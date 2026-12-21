class_name RuneBridge
extends Node2D
## Ancient emerald rune switch that materializes and extends a multi-tile
## Level 1 grass bridge across a wide chasm when Kana steps on or strikes it.

signal activated

const LEVEL1_TILES_TEX: Texture2D = preload("res://Assets/Tilesets/Level_1/tiles for level one.png")
const TILE_REGION := Rect2(1036, 33, 121, 63)

@export var bridge_tiles: int = 6
@export var bridge_start_offset: Vector2 = Vector2(59.0, 29.0)
@export var extend_duration: float = 0.85

var is_activated: bool = false

@onready var rune_pad: Area2D = $RunePad
@onready var rune_sprite: Sprite2D = $RunePad/Sprite2D
@onready var bridge_body: StaticBody2D = $BridgeBody
@onready var bridge_visuals: Node2D = $BridgeBody/Visuals
@onready var bridge_shape: CollisionShape2D = $BridgeBody/CollisionShape2D


func _ready() -> void:
	_build_rune_texture()
	_build_bridge_geometry()
	_set_bridge_active(false)

	if rune_pad != null:
		rune_pad.collision_layer = 0
		rune_pad.collision_mask = 2
		rune_pad.monitoring = true
		if not rune_pad.body_entered.is_connected(_on_rune_pad_body_entered):
			rune_pad.body_entered.connect(_on_rune_pad_body_entered)


func _on_rune_pad_body_entered(body: Node2D) -> void:
	if is_activated or body == null or not body.is_in_group("player"):
		return
	activate()


func activate() -> void:
	if is_activated:
		return
	is_activated = true
	if rune_pad != null:
		rune_pad.set_deferred("monitoring", false)
	if rune_sprite != null:
		rune_sprite.modulate = Color(0.55, 1.0, 0.82, 1.0)
		rune_sprite.position.y += 3.0

	_set_bridge_active(true)
	if bridge_visuals != null:
		bridge_visuals.scale.x = 0.05
		bridge_visuals.modulate.a = 0.25
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(bridge_visuals, "scale:x", 1.0, extend_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(bridge_visuals, "modulate:a", 1.0, extend_duration * 0.6)
	activated.emit()


func _set_bridge_active(enabled: bool) -> void:
	if bridge_shape != null:
		bridge_shape.set_deferred("disabled", not enabled)
	if bridge_visuals != null:
		bridge_visuals.visible = enabled


func _build_bridge_geometry() -> void:
	var tile_w := 118.0
	var total_w := float(maxi(1, bridge_tiles)) * tile_w
	if bridge_body != null:
		bridge_body.collision_layer = 1
		bridge_body.collision_mask = 0
		bridge_body.position = bridge_start_offset
	if bridge_shape != null:
		bridge_shape.position = Vector2(total_w * 0.5, 0.0)
		var rect := RectangleShape2D.new()
		rect.size = Vector2(total_w, 57.0)
		bridge_shape.shape = rect
	if bridge_visuals != null:
		for ch in bridge_visuals.get_children():
			ch.queue_free()
		for i in range(maxi(1, bridge_tiles)):
			var sp := Sprite2D.new()
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sp.texture = LEVEL1_TILES_TEX
			sp.centered = false
			sp.region_enabled = true
			sp.region_rect = TILE_REGION
			sp.position = Vector2(float(i) * tile_w - 1.5, -28.0)
			bridge_visuals.add_child(sp)


func _build_rune_texture() -> void:
	if rune_sprite == null:
		return
	var w := 36
	var h := 12
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var border := Color(0.14, 0.16, 0.2, 1.0)
	var stone := Color(0.36, 0.42, 0.46, 1.0)
	var rune_gold := Color(0.95, 0.80, 0.28, 1.0)
	for y in range(h):
		for x in range(w):
			var pad := 0 if y >= 6 else 4
			if x >= pad and x < w - pad:
				var is_edge := (y == 0 or y == h - 1 or x == pad or x == w - pad - 1)
				var col := border if is_edge else stone
				if y >= 2 and y <= 5 and x >= 9 and x <= w - 10:
					col = rune_gold
				img.set_pixel(x, y, col)
	rune_sprite.texture = ImageTexture.create_from_image(img)
