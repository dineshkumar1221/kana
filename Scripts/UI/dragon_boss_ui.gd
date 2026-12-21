extends CanvasLayer
## Displays the final boss Dragon_1 HP bar separately at top-center
## only when Kana is near the boss.

@export var boss_path: NodePath
@export var player_path: NodePath
@export var show_distance: float = 1250.0
@export var hide_distance: float = 1400.0

@onready var panel_root: Control = $MarginContainer
@onready var boss_label: Label = $MarginContainer/PanelContainer/MarginContainer/VBoxContainer/BossHealthLabel
@onready var boss_bar: ProgressBar = $MarginContainer/PanelContainer/MarginContainer/VBoxContainer/BossHealthBar

var _bound_boss: Node = null
var _bound_player: Node = null


func _ready() -> void:
	add_to_group("dragon_boss_ui")
	visible = false
	call_deferred("_auto_bind_targets")


func _process(_delta: float) -> void:
	if not is_instance_valid(_bound_boss) or not is_instance_valid(_bound_player):
		_auto_bind_targets()
	if not is_instance_valid(_bound_boss) or not is_instance_valid(_bound_player):
		visible = false
		return

	var boss_pos: Vector2 = (_bound_boss as Node2D).global_position
	var player_pos: Vector2 = (_bound_player as Node2D).global_position
	var dist: float = player_pos.distance_to(boss_pos)

	if visible:
		if dist > hide_distance and not bool(_bound_boss.get("is_dead")):
			visible = false
	else:
		if dist <= show_distance:
			visible = true


func _auto_bind_targets() -> void:
	if not is_instance_valid(_bound_player):
		if not player_path.is_empty():
			_bound_player = get_node_or_null(player_path)
		if _bound_player == null:
			_bound_player = get_tree().get_first_node_in_group("player")

	if not is_instance_valid(_bound_boss):
		var boss: Node = null
		if not boss_path.is_empty():
			boss = get_node_or_null(boss_path)
		if boss == null:
			boss = get_tree().get_first_node_in_group("dragon_boss")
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

	var current_hp: int = int(boss.get("health")) if boss.get("health") != null else 100
	var max_hp: int = int(boss.get("max_health")) if boss.get("max_health") != null else 100
	_on_boss_health_changed(current_hp, max_hp)


func _on_boss_health_changed(new_health: int, max_health: int) -> void:
	if boss_bar != null:
		boss_bar.max_value = max_health
		boss_bar.value = new_health
		boss_bar.modulate = Color(0.95, 0.25, 0.2, 1.0)
	if boss_label != null:
		if new_health <= 0:
			boss_label.text = "Dragon Boss: DEFEATED (0 / %d)" % max_health
		else:
			boss_label.text = "Dragon Boss HP: %d / %d" % [new_health, max_health]
