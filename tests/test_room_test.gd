extends SceneTree
## godot --headless --xr-mode off -s tests/test_room_test.gd

var _failed := false


func _init() -> void:
	var room: Node3D = load("res://scenes/test_room.tscn").instantiate()
	root.add_child(room)
	await process_frame
	var cam: Node3D = room.get_node("XROrigin3D/XRCamera3D")
	var start := cam.global_position
	room.move(Vector2(0, 1), 0.4)
	_check("stick forward moves 1 m forward", cam.global_position.is_equal_approx(start + Vector3(0, 0, -1)))
	var before := cam.global_position
	room.turn(1.0)
	_check("turning keeps the head in place", cam.global_position.is_equal_approx(before))
	_check("stick right turns right 45 degrees", absf(rad_to_deg(cam.global_basis.get_euler().y) + 45.0) < 0.01)
	room.turn(1.0)
	_check("holding the stick turns once", absf(rad_to_deg(cam.global_basis.get_euler().y) + 45.0) < 0.01)
	for i in 100:
		room.move(Vector2(0, 1), 0.1)
	_check("walls stop you", absf(cam.global_position.x) <= 4.61 and absf(cam.global_position.z) <= 4.61)
	for side in ["LeftHand", "RightHand"]:
		var hand: Node3D = room.get_node("XROrigin3D/" + side)
		_check(side + " is one connected mesh", hand.find_children("*", "MeshInstance3D", true, false).size() == 1)
		var bones: Skeleton3D = hand.find_children("*", "Skeleton3D", true, false)[0]
		hand.set_curl(0.0, 0.0)
		var open := bones.get_bone_global_pose(bones.find_bone("FingerA2")).origin
		hand.set_curl(1.0, 1.0)
		_check(side + " fingers curl towards the palm", bones.get_bone_global_pose(bones.find_bone("FingerA2")).origin.y < open.y - 0.02)
	_check("action map loads", load("res://openxr_action_map.tres") is OpenXRActionMap)
	quit(1 if _failed else 0)


func _check(what: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", what)
	_failed = _failed or not ok
