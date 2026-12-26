class_name Holdable
extends Node3D
## Something that lives in a holster and can be taken by a hand.
## Outline only: movement-coder fills this in. See docs/BLUEPRINT.md.

@export var holster: StringName = &"chest"
@export var grip_offset := Transform3D.IDENTITY

var hand: PlayerHand


func _on_taken(_hand: PlayerHand) -> void:
	pass


func _on_stowed() -> void:
	pass


func _on_held(_hand: PlayerHand, _delta: float) -> void:
	pass
