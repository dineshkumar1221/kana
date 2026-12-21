extends CanvasLayer
## Displays Kana's current health in the top-left corner during gameplay.

@export var player_path: NodePath

@onready var health_label: Label = $MarginContainer/PanelContainer/MarginContainer/VBoxContainer/HealthLabel
@onready var health_bar: ProgressBar = $MarginContainer/PanelContainer/MarginContainer/VBoxContainer/HealthBar

var _bound_player: Node = null


func _ready() -> void:
	add_to_group("health_ui")
	# Wait one frame so player nodes in the same scene have completed _ready().
	call_deferred("_auto_bind_player")


func _auto_bind_player() -> void:
	var player: Node = null
	if not player_path.is_empty():
		player = get_node_or_null(player_path)
	if player == null:
		player = get_tree().get_first_node_in_group("player")
	if player != null:
		bind_player(player)


func bind_player(player: Node) -> void:
	if _bound_player == player:
		return
	if _bound_player != null and _bound_player.has_signal("health_changed"):
		if _bound_player.health_changed.is_connected(_on_player_health_changed):
			_bound_player.health_changed.disconnect(_on_player_health_changed)

	_bound_player = player
	if player.has_signal("health_changed"):
		player.health_changed.connect(_on_player_health_changed)

	var current_hp: int = int(player.get("health")) if player.get("health") != null else 100
	var max_hp: int = int(player.get("max_health")) if player.get("max_health") != null else 100
	_on_player_health_changed(current_hp, max_hp)


func _on_player_health_changed(new_health: int, max_health: int) -> void:
	health_bar.max_value = max_health
	health_bar.value = new_health
	if new_health <= 0 and is_instance_valid(_bound_player) and bool(_bound_player.get("is_dead")):
		health_label.text = "Kana: DEFEATED (0 / %d)" % max_health
	else:
		health_label.text = "Kana HP: %d / %d" % [new_health, max_health]

	var ratio: float = float(new_health) / maxf(1.0, float(max_health))
	if ratio > 0.5:
		health_bar.modulate = Color(0.35, 0.9, 0.4, 1.0)
	elif ratio > 0.25:
		health_bar.modulate = Color(0.95, 0.75, 0.25, 1.0)
	else:
		health_bar.modulate = Color(0.95, 0.3, 0.3, 1.0)
