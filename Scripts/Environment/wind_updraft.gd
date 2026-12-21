class_name WindUpdraft
extends Area2D
## Rising pixel-art forest wind geyser that lifts Kana vertically onto high ledges.

@export var updraft_width: float = 110.0
@export var updraft_height: float = 360.0
@export var lift_speed: float = -540.0
@export var lift_accel: float = 2800.0
@export var entry_boost: float = -580.0

var _bodies_inside: Array[CharacterBody2D] = []

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var vent_sprite: Sprite2D = $VentSprite
@onready var stream_particles: CPUParticles2D = $StreamParticles


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	_configure_dimensions()
	_build_vent_texture()

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)


func _physics_process(delta: float) -> void:
	for body in _bodies_inside:
		if not is_instance_valid(body) or body.get("is_dead") == true or not _is_within_column(body):
			continue
		body.velocity.y = move_toward(body.velocity.y, lift_speed, lift_accel * delta)


func _is_within_column(body: Node2D) -> bool:
	var dx: float = absf(body.global_position.x - global_position.x)
	var rel_y: float = body.global_position.y - global_position.y
	return dx <= updraft_width * 0.55 and rel_y <= 24.0 and rel_y >= -updraft_height - 16.0


func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D and body.is_in_group("player"):
		var player := body as CharacterBody2D
		if not _bodies_inside.has(player):
			_bodies_inside.append(player)
		if player.velocity.y > entry_boost:
			player.velocity.y = minf(player.velocity.y, entry_boost * 0.72)


func _on_body_exited(body: Node2D) -> void:
	if body is CharacterBody2D:
		_bodies_inside.erase(body as CharacterBody2D)


func _configure_dimensions() -> void:
	if collision_shape != null:
		collision_shape.position = Vector2(0.0, -updraft_height * 0.5)
		if collision_shape.shape is RectangleShape2D:
			var rect := (collision_shape.shape as RectangleShape2D).duplicate() as RectangleShape2D
			rect.size = Vector2(updraft_width, updraft_height)
			collision_shape.shape = rect
	if stream_particles != null:
		stream_particles.position = Vector2(0.0, -updraft_height * 0.45)
		stream_particles.emission_rect_extents = Vector2(updraft_width * 0.4, updraft_height * 0.45)
		stream_particles.lifetime = clampf(updraft_height / 240.0, 0.8, 2.2)


func _build_vent_texture() -> void:
	if vent_sprite == null:
		return
	var w := 46
	var h := 14
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var border := Color(0.14, 0.16, 0.22, 1.0)
	var stone := Color(0.28, 0.34, 0.38, 1.0)
	var glow := Color(0.32, 0.96, 0.72, 1.0)
	var moss := Color(0.24, 0.76, 0.32, 1.0)
	for y in range(h):
		for x in range(w):
			var pad := 0 if y >= 6 else (3 if y >= 2 else 6)
			if x >= pad and x < w - pad:
				var is_edge := (y == 0 or y == h - 1 or x == pad or x == w - pad - 1)
				var col := border if is_edge else stone
				if y <= 3 and not is_edge and (x % 3 != 0):
					col = moss
				if y >= 5 and y <= 7 and x >= 11 and x <= w - 12 and x % 4 != 0:
					col = glow
				img.set_pixel(x, y, col)
	vent_sprite.texture = ImageTexture.create_from_image(img)
