class_name Door
extends Node2D
## Reusable door node.
## Blocks the player while closed, and plays its opening animation and disables
## collision when the main character acquires a matching key.

signal opened

const DOOR_FRAMES: Array[Rect2] = [
	Rect2(125, 48, 45, 358),
	Rect2(386, 48, 80, 359),
	Rect2(683, 47, 99, 359),
	Rect2(980, 48, 135, 359),
	Rect2(1286, 48, 167, 359),
	Rect2(78, 575, 169, 354),
	Rect2(380, 575, 172, 354),
	Rect2(683, 575, 181, 354),
	Rect2(983, 575, 172, 354),
	Rect2(1287, 574, 184, 355),
]

@export var required_key_id: String = ""
@export var open_on_key_acquired: bool = true
@export var consume_key: bool = false
@export var frame_duration: float = 0.045

var is_open: bool = false
var _is_opening: bool = false
var _frame_index: int = 0
var _frame_timer: float = 0.0
var _hinge_left_x: float = -11.7
var _ground_y: float = 0.0
var _initialized: bool = false

var sprite: Sprite2D
var static_body: StaticBody2D
var collision_shape: CollisionShape2D


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	sprite = get_node_or_null("Sprite2D") as Sprite2D
	static_body = get_node_or_null("StaticBody2D") as StaticBody2D
	collision_shape = get_node_or_null("StaticBody2D/CollisionShape2D") as CollisionShape2D
	add_to_group("doors")
	set_process(true)
	if sprite != null:
		_hinge_left_x = sprite.position.x - (sprite.region_rect.size.x * sprite.scale.x) * 0.5
		_ground_y = sprite.position.y + (sprite.region_rect.size.y * sprite.scale.y) * 0.5
		_apply_frame(0)
	_check_existing_player_key()


func _process(delta: float) -> void:
	if not _is_opening:
		return
	_frame_timer += delta
	while _frame_timer >= frame_duration and _is_opening:
		_frame_timer -= frame_duration
		if _frame_index < DOOR_FRAMES.size() - 1:
			_frame_index += 1
			_apply_frame(_frame_index)
		else:
			_finish_opening()


func _check_existing_player_key() -> void:
	if not open_on_key_acquired:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("has_key") and player.has_key(required_key_id):
		if consume_key and player.has_method("consume_key"):
			if not player.consume_key(required_key_id):
				return
		open()


func on_player_key_acquired(player: Node = null, key_id: String = "") -> void:
	if is_open or _is_opening or not open_on_key_acquired:
		return
	if not required_key_id.is_empty() and key_id != required_key_id:
		return
	if consume_key and player != null and player.has_method("consume_key"):
		if not player.consume_key(required_key_id):
			return
	open()


func open(_source: Variant = null) -> void:
	_ensure_initialized()
	if is_open or _is_opening:
		return
	_is_opening = true
	_frame_index = 0
	_frame_timer = 0.0
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	if DOOR_FRAMES.size() <= 1:
		_finish_opening()


func _finish_opening() -> void:
	_is_opening = false
	is_open = true
	_apply_frame(DOOR_FRAMES.size() - 1)
	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	opened.emit()


func _apply_frame(index: int) -> void:
	if sprite == null or index < 0 or index >= DOOR_FRAMES.size():
		return
	var frame_rect: Rect2 = DOOR_FRAMES[index]
	sprite.region_enabled = true
	sprite.region_rect = frame_rect
	sprite.position.x = _hinge_left_x + (frame_rect.size.x * sprite.scale.x) * 0.5
	sprite.position.y = _ground_y - (frame_rect.size.y * sprite.scale.y) * 0.5
