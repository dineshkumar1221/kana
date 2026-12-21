extends CanvasLayer
## Pixel-art RPG dialogue box for the Level 1 Ancient Dragon confrontation.
## Displays speaker names, full wrapped subtitles, and a NEXT button while
## keeping Kana's movement and combat paused until the sequence finishes.

signal dialogue_started
signal line_changed(index: int, speaker: String, line_text: String)
signal dialogue_finished

const DRAGON_DIALOGUE_LINES := [
	{
		"speaker": "KANA",
		"text": "Wait! I don't want to fight anymore. Tell me where the legendary sword is!",
	},
	{
		"speaker": "ANCIENT DRAGON",
		"text": "You are searching for the sword that imprisoned the Demon King?",
	},
	{
		"speaker": "KANA",
		"text": "Yes! I need its power to save the princess.",
	},
	{
		"speaker": "ANCIENT DRAGON",
		"text": "The legendary sword is not one weapon. It is formed from four elemental swords: Fire, Forest, Ocean and Wind.",
	},
	{
		"speaker": "KANA",
		"text": "Where can I find them?",
	},
	{
		"speaker": "ANCIENT DRAGON",
		"text": "They are scattered across distant lands, each protected by a powerful guardian. Your real journey begins now.",
	},
]

@onready var root_container: Control = $BottomMargin
@onready var speaker_panel: PanelContainer = $BottomMargin/OuterPanel/InnerMargin/MainVBox/HeaderRow/SpeakerBadge
@onready var speaker_label: Label = $BottomMargin/OuterPanel/InnerMargin/MainVBox/HeaderRow/SpeakerBadge/SpeakerMargin/SpeakerLabel
@onready var progress_label: Label = $BottomMargin/OuterPanel/InnerMargin/MainVBox/HeaderRow/ProgressLabel
@onready var dialogue_label: Label = $BottomMargin/OuterPanel/InnerMargin/MainVBox/BodyRow/DialogueLabel
@onready var next_button: Button = $BottomMargin/OuterPanel/InnerMargin/MainVBox/BodyRow/NextButton

var _current_index: int = -1
var _is_active: bool = false
var _bound_player: Node = null
var _bound_dragon: Node = null
var _subtitle_timer: float = 0.0
var _showing_subtitle: bool = false


func _ready() -> void:
	add_to_group("dragon_dialogue_ui")
	visible = false
	next_button.pressed.connect(_on_next_pressed)


func _process(delta: float) -> void:
	if _showing_subtitle and _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			hide_subtitle()


func is_dialogue_active() -> bool:
	return _is_active


func is_subtitle_visible() -> bool:
	return _showing_subtitle and visible


func show_subtitle(text: String, duration: float = 8.0) -> void:
	_is_active = false
	_showing_subtitle = true
	_subtitle_timer = duration
	root_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speaker_panel.visible = false
	progress_label.visible = false
	next_button.visible = false
	next_button.release_focus()
	dialogue_label.text = text
	visible = true


func hide_subtitle() -> void:
	_showing_subtitle = false
	_subtitle_timer = 0.0
	if not _is_active:
		visible = false


func start_dialogue(dragon_node: Node = null, player_node: Node = null) -> void:
	if _is_active:
		return
	_showing_subtitle = false
	_subtitle_timer = 0.0
	root_container.mouse_filter = Control.MOUSE_FILTER_STOP
	speaker_panel.visible = true
	progress_label.visible = true
	next_button.visible = true

	_bound_dragon = dragon_node
	_bound_player = player_node if player_node != null else get_tree().get_first_node_in_group("player")
	if _bound_player != null and _bound_player.has_method("set_dialogue_locked"):
		_bound_player.set_dialogue_locked(true)

	_is_active = true
	_current_index = 0
	visible = true
	_show_current_line()
	next_button.grab_focus()
	dialogue_started.emit()


func _show_current_line() -> void:
	if _current_index < 0 or _current_index >= DRAGON_DIALOGUE_LINES.size():
		_finish_dialogue()
		return

	var entry: Dictionary = DRAGON_DIALOGUE_LINES[_current_index]
	var speaker: String = entry["speaker"]
	var text: String = entry["text"]

	speaker_label.text = speaker
	if speaker == "KANA":
		speaker_label.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0, 1.0))
	else:
		speaker_label.add_theme_color_override("font_color", Color(1.0, 0.62, 0.3, 1.0))

	dialogue_label.text = text
	progress_label.text = "%d / %d" % [_current_index + 1, DRAGON_DIALOGUE_LINES.size()]
	line_changed.emit(_current_index, speaker, text)


func _on_next_pressed() -> void:
	if not _is_active:
		return
	_current_index += 1
	if _current_index >= DRAGON_DIALOGUE_LINES.size():
		_finish_dialogue()
	else:
		_show_current_line()


func _finish_dialogue() -> void:
	_is_active = false
	_current_index = -1
	if next_button != null:
		next_button.release_focus()
	visible = false
	if is_instance_valid(_bound_player) and _bound_player.has_method("set_dialogue_locked"):
		_bound_player.set_dialogue_locked(false)
	dialogue_finished.emit()
