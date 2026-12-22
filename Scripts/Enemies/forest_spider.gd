extends "res://Scripts/Enemies/ground_enemy_l2.gd"
## Level 2 Forest Spider: subterranean and platform crawler that lunges into close-range strikes.


func _init() -> void:
	max_health = 35
	patrol_speed = 82.0
	chase_speed = 138.0
	patrol_distance = 110.0
	contact_damage = 10
	attack_cooldown = 0.90
	attack_range = 74.0
	attack_hit_frame = 3
	body_half_height = 30.0
	xp_category = "small"
