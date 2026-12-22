extends CanvasLayer
## Top-center health bar UI for LEVEL 2 BOSS.
## Displays automatically when Kana enters the Boss Arena and updates live on damage.

@export var show_x_min: float = 49900.0
@export var show_x_max: float = 53920.0

@onready var boss_label: Label = $MarginContainer/PanelContainer/MarginContainer/VBoxContainer/BossHealthLabel
@onready var boss_bar: ProgressBar = $MarginContainer/PanelContainer/MarginContainer/VBoxContainer/BossHealthBar

var _bound_boss: Node = null
var _bound_player: Node = null
var _defeated_hide_timer: float = -1.0
var _bind_cooldown: float = 0.0


func _ready() -> void:
	add_to_group("level_2_boss_ui")
	visible = false
	call_deferred("_auto_bind")


func _process(delta: float) -> void:
	if not is_instance_valid(_bound_boss) or not is_instance_valid(_bound_player):
		_bind_cooldown -= delta
		if _bind_cooldown <= 0.0:
			_bind_cooldown = 0.25
			_auto_bind()
	if not is_instance_valid(_bound_boss) or not is_instance_valid(_bound_player):
		visible = false
		return

	var player_x: float = (_bound_player as Node2D).global_position.x
	var boss_dead: bool = bool(_bound_boss.get("is_defeated"))
	if boss_dead:
		if _defeated_hide_timer < 0.0:
			_defeated_hide_timer = 3.0
		_defeated_hide_timer -= delta
		visible = _defeated_hide_timer > 0.0 and player_x >= show_x_min
	else:
		visible = (player_x >= show_x_min and player_x <= show_x_max)


func _auto_bind() -> void:
	if not is_instance_valid(_bound_player):
		_bound_player = get_tree().get_first_node_in_group("player")
	if not is_instance_valid(_bound_boss):
		var boss := get_tree().get_first_node_in_group("level_2_boss")
		if boss != null:
			bind_boss(boss)


func bind_boss(boss: Node) -> void:
	if _bound_boss == boss:
		return
	if is_instance_valid(_bound_boss) and _bound_boss.has_signal("health_changed"):
		if _bound_boss.health_changed.is_connected(_on_boss_health_changed):
			_bound_boss.health_changed.disconnect(_on_boss_health_changed)

	_bound_boss = boss
	if boss.has_signal("health_changed"):
		boss.health_changed.connect(_on_boss_health_changed)

	var current_hp: int = int(boss.get("health")) if boss.get("health") != null else 200
	var max_hp: int = int(boss.get("max_health")) if boss.get("max_health") != null else 200
	_on_boss_health_changed(current_hp, max_hp)


func _on_boss_health_changed(new_health: int, max_health: int) -> void:
	if boss_bar != null:
		boss_bar.max_value = max_health
		boss_bar.value = maxi(0, new_health)
	if boss_label != null:
		if new_health <= 0:
			boss_label.text = "LEVEL 2 BOSS — DEFEATED (0 / %d)" % max_health
		else:
			boss_label.text = "LEVEL 2 BOSS   %d / %d" % [maxi(0, new_health), max_health]
