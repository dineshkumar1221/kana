extends CanvasLayer
## Displays Kana's current coin count in the top-right corner during gameplay.

@export var player_path: NodePath

@onready var coin_label: Label = $MarginContainer/PanelContainer/MarginContainer/HBoxContainer/CoinLabel

var _bound_player: Node = null


func _ready() -> void:
	add_to_group("coin_ui")
	_update_coin_display(0)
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
	if _bound_player != null and _bound_player.has_signal("coins_changed"):
		if _bound_player.coins_changed.is_connected(_on_player_coins_changed):
			_bound_player.coins_changed.disconnect(_on_player_coins_changed)

	_bound_player = player
	if player.has_signal("coins_changed"):
		player.coins_changed.connect(_on_player_coins_changed)

	var current_coins: int = int(player.get("coins")) if player.get("coins") != null else 0
	_update_coin_display(current_coins)


func _on_player_coins_changed(new_coins: int) -> void:
	_update_coin_display(new_coins)


func _update_coin_display(amount: int) -> void:
	if coin_label != null:
		coin_label.text = str(amount)
