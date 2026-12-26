class_name PlayerHand
extends Node3D
## One of the player's hands.
## Outline only: movement-coder fills this in. See docs/BLUEPRINT.md.

signal planted(point: Vector3, normal: Vector3, speed: float)
signal unplanted
signal gripped(body: Node3D)
signal ungripped

var held: Holdable
var velocity := Vector3.ZERO


func pulse(_strength: float, _seconds: float) -> void:
	pass
