


class_name MovingPlatformOpposite
extends "res://Scripts/Environment/moving_platform.gd"
## MovingPlatform variant that moves in the opposite (-X) direction by default.


func _init() -> void:
	move_offset = Vector2(-240.0, 0.0)
