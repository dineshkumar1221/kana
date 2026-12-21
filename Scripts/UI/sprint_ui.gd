extends CanvasLayer
## Displays Kana's current sprint stamina in the top-left corner directly below Health_UI.

@export var player_path: NodePath

@onready var sprint_label: Label = $MarginContainer/PanelContainer/MarginContainer/VBoxContainer/SprintLabel
@onready var sprint_bar: ProgressBar = $MarginContainer/PanelContainer/MarginContainer/VBoxContainer/SprintBar

var _bound_player: Node = null


func _ready() -> void:
	add_to_group("sprint_ui")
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
	if _bound_player != null and _bound_player.has_signal("sprint_changed"):
		if _bound_player.sprint_changed.is_connected(_on_player_sprint_changed):
			_bound_player.sprint_changed.disconnect(_on_player_sprint_changed)

	_bound_player = player
	if player.has_signal("sprint_changed"):
		player.sprint_changed.connect(_on_player_sprint_changed)

	var current_sprint: float = float(player.get("sprint_energy")) if player.get("sprint_energy") != null else 100.0
	var max_sprint: float = float(player.get("max_sprint")) if player.get("max_sprint") != null else 100.0
	_on_player_sprint_changed(current_sprint, max_sprint)


func _on_player_sprint_changed(new_sprint: float, max_sprint: float) -> void:
	sprint_bar.max_value = max_sprint
	sprint_bar.value = new_sprint
	sprint_label.text = "Kana Sprint: %d / %d" % [int(round(new_sprint)), int(round(max_sprint))]

	var ratio: float = new_sprint / maxf(1.0, max_sprint)
	if ratio > 0.5:
		sprint_bar.modulate = Color(0.28, 0.78, 0.98, 1.0)
	elif ratio > 0.25:
		sprint_bar.modulate = Color(0.95, 0.75, 0.25, 1.0)
	else:
		sprint_bar.modulate = Color(0.95, 0.42, 0.25, 1.0)
