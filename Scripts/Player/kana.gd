extends CharacterBody2D
## Main player controller for Kana.
## Supports horizontal movement, jumping, gravity, wall/floor collision,
## melee sword attack with cooldown, and shared HealthComponent damage handling.

signal health_changed(new_health: int, max_health: int)
signal sprint_changed(new_sprint: float, max_sprint: float)
signal coins_changed(new_coins: int)
signal key_acquired(key_count: int, key_id: String)
signal died
signal respawned(spawn_pos: Vector2)

@export var move_speed: float = 280.0
@export var sprint_speed: float = 560.0
@export var max_sprint: float = 100.0
@export var sprint_duration: float = 5.0
@export var sprint_recharge_duration: float = 5.0
@export var jump_velocity: float = -560.0
@export var max_jumps: int = 2
@export var test_infinite_fly: bool = false
@export var fly_speed: float = 420.0
@export var max_health: int = 100
@export var attack_damage: int = 25
@export var attack_cooldown: float = 0.25
@export var damage_cooldown: float = 0.8
@export var regen_interval: float = 5.0
@export var regen_amount: int = 5
@export var death_enabled: bool = false
@export var respawn_delay: float = 0.8

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var is_attacking: bool = false
var is_dead: bool = false
var is_flying: bool = false
var is_dialogue_locked: bool = false
var health: int = 100
var sprint_energy: float = 100.0
var coins: int = 0
var key_count: int = 0
var collected_key_ids: Array[String] = []
var invulnerable_timer: float:
	get:
		return health_component.invulnerable_timer if health_component else 0.0
	set(value):
		if health_component:
			health_component.invulnerable_timer = value

var _attack_cooldown_timer: float = 0.0
var _damage_flash_timer: float = 0.0
var _regen_timer: float = 0.0
var _broke_box_this_swing: bool = false
var _hit_targets_this_swing: Array[Node] = []
var _jumps_remaining: int = 2
var _fly_toggle_was_pressed: bool = false
var _sprint_exhausted: bool = false
var _respawn_timer: float = 0.0
var _initial_spawn_position: Vector2 = Vector2.ZERO

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
var sword_hitbox: Area2D
var sword_shape: CollisionShape2D
var health_component: HealthComponent


func _ready() -> void:
	add_to_group("player")
	_initial_spawn_position = global_position
	if z_index <= 0:
		z_index = 1
	collision_mask |= 88
	_ensure_health_component()
	_ensure_sword_hitbox()
	animated_sprite.animation_finished.connect(_on_animated_sprite_animation_finished)
	sword_hitbox.body_entered.connect(_on_sword_hitbox_body_entered)
	sword_hitbox.monitoring = false
	animated_sprite.play("idle")
	_jumps_remaining = max_jumps
	sprint_energy = max_sprint
	_sprint_exhausted = false
	health_changed.emit(health, max_health)
	sprint_changed.emit(sprint_energy, max_sprint)
	coins_changed.emit(coins)
	call_deferred("_ensure_health_ui")
	call_deferred("_ensure_sprint_ui")
	call_deferred("_ensure_coin_ui")
	call_deferred("_ensure_doors_scripted")
	var pause_mgr := get_node_or_null("/root/PauseMenuManager")
	if pause_mgr != null and pause_mgr.has_method("restore_player_progress"):
		pause_mgr.restore_player_progress(self)


func _ensure_health_ui() -> void:
	_ensure_ui_scene("health_ui", "res://Scenes/UI/Health_UI.tscn", "Health_UI")


func _ensure_sprint_ui() -> void:
	_ensure_ui_scene("sprint_ui", "res://Scenes/UI/Sprint_UI.tscn", "Sprint_UI")


func _ensure_coin_ui() -> void:
	_ensure_ui_scene("coin_ui", "res://Scenes/UI/Coin_UI.tscn", "Coin_UI")


func _ensure_ui_scene(group_name: String, scene_path: String, node_name: String) -> void:
	if not is_inside_tree():
		return
	if get_tree().get_first_node_in_group(group_name) != null:
		return
	var ui_scene: PackedScene = load(scene_path) as PackedScene
	if ui_scene != null and get_parent() != null:
		var ui := ui_scene.instantiate()
		ui.name = node_name
		get_parent().add_child(ui)


func _ensure_health_component() -> void:
	health_component = get_node_or_null("HealthComponent") as HealthComponent
	if health_component == null:
		health_component = HealthComponent.new()
		health_component.name = "HealthComponent"
		add_child(health_component)
	health_component.setup(max_health, damage_cooldown)
	health = health_component.health
	if not health_component.health_changed.is_connected(_on_health_component_changed):
		health_component.health_changed.connect(_on_health_component_changed)
	if not health_component.defeated.is_connected(_on_health_component_defeated):
		health_component.defeated.connect(_on_health_component_defeated)


func _ensure_sword_hitbox() -> void:
	sword_hitbox = get_node_or_null("SwordHitbox") as Area2D
	if sword_hitbox == null:
		sword_hitbox = Area2D.new()
		sword_hitbox.name = "SwordHitbox"
		sword_hitbox.position = Vector2(56.0, -56.0)
		sword_hitbox.collision_layer = 0
		sword_hitbox.collision_mask = 36
		sword_hitbox.monitoring = false
		add_child(sword_hitbox)
	sword_shape = sword_hitbox.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if sword_shape == null:
		sword_shape = CollisionShape2D.new()
		sword_shape.name = "CollisionShape2D"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(96.0, 86.0)
		sword_shape.shape = rect
		sword_hitbox.add_child(sword_shape)


func _physics_process(delta: float) -> void:
	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer = maxf(0.0, _attack_cooldown_timer - delta)
	if _damage_flash_timer > 0.0:
		_damage_flash_timer = maxf(0.0, _damage_flash_timer - delta)

	if test_infinite_fly:
		var fly_pressed: bool = Input.is_key_pressed(KEY_F)
		if fly_pressed and not _fly_toggle_was_pressed:
			is_flying = not is_flying
			if is_flying:
				velocity.y = 0.0
		_fly_toggle_was_pressed = fly_pressed
	else:
		is_flying = false

	# Apply gravity whenever Kana is in the air (disabled during free-fly mode).
	if not is_on_floor() and not is_flying:
		velocity.y += gravity * delta

	if is_dead:
		_regen_timer = 0.0
		velocity.x = move_toward(velocity.x, 0.0, move_speed)
		move_and_slide()
		if _respawn_timer > 0.0:
			_respawn_timer -= delta
			if _respawn_timer <= 0.0:
				_respawn_at_floor_start()
		return

	if is_dialogue_locked:
		is_attacking = false
		sword_hitbox.monitoring = false
		_hit_targets_this_swing.clear()
		velocity.x = move_toward(velocity.x, 0.0, move_speed)
		move_and_slide()
		animated_sprite.speed_scale = 1.0
		if animated_sprite.animation != "idle":
			animated_sprite.play("idle")
		return

	if regen_interval > 0.0 and regen_amount > 0 and health < max_health:
		_regen_timer += delta
		if _regen_timer >= regen_interval:
			_regen_timer -= regen_interval
			heal(regen_amount)
	else:
		_regen_timer = 0.0

	var flash_time: float = maxf(invulnerable_timer, _damage_flash_timer)
	if flash_time > 0.0:
		animated_sprite.modulate = Color(1.0, 0.55, 0.55, 1.0) if int(flash_time * 15.0) % 2 == 0 else Color(1.0, 1.0, 1.0, 1.0)
	elif animated_sprite.modulate != Color.WHITE:
		animated_sprite.modulate = Color.WHITE

	# Trigger melee attack when pressing Attack (J) if cooldown elapsed.
	if Input.is_action_just_pressed("attack") and can_attack():
		_start_attack()

	# Read left/right movement input (A/Left, D/Right) and 5s limited sprint (Shift).
	var direction: float = Input.get_axis("move_left", "move_right")
	var shift_held: bool = (InputMap.has_action("sprint") and Input.is_action_pressed("sprint")) or Input.is_key_pressed(KEY_SHIFT)
	if not shift_held and _sprint_exhausted and sprint_energy > 0.0:
		_sprint_exhausted = false

	var can_sprint: bool = not _sprint_exhausted and sprint_energy > 0.0 and not is_attacking and direction != 0.0
	var is_sprinting: bool = shift_held and can_sprint
	var prev_sprint: float = sprint_energy

	if is_sprinting:
		var drain_rate: float = max_sprint / maxf(0.1, sprint_duration)
		sprint_energy = maxf(0.0, sprint_energy - drain_rate * delta)
		if sprint_energy <= 0.001:
			sprint_energy = 0.0
			_sprint_exhausted = true
			is_sprinting = false
	else:
		var recharge_rate: float = max_sprint / maxf(0.1, sprint_recharge_duration)
		sprint_energy = minf(max_sprint, sprint_energy + recharge_rate * delta)
		if _sprint_exhausted and sprint_energy >= max_sprint:
			_sprint_exhausted = false

	if not is_equal_approx(sprint_energy, prev_sprint):
		sprint_changed.emit(sprint_energy, max_sprint)

	var active_speed: float = sprint_speed if is_sprinting else (fly_speed if is_flying else move_speed)

	if is_flying:
		var fly_v_dir: float = 0.0
		if Input.is_action_pressed("jump") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			fly_v_dir -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			fly_v_dir += 1.0
		velocity.y = fly_v_dir * active_speed
	else:
		# Jump on ground, double jump normally, or fly infinitely while testing.
		if is_on_floor():
			_jumps_remaining = max_jumps
		elif _jumps_remaining >= max_jumps:
			_jumps_remaining = maxi(0, max_jumps - 1)

		if Input.is_action_just_pressed("jump") and not is_attacking and (test_infinite_fly or _jumps_remaining > 0):
			velocity.y = jump_velocity
			if not test_infinite_fly:
				_jumps_remaining -= 1
		elif test_infinite_fly and not is_attacking and not is_on_floor() and Input.is_action_pressed("jump"):
			velocity.y = minf(velocity.y, -fly_speed)

	if is_attacking:
		velocity.x = move_toward(velocity.x, 0.0, move_speed)
		_update_sword_hitbox()
	elif direction != 0.0:
		velocity.x = direction * active_speed
		animated_sprite.flip_h = direction < 0.0
		_sync_sword_facing()
	else:
		velocity.x = move_toward(velocity.x, 0.0, active_speed if is_flying else move_speed)

	# Move and automatically stop on walls / land on floors.
	move_and_slide()
	_update_animation(direction, is_sprinting)


func can_attack() -> bool:
	return not is_dead and not is_dialogue_locked and not is_attacking and _attack_cooldown_timer <= 0.0


func set_dialogue_locked(locked: bool) -> void:
	is_dialogue_locked = locked
	if locked:
		is_attacking = false
		is_flying = false
		velocity.x = 0.0
		if sword_hitbox != null:
			sword_hitbox.set_deferred("monitoring", false)
		_hit_targets_this_swing.clear()
		if animated_sprite != null:
			animated_sprite.speed_scale = 1.0
			animated_sprite.play("idle")


func take_damage(amount: int, source_x: float = global_position.x, bypass_cooldown: bool = false, knockback_scale: float = 1.0) -> void:
	if is_dead or is_dialogue_locked or health_component == null:
		return
	if not health_component.take_damage(amount, source_x, bypass_cooldown):
		return
	if bypass_cooldown:
		_damage_flash_timer = 0.25

	# Knockback away from the attacker.
	if knockback_scale > 0.0:
		var push_dir: float = -1.0 if global_position.x < source_x else 1.0
		velocity.x = push_dir * 200.0 * knockback_scale
		if knockback_scale >= 0.5 and is_on_floor():
			velocity.y = -220.0 * knockback_scale


func heal(amount: int) -> int:
	if is_dead or health_component == null:
		return 0
	return health_component.heal(amount)


func add_coins(amount: int) -> int:
	if amount <= 0:
		return coins
	coins += amount
	coins_changed.emit(coins)
	return coins


func collect_key(key_id: String = "") -> void:
	key_count += 1
	if not key_id.is_empty() and key_id not in collected_key_ids:
		collected_key_ids.append(key_id)
	_ensure_doors_scripted()
	key_acquired.emit(key_count, key_id)
	get_tree().call_group("doors", "on_player_key_acquired", self, key_id)


func _ensure_doors_scripted() -> void:
	if not is_inside_tree():
		return
	var search_root: Node = get_tree().current_scene
	if search_root == null:
		search_root = get_parent()
	if search_root == null:
		return
	var door_script: Script = load("res://Scripts/Environment/door.gd") as Script
	if door_script == null:
		return
	_attach_door_script_recursive(search_root, door_script)


func _attach_door_script_recursive(node: Node, door_script: Script) -> void:
	var is_door_node: bool = node.scene_file_path == "res://Scenes/Environment/Door.tscn" or (
		node.name.begins_with("Door") and node.has_node("Sprite2D") and node.has_node("StaticBody2D/CollisionShape2D")
	)
	if is_door_node and not node.has_method("on_player_key_acquired"):
		node.set_script(door_script)
		if node.has_method("_ensure_initialized"):
			node._ensure_initialized()
	for child in node.get_children():
		_attach_door_script_recursive(child, door_script)


func has_key(key_id: String = "") -> bool:
	if key_id.is_empty():
		return key_count > 0
	return key_id in collected_key_ids


func consume_key(key_id: String = "") -> bool:
	if not has_key(key_id):
		return false
	key_count = maxi(0, key_count - 1)
	if not key_id.is_empty():
		collected_key_ids.erase(key_id)
	return true


func _on_health_component_changed(new_health: int, p_max_health: int) -> void:
	health = new_health
	health_changed.emit(new_health, p_max_health)


func _on_health_component_defeated() -> void:
	if not death_enabled:
		is_dead = false
		if health_component != null:
			health_component.is_dead = false
		return

	is_dead = true
	is_attacking = false
	_respawn_timer = respawn_delay
	sword_hitbox.set_deferred("monitoring", false)
	_hit_targets_this_swing.clear()
	animated_sprite.speed_scale = 1.0
	animated_sprite.modulate = Color(0.55, 0.55, 0.55, 0.85)
	if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("dead"):
		animated_sprite.play("dead")
	else:
		animated_sprite.play("idle")
	died.emit()


func _respawn_at_floor_start() -> void:
	var target_pos: Vector2 = _initial_spawn_position
	var level_node: Node = get_parent()
	if level_node == null or not level_node.has_method("get_floor_respawn_position"):
		level_node = get_tree().current_scene
	if level_node != null and level_node.has_method("get_floor_respawn_position"):
		target_pos = level_node.get_floor_respawn_position(global_position)

	global_position = target_pos
	velocity = Vector2.ZERO
	is_dead = false
	is_attacking = false
	is_flying = false
	_jumps_remaining = max_jumps
	_regen_timer = 0.0
	_damage_flash_timer = 0.0
	_attack_cooldown_timer = 0.0
	_respawn_timer = 0.0

	animated_sprite.modulate = Color.WHITE
	animated_sprite.speed_scale = 1.0
	animated_sprite.play("idle")

	if health_component != null:
		health_component.setup(max_health, damage_cooldown)
		health_component.invulnerable_timer = 1.2
		health = health_component.health
	else:
		health = max_health
	health_changed.emit(health, max_health)

	sprint_energy = max_sprint
	_sprint_exhausted = false
	sprint_changed.emit(sprint_energy, max_sprint)

	var cam := get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.reset_smoothing()

	respawned.emit(target_pos)


func _start_attack() -> void:
	is_attacking = true
	_broke_box_this_swing = false
	_hit_targets_this_swing.clear()
	_sync_sword_facing()
	animated_sprite.speed_scale = 1.0
	animated_sprite.play("attack")


func _sync_sword_facing() -> void:
	var facing_sign: float = -1.0 if animated_sprite.flip_h else 1.0
	sword_hitbox.position.x = facing_sign * 56.0


func _update_sword_hitbox() -> void:
	var active: bool = animated_sprite.animation == "attack" and animated_sprite.frame >= 1 and animated_sprite.frame <= 4
	sword_hitbox.monitoring = active
	if active:
		var closest_breakable: Node2D = null
		var closest_dist_sq: float = INF
		for body in sword_hitbox.get_overlapping_bodies():
			if body.is_in_group("breakables"):
				if not _broke_box_this_swing and body is Node2D and not (body in _hit_targets_this_swing):
					var d_sq: float = global_position.distance_squared_to((body as Node2D).global_position)
					if d_sq < closest_dist_sq:
						closest_dist_sq = d_sq
						closest_breakable = body as Node2D
			else:
				_try_damage_body(body)
		if closest_breakable != null:
			_try_damage_body(closest_breakable)


func _on_sword_hitbox_body_entered(body: Node2D) -> void:
	if is_attacking and sword_hitbox.monitoring:
		_try_damage_body(body)


func _try_damage_body(body: Node) -> void:
	if body == self or body in _hit_targets_this_swing:
		return
	if body.is_in_group("breakables"):
		if _broke_box_this_swing:
			return
		if body.has_method("take_damage"):
			_broke_box_this_swing = true
			_hit_targets_this_swing.append(body)
			body.take_damage(attack_damage, global_position.x)
		return
	if body.is_in_group("enemies") and body.has_method("take_damage"):
		_hit_targets_this_swing.append(body)
		body.take_damage(attack_damage, global_position.x)


func _update_animation(direction: float, is_sprinting: bool = false) -> void:
	if is_attacking or is_dead:
		return

	if direction != 0.0:
		animated_sprite.speed_scale = 1.65 if is_sprinting else 1.0
		if animated_sprite.animation != "walk":
			animated_sprite.play("walk")
	else:
		animated_sprite.speed_scale = 1.0
		if animated_sprite.animation != "idle":
			animated_sprite.play("idle")


func _on_animated_sprite_animation_finished() -> void:
	if animated_sprite.animation == "attack":
		is_attacking = false
		_broke_box_this_swing = false
		_attack_cooldown_timer = attack_cooldown
		sword_hitbox.monitoring = false
		_hit_targets_this_swing.clear()
