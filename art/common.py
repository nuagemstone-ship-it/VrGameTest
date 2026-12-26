"""Shared helpers for the model scripts.

How a model is made:
1. Describe the shape as a distance function f(P) (negative inside, metres). P is an (n, 3) array in Blender
   axes: +Y is forward (-Z in Godot), +Z is up.
2. solid() turns it into ONE closed mesh with a triangle budget.
3. crisp() cuts clean lines into the mesh where a colour changes, so colour areas end on mesh edges.
4. export() writes the .glb with vertex colours, smooth normals and an optional collision mesh, and checks it.

Vertex colour alpha is a glow mask: 1 is normal lit colour, 0 is fully glowing.
"""
import os
import sys
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "assets", "models"))
F32 = np.float32


# ---------------------------------------------------------------- colour
def rgb(h):
    """'#rrggbb' to an sRGB triple."""
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])


def linear(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def mix(a, b, t):
    t = np.clip(np.asarray(t, float), 0, 1)
    if t.ndim == 1:
        t = t[:, None]
    return a * (1 - t) + b * t


def ramp(t, *stops):
    """Colour ramp over evenly spread '#hex' stops."""
    cols = np.array([rgb(s) for s in stops])
    x = np.clip(t, 0, 1) * (len(cols) - 1)
    i = np.minimum(x.astype(int), len(cols) - 2)
    return mix(cols[i], cols[i + 1], x - i)


def pick(mask, a, b):
    """a where mask, else b."""
    return np.where(np.asarray(mask)[:, None], a, b)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- distance functions
def vec(*a):
    return np.array(a, F32)


def length(v):
    return np.sqrt((v * v).sum(-1))


def smin(a, b, k):
    """Union with a soft joint about k wide."""
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def smax(a, b, k):
    return -smin(-a, -b, k)


def sphere(P, c, r):
    return length(P - vec(*c)) - r


def ellipsoid(P, c, r):
    q = P - vec(*c)
    r = vec(*r)
    k0 = length(q / r)
    k1 = length(q / (r * r))
    return np.where(k0 < 1e-4, -r.min(), k0 * (k0 - 1) / np.maximum(k1, 1e-6))


def capsule(P, a, b, ra, rb=None):
    """Line from a to b, radius ra to rb."""
    rb = ra if rb is None else rb
    a, b = vec(*a), vec(*b)
    ab = b - a
    t = np.clip(((P - a) @ ab) / max(float(ab @ ab), 1e-9), 0, 1)
    return length(P - a - t[:, None] * ab) - (ra + (rb - ra) * t)


def tube(P, pts, k=0.0):
    """Thick line through (x, y, z, radius) points."""
    d = None
    for a, b in zip(pts, pts[1:]):
        e = capsule(P, a[:3], b[:3], a[3], b[3])
        d = e if d is None else smin(d, e, k)
    return d


def spline(pts, steps=6):
    """Smooth curve through points of any size (Catmull-Rom)."""
    p = np.array(pts, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        for s in range(steps):
            t = s / steps
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t ** 2
                              + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return np.vstack(out + [p[-2]])


def rot(axis, deg):
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    return {"x": np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), "y": np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]),
            "z": np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])}[axis].astype(F32)


def box(P, c, half, r=0.0, R=None):
    """Rounded box. R turns it."""
    q = P - vec(*c)
    if R is not None:
        q = q @ R
    q = np.abs(q) - (vec(*half) - r)
    return length(np.maximum(q, 0)) + np.minimum(q.max(-1), 0) - r


def cylinder(P, a, b, ra, rb=None, r=0.0):
    """Flat-ended round bar from a to b, edges rounded by r."""
    rb = ra if rb is None else rb
    a, b = vec(*a), vec(*b)
    ab = b - a
    n = float(np.sqrt(ab @ ab))
    h = (P - a) @ (ab / n)
    rad = length(P - a - h[:, None] * (ab / n))
    t = np.clip(h / n, 0, 1)
    dr = rad - (ra + (rb - ra) * t) + r
    dh = np.abs(h - n / 2) - n / 2 + r
    return np.sqrt(np.maximum(dr, 0) ** 2 + np.maximum(dh, 0) ** 2) + np.minimum(np.maximum(dr, dh), 0) - r


def torus(P, c, R, r, axis=2):
    q = P - vec(*c)
    o = [i for i in range(3) if i != axis]
    return np.sqrt((np.sqrt(q[:, o[0]] ** 2 + q[:, o[1]] ** 2) - R) ** 2 + q[:, axis] ** 2) - r


def directions(n, seed=0, jitter=0.35):
    """n roughly even directions."""
    i = np.arange(n) + 0.5
    z = 1 - 2 * i / n
    a = i * 2.399963
    d = np.stack([np.cos(a) * np.sqrt(1 - z * z), np.sin(a) * np.sqrt(1 - z * z), z], 1)
    d += np.random.default_rng(seed).normal(0, jitter, d.shape)
    return (d / np.linalg.norm(d, axis=1, keepdims=True)).astype(F32)


def rock(P, c, r, seed=0, planes=14, edge=0.12, R=None, flat=None):
    """Chunky boulder cut by flat planes with soft edges. flat: height (0 to 1) of a level top."""
    rng = np.random.default_rng(seed)
    q = P - vec(*c)
    if R is not None:
        q = q @ R
    r = vec(*r)
    q = q / r
    n = directions(planes, seed)
    h = rng.uniform(0.80, 1.0, planes).astype(F32)
    if flat is not None:
        n = np.vstack([n[n[:, 2] < 0.75], [[0, 0, 1]]]).astype(F32)
        h = np.append(h[:len(n) - 1], flat).astype(F32)
    m = q @ n.T - h
    top = m.max(1)
    d = top + edge * np.log(np.exp((m - top[:, None]) / edge).sum(1)) - edge * 0.5
    return smax(d, length(q) - 1.15, 0.12) * float(r.min())


def add_local(d, P, c, reach, part, k):
    """Join a small part to d, working only on points near it (fast)."""
    i = np.nonzero(((P - vec(*c)) ** 2).sum(1) < reach * reach)[0]
    if len(i):
        d[i] = smin(d[i], part(P[i]), k)
    return d


def _hash(ix, iy, iz, seed):
    h = (ix * 374761393 + iy * 668265263 + iz * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF).astype(F32) / 32767.5 - 1


def noise(P, scale, seed=0):
    """Smooth random bumps, about -1 to 1. scale: bump size in metres (number or x, y, z)."""
    q = P / np.asarray(scale, F32) + 1000.0
    i = np.floor(q).astype(np.int64)
    f = (q - i).astype(F32)
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = np.abs(1 - dx - f[:, 0]) * np.abs(1 - dy - f[:, 1]) * np.abs(1 - dz - f[:, 2])
                out = out + w * _hash(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed)
    return out


def gradient(f, P, h):
    g = np.stack([f(P + vec(*(h if i == j else 0 for j in range(3)))) - f(P - vec(*(h if i == j else 0 for j in range(3))))
                  for i in range(3)], 1) / (2 * h)
    return g


def normal(f, P, h):
    g = gradient(f, P, h)
    return g / np.maximum(length(g), 1e-9)[:, None]


# ---------------------------------------------------------------- meshing
def _polygonize(f, lo, hi, step):
    """Closed surface of f by marching tetrahedra. Only blocks near the surface are worked out in full."""
    lo, hi = np.array(lo, float), np.array(hi, float)
    B = 8
    n = (np.ceil((hi - lo) / step / B).astype(int)) * B + 1
    axes = [(lo[i] + np.arange(n[i]) * step).astype(F32) for i in range(3)]
    # coarse pass
    cs = [np.minimum(np.arange(0, n[i], B) + B // 2, n[i] - 1) for i in range(3)]
    g = np.stack(np.meshgrid(*[axes[i][cs[i]] for i in range(3)], indexing="ij"), -1).reshape(-1, 3)
    coarse = f(g).reshape([len(c) for c in cs])
    near = np.abs(coarse) < step * B * 1.75
    vol = np.repeat(np.repeat(np.repeat(np.sign(coarse).astype(F32), B, 0), B, 1), B, 2)[:n[0], :n[1], :n[2]] * step * B
    mask = np.repeat(np.repeat(np.repeat(near, B, 0), B, 1), B, 2)[:n[0], :n[1], :n[2]]
    ids = np.nonzero(mask.ravel())[0]
    flat = vol.ravel().copy()
    for part in np.array_split(ids, max(1, len(ids) // 400000)):
        a = np.stack(np.unravel_index(part, n), 1)
        flat[part] = f(np.stack([axes[i][a[:, i]] for i in range(3)], 1))
    flat[flat == 0] = 1e-7
    vol = flat.reshape(n)
    inside = vol < 0
    sides = {"-x": inside[0], "+x": inside[-1], "-y": inside[:, 0], "+y": inside[:, -1], "-z": inside[:, :, 0], "+z": inside[:, :, -1]}
    assert not any(v.any() for v in sides.values()), f"shape touches its box at {[k for k, v in sides.items() if v.any()]}"
    c = inside[:-1, :-1, :-1].astype(int)
    c = sum(inside[dx:n[0] - 1 + dx, dy:n[1] - 1 + dy, dz:n[2] - 1 + dz].astype(np.int8) for dx in (0, 1) for dy in (0, 1) for dz in (0, 1))
    cells = np.stack(np.nonzero((c > 0) & (c < 8)), 1)
    base = np.ravel_multi_index(cells.T, n)
    off = lambda x, y, z: x * n[1] * n[2] + y * n[2] + z
    corner = [off(0, 0, 0), off(1, 0, 0), off(1, 1, 0), off(0, 1, 0), off(0, 0, 1), off(1, 0, 1), off(1, 1, 1), off(0, 1, 1)]
    keys, tris = [], []
    for t in ((0, 5, 1, 6), (0, 1, 2, 6), (0, 2, 3, 6), (0, 3, 7, 6), (0, 7, 4, 6), (0, 4, 5, 6)):
        v = np.stack([base + corner[i] for i in t], 1)
        s = flat[v] < 0
        code = s @ np.array([1, 2, 4, 8])
        for one in range(1, 15):
            w = v[code == one]
            if not len(w):
                continue
            ins = [i for i in range(4) if one >> i & 1]
            out = [i for i in range(4) if not one >> i & 1]
            if len(ins) == 1:
                fs = [[(ins[0], o) for o in out]]
            elif len(ins) == 3:
                fs = [[(i, out[0]) for i in ins]]
            else:
                q = [(ins[0], out[0]), (ins[0], out[1]), (ins[1], out[1]), (ins[1], out[0])]
                fs = [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
            for tri in fs:
                tris.append(np.stack([np.stack([w[:, a], w[:, b]], 1) for a, b in tri], 1))
    T = np.concatenate(tris)  # (m, 3, 2): inside corner, outside corner
    k = T[..., 0].astype(np.int64) * flat.size + T[..., 1]
    uniq, inv = np.unique(k.ravel(), return_inverse=True)
    a, b = uniq // flat.size, uniq % flat.size
    pos = lambda i: np.stack([axes[j][x] for j, x in enumerate(np.unravel_index(i, n))], 1)
    pa, pb = pos(a), pos(b)
    t = np.clip(flat[a] / (flat[a] - flat[b]), 0.02, 0.98)[:, None]
    V = pa + (pb - pa) * t
    F = inv.reshape(-1, 3)
    # face outwards: the outside corner must be in front
    n_ = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    out = pos(T[:, 0, 1]) - pos(T[:, 0, 0])
    flip = (n_ * out).sum(1) < 0
    F[flip] = F[flip][:, ::-1]
    return V, F


def make_mesh(V, F, name="tmp"):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(map(float, v)) for v in V], [], [tuple(map(int, f)) for f in F])
    me.update()
    return me


def triangles(me):
    me.calc_loop_triangles()
    V = np.empty(len(me.vertices) * 3, F32)
    me.vertices.foreach_get("co", V)
    F = np.empty(len(me.loop_triangles) * 3, np.int32)
    me.loop_triangles.foreach_get("vertices", F)
    return V.reshape(-1, 3), F.reshape(-1, 3)


def decimate(V, F, target, smoothing=0):
    """Fewer triangles, same closed surface."""
    ob = bpy.data.objects.new("tmp", make_mesh(V, F))
    bpy.context.collection.objects.link(ob)
    if smoothing:
        m = ob.modifiers.new("s", "SMOOTH")
        m.factor, m.iterations = 0.5, smoothing
    m = ob.modifiers.new("d", "DECIMATE")
    m.ratio = min(1.0, target / len(F))
    out = triangles(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh())
    me = ob.data
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    return out


def closed_and_whole(F):
    """(edges that are not shared by exactly two faces, separate shells)"""
    e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1)
    _, inv, cnt = np.unique(e, axis=0, return_inverse=True, return_counts=True)
    parent = np.arange(F.max() + 1)
    while True:
        new = parent.copy()
        np.minimum.at(new, e[:, 0], parent[e[:, 1]])
        np.minimum.at(new, e[:, 1], parent[e[:, 0]])
        new = new[new]
        if (new == parent).all():
            break
        parent = new
    return int((cnt != 2).sum()), len(np.unique(parent[np.unique(F)]))


def solid(f, lo, hi, step, tris, whole=True, snap=True):
    """One closed mesh of f with about this many triangles."""
    V, F = _polygonize(f, lo, hi, step)
    V, F = _keep_largest(V, F) if whole else (V, F)
    fine = V
    V, F = decimate(V, F, tris, smoothing=2)
    if snap:  # pull the points back onto the true surface
        for _ in range(3):
            g = gradient(f, V, step * 0.5)
            move = -(f(V) / np.maximum((g * g).sum(1), 0.25))[:, None] * g
            size = length(move)
            V = V + move * np.minimum(1, step * 0.7 / np.maximum(size, 1e-9))[:, None] * 0.8
    return V, F


def _keep_largest(V, F):
    parent = np.arange(len(V))
    e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    while True:
        new = parent.copy()
        np.minimum.at(new, e[:, 0], parent[e[:, 1]])
        np.minimum.at(new, e[:, 1], parent[e[:, 0]])
        new = new[new]
        if (new == parent).all():
            break
        parent = new
    ids, cnt = np.unique(parent[F[:, 0]], return_counts=True)
    F = F[parent[F[:, 0]] == ids[cnt.argmax()]]
    used = np.unique(F)
    back = np.zeros(len(V), int)
    back[used] = np.arange(len(used))
    return V[used], back[F]


def crisp(V, F, field, locked=None, label=None):
    """Cut the mesh along field == 0, so a colour change there is a clean line of edges.
    Points close to the line are moved onto it, which keeps the triangle count low. locked: points that must stay.
    Returns V, F, which faces are above zero, locked, label (carried over from the faces that were cut)."""
    locked = np.zeros(len(V), bool) if locked is None else locked.copy()
    label = np.zeros(len(F), int) if label is None else label
    V = V.astype(F32)
    g = field(V)
    s = np.sign(g).astype(int)
    tiny = np.median(length(V[F[:, 0]] - V[F[:, 1]])) * 1e-3
    s[np.abs(g) < tiny] = 0

    def cross(u):
        p, q = V[u[:, 0]], V[u[:, 1]]
        t0, t1 = np.zeros(len(u)), np.ones(len(u))
        up = s[u[:, 1]] > 0
        for _ in range(12):
            t = (t0 + t1) / 2
            hit = (field((p + (q - p) * t[:, None]).astype(F32)) > 0) == up
            t1, t0 = np.where(hit, t, t1), np.where(hit, t0, t)
        return (t0 + t1) / 2

    edges = np.unique(np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1), axis=0)
    e = edges[s[edges[:, 0]] * s[edges[:, 1]] < 0]
    if len(e):
        t = cross(e)
        near = np.concatenate([np.stack([e[:, 0], e[:, 1]], 1), np.stack([e[:, 1], e[:, 0]], 1)])
        d = np.concatenate([t, 1 - t])
        old = V.copy()
        for k in np.argsort(d):
            v, w = near[k]
            if d[k] > 0.3:
                break
            if s[v] and not locked[v]:
                V[v] = old[v] + (old[w] - old[v]) * d[k]
                s[v] = 0
        e = e[s[e[:, 0]] * s[e[:, 1]] < 0]
    if len(e):
        t = np.clip(cross(e), 0.05, 0.95)
        base = len(V)
        V = np.vstack([V, V[e[:, 0]] + (V[e[:, 1]] - V[e[:, 0]]) * t[:, None]]).astype(F32)
        s = np.append(s, np.zeros(len(e), int))
        locked = np.append(locked, np.ones(len(e), bool))
        new = {(int(a), int(b)): base + i for i, (a, b) in enumerate(e)}
        cut = ((s[F] > 0).any(1)) & ((s[F] < 0).any(1))
        keepF, keepL = [F[~cut]], [label[~cut]]
        out, lab = [], []
        for f, l in zip(F[cut], label[cut]):
            f = [int(x) for x in f]
            zero = [i for i in range(3) if s[f[i]] == 0]
            if zero:
                a, b, c = (f[(zero[0] + i) % 3] for i in range(3))
                m = new[(min(b, c), max(b, c))]
                fs = [(a, b, m), (a, m, c)]
            else:
                i = next(i for i in range(3) if s[f[i]] != s[f[(i + 1) % 3]] and s[f[i]] != s[f[(i + 2) % 3]])
                a, b, c = (f[(i + j) % 3] for j in range(3))
                ab, ac = new[(min(a, b), max(a, b))], new[(min(a, c), max(a, c))]
                fs = [(a, ab, ac), (ab, b, c), (ab, c, ac)]
            out += fs
            lab += [l] * len(fs)
        F = np.vstack(keepF + ([out] if out else [])).astype(int)
        label = np.concatenate(keepL + ([lab] if lab else [])).astype(int)
    locked |= s == 0
    total = s[F].sum(1)
    flat = (s[F] == 0).all(1)
    above = np.where(flat, field(V[F].mean(1).astype(F32)) > 0, total > 0)
    return V, F, above, locked, label


# ---------------------------------------------------------------- lathes, sweeps and parts
def refine(V, F, fields, size, f=None):
    """Smaller triangles (edges under size) only along the colour lines, so thin or curvy areas are drawn properly."""
    for _ in range(6):
        edges, inv = np.unique(np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1), axis=0, return_inverse=True)
        inv = inv.ravel().reshape(3, -1).T  # edge ids of each face: 01, 12, 20
        a, b = V[edges[:, 0]], V[edges[:, 1]]
        ln = length(b - a)
        mid = ((a + b) / 2).astype(F32)
        close = np.zeros(len(edges), bool)
        for g in fields:
            close |= np.abs(g(mid)) < np.maximum(ln * 0.6, size * 0.5)
        split = close & (ln > size)
        # only a triangle's longest edge is cut first, which keeps shapes even
        far = ln[inv].argmax(1)
        long = np.zeros(len(edges), bool)
        long[inv[np.arange(len(F)), far]] = True
        want = split & long
        if not want.any():
            break
        new = np.full(len(edges), -1)
        new[want] = len(V) + np.arange(want.sum())
        P = mid[want]
        if f is not None:
            for _ in range(2):
                g = gradient(f, P, size * 0.1)
                step = -(f(P) / np.maximum((g * g).sum(1), 0.25))[:, None] * g
                P = P + step * np.minimum(1, size * 0.15 / np.maximum(length(step), 1e-9))[:, None]
        V = np.vstack([V, P]).astype(F32)
        out = []
        for t, e in zip(F, new[inv]):
            t, e = [int(x) for x in t], [int(x) for x in e]
            n = sum(x >= 0 for x in e)
            if n == 0:
                out.append(t)
            elif n == 3:
                out += [(t[0], e[0], e[2]), (e[0], t[1], e[1]), (e[2], e[1], t[2]), (e[0], e[1], e[2])]
            else:
                i = next(i for i in range(3) if e[i] >= 0 and (n == 1 or e[(i + 1) % 3] >= 0))
                p, q, r = t[i], t[(i + 1) % 3], t[(i + 2) % 3]
                if n == 1:
                    out += [(p, e[i], r), (e[i], q, r)]
                else:
                    m, k = e[i], e[(i + 1) % 3]
                    out += [(m, q, k), (p, m, k), (p, k, r)]
        F = np.array(out)
    return V, F


def grid_faces(rows, cols, wrap=True, caps=True, flip=False):
    """Quads as triangles for a rows x cols grid, with fan caps on two extra points (first end, last end)."""
    F = []
    for i in range(rows - 1):
        for j in range(cols if wrap else cols - 1):
            a, b = i * cols + j, i * cols + (j + 1) % cols
            c, d = a + cols, b + cols
            F += [(a, b, d), (a, d, c)]
    if caps:
        s, e = rows * cols, rows * cols + 1
        for j in range(cols):
            F.append((s, (j + 1) % cols, j))
            F.append((e, (rows - 1) * cols + j, (rows - 1) * cols + (j + 1) % cols))
    F = np.array(F)
    return F[:, ::-1] if flip else F


def smooth_normals(V, F):
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    out = np.zeros_like(V, float)
    for i in range(3):
        a, b, c = V[F[:, i]], V[F[:, (i + 1) % 3]], V[F[:, (i + 2) % 3]]
        u, w = b - a, c - a
        cosine = (u * w).sum(1) / np.maximum(length(u) * length(w), 1e-12)
        unit = n / np.maximum(length(n), 1e-12)[:, None]
        np.add.at(out, F[:, i], unit * np.arccos(np.clip(cosine, -1, 1))[:, None])
    return out / np.maximum(length(out), 1e-9)[:, None]


def outward(V, F):
    """Turn a closed shell the right way round."""
    vol = (V[F[:, 0]] * np.cross(V[F[:, 1]], V[F[:, 2]])).sum()
    return F if vol > 0 else F[:, ::-1]


def loop_solid(rings):
    """Closed shell through a list of (n, 3) rings, ends closed with fans."""
    rings = np.asarray(rings, float)
    m, n = rings.shape[:2]
    V = np.vstack([rings.reshape(-1, 3), rings[0].mean(0), rings[-1].mean(0)])
    return V, outward(V, grid_faces(m, n))


def bar(path, sides=10, squash=1.0, up=(0, 0, 1)):
    """Round bar along (x, y, z, r) points, with rounded ends."""
    p = np.asarray(path, float)
    first, last = p[0].copy(), p[-1].copy()
    d0, d1 = p[0, :3] - p[1, :3], p[-1, :3] - p[-2, :3]
    first[:3] += d0 / np.linalg.norm(d0) * first[3] * 0.35
    last[:3] += d1 / np.linalg.norm(d1) * last[3] * 0.35
    first[3] *= 0.6
    last[3] *= 0.6
    p = np.vstack([first, p, last])
    rings = []
    for i in range(len(p)):
        t = p[min(i + 1, len(p) - 1), :3] - p[max(i - 1, 0), :3]
        t /= np.linalg.norm(t)
        side = np.cross(t, np.array(up, float))
        side /= np.linalg.norm(side)
        top = np.cross(side, t)
        a = np.arange(sides) / sides * 2 * np.pi
        rings.append(p[i, :3] + p[i, 3] * (np.cos(a)[:, None] * side + np.sin(a)[:, None] * top * squash))
    return loop_solid(rings)


class Model:
    """Collects closed shells (V, F, N, colour) into one mesh."""

    def __init__(self, name):
        self.name = name
        self.V, self.F, self.N, self.C, self.count = [], [], [], [], 0
        self.keys = {}
        self.solid_parts = []

    def add(self, V, F, color, N=None, glow=0.0, collide=None):
        """color: one sRGB, or one per point, or one per triangle. glow: the same, 0 to 1.
        collide: triangles for collision (None: as it is, 0: none)."""
        V, F = np.asarray(V, float), np.asarray(F)
        N = smooth_normals(V, F) if N is None else N
        color, glow = np.asarray(color, float), np.asarray(glow, float)

        def corners(x, width):
            if x.ndim == (1 if width else 0):
                return np.broadcast_to(x, (len(F), 3, 3) if width else (len(F), 3))
            return np.repeat(x[:, None], 3, 1) if len(x) == len(F) else x[F]
        self.V.append(V), self.F.append(F + self.count), self.N.append(N)
        self.C.append(np.concatenate([linear(corners(color, True)), 1 - corners(glow, False)[..., None]], 2))
        self.count += len(V)
        if collide is None:
            self.solid_parts.append((V, F))
        elif collide:
            self.solid_parts.append(decimate(V, F, collide))
        return self

    def add_solid(self, f, lo, hi, step, tris, base, areas=(), eps=None, collide=None, whole=True, base_glow=0.0, fine=None):
        """Mesh a distance function and paint it with flat colour areas that end on mesh edges.
        areas: (field, '#colour' or sRGB) or (field, colour, glow). The area is where field(P) > 0. Later ones lie on top.
        fine: (longest edge, fields) splits triangles along those lines, for thin or curvy areas on big flat surfaces."""
        V, F = solid(f, lo, hi, step, tris, whole)
        plain = (V, F)
        if fine:
            V, F = refine(V, F, fine[1], fine[0], f)
        locked, label = None, None
        tones = [(base, base_glow)] + [(a[1], a[2] if len(a) > 2 else 0.0) for a in areas]
        for i, area in enumerate(areas):
            V, F, above, locked, label = crisp(V, F, area[0], locked, label)
            label = np.where(above, i + 1, label)
        label = np.zeros(len(F), int) if label is None else label
        C = np.array([rgb(c) if isinstance(c, str) else c for c, _ in tones])[label]
        G = np.array([g for _, g in tones])[label]
        N = normal(f, V.astype(F32), eps or step)
        self.add(V, F, C, N, G, collide=0)
        if collide != 0:
            self.solid_parts.append(plain if collide is None else decimate(*plain, collide))
        return self

    def mesh(self):
        return np.vstack(self.V), np.vstack(self.F)


REPORT = []


def export(model, collision=False, sliceable=False, variant=""):
    """Write the .glb. collision: True, or (V, F) made by hand. sliceable: must be one closed shell."""
    V, F = model.mesh()
    N, C = np.vstack(model.N), np.vstack(model.C)
    open_edges, shells = closed_and_whole(F)
    if sliceable:
        assert (open_edges, shells) == (0, 1), f"{model.name}: {open_edges} open edges, {shells} shells"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    title = "".join(w.capitalize() for w in model.name.split("_"))
    me = make_mesh(V, F, title)
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    layer = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    layer.data.foreach_set("color", C.astype(F32).ravel())
    me.color_attributes.active_color = layer
    me.normals_split_custom_set_from_vertices([tuple(n) for n in N])
    ob = bpy.data.objects.new(title, me)
    bpy.context.collection.objects.link(ob)
    if model.keys:
        ob.shape_key_add(name="Basis")
        for key, pts in model.keys.items():
            k = ob.shape_key_add(name=key)
            k.data.foreach_set("co", pts.astype(F32).ravel())
    note, ct = "", 0
    if collision:
        if collision is True:
            cv, cf, n = [], [], 0
            for v, f in model.solid_parts:
                cv.append(v), cf.append(np.asarray(f) + n)
                n += len(v)
            collision = (np.vstack(cv), np.vstack(cf))
        cv, cf = collision
        bad, _ = closed_and_whole(np.asarray(cf))
        assert bad == 0, f"{model.name} collision has {bad} open edges"
        col = bpy.data.objects.new(title + "-colonly", make_mesh(cv, cf, title + "Col"))
        bpy.context.collection.objects.link(col)
        ct = len(cf)
        tree = BVHTree.FromPolygons([tuple(map(float, v)) for v in cv], [tuple(map(int, f)) for f in cf])
        mids = np.vstack([V, V[F].mean(1)])
        away = np.array([tree.find_nearest(Vector(p))[3] for p in mids])
        note = f"  collision {ct}, gap mean {away.mean() * 100:.1f} cm, 99% {np.quantile(away, .99) * 100:.1f} cm, worst {away.max() * 100:.1f} cm"
    os.makedirs(OUT, exist_ok=True)
    name = model.name + (f"_{variant}" if variant else "")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_yup=True, export_materials="NONE",
                              export_vertex_color="ACTIVE", export_active_vertex_color_when_no_material=True, export_animations=False,
                              export_morph=True, export_morph_normal=True)
    size = V.max(0) - V.min(0)
    REPORT.append((name, len(F)))
    print(f"MODEL {name}: {len(F)} triangles, {len(V)} points, {size[0]:.2f} wide x {size[1]:.2f} long x {size[2]:.2f} high m, "
          f"open edges {open_edges}, shells {shells}{note}", flush=True)


def run(models):
    """Command line: python3 art/<file>.py [model ...] [--palette name]"""
    args = sys.argv[1:]
    palette = None
    if "--palette" in args:
        i = args.index("--palette")
        palette = args[i + 1]
        del args[i:i + 2]
    for name in args or models:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        models[name](palette) if palette else models[name]()
