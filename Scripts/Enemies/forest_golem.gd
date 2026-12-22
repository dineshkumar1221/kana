extends "res://Scripts/Enemies/ground_enemy_l2.gd"
## Level 2 Forest Golem: slow, sturdy rocky guardian with heavy ground-level slam attacks.


func _init() -> void:
	max_health = 50
	patrol_speed = 48.0
	chase_speed = 78.0
	patrol_distance = 95.0
	contact_damage = 16
	attack_cooldown = 1.25
	attack_range = 92.0
	attack_hit_margin = 28.0
	attack_hit_frame = 3
	hurt_knockback_speed = 75.0
	body_half_height = 46.0
	xp_category = "large"
