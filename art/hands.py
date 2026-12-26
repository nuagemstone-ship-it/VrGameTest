"""Builds the player's hands: forearm, slim palm, two fingers in a slight V and a thumb out to the side.

Run: python3 art/hands.py
Each hand is ONE closed mesh bent by a skeleton, so there are no seams.
Fingers point along +Y in Blender (-Z in Godot) and the palm faces down.
Bones: Palm, FingerA1/A2, FingerB1/B2, Thumb1/Thumb2.
"""
import os
import bpy
from mathutils import Vector

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "models")

# name, parent, start, end (left hand, metres)
BONES = [
    ("Palm", None, (0, -0.230, 0), (0, 0.018, 0)),
    ("FingerA1", "Palm", (0.0165, 0.022, 0.002), (0.0215, 0.050, 0.005)),
    ("FingerA2", "FingerA1", (0.0215, 0.050, 0.005), (0.0260, 0.079, 0.000)),
    ("FingerB1", "Palm", (-0.0165, 0.022, 0.002), (-0.0205, 0.050, 0.005)),
    ("FingerB2", "FingerB1", (-0.0205, 0.050, 0.005), (-0.0235, 0.082, 0.000)),
    ("Thumb1", "Palm", (0.018, -0.040, -0.004), (0.050, -0.012, -0.007)),
    ("Thumb2", "Thumb1", (0.050, -0.012, -0.007), (0.066, 0.011, -0.009)),
]


def chain(points, steps=8):
    out = []
    for a, b in zip(points, points[1:]):
        for i in range(steps):
            t = i / steps
            out.append([a[k] + (b[k] - a[k]) * t for k in range(4)])
    return out + [list(points[-1])]


def finger(base, mid, tip):
    """Slim finger: a little thicker at the joint and near the tip."""
    lerp = lambda a, b, k: [a[i] + (b[i] - a[i]) * k for i in range(3)]
    return chain([
        (*base, 0.0155), (*lerp(base, mid, 0.55), 0.0120), (*mid, 0.0127),
        (*lerp(mid, tip, 0.45), 0.0112), (*lerp(mid, tip, 0.8), 0.0117), (*tip, 0.0100),
    ], 5)


def shape():
    # forearm, narrowing to the wrist
    s = chain([(0, -0.225, 0, 0.035), (0, -0.150, 0, 0.033), (0, -0.085, 0, 0.0255)], 10)
    # palm: narrow at the wrist, wide at the knuckles
    for x in (-0.017, -0.0085, 0.0, 0.0085, 0.017):
        s += chain([(x * 0.35, -0.080, 0, 0.0235), (x * 0.8, -0.035, 0.001, 0.0215), (x, 0.012, 0.002, 0.0175)], 6)
    s += finger((0.0165, 0.018, 0.002), (0.0215, 0.050, 0.005), (0.0260, 0.079, 0.000))
    s += finger((-0.0165, 0.018, 0.002), (-0.0205, 0.050, 0.005), (-0.0235, 0.082, 0.000))
    # thumb, with a soft pad where it joins the palm
    s += chain([(0.006, -0.058, -0.003, 0.0215), (0.028, -0.032, -0.005, 0.0185), (0.050, -0.012, -0.007, 0.0142),
                (0.058, -0.001, -0.008, 0.0122), (0.066, 0.011, -0.009, 0.0105)], 6)
    return s


def paint(hand, joints):
    """Skin tone in the vertex colours: soft blotches, darker joints, lighter palm."""
    from mathutils import noise
    layer = hand.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for v in hand.data.vertices:
        tone = 0.90 + 0.16 * noise.noise(v.co * 55.0) + 0.10 * noise.noise(v.co * 140.0)
        crease = min((v.co - j).length for j in joints)
        if v.normal.z > 0.1:
            tone -= 0.26 * max(0.0, 1.0 - crease / 0.017)
        elif v.normal.z < -0.3:
            tone += 0.10
        tone = max(0.45, min(1.0, tone))
        layer.data[v.index].color = (tone, tone, tone, 1.0)
    hand.data.color_attributes.active_color = layer


def distance(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


def build(side):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = 1.0 if side == "left" else -1.0  # the left thumb is on the +X side
    for x, y, z, r in shape():
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=8, radius=r, location=(x * s, y, z))
        bpy.context.object.scale.z = 0.86
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.join()
    hand = bpy.context.object
    hand.name = hand.data.name = "Hand"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    m = hand.modifiers.new("remesh", "REMESH")
    m.mode, m.voxel_size = "VOXEL", 0.0020
    m = hand.modifiers.new("smooth", "SMOOTH")
    m.factor, m.iterations = 0.5, 16
    m = hand.modifiers.new("dec", "DECIMATE")
    m.ratio = 0.16
    for m in list(hand.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.shade_smooth()

    flip = lambda v: Vector((v[0] * s, v[1], v[2]))
    arm = bpy.data.objects.new("Rig", bpy.data.armatures.new("Rig"))
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, a, b in BONES:
        bone = arm.data.edit_bones.new(name)
        bone.head, bone.tail = flip(a), flip(b)
        if parent:
            bone.parent = arm.data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")

    # Soft weights: each point follows its nearest bones, blended at the joints.
    groups = {b[0]: hand.vertex_groups.new(name=b[0]) for b in BONES}
    segs = {n: (flip(a), flip(b)) for n, _, a, b in BONES}
    # The palm is wide, so it is measured as three lines.
    palm = [(flip((x * 0.4, -0.220, 0)), flip((x, 0.010, 0))) for x in (-0.018, 0.0, 0.018)]
    weights = []
    for v in hand.data.vertices:
        near = min(segs, key=lambda n: distance(v.co, *segs[n]) if n != "Palm" else min(distance(v.co, *p) for p in palm))
        family = near[:-1] if near != "Palm" else None
        w = {}
        for n in segs:
            if n != "Palm" and family and not n.startswith(family):
                continue  # one finger never drags its neighbour
            d = min(distance(v.co, *p) for p in palm) if n == "Palm" else distance(v.co, *segs[n])
            w[n] = 1.0 / max(d, 0.002) ** 6
        top = sorted(w.items(), key=lambda kv: -kv[1])[:4]
        total = sum(x for _, x in top)
        weights.append({n: x / total for n, x in top})
    # Even the weights out across the skin, so joints bend without creases.
    around = [[] for _ in hand.data.vertices]
    for e in hand.data.edges:
        i, j = e.vertices
        around[i].append(j)
        around[j].append(i)
    for _ in range(10):
        weights = [
            {n: 0.5 * weights[i].get(n, 0.0) + 0.5 * sum(weights[j].get(n, 0.0) for j in near) / len(near) for n in segs}
            for i, near in enumerate(around)
        ]
    for i, w in enumerate(weights):
        top = sorted(w.items(), key=lambda kv: -kv[1])[:4]
        total = sum(x for _, x in top)
        for n, x in top:
            if x > 0.0:
                groups[n].add([i], x / total, "REPLACE")
    paint(hand, [flip(b[2]) for b in BONES if b[0] != "Palm"])
    hand.parent = arm
    hand.modifiers.new("rig", "ARMATURE").object = arm

    import bmesh
    bm = bmesh.new()
    bm.from_mesh(hand.data)
    open_edges = sum(not e.is_manifold for e in bm.edges)
    seen, islands = set(), 0
    for v in bm.verts:
        if v in seen:
            continue
        islands += 1
        stack = [v]
        while stack:
            q = stack.pop()
            if q not in seen:
                seen.add(q)
                stack += [e.other_vert(q) for e in q.link_edges]
    tris = sum(len(f.verts) - 2 for f in bm.faces)
    assert islands == 1 and open_edges == 0, (islands, open_edges)
    path = os.path.abspath(os.path.join(OUT, f"hand_{side}.glb"))
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_materials="NONE",
                              export_vertex_color="ACTIVE", export_active_vertex_color_when_no_material=True, export_animations=False)
    print(f"{side}: one closed mesh, {tris} triangles, {len(BONES)} bones")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    build("left")
    build("right")
