class_name ThornHazard
extends Area2D
## Pixel-art forest bramble/crystal spike hazard. Supports static and cyclic modes.

enum CyclePhase {
	RETRACTED,
	TELEGRAPH,
	ACTIVE,
}

@export var contact_damage: int = 15
@export var bounce_velocity_y: float = -440.0
@export var cyclic: bool = false
@export var retracted_duration: float = 1.6
@export var telegraph_duration: float = 0.45
@export var active_duration: float = 1.4
@export var phase_offset: float = 0.0

var _phase: CyclePhase = CyclePhase.ACTIVE
var _cycle_timer: float = 0.0
var _base_sprite_y: float = -18.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_build_thorn_texture()
	if sprite != null:
		_base_sprite_y = sprite.position.y

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

	if cyclic:
		_init_cycle_from_offset()
	else:
		_apply_phase(CyclePhase.ACTIVE)


func _physics_process(delta: float) -> void:
	if not cyclic:
		if monitoring:
			_check_overlapping_players()
		return

	_cycle_timer -= delta
	while _cycle_timer <= 0.0:
		match _phase:
			CyclePhase.RETRACTED:
				_apply_phase(CyclePhase.TELEGRAPH)
				_cycle_timer += telegraph_duration
			CyclePhase.TELEGRAPH:
				_apply_phase(CyclePhase.ACTIVE)
				_cycle_timer += active_duration
			CyclePhase.ACTIVE:
				_apply_phase(CyclePhase.RETRACTED)
				_cycle_timer += retracted_duration

	if _phase == CyclePhase.ACTIVE and monitoring:
		_check_overlapping_players()


func _init_cycle_from_offset() -> void:
	var total: float = retracted_duration + telegraph_duration + active_duration
	if total <= 0.01:
		_apply_phase(CyclePhase.ACTIVE)
		return
	var t: float = fmod(maxf(0.0, phase_offset), total)
	if t < retracted_duration:
		_apply_phase(CyclePhase.RETRACTED)
		_cycle_timer = retracted_duration - t
	elif t < retracted_duration + telegraph_duration:
		_apply_phase(CyclePhase.TELEGRAPH)
		_cycle_timer = retracted_duration + telegraph_duration - t
	else:
		_apply_phase(CyclePhase.ACTIVE)
		_cycle_timer = total - t


func _apply_phase(new_phase: CyclePhase) -> void:
	_phase = new_phase
	match _phase:
		CyclePhase.RETRACTED:
			monitoring = false
			if collision_shape != null:
				collision_shape.set_deferred("disabled", true)
			if sprite != null:
				sprite.position.y = _base_sprite_y + 16.0
				sprite.modulate = Color(0.55, 0.72, 0.62, 0.5)
		CyclePhase.TELEGRAPH:
			monitoring = false
			if collision_shape != null:
				collision_shape.set_deferred("disabled", true)
			if sprite != null:
				sprite.position.y = _base_sprite_y + 9.0
				sprite.modulate = Color(1.0, 0.78, 0.36, 0.92)
		CyclePhase.ACTIVE:
			monitoring = true
			if collision_shape != null:
				collision_shape.set_deferred("disabled", false)
			if sprite != null:
				sprite.position.y = _base_sprite_y
				sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _on_body_entered(body: Node2D) -> void:
	_hurt_player(body)


func _check_overlapping_players() -> void:
	for body in get_overlapping_bodies():
		_hurt_player(body)


func _hurt_player(body: Node2D) -> void:
	if body == null or not body.is_in_group("player") or body.get("is_dead") == true:
		return
	if absf(body.global_position.x - global_position.x) > 70.0 or absf(body.global_position.y - global_position.y) > 48.0:
		return
	if body.has_method("take_damage"):
		body.take_damage(contact_damage, global_position.x, false, 0.55)
	if body is CharacterBody2D:
		var player := body as CharacterBody2D
		if player.velocity.y > bounce_velocity_y:
			player.velocity.y = bounce_velocity_y


func _build_thorn_texture() -> void:
	if sprite == null:
		return
	var w := 52
	var h := 18
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color(0.14, 0.08, 0.16, 1.0)
	var body_dark := Color(0.28, 0.52, 0.24, 1.0)
	var body_light := Color(0.46, 0.84, 0.34, 1.0)
	var tip_col := Color(0.95, 0.36, 0.42, 1.0)
	var spike_centers := [8, 20, 32, 44]
	for y in range(h):
		for x in range(w):
			if y >= h - 3:
				img.set_pixel(x, y, outline if (x == 0 or x == w - 1 or y == h - 1) else body_dark)
				continue
			for sc in spike_centers:
				var half_w := float(y) * 0.34
				var dx := absf(float(x) - float(sc))
				if dx <= half_w + 0.9:
					if dx > half_w - 0.1 or y == 0:
						img.set_pixel(x, y, outline)
					elif y <= 4:
						img.set_pixel(x, y, tip_col)
					elif x < sc:
						img.set_pixel(x, y, body_light)
					else:
						img.set_pixel(x, y, body_dark)
					break
	sprite.texture = ImageTexture.create_from_image(img)
