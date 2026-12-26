"""Builds the player's hands: two fingers and a thumb, set close together.

Run: python3 art/hands.py
Fingers point along +Y in Blender (-Z in Godot) and the palm faces down.
Each finger is its own object with its origin at the knuckle, so Godot can curl it.
"""
import math
import os
import bpy
from mathutils import Matrix, Vector

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "models")


def blob(name, spheres, origin):
    """One smooth closed shape from overlapping spheres (x, y, z, radius)."""
    bpy.ops.object.select_all(action="DESELECT")
    verts_obj = []
    for x, y, z, r in spheres:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=r, location=(x, y, z))
        verts_obj.append(bpy.context.object)
    for o in verts_obj:
        o.select_set(True)
    bpy.context.view_layer.objects.active = verts_obj[0]
    bpy.ops.object.join()
    obj = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    remesh = obj.modifiers.new("remesh", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = 0.0022
    smooth = obj.modifiers.new("smooth", "SMOOTH")
    smooth.factor, smooth.iterations = 0.5, 12
    dec = obj.modifiers.new("dec", "DECIMATE")
    dec.ratio = 0.12
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.shade_smooth()
    obj.name = obj.data.name = name
    obj.data.transform(Matrix.Translation(-Vector(origin)))
    obj.location = origin
    return obj


def chain(points, steps=7):
    out = []
    for a, b in zip(points, points[1:]):
        for i in range(steps):
            t = i / steps
            out.append(tuple(a[k] + (b[k] - a[k]) * t for k in range(4)))
    return out + [points[-1]]


def build(side):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = 1.0 if side == "left" else -1.0  # the left thumb is on the +X side
    fx = lambda pts: [(x * s, y, z, r) for x, y, z, r in pts]
    palm = chain(fx([(0, -0.050, 0, 0.024), (0, -0.025, 0, 0.028)]))
    for x in (-0.018, 0.0, 0.018):
        palm += chain(fx([(x * 0.6, -0.03, 0, 0.024), (x, 0.022, 0, 0.022)]))
    blob("Palm", palm, (0, 0, 0))
    for name, x, length in (("FingerA", 0.017, 0.075), ("FingerB", -0.017, 0.070)):
        pts = [(x, 0.026, 0.001, 0.0165), (x, 0.026 + length * 0.55, 0.004, 0.0155), (x, 0.026 + length, -0.004, 0.0175)]
        blob(name, chain(fx(pts)), (x * s, 0.026, 0))
    pts = [(0.022, -0.018, -0.004, 0.018), (0.043, 0.010, -0.008, 0.0155), (0.047, 0.036, -0.012, 0.0165)]
    blob("Thumb", chain(fx(pts)), (0.022 * s, -0.018, -0.004))
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects for p in o.data.polygons)
    path = os.path.abspath(os.path.join(OUT, f"hand_{side}.glb"))
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_materials="NONE")
    print(f"{side}: {tris} triangles -> {path}")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    build("left")
    build("right")
