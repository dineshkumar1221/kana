class_name HealthComponent
extends Node
## Reusable health and damage-cooldown component shared by Kana and Level 1 enemies.

signal health_changed(new_health: int, max_health: int)
signal damaged(amount: int, source_x: float)
signal defeated

@export var max_health: int = 100
@export var damage_cooldown: float = 0.0

var health: int = 100
var is_dead: bool = false
var invulnerable_timer: float = 0.0


func _ready() -> void:
	health = max_health
	is_dead = false


func _physics_process(delta: float) -> void:
	if invulnerable_timer > 0.0:
		invulnerable_timer = maxf(0.0, invulnerable_timer - delta)


func setup(p_max_health: int, p_damage_cooldown: float = 0.0) -> void:
	max_health = maxi(1, p_max_health)
	damage_cooldown = maxf(0.0, p_damage_cooldown)
	health = max_health
	is_dead = false
	invulnerable_timer = 0.0


func take_damage(amount: int, source_x: float = 0.0, bypass_cooldown: bool = false) -> bool:
	if is_dead or amount <= 0 or (not bypass_cooldown and invulnerable_timer > 0.0):
		return false

	health = maxi(0, health - amount)
	if damage_cooldown > 0.0 and not bypass_cooldown:
		invulnerable_timer = damage_cooldown

	health_changed.emit(health, max_health)
	damaged.emit(amount, source_x)

	if health <= 0:
		is_dead = true
		defeated.emit()

	return true


func heal(amount: int) -> int:
	if is_dead or amount <= 0 or health >= max_health:
		return 0
	var previous_health := health
	health = mini(max_health, health + amount)
	var gained := health - previous_health
	if gained > 0:
		health_changed.emit(health, max_health)
	return gained
