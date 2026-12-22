extends Node2D
## Forest Eruption zone for Level 2 Boss Special Attack.
## Shows an unmistakable warning indicator before erupting into forest crystals,
## with safe area outside the target slice and clean automatic expiry.

@export var zone_width: float = 700.0
@export var zone_height: float = 175.0
@export var damage: int = 25
@export var warning_duration: float = 1.05
@export var active_duration: float = 0.55

var _elapsed: float = 0.0
var _erupted: bool = false
var _cancelled: bool = false
var _hit_player_this_eruption: bool = false
var _overlap_check_timer: float = 0.0

@onready var warning_visual: ColorRect = $WarningVisual
@onready var border_top: ColorRect = $WarningBorderTop
@onready var crystal_left: AnimatedSprite2D = $CrystalLeft
@onready var crystal_center: AnimatedSprite2D = $CrystalCenter
@onready var crystal_right: AnimatedSprite2D = $CrystalRight
@onready var damage_area: Area2D = $DamageArea
@onready var damage_shape: CollisionShape2D = $DamageArea/CollisionShape2D


func _ready() -> void:
	_apply_dimensions()
	damage_area.monitoring = false
	if not damage_area.body_entered.is_connected(_on_damage_area_body_entered):
		damage_area.body_entered.connect(_on_damage_area_body_entered)
	for spr in [crystal_left, crystal_center, crystal_right]:
		if spr != null:
			spr.visible = false
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_update_warning_visual()


func _apply_dimensions() -> void:
	var half_w: float = zone_width * 0.5
	if warning_visual != null:
		warning_visual.position = Vector2(-half_w, -zone_height)
		warning_visual.size = Vector2(zone_width, zone_height)
	if border_top != null:
		border_top.position = Vector2(-half_w, -zone_height)
		border_top.size = Vector2(zone_width, 5.0)
	if damage_shape != null and damage_shape.shape is RectangleShape2D:
		var rect := damage_shape.shape as RectangleShape2D
		var target_size := Vector2(zone_width - 28.0, zone_height - 16.0)
		if rect.size != target_size:
			var dup := rect.duplicate() as RectangleShape2D
			dup.size = target_size
			damage_shape.shape = dup
		damage_shape.position = Vector2(0.0, -(zone_height - 16.0) * 0.5)


func _physics_process(delta: float) -> void:
	if _cancelled:
		return
	_elapsed += delta

	if not _erupted:
		_update_warning_visual()
		if _elapsed >= warning_duration:
			_trigger_eruption()
	else:
		if not _hit_player_this_eruption:
			_overlap_check_timer -= delta
			if _overlap_check_timer <= 0.0:
				_overlap_check_timer = 0.08
				for body in damage_area.get_overlapping_bodies():
					_try_hit_player(body)
		if _elapsed >= warning_duration + active_duration:
			cancel_attack()


func _update_warning_visual() -> void:
	var ratio: float = clampf(_elapsed / maxf(warning_duration, 0.01), 0.0, 1.0)
	var blink: float = 0.5 + 0.5 * sin(_elapsed * (12.0 + ratio * 16.0))
	if warning_visual != null:
		warning_visual.color = Color(0.18, 0.95, 0.52, 0.14 + 0.24 * ratio * blink)
	if border_top != null:
		border_top.color = Color(0.45, 1.0, 0.72, 0.55 + 0.45 * blink)


func _trigger_eruption() -> void:
	_erupted = true
	_overlap_check_timer = 0.0
	if warning_visual != null:
		warning_visual.color = Color(0.18, 1.0, 0.55, 0.36)
	if border_top != null:
		border_top.visible = false
	for spr in [crystal_left, crystal_center, crystal_right]:
		if spr != null:
			spr.visible = true
			if spr.sprite_frames and spr.sprite_frames.has_animation("erupt"):
				spr.play("erupt")
	damage_area.monitoring = true
	for body in damage_area.get_overlapping_bodies():
		_try_hit_player(body)


func _on_damage_area_body_entered(body: Node2D) -> void:
	if _erupted and not _cancelled and not _hit_player_this_eruption:
		_try_hit_player(body)


func _try_hit_player(body: Node) -> void:
	if body == null or _hit_player_this_eruption or _cancelled:
		return
	if body.is_in_group("player") and body.has_method("take_damage"):
		if body.get("is_dead") == true:
			return
		_hit_player_this_eruption = true
		body.take_damage(damage, global_position.x)


func cancel_attack() -> void:
	if _cancelled:
		return
	_cancelled = true
	set_physics_process(false)
	if damage_area != null:
		damage_area.set_deferred("monitoring", false)
	queue_free()
