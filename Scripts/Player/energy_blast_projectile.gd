extends Area2D
## Green and cyan pixel-art Energy Blast projectile fired by Kana.
## Supports both Power 1 (Energy Blast: 15 DMG) and Power 4 (Enhanced Energy Blast: 25 DMG).
## Never damages Kana, never passes through an enemy without applying damage, and cleans up safely.

@export var speed: float = 580.0
@export var damage: int = 15
@export var max_distance: float = 720.0
@export var max_lifetime: float = 1.8
@export var is_enhanced: bool = false

var direction: Vector2 = Vector2.RIGHT
var shooter: Node = null

var _traveled: float = 0.0
var _life_timer: float = 0.0
var _anim_time: float = 0.0
var _hit_triggered: bool = false

@onready var blast_sprite: Sprite2D = $BlastSprite
@onready var trail_particles: CPUParticles2D = $TrailParticles
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 69 # World (1) + Enemies (4) + DragonBoss (64); excludes Player (2)
	monitoring = true
	monitorable = false
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	_build_pixel_art_texture()
	_apply_tier_visuals()


func setup(p_direction: Vector2, p_damage: int, p_enhanced: bool, p_shooter: Node = null) -> void:
	direction = p_direction.normalized() if p_direction.length_squared() > 0.001 else Vector2.RIGHT
	damage = p_damage
	is_enhanced = p_enhanced
	shooter = p_shooter
	if is_node_ready():
		_build_pixel_art_texture()
		_apply_tier_visuals()
		call_deferred("_check_initial_overlaps")


func _check_initial_overlaps() -> void:
	if _hit_triggered or not monitoring:
		return
	for body in get_overlapping_bodies():
		_on_body_entered(body)
		if _hit_triggered:
			break


func _apply_tier_visuals() -> void:
	var dir_angle: float = direction.angle()
	if blast_sprite != null:
		blast_sprite.rotation = dir_angle
		blast_sprite.scale = Vector2(1.45, 1.45) if is_enhanced else Vector2(1.0, 1.0)
	if collision_shape != null and collision_shape.shape is CircleShape2D:
		var c := (collision_shape.shape as CircleShape2D).duplicate() as CircleShape2D
		c.radius = 21.0 if is_enhanced else 15.0
		collision_shape.shape = c
	if trail_particles != null:
		trail_particles.amount = 24 if is_enhanced else 14
		trail_particles.direction = -direction
		trail_particles.scale_amount_max = 5.5 if is_enhanced else 3.5


func _physics_process(delta: float) -> void:
	if _hit_triggered:
		return
	_life_timer += delta
	_anim_time += delta
	if _life_timer >= max_lifetime:
		_despawn_quietly()
		return

	var step: Vector2 = direction * speed * delta
	position += step
	_traveled += step.length()

	if blast_sprite != null:
		var base_s: float = 1.45 if is_enhanced else 1.0
		var pulse: float = 1.0 + sin(_anim_time * 24.0) * 0.08
		blast_sprite.scale = Vector2(base_s * pulse, base_s * (2.0 - pulse))

	if not _hit_triggered:
		for body in get_overlapping_bodies():
			_on_body_entered(body)
			if _hit_triggered:
				break

	if _traveled >= max_distance and not _hit_triggered:
		_spawn_impact_fx(false)
		_despawn_quietly()


func _on_body_entered(body: Node) -> void:
	if _hit_triggered or body == null or body == shooter:
		return
	if body.is_in_group("player"):
		return
	if body.is_in_group("enemies"):
		if body.get("is_dead") == true:
			return
		var applied: bool = false
		var mgr := get_node_or_null("/root/ProgressionManager")
		if mgr != null and mgr.has_method("apply_ability_damage"):
			applied = mgr.apply_ability_damage(body, damage, global_position.x)
		elif body.has_method("take_damage"):
			body.take_damage(damage, global_position.x)
			applied = true
		if applied:
			_hit_triggered = true
			_spawn_impact_fx(true)
			_despawn_quietly()
		return

	# Solid wall / ground / door impact.
	_hit_triggered = true
	_spawn_impact_fx(false)
	_despawn_quietly()


func _spawn_impact_fx(hit_enemy: bool) -> void:
	if get_parent() == null:
		return
	var burst := CPUParticles2D.new()
	burst.z_index = 12
	burst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = 26 if is_enhanced else (16 if hit_enemy else 10)
	burst.lifetime = 0.38 if is_enhanced else 0.28
	burst.spread = 180.0
	burst.gravity = Vector2.ZERO
	burst.initial_velocity_min = 65.0 if is_enhanced else 45.0
	burst.initial_velocity_max = 195.0 if is_enhanced else 135.0
	burst.scale_amount_min = 3.0 if is_enhanced else 2.0
	burst.scale_amount_max = 6.5 if is_enhanced else 4.0
	burst.color = Color(0.55, 1.0, 0.88, 1.0) if is_enhanced else Color(0.32, 0.96, 0.65, 1.0)
	burst.global_position = global_position
	get_parent().add_child(burst)
	burst.emitting = true
	var t := burst.create_tween()
	t.tween_interval(0.55)
	t.tween_callback(burst.queue_free)

	if is_enhanced and hit_enemy:
		var ring := _ImpactRing.new()
		ring.z_index = 11
		ring.global_position = global_position
		get_parent().add_child(ring)


func _despawn_quietly() -> void:
	_hit_triggered = true
	set_physics_process(false)
	set_deferred("monitoring", false)
	queue_free()


func _build_pixel_art_texture() -> void:
	if blast_sprite == null:
		return
	var w := 30
	var h := 18
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outer := Color(0.10, 0.72, 0.38, 0.85)
	var mid := Color(0.24, 0.96, 0.62, 1.0)
	var cyan := Color(0.45, 1.0, 0.94, 1.0)
	var core := Color(0.92, 1.0, 0.96, 1.0)
	if is_enhanced:
		outer = Color(0.14, 0.85, 0.56, 0.92)
		mid = Color(0.34, 1.0, 0.82, 1.0)
		cyan = Color(0.68, 1.0, 0.98, 1.0)

	var cx := 18.0
	var cy := 8.5
	for y in range(h):
		for x in range(w):
			var dx := float(x) - cx
			var dy := float(y) - cy
			# Trailing comet wake on left side
			var dist := Vector2(dx / (9.5 if dx < 0.0 else 6.5), dy / 6.8).length()
			if dist <= 1.0:
				if dist < 0.38:
					img.set_pixel(x, y, core)
				elif dist < 0.62:
					img.set_pixel(x, y, cyan)
				elif dist < 0.85:
					img.set_pixel(x, y, mid)
				else:
					img.set_pixel(x, y, outer)
			elif x < 16 and absf(dy) <= (float(x) / 16.0) * 4.2 and (x + y) % 2 == 0:
				img.set_pixel(x, y, mid if x > 9 else outer)

	blast_sprite.texture = ImageTexture.create_from_image(img)


class _ImpactRing extends Node2D:
	var _t: float = 0.0
	const DURATION := 0.24

	func _process(delta: float) -> void:
		_t += delta
		if _t >= DURATION:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var r: float = _t / DURATION
		var rad: float = lerpf(10.0, 44.0, r)
		var col := Color(0.45, 1.0, 0.85, (1.0 - r) * 0.9)
		draw_arc(Vector2.ZERO, rad, 0.0, TAU, 24, col, 3.5)
