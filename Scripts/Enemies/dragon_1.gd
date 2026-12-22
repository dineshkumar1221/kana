extends EnemyBase
## Dragon 1 enemy controller for Level 1.
## Main boss of Level 1: patrols open ground, detects and faces Kana,
## takes off into flight to line up above the player, unleashes downward fire breath,
## and stops permanently at 1 HP to trigger the Ancient Dragon dialogue.

signal final_phase_reached
signal portal_spawned(portal_node: Node2D)

const MAGICAL_PORTAL_SCENE: PackedScene = preload("res://Scenes/Environment/MagicalPortal.tscn")

enum State {
	PATROL,
	IDLE_PAUSE,
	CHASE,
	WALK_ATTACK,
	TAKE_OFF,
	FLIGHT,
	ATTACK,
	LANDING,
	FINAL_PHASE,
	DEAD,
}

@export var attack_range: float = 340.0
@export var flight_speed: float = 295.0
@export var max_flight_duration: float = 10.0
@export var special_damage: int = 30
@export var walk_attack_speed: float = 390.0
@export var walk_attack_range: float = 480.0
@export var walk_attack_damage: int = 15
@export var walk_attack_duration: float = 1.15
@export var boss_action_anim_speed: float = 1.45
@export var walk_attack_anim_speed: float = 2.4
@export var fire_damage_cooldown: float = 0.8
@export var body_damage_interval: float = 1.0
@export var max_damage_per_hit: int = 10
@export var fire_breath_offset_x: float = 215.0
@export var dungeon_min_x: float = 13096.0
@export var dungeon_max_x: float = 15102.0
@export var dungeon_min_y: float = -342.0
@export var dungeon_max_y: float = 620.0

var state: State = State.PATROL
var patrol_direction: float = -1.0
var _idle_timer: float = 0.0
var _flight_timer: float = 0.0
var _flight_elapsed: float = 0.0
var _body_damage_cooldown_timer: float = 0.0
var _fire_damage_cooldown_timer: float = 0.0
var _special_dealt_damage: bool = false
var _use_dungeon_bounds: bool = false
var _has_locked_target: bool = false
var _locked_target_pos: Vector2 = Vector2.ZERO
var _locked_flight_pos: Vector2 = Vector2.ZERO
var _locked_face_left: bool = true
var _final_one_hp_phase: bool = false
var _dialogue_triggered: bool = false
var _portal_spawned: bool = false
var _next_attack_is_walk: bool = false
var _walk_attack_dir: float = -1.0
var _walk_attack_timer: float = 0.0
var _walk_attack_dealt_damage: bool = false

@onready var fire_breath_area: Area2D = $FireBreathArea


func _init() -> void:
	max_health = 100
	patrol_speed = 115.0
	chase_speed = 210.0
	patrol_distance = 140.0
	contact_damage = 0
	attack_cooldown = 1.35
	xp_category = "mini_boss"


func _on_enemy_ready() -> void:
	add_to_group("dragon_boss")
	collision_layer |= 68
	collision_mask |= 3
	_use_dungeon_bounds = _is_pos_in_dungeon(spawn_position)
	_ensure_boss_scale_and_shapes()
	fire_breath_area.body_entered.connect(_on_fire_breath_area_body_entered)
	fire_breath_area.monitoring = false
	_set_facing(patrol_direction < 0.0)
	animated_sprite.play("walk")
	health_changed.emit(health, max_health)
	call_deferred("_ensure_boss_ui")


func _ensure_boss_ui() -> void:
	if not is_inside_tree():
		return
	if get_tree().get_first_node_in_group("dragon_boss_ui") != null:
		return
	var ui_scene: PackedScene = load("res://Scenes/UI/Dragon_Boss_UI.tscn") as PackedScene
	if ui_scene != null and get_parent() != null:
		var ui := ui_scene.instantiate()
		ui.name = "Dragon_Boss_UI"
		get_parent().add_child(ui)


func _ensure_boss_scale_and_shapes() -> void:
	# Keep sprite scale, feet alignment, and combat shapes consistent if edited in scene.
	if animated_sprite.scale.x < 2.9:
		animated_sprite.scale = Vector2(3.0, 3.0)
		animated_sprite.position = Vector2(0.0, -18.0)

	var body_col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if body_col != null and body_col.shape is CapsuleShape2D:
		var cap := body_col.shape as CapsuleShape2D
		if cap.radius < 100.0:
			cap.radius = 105.0
			cap.height = 372.0
		body_col.position = Vector2(0.0, -cap.radius)

	var detect_col := detection_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if detect_col != null and detect_col.shape is CircleShape2D:
		var circle := detect_col.shape as CircleShape2D
		if circle.radius < 600.0:
			circle.radius = 650.0
		detect_col.position = Vector2(0.0, -105.0)

	var dmg_col := damage_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if dmg_col != null and dmg_col.shape is RectangleShape2D:
		var rect := dmg_col.shape as RectangleShape2D
		if rect.size.x < 350.0:
			rect.size = Vector2(390.0, 210.0)
		dmg_col.position = Vector2(0.0, -105.0)

	var fire_col := fire_breath_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if fire_col != null and fire_col.shape is RectangleShape2D:
		var frect := fire_col.shape as RectangleShape2D
		if frect.size.x < 200.0 or frect.size.y < 340.0:
			frect.size = Vector2(maxf(frect.size.x, 220.0), maxf(frect.size.y, 340.0))
		fire_breath_area.position.y = 105.0


func _on_detection_area_body_entered(body: Node2D) -> void:
	if _final_one_hp_phase:
		return
	super._on_detection_area_body_entered(body)
	if not is_dead and body == target_player and is_instance_valid(target_player):
		_set_facing(target_player.global_position.x < global_position.x)


func take_damage(amount: int, source_x: float = global_position.x, from_ability: bool = false) -> void:
	if is_dead or _final_one_hp_phase or health <= 1 or amount <= 0:
		return
	var applied_damage: int = amount
	if not from_ability and max_damage_per_hit > 0:
		var hit_cap: int = max_damage_per_hit
		var mgr := get_node_or_null("/root/ProgressionManager")
		if mgr != null and mgr.has_method("is_power_unlocked") and mgr.is_power_unlocked("power_sword"):
			hit_cap = int(round(float(hit_cap) * 1.25))
		applied_damage = mini(amount, hit_cap)
	var max_allowed_damage: int = maxi(0, health - 1)
	applied_damage = mini(applied_damage, max_allowed_damage)
	if applied_damage <= 0:
		_enter_final_one_hp_phase()
		return
	super.take_damage(applied_damage, source_x)
	if health <= 1:
		_enter_final_one_hp_phase()


func _on_health_component_changed(new_health: int, p_max_health: int) -> void:
	if new_health <= 1:
		if health_component != null and health_component.health < 1:
			health_component.health = 1
			health_component.is_dead = false
		new_health = 1
	super._on_health_component_changed(new_health, p_max_health)
	if new_health <= 1 and not _final_one_hp_phase:
		_enter_final_one_hp_phase()


func _on_health_component_defeated() -> void:
	if health_component != null:
		health_component.health = 1
		health_component.is_dead = false
	is_dead = false
	health = 1
	_enter_final_one_hp_phase()
	health_changed.emit(1, max_health)


func _enter_final_one_hp_phase() -> void:
	if _final_one_hp_phase and state == State.FINAL_PHASE:
		return
	_final_one_hp_phase = true
	is_dead = false
	state = State.FINAL_PHASE
	velocity = Vector2.ZERO
	target_player = null
	_has_locked_target = false
	_special_dealt_damage = true
	_hurt_flash_timer = 0.0
	_fire_damage_cooldown_timer = 0.0
	_attack_cooldown_timer = attack_cooldown
	animated_sprite.modulate = Color.WHITE
	animated_sprite.speed_scale = 1.0
	fire_breath_area.monitoring = false
	fire_breath_area.set_deferred("monitoring", false)
	if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("idle"):
		animated_sprite.play("idle")
	grant_defeat_xp()
	if not _dialogue_triggered:
		_dialogue_triggered = true
		final_phase_reached.emit()
		call_deferred("_start_final_dialogue")


func _start_final_dialogue() -> void:
	if not is_inside_tree():
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		_set_facing(player.global_position.x < global_position.x)
		var p_sprite := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		if p_sprite != null:
			p_sprite.flip_h = global_position.x < player.global_position.x

	var dialogue_ui := get_tree().get_first_node_in_group("dragon_dialogue_ui")
	if dialogue_ui == null:
		var ui_scene: PackedScene = load("res://Scenes/UI/DragonDialogue_UI.tscn") as PackedScene
		if ui_scene != null and get_parent() != null:
			dialogue_ui = ui_scene.instantiate()
			dialogue_ui.name = "DragonDialogue_UI"
			get_parent().add_child(dialogue_ui)
	if dialogue_ui != null and dialogue_ui.has_method("start_dialogue"):
		if dialogue_ui.has_signal("dialogue_finished") and not dialogue_ui.dialogue_finished.is_connected(_on_final_dialogue_finished):
			dialogue_ui.dialogue_finished.connect(_on_final_dialogue_finished, CONNECT_ONE_SHOT)
		dialogue_ui.start_dialogue(self, player)


func _on_final_dialogue_finished() -> void:
	if _portal_spawned or not is_inside_tree():
		return
	_portal_spawned = true

	var player := get_tree().get_first_node_in_group("player") as Node2D
	var portal_pos: Vector2 = _choose_portal_spawn_position(player)
	var parent_node: Node = get_parent() if get_parent() != null else get_tree().current_scene
	var portal := MAGICAL_PORTAL_SCENE.instantiate() as Node2D
	if portal != null and parent_node != null:
		portal.name = "FirstElementalPortal"
		parent_node.add_child(portal)
		portal.global_position = portal_pos
		if portal.has_signal("portal_entered"):
			portal.portal_entered.connect(_on_portal_entered)
		portal_spawned.emit(portal)

	var dialogue_ui := get_tree().get_first_node_in_group("dragon_dialogue_ui")
	if dialogue_ui != null and dialogue_ui.has_method("show_subtitle"):
		dialogue_ui.show_subtitle("A mysterious portal has appeared. It may lead to the first elemental world.")


func _on_portal_entered() -> void:
	var dialogue_ui := get_tree().get_first_node_in_group("dragon_dialogue_ui")
	if dialogue_ui != null and dialogue_ui.has_method("hide_subtitle"):
		dialogue_ui.hide_subtitle()


func _choose_portal_spawn_position(player: Node2D) -> Vector2:
	if not _use_dungeon_bounds:
		var free_x: float = (player.global_position.x - 230.0) if player != null else (global_position.x - 360.0)
		var free_y: float = player.global_position.y if player != null else global_position.y
		return Vector2(free_x, free_y)

	var floor_y: float = 571.0
	var min_x: float = dungeon_min_x + 170.0
	var max_x: float = 14640.0
	var dragon_block_left: float = global_position.x - 220.0
	var dragon_block_right: float = global_position.x + 350.0

	if player == null:
		var fallback_x: float = clampf(global_position.x - 360.0, min_x, max_x)
		return Vector2(fallback_x, floor_y)

	var away_dir: float = -1.0 if player.global_position.x <= global_position.x else 1.0
	var candidates := [
		clampf(player.global_position.x + away_dir * 230.0, min_x, max_x),
		clampf(player.global_position.x - away_dir * 230.0, min_x, max_x),
		clampf(global_position.x - 420.0, min_x, max_x),
		13650.0,
	]
	for cand_x in candidates:
		var clear_of_player: bool = absf(cand_x - player.global_position.x) >= 160.0
		var clear_of_dragon: bool = cand_x < dragon_block_left or cand_x > dragon_block_right
		if clear_of_player and clear_of_dragon:
			return Vector2(cand_x, floor_y)

	return Vector2(clampf(global_position.x - 420.0, min_x, max_x), floor_y)


func _physics_process(delta: float) -> void:
	if _body_damage_cooldown_timer > 0.0:
		_body_damage_cooldown_timer = maxf(0.0, _body_damage_cooldown_timer - delta)
	if _fire_damage_cooldown_timer > 0.0:
		_fire_damage_cooldown_timer = maxf(0.0, _fire_damage_cooldown_timer - delta)

	if _final_one_hp_phase or state == State.FINAL_PHASE:
		velocity = Vector2.ZERO
		fire_breath_area.monitoring = false
		if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("idle") and animated_sprite.animation != "idle":
			animated_sprite.play("idle")
		return

	if state == State.DEAD:
		if not is_on_floor():
			velocity.y += gravity * delta
		velocity.x = 0.0
		move_and_slide()
		return

	_tick_shared_timers(delta)
	_sync_dungeon_target()

	var airborne: bool = state in [State.TAKE_OFF, State.FLIGHT, State.ATTACK, State.LANDING]
	if not airborne and not is_on_floor():
		velocity.y += gravity * delta

	if _can_deal_contact_damage():
		_process_contact_damage()

	match state:
		State.PATROL:
			_process_patrol(delta)
		State.IDLE_PAUSE:
			_process_idle_pause(delta)
		State.CHASE:
			_process_chase(delta)
		State.WALK_ATTACK:
			_process_walk_attack(delta)
		State.TAKE_OFF:
			velocity.x = 0.0
			velocity.y = -210.0
			animated_sprite.speed_scale = boss_action_anim_speed
		State.FLIGHT:
			_process_flight(delta)
		State.ATTACK:
			_process_attack()
		State.LANDING:
			velocity.x = 0.0
			velocity.y = 300.0
			animated_sprite.speed_scale = boss_action_anim_speed
			if _is_colliding_with_player():
				var slide_dir: float = -1.0 if (is_instance_valid(target_player) and global_position.x < target_player.global_position.x) else 1.0
				velocity.x = slide_dir * 200.0
			if animated_sprite.animation != "flight":
				animated_sprite.play("flight")
			if is_on_floor() and not _is_colliding_with_player():
				velocity.y = 0.0
				animated_sprite.speed_scale = 1.0
				animated_sprite.play("idle")
				state = State.CHASE if is_instance_valid(target_player) else State.PATROL

	move_and_slide()


func _is_pos_in_dungeon(pos: Vector2) -> bool:
	return pos.x >= dungeon_min_x and pos.x <= dungeon_max_x and pos.y >= dungeon_min_y and pos.y <= dungeon_max_y


func _sync_dungeon_target() -> void:
	if not _use_dungeon_bounds or is_dead or _final_one_hp_phase:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	if _is_pos_in_dungeon(player.global_position):
		target_player = player
	elif target_player == player:
		var overlapping: bool = player in detection_area.get_overlapping_bodies()
		if not overlapping:
			target_player = null


func _is_colliding_with_player() -> bool:
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		if col != null and col.get_collider() != null and col.get_collider().is_in_group("player"):
			return true
	return false


func _can_deal_contact_damage() -> bool:
	return state == State.WALK_ATTACK and not is_dead and not _final_one_hp_phase and not _walk_attack_dealt_damage


func _process_contact_damage() -> void:
	if not _can_deal_contact_damage():
		return
	for body in damage_area.get_overlapping_bodies():
		if _try_deal_body_damage(body):
			return
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		if col != null and col.get_collider() != null:
			if _try_deal_body_damage(col.get_collider() as Node):
				return


func _on_damage_area_body_entered(body: Node2D) -> void:
	if _can_deal_contact_damage():
		_try_deal_body_damage(body)


func _try_deal_body_damage(body: Node) -> bool:
	if not _can_deal_contact_damage() or body == null or body == self:
		return false
	if body.is_in_group("player") and body.has_method("take_damage"):
		if body.get("is_dead") == true:
			return false
		body.take_damage(walk_attack_damage, global_position.x, true, 1.0)
		_walk_attack_dealt_damage = true
		_finish_walk_attack()
		return true
	return false


func _on_enemy_hurt(source_x: float) -> void:
	if _final_one_hp_phase or health <= 1:
		_enter_final_one_hp_phase()
		return
	_hurt_flash_timer = 0.18
	animated_sprite.modulate = Color(1.6, 0.45, 0.45, 1.0)
	var push_dir: float = -1.0 if global_position.x < source_x else 1.0
	velocity.x = push_dir * 70.0


func _on_enemy_defeated() -> void:
	state = State.DEAD
	animated_sprite.speed_scale = 1.0
	fire_breath_area.set_deferred("monitoring", false)


func _process_patrol(delta: float) -> void:
	if is_instance_valid(target_player):
		state = State.CHASE
		return

	velocity.x = move_toward(velocity.x, patrol_direction * patrol_speed, 800.0 * delta)
	animated_sprite.speed_scale = 1.25
	_set_facing(patrol_direction < 0.0)
	if animated_sprite.animation != "walk":
		animated_sprite.play("walk")

	var hit_right_limit: bool = patrol_direction > 0.0 and global_position.x >= spawn_position.x + patrol_distance
	var hit_left_limit: bool = patrol_direction < 0.0 and global_position.x <= spawn_position.x - patrol_distance
	if hit_right_limit or hit_left_limit or is_on_wall():
		patrol_direction *= -1.0
		state = State.IDLE_PAUSE
		_idle_timer = 0.65
		velocity.x = 0.0
		animated_sprite.play("idle")


func _process_idle_pause(delta: float) -> void:
	if is_instance_valid(target_player):
		state = State.CHASE
		return

	velocity.x = 0.0
	if animated_sprite.animation != "idle":
		animated_sprite.play("idle")
	_idle_timer -= delta
	if _idle_timer <= 0.0:
		state = State.PATROL
		animated_sprite.play("walk")


func _process_chase(delta: float) -> void:
	if not is_instance_valid(target_player):
		state = State.PATROL
		return

	var dx: float = target_player.global_position.x - global_position.x
	var dy: float = absf(target_player.global_position.y - global_position.y)
	var dist_x: float = absf(dx)

	if dist_x > 6.0:
		_set_facing(dx < 0.0)

	var can_reach_from_dungeon: bool = _use_dungeon_bounds and _is_pos_in_dungeon(target_player.global_position)
	if (can_reach_from_dungeon or (dist_x <= walk_attack_range and dy < 180.0)) and _attack_cooldown_timer <= 0.0:
		if _next_attack_is_walk and dy < 160.0 and dist_x <= walk_attack_range:
			_start_walk_attack(dx)
			return
		if dist_x <= attack_range or can_reach_from_dungeon:
			_next_attack_is_walk = true
			_lock_flame_target()
			state = State.TAKE_OFF
			velocity = Vector2.ZERO
			animated_sprite.speed_scale = boss_action_anim_speed
			animated_sprite.play("take_off")
			return

	if dist_x > 235.0:
		velocity.x = move_toward(velocity.x, signf(dx) * chase_speed, 950.0 * delta)
		animated_sprite.speed_scale = 1.45
		if animated_sprite.animation != "walk":
			animated_sprite.play("walk")
	else:
		velocity.x = 0.0
		animated_sprite.speed_scale = 1.15
		if animated_sprite.animation != "idle":
			animated_sprite.play("idle")


func _start_walk_attack(dx: float) -> void:
	_next_attack_is_walk = false
	_walk_attack_dir = -1.0 if dx < 0.0 else 1.0
	_walk_attack_timer = walk_attack_duration
	_walk_attack_dealt_damage = false
	velocity.x = _walk_attack_dir * walk_attack_speed
	_set_facing(_walk_attack_dir < 0.0)
	state = State.WALK_ATTACK
	animated_sprite.speed_scale = walk_attack_anim_speed
	animated_sprite.play("walk")


func _process_walk_attack(delta: float) -> void:
	_walk_attack_timer -= delta
	_set_facing(_walk_attack_dir < 0.0)
	animated_sprite.speed_scale = walk_attack_anim_speed
	if animated_sprite.animation != "walk":
		animated_sprite.play("walk")

	velocity.x = _walk_attack_dir * walk_attack_speed

	var hit_left_bound: bool = _use_dungeon_bounds and _walk_attack_dir < 0.0 and global_position.x <= dungeon_min_x + 120.0
	var hit_right_bound: bool = _use_dungeon_bounds and _walk_attack_dir > 0.0 and global_position.x >= dungeon_max_x - 120.0
	if _walk_attack_timer <= 0.0 or is_on_wall() or hit_left_bound or hit_right_bound:
		_finish_walk_attack()


func _finish_walk_attack() -> void:
	if state != State.WALK_ATTACK:
		return
	velocity.x = 0.0
	animated_sprite.speed_scale = 1.0
	_attack_cooldown_timer = attack_cooldown
	animated_sprite.play("idle")
	state = State.CHASE if is_instance_valid(target_player) else State.PATROL


func _lock_flame_target() -> void:
	if not is_instance_valid(target_player):
		_has_locked_target = false
		return
	_has_locked_target = true
	_locked_target_pos = target_player.global_position
	_locked_face_left = _locked_target_pos.x < global_position.x
	var target_x: float = _locked_target_pos.x + (fire_breath_offset_x if _locked_face_left else -fire_breath_offset_x)
	if _use_dungeon_bounds:
		target_x = clampf(target_x, dungeon_min_x + 195.0, dungeon_max_x - 195.0)
	var target_y: float = _locked_target_pos.y - 115.0
	if _use_dungeon_bounds:
		target_y = clampf(minf(target_y, 310.0), dungeon_min_y + 180.0, 440.0)
	_locked_flight_pos = Vector2(target_x, target_y)
	_set_facing(_locked_face_left)


func _process_flight(delta: float) -> void:
	animated_sprite.speed_scale = boss_action_anim_speed
	if animated_sprite.animation != "flight":
		animated_sprite.play("flight")

	_flight_elapsed += delta
	_flight_timer -= delta

	var aligned_x: bool = true
	var aligned_y: bool = true

	if _has_locked_target:
		_set_facing(_locked_face_left)
		var offset_x: float = _locked_flight_pos.x - global_position.x
		aligned_x = absf(offset_x) <= 45.0 or is_on_wall()
		if aligned_x or absf(offset_x) <= 12.0:
			velocity.x = 0.0
		else:
			velocity.x = move_toward(velocity.x, signf(offset_x) * flight_speed, 950.0 * delta)

		var offset_y: float = _locked_flight_pos.y - global_position.y
		aligned_y = absf(offset_y) <= 45.0
		if aligned_y or absf(offset_y) <= 10.0:
			velocity.y = 0.0
		else:
			velocity.y = move_toward(velocity.y, signf(offset_y) * (flight_speed * 0.75), 800.0 * delta)
	else:
		velocity = Vector2.ZERO

	var ready_to_breathe: bool = _flight_timer <= 0.0 and ((aligned_x and aligned_y) or _flight_elapsed >= max_flight_duration)
	if ready_to_breathe:
		state = State.ATTACK
		_special_dealt_damage = false
		velocity = Vector2.ZERO
		_set_facing(_locked_face_left)
		animated_sprite.speed_scale = boss_action_anim_speed
		animated_sprite.play("attack")


func _process_attack() -> void:
	if _final_one_hp_phase:
		velocity = Vector2.ZERO
		fire_breath_area.monitoring = false
		return
	velocity = Vector2.ZERO
	animated_sprite.speed_scale = boss_action_anim_speed
	var active: bool = animated_sprite.animation == "attack" and animated_sprite.frame >= 2 and animated_sprite.frame <= 5
	fire_breath_area.monitoring = active
	if active and not _special_dealt_damage:
		for body in fire_breath_area.get_overlapping_bodies():
			if _try_damage_with_fire_breath(body):
				break


func _try_damage_with_fire_breath(body: Node) -> bool:
	if is_dead or _final_one_hp_phase or body == self or _special_dealt_damage or _fire_damage_cooldown_timer > 0.0:
		return false
	if body != null and body.is_in_group("player") and body.has_method("take_damage"):
		if body.get("is_dead") == true:
			return false
		body.take_damage(special_damage, global_position.x, true, 1.0)
		_special_dealt_damage = true
		_fire_damage_cooldown_timer = fire_damage_cooldown
		return true
	return false


func _set_facing(face_left: bool) -> void:
	animated_sprite.flip_h = face_left
	fire_breath_area.position.x = -fire_breath_offset_x if face_left else fire_breath_offset_x


func _on_fire_breath_area_body_entered(body: Node2D) -> void:
	if _final_one_hp_phase:
		fire_breath_area.set_deferred("monitoring", false)
		return
	if state == State.ATTACK and fire_breath_area.monitoring:
		_try_damage_with_fire_breath(body)


func _on_enemy_animation_finished() -> void:
	if is_dead or _final_one_hp_phase or state == State.FINAL_PHASE:
		return
	if state == State.TAKE_OFF:
		state = State.FLIGHT
		_flight_timer = 0.12
		_flight_elapsed = 0.0
		animated_sprite.speed_scale = boss_action_anim_speed
		animated_sprite.play("flight")
	elif state == State.ATTACK:
		fire_breath_area.set_deferred("monitoring", false)
		_has_locked_target = false
		_attack_cooldown_timer = attack_cooldown
		state = State.LANDING
		animated_sprite.play("flight")
