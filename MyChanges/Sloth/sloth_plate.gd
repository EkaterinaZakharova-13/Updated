extends "res://Scripts/pressure_plate.gd"
## MyChanges/Sloth: a pressure plate that a crate OR a Shade can hold down.

func _ready() -> void:
	collision_mask |= 8
	super._ready()


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("SlothWeight"):
		if not _occupying_crates.has(body):
			_occupying_crates.append(body)
		_update_pressed_state()
		return
	super._on_body_entered(body)


func is_pressed() -> bool:
	return _is_pressed
