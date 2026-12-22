extends Node2D
## Pixel-art Magic Shield visual dome attached to Kana when Power 2 activates.
## Plays activation pop-in, shimmering 5-second barrier orbit, expiring flicker, and deactivation dissolve.

var is_active: bool = false
var remaining_time: float = 0.0
var total_duration: float = 5.0

var _anim_time: float = 0.0
var _deactivating: bool = false
var _deact_timer: float = 0.0
var _activate_timer: float = 0.0

const ACTIVATION_DUR := 0.22
const DEACTIVATION_DUR := 0.24
const SHIELD_RADIUS := 58.0


func _ready() -> void:
	visible = false
	z_index = 8
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func activate(duration: float = 5.0) -> void:
	total_duration = maxf(0.1, duration)
	remaining_time = total_duration
	is_active = true
	_deactivating = false
	_activate_timer = ACTIVATION_DUR
	_anim_time = 0.0
	visible = true
	queue_redraw()


func deactivate() -> void:
	if not is_active and not _deactivating:
		return
	is_active = false
	remaining_time = 0.0
	_deactivating = true
	_deact_timer = DEACTIVATION_DUR


func update_timer(p_remaining: float) -> void:
	remaining_time = maxf(0.0, p_remaining)


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_time += delta
	if _activate_timer > 0.0:
		_activate_timer = maxf(0.0, _activate_timer - delta)
	if _deactivating:
		_deact_timer -= delta
		if _deact_timer <= 0.0:
			_deactivating = false
			visible = false
			return
	queue_redraw()


func _draw() -> void:
	var scale_mult: float = 1.0
	var alpha_mult: float = 1.0

	if _activate_timer > 0.0:
		var t: float = 1.0 - (_activate_timer / ACTIVATION_DUR)
		scale_mult = lerpf(0.35, 1.08, t)
		alpha_mult = lerpf(0.3, 1.0, t)
	elif _deactivating:
		var t_out: float = 1.0 - (_deact_timer / DEACTIVATION_DUR)
		scale_mult = lerpf(1.0, 1.38, t_out)
		alpha_mult = 1.0 - t_out
	elif remaining_time <= 1.0:
		# Blink gently when almost expired
		alpha_mult = 0.45 + 0.55 * absf(sin(_anim_time * 16.0))

	var radius: float = (SHIELD_RADIUS + sin(_anim_time * 5.0) * 2.5) * scale_mult
	var fill_col := Color(0.22, 0.92, 0.85, 0.16 * alpha_mult)
	var ring_col := Color(0.36, 1.0, 0.82, 0.88 * alpha_mult)
	var inner_col := Color(0.68, 1.0, 0.96, 0.55 * alpha_mult)

	draw_circle(Vector2.ZERO, radius, fill_col)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, ring_col, 3.0)
	draw_arc(Vector2.ZERO, radius * 0.84, 0.0, TAU, 24, inner_col, 1.5)

	# 6 orbiting pixel runes around Kana's barrier
	for i in range(6):
		var ang: float = _anim_time * 2.8 + float(i) * (TAU / 6.0)
		var pos := Vector2(cos(ang), sin(ang)) * (radius - 2.0)
		draw_rect(Rect2(pos - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), Color(0.75, 1.0, 0.95, alpha_mult))
