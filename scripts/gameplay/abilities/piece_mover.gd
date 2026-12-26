class_name PieceMover
extends Node
## Moves one big piece by code, so it can carry the player: a falling trunk, a floating melon.
## Cut it and one part goes on, the others drop.

var piece: LoosePiece


func _init() -> void:
	process_physics_priority = -20


func start(of_piece: LoosePiece) -> void:
	piece = of_piece
	piece.mover = self
	piece.set_state(LoosePiece.State.PLACED)
	PieceManager.of(piece).add_child(self)


## The part that goes on after a cut, or null if all of it drops.
func keep(_parts: Array[PieceManager.Part]) -> PieceManager.Part:
	return null


## The piece is an ordinary one again.
func stop() -> void:
	if piece != null:
		piece.mover = null
		piece = null
	queue_free()
