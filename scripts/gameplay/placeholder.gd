class_name Placeholder
extends RefCounted
## Stand-in models made in code, used until the Blender models are assigned.
## Each one is a single closed mesh with smooth normals. Vertex colours are linear, like Blender's.


static func mushroom(cap := Color(0.93, 0.2, 0.36), stem := Color(1.0, 0.9, 0.74), size := 1.0) -> ArrayMesh:
	var gill := Color(0.98, 0.62, 0.5)
	return lathe([
		[0.0, 0.0, stem], [0.05, 0.0, stem], [0.062, 0.02, stem], [0.05, 0.08, stem], [0.042, 0.18, stem],
		[0.042, 0.28, stem], [0.05, 0.3, gill], [0.12, 0.285, gill], [0.185, 0.262, gill], [0.2, 0.27, cap],
		[0.198, 0.3, cap], [0.17, 0.355, cap], [0.12, 0.395, cap], [0.06, 0.418, cap], [0.0, 0.425, cap]], 28, size)


## A round crop: a melon or bulb sitting on a short stalk.
static func bulb(skin := Color(0.25, 0.75, 0.35), stalk := Color(0.2, 0.45, 0.2), size := 1.0) -> ArrayMesh:
	var light := skin.lightened(0.3)
	return lathe([
		[0.0, 0.0, stalk], [0.03, 0.0, stalk], [0.026, 0.05, stalk], [0.026, 0.09, stalk], [0.07, 0.1, light],
		[0.13, 0.14, light], [0.16, 0.2, skin], [0.16, 0.26, skin], [0.13, 0.33, skin], [0.08, 0.38, skin],
		[0.03, 0.42, stalk], [0.012, 0.47, stalk], [0.0, 0.475, stalk]], 28, size, 6, 0.1)


## Spins a side outline around the middle. Entries are [radius, height, colour], bottom to top.
## `lobes` and `lobe_depth` press grooves into it, like a pumpkin.
static func lathe(profile: Array, segments: int, size := 1.0, lobes := 0, lobe_depth := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var at := func(row: int, seg: int) -> Vector3:
		var a := TAU * (seg % segments) / segments
		var r: float = profile[row][0] * size * (1.0 - lobe_depth * absf(cos(a * lobes * 0.5)))
		return Vector3(cos(a) * r, profile[row][1] * size, sin(a) * r)
	for row in profile.size() - 1:
		var low: Color = profile[row][2]
		var high: Color = profile[row + 1][2]
		for s in segments:
			if profile[row][0] > 0.0:
				_tri(st, at.call(row, s), at.call(row, s + 1), at.call(row + 1, s), low, low, high)
			if profile[row + 1][0] > 0.0:
				_tri(st, at.call(row, s + 1), at.call(row + 1, s + 1), at.call(row + 1, s), low, high, high)
	st.generate_normals()
	st.index()
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca.srgb_to_linear())
	st.add_vertex(a)
	st.set_color(cb.srgb_to_linear())
	st.add_vertex(b)
	st.set_color(cc.srgb_to_linear())
	st.add_vertex(c)


## A solid block standing on the ground, with a collider.
static func box(size: Vector3, color: Color) -> Node3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	var visual := MeshInstance3D.new()
	visual.mesh = lathe([[0.0, 0.0, color], [0.7071, 0.0, color], [0.7071, 1.0, color], [0.0, 1.0, color]], 4)
	visual.rotation.y = PI / 4.0
	var turn := Node3D.new()
	turn.scale = size
	turn.add_child(visual)
	body.add_child(turn)
	return body


static func knife() -> ArrayMesh:
	var steel := Color(0.8, 0.88, 0.95)
	var edge := Color(1.0, 1.0, 1.0)
	var grip := Color(0.2, 0.55, 0.6)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_prism(st, [Vector2(0.06, 0.016), Vector2(-0.06, 0.018), Vector2(-0.06, -0.014), Vector2(0.06, -0.012)], 0.012, 0.012, grip, grip)
	_prism(st, [Vector2(-0.06, 0.02), Vector2(-0.27, 0.012), Vector2(-0.31, -0.012), Vector2(-0.25, -0.034), Vector2(-0.06, -0.03)], 0.005, 0.0008, steel, edge)
	st.generate_normals()
	return st.commit()


## An outline in the z/y plane given thickness along x. Points below the middle use `thin`.
static func _prism(st: SurfaceTool, outline: Array, thick: float, thin: float, top: Color, bottom: Color) -> void:
	var n := outline.size()
	var side := func(i: int, s: float) -> Vector3:
		var p: Vector2 = outline[i % n]
		return Vector3(s * (thick if p.y > 0.0 else thin), p.y, p.x)
	var tint := func(i: int) -> Color: return top if outline[i % n].y > 0.0 else bottom
	for i in range(1, n - 1):
		_tri(st, side.call(0, 1.0), side.call(i, 1.0), side.call(i + 1, 1.0), tint.call(0), tint.call(i), tint.call(i + 1))
		_tri(st, side.call(0, -1.0), side.call(i + 1, -1.0), side.call(i, -1.0), tint.call(0), tint.call(i + 1), tint.call(i))
	for i in n:
		_tri(st, side.call(i, 1.0), side.call(i, -1.0), side.call(i + 1, 1.0), tint.call(i), tint.call(i), tint.call(i + 1))
		_tri(st, side.call(i + 1, 1.0), side.call(i, -1.0), side.call(i + 1, -1.0), tint.call(i + 1), tint.call(i), tint.call(i + 1))


## An open sack, mouth up, with the inside visible.
static func bag() -> ArrayMesh:
	var cloth := Color(0.86, 0.6, 0.3)
	var rim := Color(0.95, 0.85, 0.55)
	var dark := Color(0.4, 0.24, 0.16)
	return lathe([
		[0.0, -0.17, cloth], [0.07, -0.165, cloth], [0.115, -0.12, cloth], [0.125, -0.05, cloth], [0.11, 0.0, cloth],
		[0.115, 0.012, rim], [0.115, 0.03, rim], [0.1, 0.03, rim], [0.098, 0.0, dark], [0.11, -0.05, dark],
		[0.1, -0.12, dark], [0.0, -0.15, dark]], 20)
