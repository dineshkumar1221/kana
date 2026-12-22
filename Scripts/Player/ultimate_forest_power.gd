extends Node2D
## Power 5 – Ultimate Forest Power controller/visuals.
## 3 phases: (1) Preparation + ground area telegraph, (2) Forest Energy eruption dealing
## 35 DMG strictly within intended radius, (3) Recovery & clean fade.

signal phase_finished

@export var radius: float = 230.0
@export var damage: int = 35
@export var prep_duration: float = 0.42
@export var active_duration: float = 0.38
@export var recovery_duration: float = 0.25

var shooter: Node = null

var _elapsed: float = 0.0
var _phase: int = 0 # 0=prep, 1=erupt, 2=recover, 3=done
var _hit_enemies: Array[Node] = []
var _detect_area: Area2D = null


func setup(p_shooter: Node, p_damage: int = 35, p_radius: float = 230.0) -> void:
	shooter = p_shooter
	damage = p_damage
	radius = p_radius


func _ready() -> void:
	z_index = 10
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_detect_area = Area2D.new()
	_detect_area.collision_layer = 0
	_detect_area.collision_mask = 68 # Enemies (4) + DragonBoss (64)
	_detect_area.monitoring = true
	_detect_area.monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	_detect_area.add_child(shape)
	add_child(_detect_area)
	_spawn_prep_particles()


func _process(delta: float) -> void:
	_elapsed += delta
	if is_instance_valid(shooter) and shooter is Node2D:
		global_position = (shooter as Node2D).global_position + Vector2(0.0, -48.0)

	if _phase == 0:
		if _elapsed >= prep_duration:
			_phase = 1
			_elapsed = 0.0
			_trigger_eruption()
	elif _phase == 1:
		_apply_radius_damage()
		if _elapsed >= active_duration:
			_phase = 2
			_elapsed = 0.0
	elif _phase == 2:
		if _elapsed >= recovery_duration:
			_phase = 3
			phase_finished.emit()
			queue_free()
			return

	queue_redraw()


func _trigger_eruption() -> void:
	_apply_radius_damage()
	var burst := CPUParticles2D.new()
	burst.z_index = 11
	burst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.amount = 48
	burst.lifetime = 0.52
	burst.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = radius * 0.45
	burst.spread = 180.0
	burst.gravity = Vector2(0, -35)
	burst.initial_velocity_min = 95.0
	burst.initial_velocity_max = 260.0
	burst.scale_amount_min = 3.0
	burst.scale_amount_max = 7.0
	burst.color = Color(0.32, 1.0, 0.70, 1.0)
	add_child(burst)
	burst.emitting = true


func _spawn_prep_particles() -> void:
	var gather := CPUParticles2D.new()
	gather.z_index = 11
	gather.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gather.one_shot = true
	gather.amount = 24
	gather.lifetime = prep_duration
	gather.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	gather.emission_sphere_radius = radius * 0.85
	gather.radial_accel_min = -180.0
	gather.radial_accel_max = -95.0
	gather.gravity = Vector2.ZERO
	gather.scale_amount_min = 2.0
	gather.scale_amount_max = 4.5
	gather.color = Color(0.55, 1.0, 0.85, 0.9)
	add_child(gather)
	gather.emitting = true


func _apply_radius_damage() -> void:
	if _detect_area == null:
		return
	var mgr := get_node_or_null("/root/ProgressionManager")
	for body in _detect_area.get_overlapping_bodies():
		if body == null or body == shooter or (body in _hit_enemies):
			continue
		if body.is_in_group("player") or not body.is_in_group("enemies"):
			continue
		if body.get("is_dead") == true:
			continue
		# Strict radius verification so enemies outside the visual circle never get hit.
		if body is Node2D and (body as Node2D).global_position.distance_to(global_position) > radius + 68.0:
			continue
		var ok: bool = false
		if mgr != null and mgr.has_method("apply_ability_damage"):
			ok = mgr.apply_ability_damage(body, damage, global_position.x)
		elif body.has_method("take_damage"):
			body.take_damage(damage, global_position.x)
			ok = true
		if ok:
			_hit_enemies.append(body)


func _draw() -> void:
	if _phase == 0:
		var t: float = clampf(_elapsed / maxf(prep_duration, 0.01), 0.0, 1.0)
		var blink: float = 0.55 + 0.45 * sin(_elapsed * 22.0)
		draw_circle(Vector2.ZERO, radius * t, Color(0.20, 0.95, 0.55, 0.14 + 0.12 * t))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.42, 1.0, 0.72, (0.45 + 0.5 * t) * blink), 3.5)
		draw_arc(Vector2.ZERO, radius * (0.4 + 0.6 * t), 0.0, TAU, 36, Color(0.70, 1.0, 0.92, 0.75), 2.0)
	elif _phase == 1:
		var t1: float = clampf(_elapsed / maxf(active_duration, 0.01), 0.0, 1.0)
		var wave_r: float = lerpf(radius * 0.25, radius, minf(1.0, t1 * 1.4))
		draw_circle(Vector2.ZERO, wave_r, Color(0.28, 1.0, 0.66, 0.34 * (1.0 - t1 * 0.5)))
		draw_arc(Vector2.ZERO, wave_r, 0.0, TAU, 48, Color(0.75, 1.0, 0.90, 0.95 * (1.0 - t1 * 0.4)), 6.0)
		# Forest energy pillars around circumference
		for i in range(8):
			var ang: float = float(i) * (TAU / 8.0) + _elapsed * 1.5
			var p_base := Vector2(cos(ang), sin(ang)) * (wave_r * 0.68)
			draw_line(p_base + Vector2(0, 22), p_base + Vector2(0, -68), Color(0.42, 1.0, 0.78, 0.85 * (1.0 - t1)), 5.0)
	elif _phase == 2:
		var t2: float = clampf(_elapsed / maxf(recovery_duration, 0.01), 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(0.35, 0.95, 0.68, 0.45 * (1.0 - t2)), 2.5)
