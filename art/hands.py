"""Builds the player's hands: two fingers and a thumb, set close together.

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
    ("Palm", None, (0, -0.060, 0), (0, 0.020, 0)),
    ("FingerA1", "Palm", (0.0195, 0.024, 0.001), (0.0195, 0.064, 0.003)),
    ("FingerA2", "FingerA1", (0.0195, 0.064, 0.003), (0.0195, 0.103, -0.003)),
    ("FingerB1", "Palm", (-0.0195, 0.024, 0.001), (-0.0195, 0.061, 0.003)),
    ("FingerB2", "FingerB1", (-0.0195, 0.061, 0.003), (-0.0195, 0.097, -0.003)),
    ("Thumb1", "Palm", (0.020, -0.022, -0.004), (0.047, 0.006, -0.008)),
    ("Thumb2", "Thumb1", (0.047, 0.006, -0.008), (0.054, 0.036, -0.011)),
]


def chain(points, steps=8):
    out = []
    for a, b in zip(points, points[1:]):
        for i in range(steps):
            t = i / steps
            out.append([a[k] + (b[k] - a[k]) * t for k in range(4)])
    return out + [list(points[-1])]


def shape():
    s = chain([(0, -0.052, 0, 0.023), (0, -0.025, 0, 0.027)])
    for x in (-0.018, -0.009, 0.0, 0.009, 0.018):
        s += chain([(x * 0.5, -0.03, 0, 0.024), (x, 0.018, 0, 0.0205)])
    s += chain([(0.0185, 0.010, 0, 0.0185), (0.0195, 0.064, 0.003, 0.0155), (0.0195, 0.103, -0.003, 0.0165)])
    s += chain([(-0.0185, 0.010, 0, 0.0185), (-0.0195, 0.061, 0.003, 0.0155), (-0.0195, 0.097, -0.003, 0.0165)])
    s += chain([(0.012, -0.030, -0.002, 0.021), (0.046, 0.006, -0.008, 0.0155), (0.054, 0.036, -0.011, 0.0160)])
    return s


def distance(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


def build(side):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = 1.0 if side == "left" else -1.0  # the left thumb is on the +X side
    for x, y, z, r in shape():
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=r, location=(x * s, y, z))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.join()
    hand = bpy.context.object
    hand.name = hand.data.name = "Hand"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    m = hand.modifiers.new("remesh", "REMESH")
    m.mode, m.voxel_size = "VOXEL", 0.0018
    m = hand.modifiers.new("smooth", "SMOOTH")
    m.factor, m.iterations = 0.5, 40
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
    palm = [(flip((x * 0.5, -0.055, 0)), flip((x, 0.014, 0))) for x in (-0.018, 0.0, 0.018)]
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
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_materials="NONE", export_animations=False)
    print(f"{side}: one closed mesh, {tris} triangles, {len(BONES)} bones")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    build("left")
    build("right")
