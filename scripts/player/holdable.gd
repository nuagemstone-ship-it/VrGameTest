class_name Holdable
extends Node3D
## Something that lives in a holster and can be taken by a hand.
## Put it anywhere in a scene: it finds the player and goes to its holster by itself.
## Squeeze near the holster to take it, let go and it flies back, so it can never be lost.
## See docs/BLUEPRINT.md.

const RETURN_SECONDS := 0.15

## Which holster it lives in. The player has one: &"chest".
@export var holster: StringName = &"chest"
## Where the item sits in the right hand. The left hand gets the mirror image.
@export var grip_offset := Transform3D.IDENTITY

## The hand holding it, or null when it is in the holster.
var hand: PlayerHand

var _return_from := Transform3D.IDENTITY
var _return_left := 0.0


## Called when a hand takes it.
func _on_taken(_hand: PlayerHand) -> void:
	pass


## Called when it has been let go and is on its way to the holster.
func _on_stowed() -> void:
	pass


## Called every physics step while a hand holds it, after the hand has moved.
func _on_held(_hand: PlayerHand, _delta: float) -> void:
	pass


# _notification still runs when an extending script writes its own _ready.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_TREE:
			top_level = true
			add_to_group(&"holdable")
			_join.call_deferred()
		NOTIFICATION_EXIT_TREE:
			if is_instance_valid(hand):
				hand.held = null
			hand = null
			var player := _player()
			if player != null:
				player.remove_holdable(self)


func _join() -> void:
	var player := _player()
	if player != null:
		player.add_holdable(self)


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player if is_inside_tree() else null


## The player calls this. Extending scripts should use _on_taken instead.
func take(by: PlayerHand) -> void:
	hand = by
	hand.held = self
	_return_left = 0.0
	_on_taken(by)


## The player calls this. Extending scripts should use _on_stowed instead.
func stow() -> void:
	if is_instance_valid(hand):
		hand.held = null
	hand = null
	_return_from = global_transform
	_return_left = RETURN_SECONDS
	_on_stowed()


## Where the item sits in one hand.
func grip_in(which: PlayerHand) -> Transform3D:
	if which.model.side < 0.0:
		return grip_offset
	var flip := Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
	return Transform3D(flip * grip_offset.basis * flip, flip * grip_offset.origin)


## Keeps the item in the hand or in its holster.
func follow(holster_place: Transform3D, delta: float) -> void:
	if is_instance_valid(hand):
		global_transform = hand.global_transform * grip_in(hand)
		return
	_return_left = maxf(_return_left - delta, 0.0)
	var t := _return_left / RETURN_SECONDS
	global_transform = holster_place.interpolate_with(_return_from, t * t) if t > 0.0 else holster_place
