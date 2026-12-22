extends "res://Scripts/Enemies/ground_enemy_l2.gd"
## Level 2 Forest Wolf: agile ground patroller that runs toward Kana and delivers a quick bite attack.


func _init() -> void:
	max_health = 30
	patrol_speed = 95.0
	chase_speed = 185.0
	patrol_distance = 120.0
	contact_damage = 8
	attack_cooldown = 0.85
	attack_range = 78.0
	attack_hit_frame = 2
	body_half_height = 34.0
	xp_category = "medium"
