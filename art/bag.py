"""Builds the harvest bag: a plump cloth sack, cinched by a rope behind a brass ring.

Run: python3 art/bag.py
The mouth faces +Y in Blender (-Z in Godot). The origin is the middle of the handle grip.
Shape key "full" swells the sack.
"""
import math
import os
import bpy

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "models", "bag.glb")
MOUTH = 0.165
DROP = MOUTH + 0.088  # the grip sits this far above the middle of the mouth
CLOTH, CLOTH_DARK, INSIDE = (0.30, 0.10, 0.62), (0.21, 0.06, 0.47), (0.055, 0.02, 0.13)
BRASS, ROPE, ROPE_DARK = (1.0, 0.60, 0.08), (1.0, 0.84, 0.55), (0.80, 0.52, 0.24)
LEATHER, LEATHER_DARK, GLOW = (0.55, 0.17, 0.06), (0.32, 0.08, 0.03), (0.10, 0.90, 0.72)

rest, full, faces, colors = [], [], [], []


def add(points, quads, color):
    """points: list of (resting position, full position)."""
    n = len(rest)
    for a, b in points:
        rest.append(a)
        full.append(b)
    for i, q in enumerate(quads):
        faces.append([k + n for k in q])
        colors.append(color(i) if callable(color) else color)


def curve(t, keys):
    """Smooth curve through (t, value) keys."""
    for (t0, v0), (t1, v1) in zip(keys, keys[1:]):
        if t <= t1:
            k = (t - t0) / (t1 - t0)
            return v0 + (v1 - v0) * k * k * (3 - 2 * k)
    return keys[-1][1]


def sack(t, a, fill, lift=0.0, folds=1.0):
    """A point on the cloth. t runs from the mouth (0) to the bottom (1)."""
    belly = 0.192 + 0.050 * fill
    if t < 0.16:
        r = curve(t, [(0, MOUTH), (0.16, 0.128)])
    else:
        k = (t - 0.16) / 0.84
        r = 0.128 + (belly - 0.128) * math.sin(min(1.0, k / 0.5) * math.pi / 2) if k < 0.5 else belly * math.sqrt(max(0.0, 1 - ((k - 0.5) / 0.5) ** 2.4))
    fold = math.exp(-((t - 0.16) / 0.13) ** 2) * (1 - 0.35 * fill)
    r *= 1 + 0.055 * folds * fold * math.cos(12 * a)
    r += lift
    y = -(0.40 + 0.04 * fill) * t
    sag = -(0.050 + 0.020 * fill) * curve(t, [(0, 0), (0.16, 0), (0.75, 1), (1, 1)])
    return (r * math.cos(a), y, r * math.sin(a) + sag - DROP)


def both(f):
    return (f(0.0), f(1.0))


def grid(rows, cols, wrap):
    q = []
    for i in range(rows - 1):
        for j in range(cols if wrap else cols - 1):
            k = (j + 1) % cols
            q.append((i * cols + j, i * cols + k, (i + 1) * cols + k, (i + 1) * cols + j))
    return q


def tube(path, radius, color, sides=10, closed=False, twist=0.0, flute=0.0, flute_n=3):
    """A round tube along path, a list of (resting, full) points."""
    def frame(pts, i, j):
        n = len(pts)
        a = pts[(i - 1) % n] if closed or i > 0 else pts[i]
        b = pts[(i + 1) % n] if closed or i < n - 1 else pts[i]
        d = [b[k] - a[k] for k in range(3)]
        ln = math.sqrt(sum(x * x for x in d))
        d = [x / ln for x in d]
        up = (0, 1, 0) if abs(d[1]) < 0.9 else (1, 0, 0)
        s = [d[1] * up[2] - d[2] * up[1], d[2] * up[0] - d[0] * up[2], d[0] * up[1] - d[1] * up[0]]
        ln = math.sqrt(sum(x * x for x in s))
        s = [x / ln for x in s]
        u = [s[1] * d[2] - s[2] * d[1], s[2] * d[0] - s[0] * d[2], s[0] * d[1] - s[1] * d[0]]
        an = 2 * math.pi * j / sides
        rr = radius(i / (n - 1)) if callable(radius) else radius
        rr *= 1 + flute * math.cos(flute_n * (an + twist * i))
        return tuple(pts[i][k] + rr * (math.cos(an) * s[k] + math.sin(an) * u[k]) for k in range(3))
    r0, r1 = [p[0] for p in path], [p[1] for p in path]
    n = len(path)
    pts = [(frame(r0, i, j), frame(r1, i, j)) for i in range(n) for j in range(sides)]
    q = grid(n, sides, True)
    if closed:
        q += [((n - 1) * sides + j, (n - 1) * sides + (j + 1) % sides, (j + 1) % sides, j) for j in range(sides)]
    else:
        q += [tuple(range(sides - 1, -1, -1)), tuple((n - 1) * sides + j for j in range(sides))]
    add(pts, q, color)


def ball(center, r, color, seg=12, rows=7):
    pts, q = [], []
    for i in range(rows):
        p = math.pi * (0.06 + 0.88 * i / (rows - 1))
        for j in range(seg):
            a = 2 * math.pi * j / seg
            off = (r * math.sin(p) * math.cos(a), r * math.cos(p), r * math.sin(p) * math.sin(a))
            pts.append(tuple(tuple(c[k] + off[k] for k in range(3)) for c in center))
    q = grid(rows, seg, True) + [tuple(range(seg - 1, -1, -1)), tuple((rows - 1) * seg + j for j in range(seg))]
    add(pts, q, color)


def dense(outline, step=0.12):
    """Adds points along long edges, so a flat shape can follow the curved cloth."""
    out = []
    for (u0, v0), (u1, v1) in zip(outline, outline[1:] + outline[:1]):
        n = max(1, math.ceil(math.hypot(u1 - u0, v1 - v0) / step))
        out += [(u0 + (u1 - u0) * i / n, v0 + (v1 - v0) * i / n) for i in range(n)]
    return out


SIZE, PATCH_T = 0.075, 0.56


def on_cloth(u, v, side, lift):
    """A point on the side of the bag: u is up, v is towards the bottom."""
    a0 = 0.02 if side > 0 else math.pi - 0.02
    return both(lambda f: sack(PATCH_T + v * SIZE / 0.40, a0 + side * u * SIZE / 0.19, f, lift))


def decal(outline, side, lift, color, middle=(0.0, 0.0)):
    """A shape laid on the cloth, from (u, v) points."""
    outline = dense(outline)
    mu, mv = middle
    def place(u, v, up):
        return on_cloth(mu + u, mv + v, side, up)
    n, rings = len(outline), (1.0, 0.66, 0.33)
    pts = [place(u, v, lift - 0.006) for u, v in outline]
    for k in rings:
        pts += [place(u * k, v * k, lift) for u, v in outline]
    pts.append(place(0, 0, lift))
    q = grid(len(rings) + 1, n, True)
    q += [(len(rings) * n + j, len(rings) * n + (j + 1) % n, len(pts) - 1) for j in range(n)]
    add(pts, q, color)


def build():
    # cloth: outside, then back up the inside
    seg, rows = 48, 20
    ts = [i / (rows - 1) * 0.992 for i in range(rows)]
    ang = [2 * math.pi * j / seg for j in range(seg)]
    outer = [both(lambda f, t=t, a=a: sack(t, a, f)) for t in ts for a in ang]
    band = lambda i: CLOTH_DARK if (i // seg) in (12, 13, 16) else CLOTH
    add(outer + [both(lambda f: sack(1.0, 0, f))], grid(rows, seg, True) + [((rows - 1) * seg + j, (rows - 1) * seg + (j + 1) % seg, rows * seg) for j in range(seg)], band)
    inner = [both(lambda f, t=t, a=a: sack(t, a, f, -0.008)) for t in ts[:-1] for a in ang]
    m = rows - 1
    add(inner, [q[::-1] for q in grid(m, seg, True)] + [tuple((m - 1) * seg + j for j in reversed(range(seg)))], INSIDE)

    # brass ring round the mouth
    ring = [((MOUTH * math.cos(a), 0.004, MOUTH * math.sin(a) - DROP),) * 2 for a in ang]
    tube(ring, 0.0135, BRASS, closed=True)

    # rope at the neck, with a knot and two tails
    turns = 56
    neck = lambda j, up: both(lambda f: sack(0.16, 2 * math.pi * j / turns, f, up, 0.0))
    tube([neck(j, 0.0195) for j in range(turns)], 0.0115, lambda i: ROPE_DARK if ((i // 8) + (i % 8)) % 4 == 0 else ROPE, sides=8, closed=True)
    knot = both(lambda f: sack(0.16, 1.0, f, 0.034, 0.0))
    ball(knot, 0.021, ROPE)
    for bend, length in ((-0.30, 0.085), (0.16, 0.110)):
        path = []
        for i in range(9):
            k = i / 8
            path.append(both(lambda f: sack(0.16 + 0.10 * k + length * k, 1.0 + bend * math.sin(k * 1.6), f, 0.022 - 0.010 * k)))
        tube(path, 0.0075, lambda i: ROPE_DARK if ((i // 10) + (i % 10)) % 5 == 0 else ROPE)
        ball(path[-1], 0.0135, BRASS)

    # handle: an arch over the ring with a wrapped grip
    arch = []
    for i in range(33):
        a = math.pi * i / 32
        x = 0.112 * math.copysign(abs(math.cos(a)) ** 0.62, math.cos(a))
        z = -0.133 + 0.133 * abs(math.sin(a)) ** 0.62
        arch.append(((x, 0.004, z),) * 2)
    tube(arch, lambda k: 0.0105 + (0.0065 if 0.33 < k < 0.67 else 0.0), lambda i: (LEATHER if (i // 10) % 2 else LEATHER_DARK) if 11 <= i // 10 <= 20 else BRASS)
    for sx in (-1, 1):
        ball(((sx * 0.112, 0.004, -0.133),) * 2, 0.021, LEATHER)

    # leather patch with a glowing mushroom and stitches, on both sides
    def rounded(w, h, r, n=5):
        out = []
        for cx, cy, s in ((w - r, h - r, 0), (r - w, h - r, 1), (r - w, r - h, 2), (w - r, r - h, 3)):
            out += [(cx + r * math.cos((s + i / n) * math.pi / 2), cy + r * math.sin((s + i / n) * math.pi / 2)) for i in range(n + 1)]
        return out
    cap = [(0.52 * math.sin(math.pi * i / 16) - 0.10, 0.74 * math.cos(math.pi * i / 16)) for i in range(17)]
    cap += [(-0.24, -0.66), (-0.20, -0.30), (-0.17, 0.0), (-0.20, 0.30), (-0.24, 0.66)]
    stem = [(0.24, 0.17), (0.24, -0.17), (-0.26, -0.20), (-0.36, -0.25), (-0.40, 0.0), (-0.36, 0.25), (-0.26, 0.20)]
    for side in (1, -1):
        decal(rounded(1.0, 1.1, 0.35), side, 0.0050, LEATHER)
        decal(stem, side, 0.0080, ROPE, (-0.28, 0.0))
        decal(cap, side, 0.0100, GLOW, (0.12, 0.0))
        edge = dense(rounded(0.85, 0.95, 0.25), 0.03)
        for i in range(0, len(edge) - 4, 7):
            tube([on_cloth(*edge[i + k], side, 0.0062) for k in (0, 2, 4)], 0.0022, ROPE, sides=3)


def export():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = bpy.data.meshes.new("Bag")
    mesh.from_pydata(rest, [], faces)
    obj = bpy.data.objects.new("Bag", mesh)
    bpy.context.collection.objects.link(obj)
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for poly, c in zip(mesh.polygons, colors):
        poly.use_smooth = True
        for i in poly.loop_indices:
            layer.data[i].color = (*c, 1.0)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    obj.shape_key_add(name="Basis")
    key = obj.shape_key_add(name="full")
    for i, p in enumerate(full):
        key.data[i].co = p
    mesh.color_attributes.active_color = mesh.color_attributes["Color"]
    path = os.path.abspath(OUT)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_materials="NONE",
                              export_vertex_color="ACTIVE", export_active_vertex_color_when_no_material=True, export_animations=False)
    print("bag:", sum(len(p.vertices) - 2 for p in mesh.polygons), "triangles")


build()
export()
