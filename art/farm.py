"""The farm: island, cottage, windmill, tree, fence, planting bed and rocks. Everything can be climbed.

Run: python3 art/farm.py [name ...]
Fronts face +Y in Blender (-Z in Godot).
"""
from common import *

GRASS, GRASS_LIGHT, GRASS_DEEP = "#5dbd38", "#94d840", "#259a5c"
SOIL, SOIL_DARK, PATH = "#a8553a", "#6b2f45", "#f0b45c"
ROCK, ROCK_LIGHT, ROCK_DARK = "#7f77c9", "#a9a6ea", "#54479c"
WOOD, WOOD_LIGHT, WOOD_DARK = "#c4662c", "#eb9a45", "#6e3340"
WALL, WALL_LOW = "#ffe0a3", "#f5a86a"
ROOF, ROOF_LIGHT = "#14629e", "#1f8fc4"
LEAF, LEAF_LIGHT, LEAF_DEEP = "#f5426c", "#ff8a5c", "#b52a78"
WARM, MUSTARD, CREAM, CORAL, TEAL = "#ffe26b", "#f7a823", "#fff0cc", "#f2553d", "#19a89c"
HOLE = 3.5  # radius of the way down, metres
BOTTOM = -6.0  # the first cave_shaft joins here, with its top ring under the island


def around(P):
    return np.arctan2(P[:, 1], P[:, 0])


def ring(P):
    return np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2)


def stone(m, c, r, seed, planes, step, tris, colour, turn=0, flat=None):
    """One boulder as its own closed shell."""
    c, reach = np.array(c, float), np.max(r) * 1.35 + 0.15
    m.add_solid(lambda P: rock(P, c, r, seed, planes, 0.05, rot("z", turn), flat), c - reach, c + reach, step, tris, colour)


def zigzag(x):
    return np.abs((x / np.pi) % 2 - 1) * 2 - 1


def ground_height(P):
    """Height of the island's grass at any x, y. Flat round the house, the beds and the windmill."""
    x, y, r = P[:, 0], P[:, 1], ring(P)
    h = 0.75 * np.sin(x * 0.24 + 0.6) * np.cos(y * 0.21 - 0.4) + 0.35 * np.sin(x * 0.11 - y * 0.31 + 2)
    for cx, cy, R, z in ((-10.5, -8.0, 4.6, 0.45), (10.0, -5.5, 5.0, 0.15), (-7.5, 11.0, 3.4, 0.9)):
        t = smooth(R + 2.5, R, np.sqrt((x - cx) ** 2 + (y - cy) ** 2))
        h = h * (1 - t) + z * t
    t = smooth(8.0, 4.5, r)
    h = h * (1 - t) + 0.05 * t
    return h + 0.95 * smooth(16.6, 18.6, r) ** 2  # a low bank all round the edge


def farm_island():
    rim = [(0.20, 4.35, 0.10, (1.05, 0.80, 0.95)), (0.85, 4.30, 0.0, (0.75, 0.85, 0.62)), (1.38, 4.45, 0.15, (0.95, 0.75, 1.15)), (2.55, 4.40, 0.10, (1.10, 0.85, 0.80)),
           (3.15, 4.35, 0.15, (0.85, 0.80, 1.20)), (3.72, 4.45, 0.0, (0.90, 0.75, 0.60)), (4.40, 4.40, 0.10, (1.05, 0.85, 0.98)), (5.60, 4.40, 0.10, (1.00, 0.80, 0.75))]
    ledges = [(1.95, 3.55, -0.95, (1.15, 0.75, 0.42)), (3.05, 3.55, -1.75, (1.00, 0.75, 0.40)), (4.15, 3.60, -2.60, (1.20, 0.80, 0.45)), (5.35, 3.75, -3.40, (1.05, 0.85, 0.45)),
              (0.25, 4.10, -4.20, (1.25, 0.95, 0.50)), (1.55, 4.75, -5.00, (1.30, 1.05, 0.50)), (5.05, 3.45, -1.20, (0.80, 0.60, 0.38)), (0.90, 3.60, -2.40, (0.85, 0.70, 0.40)), (2.30, 4.05, -3.70, (0.95, 0.85, 0.42)), (3.70, 4.75, -4.75, (1.10, 0.95, 0.45))]
    edge = [(0.7, 18.9, 1.0), (1.25, 18.6, 0.7), (2.4, 18.8, 1.15), (3.5, 18.7, 0.9), (4.15, 18.9, 0.75), (5.2, 18.7, 1.1), (5.9, 18.6, 0.7)]
    stones = []
    for i, (a, r, z, s) in enumerate(rim):
        stones.append((np.array([np.cos(a) * r, np.sin(a) * r, z]), s, 10 + i, np.degrees(a) - 90, 0.82))
    for i, (a, r, z, s) in enumerate(ledges):
        stones.append((np.array([np.cos(a) * r, np.sin(a) * r, z]), s, 40 + i, np.degrees(a) - 90, 0.70))
    for i, (a, r, k) in enumerate(edge):
        stones.append((np.array([np.cos(a) * r, np.sin(a) * r, 0.9]), (1.7 * k, 1.1 * k, 1.35 * k), 70 + i, np.degrees(a) - 90, None))

    def rocks(P):
        d = np.full(len(P), 5.0, F32)
        for c, s, seed, turn, flat in stones:
            add_local(d, P, c, max(s) * 2 + 0.6, lambda Q, c=c, s=s, seed=seed, turn=turn, flat=flat: rock(Q, c, s, seed, 13, 0.05, rot("z", turn), flat), 0.0)
        return d

    def land(P):
        a, r, z = around(P), ring(P), P[:, 2]
        R = 19.7 + 0.8 * np.sin(3 * a + 0.5) + 0.45 * np.sin(5 * a + 2)
        side = r - R + np.maximum(-z - 0.3, 0) * 0.95 + 0.42 * zigzag(9 * a + 0.9 * z) * smooth(0, -1.5, z) + 0.30 * zigzag(z * 2.1 + 2 * np.sin(2 * a))
        return smax(smax((z - ground_height(P)) * 0.93, side * 0.7, 0.5), BOTTOM - z, 0.25)

    def shaft(P):
        a, z = around(P), P[:, 2]
        wall = HOLE + 2.3 * smooth(-2.2, BOTTOM + 0.4, z) + 0.16 * zigzag(7 * a + 0.8 * z) * smooth(0.0, -1.0, z) + 0.10 * zigzag(z * 3.3 + a)
        return (ring(P) - wall) * 0.8

    body = lambda P: smax(land(P), -shaft(P), 0.35)
    f = lambda P: smin(body(P), rocks(P), 0.10)
    is_land = lambda P: rocks(P) - body(P) - 0.02
    depth = lambda P: P[:, 2] - ground_height(P)
    turf = lambda P: np.minimum(is_land(P), depth(P) + 0.42 + 0.16 * zigzag(26 * around(P)))
    soil = lambda P: np.minimum(is_land(P), depth(P) + 1.15 + 0.22 * zigzag(11 * around(P) + 1))

    lane = spline([(-9.8, -4.6), (-7.6, -2.6), (-5.9, 0.8), (-3.6, 4.7), (0.4, 6.3), (4.4, 4.7), (6.3, 0.8), (7.8, -3.4)], 5)
    spur = spline([(-3.6, 4.7), (-5.0, 7.0), (-6.4, 8.8)], 4)
    yard = [(-10.5, -4.6, 1.5), (7.8, -4.2, 1.7), (-6.6, 9.2, 1.0)]

    def bare_path(P):
        Q = P.copy()
        Q[:, 2] = 0
        d = np.minimum(tube(Q, [(x, y, 0, 0.62) for x, y in lane]), tube(Q, [(x, y, 0, 0.5) for x, y in spur]))
        for x, y, r in yard:
            d = np.minimum(d, sphere(Q, (x, y, 0), r))
        return 0.14 + 0.12 * np.sin(Q[:, 0] * 2.2) * np.sin(Q[:, 1] * 2.2) - d
    path = lambda P: np.minimum(turf(P), bare_path(P))

    # meadow patches laid out by hand: (x, y, half width, half depth, turn)
    light = [(-3.5, -10.5, 4.2, 2.0, 20), (12.5, 5.5, 3.6, 2.2, 60), (-13.0, 3.5, 2.4, 3.6, 10), (3.0, 12.5, 4.4, 2.0, -15), (6.0, -13.5, 3.2, 1.7, 25)]
    deep = [(-14.0, -3.5, 1.8, 2.8, -20), (2.5, -7.8, 2.6, 1.4, -10), (13.5, -1.0, 1.7, 2.8, 15), (-1.5, 15.3, 3.2, 1.4, 8), (8.5, 9.5, 2.6, 1.6, 40), (-12.0, 8.0, 1.6, 2.4, 30)]

    def blobs(P, patches):
        d = np.full(len(P), -9.0, F32)
        for i, (x, y, w, h, t) in enumerate(patches):
            q = (P - vec(x, y, 0)) @ rot("z", t)
            a = np.arctan2(q[:, 1] / h, q[:, 0] / w)
            d = np.maximum(d, (1 + 0.10 * np.abs(np.sin(a * 4.5 + i)) - np.hypot(q[:, 0] / w, q[:, 1] / h)) * min(w, h))
        return d

    def meadow(patches):
        return lambda P: np.minimum(turf(P), blobs(P, patches))
    stone_top = lambda P: np.minimum(-is_land(P) - 0.04, normal(f, P, 0.12)[:, 2] - 0.80)
    strata = lambda P: np.minimum(is_land(P), 0.30 - np.abs(P[:, 2] + 3.1 + 0.25 * np.sin(3 * around(P))))
    m = Model("farm_island")
    m.add_solid(f, (-22.5, -22.5, -6.6), (22.5, 22.5, 3.2), 0.17, 9500, ROCK,
                [(strata, ROCK_DARK), (soil, SOIL), (turf, GRASS), (meadow(light), GRASS_LIGHT), (meadow(deep), GRASS_DEEP), (path, PATH), (stone_top, ROCK_LIGHT)], eps=0.08, fine=(1.1, [bare_path, lambda P: blobs(P, light), lambda P: blobs(P, deep)]))
    export(m, collision=True)


# ---------------------------------------------------------------- cottage
class Slope:
    """A roof line in the x, z plane, from the ridge down."""

    def __init__(self, points):
        self.p = spline(points, 8)
        ln = np.sqrt(((self.p[1:] - self.p[:-1]) ** 2).sum(1))
        self.at = np.concatenate([[0], np.cumsum(ln)])
        self.total = self.at[-1]

    def point(self, s, lift):
        """Place s metres down the slope, lifted off it."""
        s = np.asarray(s, float)
        q = lambda v: np.stack([np.interp(v, self.at, self.p[:, 0]), np.interp(v, self.at, self.p[:, 1])], -1)
        c = np.clip(s, 0.02, self.total - 0.02)
        d = q(c + 0.02) - q(c - 0.02)
        d /= np.linalg.norm(d, axis=-1, keepdims=True)
        up = np.stack([-d[..., 1], d[..., 0]], -1) * np.sign(d[..., :1] + 1e-9)
        return q(np.clip(s, 0, self.total)) + d * (s - np.clip(s, 0, self.total))[..., None] + up * np.asarray(lift)[..., None]


def tier_slab(slope, s0, s1, across, place, wrap=False, scallop=0.10, waves=7, shift=0.0, lip=0.23):
    """One row of tiles as a closed slab with a scalloped, thick lower lip.
    across: positions 0 to 1 along the row. place(xz, u) puts a slope point into the world."""
    u = np.asarray(across, float)
    down = s1 - scallop * (1 - np.abs(np.sin((u * waves + shift) * np.pi)) ** 0.6)
    # round the slab: under the top edge, over the top, out to the lip, round it, back under
    rings = [(s0, -0.08, 0), (s0, 0.02, 0), (0.55, lip * 0.62, 1), (0.93, lip * 0.98, 1), (1.0, lip * 0.80, 1), (1.0, 0.0, 1), (0.93, -0.09, 1)]
    V = np.array([place(slope.point(s0 + (down - s0) * k if rel else np.full(len(u), k), np.full(len(u), n)), u) for k, n, rel in rings])
    m, n = V.shape[:2]
    P = V.reshape(-1, 3)
    F = []
    for i in range(m):
        for j in range(n if wrap else n - 1):
            a, b, c, d = i * n + j, i * n + (j + 1) % n, ((i + 1) % m) * n + j, ((i + 1) % m) * n + (j + 1) % n
            F += [(a, b, d), (a, d, c)]
    if not wrap:
        for j in (0, n - 1):
            for i in range(1, m - 1):
                t = (j, i * n + j, (i + 1) * n + j)
                F.append(t if j == 0 else t[::-1])
    F = np.array(F)
    # one consistent side, then outwards
    return P, outward(P, F)


def farm_house():
    m = Model("farm_house")
    left = Slope([(0.22, 5.12), (-0.75, 3.95), (-1.80, 2.72), (-2.75, 1.75), (-3.55, 1.20)])
    right = Slope([(0.22, 5.12), (1.15, 4.05), (2.15, 3.15), (3.05, 2.62)])
    half = 2.45
    lines = [np.vstack([k.p[0] + (k.p[0] - k.p[3]) * 9, k.p, k.p[-1] + (k.p[-1] - k.p[-4]) * 9]) for k in (left, right)]

    def under(P):
        """How far a point is above the roof."""
        l, r = lines
        zl, zr = np.interp(P[:, 0], l[::-1, 0], l[::-1, 1]), np.interp(P[:, 0], r[:, 0], r[:, 1])
        return (P[:, 2] - np.minimum(zl, zr)) * 0.68 + 0.02
    # walls, bulging a little, cut off by the roof
    walls = lambda P: smax(box(P, (0, 0, 2.6), (2.32, 1.95, 2.65), 0.22) - 0.05 * np.cos(np.clip(P[:, 2] / 2.4, 0, 1) * np.pi - 1.2), under(P), 0.05)
    m.add_solid(walls, (-2.7, -2.3, -0.3), (2.7, 2.3, 5.4), 0.10, 700, WALL, [(lambda P: 0.95 + 0.10 * zigzag(P[:, 0] * 4 + P[:, 1] * 4) - P[:, 2], WALL_LOW)])
    for side in (left, right):
        rows = round(side.total / 0.66)
        h = side.total / rows
        for i in range(rows):
            u = np.linspace(0, 1, 22)
            wide = half + 0.03 * i
            V, F = tier_slab(side, max(0, (i - 0.25) * h), (i + 1) * h + 0.06, u,
                             lambda q, u: np.stack([q[:, 0], (u * 2 - 1) * wide, q[:, 1] + 0.16 * (u * 2 - 1) ** 2], 1), shift=0.5 * (i % 2))
            m.add(V, F, rgb(ROOF_LIGHT if i % 2 else ROOF))
    # ridge logs and front timber
    m.add(*bar([(0.22, y, 5.17 + 0.16 * (y / 2.45) ** 2, 0.17) for y in (-2.72, -1.4, 0, 1.4, 2.72)], 8), rgb(WOOD_DARK))
    for a, b, r in (((-2.28, 2.0, 0.2), (-2.28, 2.0, 1.95), 0.15), ((2.28, 2.0, 0.2), (2.28, 2.0, 2.95), 0.15),
                    ((-2.28, -2.0, 0.2), (-2.28, -2.0, 1.95), 0.15), ((2.28, -2.0, 0.2), (2.28, -2.0, 2.95), 0.15),
                    ((-1.85, 2.02, 2.42), (2.45, 2.02, 2.42), 0.13), ((0.22, 2.05, 2.5), (0.22, 2.05, 4.75), 0.12), ((-0.95, 2.04, 2.45), (0.2, 2.04, 3.85), 0.10), ((1.40, 2.04, 2.45), (0.24, 2.04, 3.85), 0.10),
                    ((-1.85, -2.02, 2.42), (2.45, -2.02, 2.42), 0.13), ((0.22, -2.05, 2.5), (0.22, -2.05, 4.75), 0.12)):
        m.add(*bar([(*a, r), (*b, r * 0.94)], 7, up=(0.3, 0.9, 0.3)), rgb(WOOD_DARK))
    # foot stones
    feet = [(-2.35, 1.9, 0.12, 0.62), (2.35, 1.95, 0.10, 0.60), (-2.35, -1.9, 0.12, 0.62), (2.38, -1.9, 0.10, 0.64), (-2.45, 0.6, 0.05, 0.55), (-2.45, -0.7, 0.08, 0.60), (2.45, 0.5, 0.06, 0.58), (2.45, -0.75, 0.04, 0.55),
            (-1.35, 2.08, 0.06, 0.50), (1.75, 2.08, 0.05, 0.50), (-1.1, -2.08, 0.06, 0.58), (0.2, -2.1, 0.04, 0.55), (1.35, -2.08, 0.08, 0.60)]
    for i, (a, b, z, r) in enumerate(feet):
        stone(m, (a, b, z), (r, r * 0.72, r * 0.80), i, 13, 0.08, 70, ROCK if i % 3 else ROCK_LIGHT)
    # round-topped door with a fat frame, a step and a knob
    dx = 0.35
    door = lambda P, r: np.where(P[:, 2] > 1.25, np.hypot(P[:, 0] - dx, P[:, 2] - 1.25) - r, np.maximum(np.abs(P[:, 0] - dx) - r, 0.0 - P[:, 2]))
    slab = lambda P, r, y0, y1: smax(door(P, r), np.maximum(P[:, 1] - y1, y0 - P[:, 1]), 0.05)
    m.add_solid(lambda P: slab(P, 0.72, 1.7, 2.18), (-0.7, 1.4, -0.3), (1.4, 2.5, 2.4), 0.05, 220, WOOD_DARK)
    m.add_solid(lambda P: slab(P, 0.56, 1.7, 2.245), (-0.7, 1.4, -0.3), (1.4, 2.5, 2.2), 0.05, 200, MUSTARD,
                [(lambda P: np.minimum(0.035 - np.abs(np.abs(P[:, 0] - dx) - 0.19), P[:, 1] - 2.2), "#c96f1c")])
    m.add_solid(lambda P: sphere(P, (0.70, 2.27, 1.02), 0.075), (0.5, 2.1, 0.8), (0.9, 2.45, 1.2), 0.03, 80, CORAL)
    stone(m, (dx, 2.55, 0.03), (0.95, 0.55, 0.20), 5, 13, 0.06, 90, ROCK_LIGHT, 0, 0.8)
    # round glowing windows with thick frames and a cross bar
    for c, axis, r in (((-1.35, 2.0, 1.62), 1, 0.40), ((2.33, 0.2, 1.75), 0, 0.48), ((0.75, -2.0, 1.55), 1, 0.46)):
        c = np.array(c)
        out = np.sign(c[axis])
        lo, hi = c - 0.75, c + 0.75
        m.add_solid(lambda P: torus(P, c + out * np.eye(3)[axis] * 0.05, r, 0.095, axis), lo, hi, 0.05, 200, WOOD)
        m.add_solid(lambda P: smax(sphere(P, c - out * np.eye(3)[axis] * 0.55, np.hypot(r + 0.02, 0.60)), np.abs(P[:, axis] - c[axis]) - 0.16, 0.02), lo - 0.2, hi + 0.2, 0.05, 90, WARM, base_glow=0.85)
        side = np.eye(3)[1 - axis]
        for d in (side, np.array([0, 0, 1])):
            p = c + out * np.eye(3)[axis] * 0.17
            m.add(*bar([(*(p - d * r), 0.045), (*(p + d * r), 0.045)], 6, up=(0.4, 0.5, 0.7)), rgb(WOOD))
    # crooked chimney of stacked stones
    for i, (cx, cy, z, r) in enumerate([(1.55, -0.85, 3.62, 0.60), (1.60, -0.82, 4.10, 0.50), (1.53, -0.88, 4.65, 0.46), (1.62, -0.85, 5.15, 0.43)]):
        stone(m, (cx, cy, z), (r, r, 0.42), 30 + i, 13, 0.07, 110, ROCK if i % 2 else ROCK_LIGHT, 0, 0.85)
    m.add_solid(lambda P: smax(cylinder(P, (1.60, -0.85, 5.35), (1.60, -0.85, 5.78), 0.40, 0.44, 0.05), -cylinder(P, (1.60, -0.85, 5.55), (1.60, -0.85, 6.2), 0.24, 0.27), 0.03),
                (0.9, -1.5, 5.1), (2.3, -0.2, 6.1), 0.05, 220, CORAL)
    export(m, collision=True)


# ---------------------------------------------------------------- windmill
HUB = (0.0, 1.52, 5.05)


def farm_windmill():
    m = Model("farm_windmill")
    R = lambda z: 1.62 - 0.125 * z + 0.28 * np.exp(-np.maximum(z, 0) / 0.5)
    tower = lambda P: smax((ring(P) - R(P[:, 2])) * 0.95, np.abs(P[:, 2] - 2.35) - 2.75, 0.10)
    m.add_solid(tower, (-2.3, -2.3, -0.7), (2.3, 2.3, 5.5), 0.10, 900, WALL,
                [(lambda P: 4.30 - P[:, 2], CORAL), (lambda P: 3.95 - P[:, 2], WALL), (lambda P: 1.0 + 0.12 * zigzag(8 * around(P)) - P[:, 2], WALL_LOW)])
    # stones winding up the tower: a natural climbing route
    for i in range(15):
        z = 0.25 + i * 0.325
        a = 2.3 + i * 0.62
        r = float(R(np.array(z))) + 0.06
        s = 0.36 - 0.006 * i
        c = (np.cos(a) * r, np.sin(a) * r, z)
        stone(m, c, (s * 1.15, s * 0.85, s * 0.62), 100 + i, 13, 0.07, 75, ROCK if i % 2 else ROCK_LIGHT, np.degrees(a) - 90, 0.75)
    # tiled cap
    slope = Slope([(0.02, 6.98), (0.55, 6.35), (1.10, 5.55), (1.72, 5.02)])
    rows = 5
    h = slope.total / rows
    for i in range(rows):
        n = 48 if i else 24
        V, F = tier_slab(slope, max(0.05, (i - 0.25) * h), (i + 1) * h + 0.05, np.arange(n) / n, lambda q, u: np.stack([q[:, 0] * np.cos(u * 2 * np.pi), q[:, 0] * np.sin(u * 2 * np.pi), q[:, 1]], 1),
                         wrap=True, scallop=0.02 + 0.02 * i, waves=12 if i else 6, shift=0.5 * (i % 2), lip=0.20)
        m.add(V, F, rgb(ROOF_LIGHT if i % 2 else ROOF))
    m.add_solid(lambda P: smax(ring(P) - 1.55, np.abs(P[:, 2] - 4.98) - 0.10, 0.05), (-2, -2, 4.6), (2, 2, 5.4), 0.08, 160, WOOD_DARK)
    m.add_solid(lambda P: sphere(P, (0, 0, 7.14), 0.17), (-0.4, -0.4, 6.8), (0.4, 0.4, 7.5), 0.06, 80, MUSTARD)
    # axle, door and window
    m.add(*bar([(0, 0.7, HUB[2], 0.20), (0, HUB[1] - 0.06, HUB[2], 0.17)], 8), rgb(WOOD_DARK))
    y = 1.55
    door = lambda P, r: np.where(P[:, 2] > 1.05, np.hypot(P[:, 0], P[:, 2] - 1.05) - r, np.maximum(np.abs(P[:, 0]) - r, -0.25 - P[:, 2]))
    m.add_solid(lambda P: smax(door(P, 0.62), np.abs(P[:, 1] - y + 0.2) - 0.36, 0.05), (-0.9, 0.7, -0.5), (0.9, 2.1, 2.0), 0.05, 200, WOOD_DARK)
    m.add_solid(lambda P: smax(door(P, 0.47), np.abs(P[:, 1] - y + 0.2) - 0.42, 0.05), (-0.9, 0.6, -0.5), (0.9, 2.2, 2.0), 0.05, 160, TEAL)
    m.add_solid(lambda P: torus(P, (0, 1.36, 2.45), 0.30, 0.08, 1), (-0.6, 1.0, 1.9), (0.6, 1.7, 3.0), 0.05, 160, WOOD)
    m.add_solid(lambda P: smax(sphere(P, (0, 0.88, 2.45), 0.58), np.abs(P[:, 1] - 1.36) - 0.15, 0.02), (-0.7, 0.8, 1.7), (0.7, 1.7, 3.2), 0.05, 70, WARM, base_glow=0.85)
    export(m, collision=True)


def farm_windmill_blades():
    """Origin at the hub. Spin it round Godot's Z axis. The hub sits at HUB on the windmill."""
    m = Model("farm_windmill_blades")
    m.add_solid(lambda P: smin(cylinder(P, (0, -0.10, 0), (0, 0.20, 0), 0.34, 0.30, 0.05), sphere(P, (0, 0.20, 0), 0.20), 0.04), (-0.6, -0.4, -0.6), (0.6, 0.6, 0.6), 0.05, 240, WOOD_DARK,
                [(lambda P: sphere(P, (0, 0.20, 0), 0.212) * -1, MUSTARD)])
    for k in range(4):
        T = rot("y", 90 * k)
        put = lambda V: V @ T.T
        V, F = bar([(0, 0.06, 0.15, 0.085), (0, 0.06, 1.5, 0.078), (0, 0.06, 2.95, 0.066)], 7, up=(0, 1, 0))
        m.add(put(V), F, rgb(WOOD))
        for z in (0.80, 1.80, 2.80):
            V, F = bar([(-0.14, 0.06, z, 0.052), (0.80, 0.02, z, 0.050)], 6)
            m.add(put(V), F, rgb(WOOD))
        # sail: a thick curved panel in two colours
        sail = lambda P: box(P + np.stack([0 * P[:, 0], 0.16 * np.sin(np.clip((P[:, 0] - 0.03) / 0.70, 0, 1) * np.pi) - 0.02, 0 * P[:, 0]], 1), (0.385, 0.03, 1.80), (0.345, 0.045, 0.98), 0.035)
        V, F = solid(sail, (-0.15, -0.35, 0.6), (0.95, 0.3, 3.0), 0.04, 130)
        V, F, up, _, _ = crisp(V, F, lambda P: P[:, 2] - 1.80)
        m.add(put(V), F, np.array([rgb(CORAL), rgb(CREAM)])[(up ^ (k % 2 == 1)).astype(int)])
    export(m, collision=True)


# ---------------------------------------------------------------- tree
def farm_tree():
    m = Model("farm_tree")
    trunk = spline([(0, 0, -0.35, 0.56), (0.02, 0, 0.35, 0.40), (0.16, 0.05, 1.15, 0.33), (0.02, 0.12, 1.95, 0.30), (-0.14, 0.05, 2.75, 0.26)], 8)
    arms = [spline([(0.10, 0.08, 1.40, 0.22), (0.75, 0.25, 1.75, 0.19), (1.45, 0.45, 2.15, 0.16), (1.85, 0.60, 2.75, 0.13)], 3),
            spline([(0.0, 0.10, 1.95, 0.22), (-0.70, -0.25, 2.25, 0.18), (-1.40, -0.55, 2.55, 0.15), (-1.70, -0.60, 3.15, 0.12)], 3),
            spline([(-0.10, 0.06, 2.55, 0.22), (0.10, -0.55, 3.05, 0.18), (0.45, -1.05, 3.45, 0.15), (0.55, -1.15, 3.95, 0.12)], 3),
            spline([(-0.14, 0.05, 2.65, 0.24), (-0.25, 0.45, 3.35, 0.19), (-0.30, 0.70, 4.05, 0.15), (-0.20, 0.65, 4.65, 0.11)], 3)]
    roots = [spline([(0.0, 0.0, 0.35, 0.28), (np.cos(a) * 0.55, np.sin(a) * 0.55, 0.10, 0.22), (np.cos(a + 0.2) * L, np.sin(a + 0.2) * L, -0.12, 0.13)], 3) for a, L in ((0.3, 1.15), (1.7, 1.0), (2.9, 1.2), (4.1, 0.95), (5.3, 1.1))]
    knobs = [((0.40, -0.05, 0.85), 0.17), ((-0.22, 0.22, 1.30), 0.17), ((0.10, -0.24, 1.75), 0.16), ((-0.33, 0.0, 2.25), 0.15)]

    def wood(P):
        d = tube(P, trunk, 0.05)
        for r in roots:
            d = smin(d, tube(P, r, 0.03), 0.30)
        for a in arms:
            d = smin(d, tube(P, a, 0.03), 0.28)
        for c, r in knobs:
            d = smin(d, sphere(P, c, r), 0.20)
        return smax(d, -(P[:, 2] + 0.30), 0.05)
    swirl = lambda P: 0.055 - 0.13 * np.abs(np.sin(2 * np.arctan2(P[:, 1] - 0.05, P[:, 0] - 0.05) + P[:, 2] * 2.3))
    bark = lambda P: np.minimum(swirl(P), 0.55 - ring(P))
    ends = lambda P: np.max([r * 0.86 - length(P - vec(*c) - vec(c[0], c[1], 0) / np.hypot(c[0], c[1]) * 0.07) for c, r in knobs], 0)
    m.add_solid(wood, (-2.1, -1.7, -0.5), (2.3, 1.6, 5.0), 0.06, 2300, WOOD, [(bark, WOOD_DARK), (ends, WOOD_LIGHT)])
    # broad leaf clouds, flat enough to sit on
    clouds = [((1.75, 0.62, 2.95), 1.15, 0.52), ((-1.68, -0.62, 3.32), 1.20, 0.54), ((0.55, -1.15, 4.12), 1.05, 0.50), ((-0.20, 0.62, 4.88), 1.30, 0.62)]
    for i, (c, r, h) in enumerate(clouds):
        c = np.array(c)
        puffs = [(c + [np.cos(a) * r * 0.62, np.sin(a) * r * 0.62, -0.06 + 0.10 * np.sin(3 * a)], r * (0.50 + 0.07 * (k % 2))) for k, a in enumerate(np.arange(6) / 6 * 2 * np.pi + i)]

        def cloud(P):
            d = ellipsoid(P, c + [0, 0, 0.06], (r * 0.80, r * 0.80, h))
            for p, q in puffs:
                d = smin(d, ellipsoid(P, p, (q, q, h * 0.74)), 0.07)
            return smax(d, -(P[:, 2] - c[2] + h * 0.42), 0.12)
        m.add_solid(cloud, c - [r * 1.5, r * 1.5, h * 1.4], c + [r * 1.5, r * 1.5, h * 1.5], 0.075, 620, LEAF,
                    [(lambda P: P[:, 2] - c[2] - h * 0.34 - 0.07 * zigzag(6 * np.arctan2(P[:, 1] - c[1], P[:, 0] - c[0])), LEAF_LIGHT),
                     (lambda P: c[2] - h * 0.16 + 0.05 * zigzag(9 * np.arctan2(P[:, 1] - c[1], P[:, 0] - c[0])) - P[:, 2], LEAF_DEEP)])
    export(m, collision=True)


# ---------------------------------------------------------------- small pieces
def farm_fence():
    """2 m long panel along X, centred. Panels join end to end."""
    m = Model("farm_fence")
    for x, h, lean, seed in ((-0.62, 1.05, 0.03, 0), (0.62, 0.98, -0.04, 1)):
        post = lambda P: box(P - np.stack([lean * P[:, 2], 0 * P[:, 0], 0 * P[:, 0]], 1), (x, 0, h / 2 - 0.12), (0.095, 0.095, h / 2 + 0.12), 0.035)
        top = lambda P: smax(post(P), (P[:, 2] - h + 0.02) * 0.8 + np.abs(P[:, 0] - x - lean * h) * 0.55, 0.03)
        m.add_solid(top, (x - 0.3, -0.25, -0.4), (x + 0.3, 0.25, h + 0.2), 0.035, 130, WOOD, [(lambda P: P[:, 2] - h + 0.16, CORAL)])
    for z, tilt in ((0.38, 0.05), (0.76, -0.04)):
        R = rot("y", np.degrees(tilt))
        plank = lambda P: box(P, (0, 0.085, z), (0.99, 0.045, 0.085), 0.03, R)
        m.add_solid(plank, (-1.1, -0.1, z - 0.25), (1.1, 0.25, z + 0.25), 0.035, 90, WOOD_LIGHT)
        for x in (-0.62, 0.62):
            m.add_solid(lambda P: sphere(P, (x, 0.135, z - tilt * x), 0.034), (x - 0.1, 0.05, z - 0.13), (x + 0.1, 0.22, z + 0.13), 0.02, 40, WOOD_DARK, collide=0)
    export(m, collision=True)


# ---------------------------------------------------------------- dressing: tiny, no collision, no outline needed
def blade(m, x, y, dx, dy, h, w, colour):
    """Three-sided leaf, bent once, 10 triangles."""
    a = np.arange(3) / 3 * 2 * np.pi + np.arctan2(dy, dx + 1e-6)
    cut = lambda k, z, r: np.stack([x + dx * k + np.cos(a) * r, y + dy * k + np.sin(a) * r, np.full(3, z)], 1)
    V = np.vstack([cut(0, -0.03, w * 0.8), cut(0.30, h * 0.55, w), [[x + dx, y + dy, h]]])
    F = np.array([(0, 1, 4), (0, 4, 3), (1, 2, 5), (1, 5, 4), (2, 0, 3), (2, 3, 5), (0, 2, 1), (3, 4, 6), (4, 5, 6), (5, 3, 6)])
    m.add(V, outward(V, F), rgb(colour), collide=0)


def lump(m, c, r, colour, sides=7, squash=1.0, turn=0.0):
    """Low round shape, closed."""
    a = np.arange(sides) / sides * 2 * np.pi + turn
    c = np.array(c, float)
    rings = [np.stack([np.cos(a) * r * k, np.sin(a) * r * k, np.full(sides, z * r * squash)], 1) for k, z in ((0.86, -0.25), (1.0, 0.25), (0.66, 0.82))]
    V = np.vstack(rings + [[[0, 0, -0.3 * r * squash]], [[0, 0, r * squash]]]) + c
    m.add(V, outward(V, grid_faces(3, sides)), rgb(colour), collide=0)


def farm_tuft():
    m = Model("farm_tuft")
    for i in range(10):
        a, k = i * 2.4, (i % 5) / 5
        blade(m, np.cos(a) * 0.03 * (1 + k), np.sin(a) * 0.03 * (1 + k), np.cos(a) * (0.05 + 0.13 * k), np.sin(a) * (0.05 + 0.13 * k), 0.34 - 0.17 * k, 0.020, (GRASS_LIGHT, GRASS_DEEP, "#3fae48")[i % 3])
    export(m)


def farm_tuft_wide():
    m = Model("farm_tuft_wide")
    for i in range(14):
        a = i * 2.4
        r = 0.045 * np.sqrt(i) * 1.6
        blade(m, np.cos(a) * r, np.sin(a) * r, np.cos(a) * 0.09, np.sin(a) * 0.09, 0.20 - 0.006 * i, 0.022, (GRASS_DEEP, GRASS_LIGHT, "#3fae48")[i % 3])
    export(m)


def flowers(name, heads, colour, heart):
    m = Model(name)
    for i, (x, y, h, r) in enumerate(heads):
        blade(m, x * 0.5, y * 0.5, x * 0.5, y * 0.5, h + 0.01, 0.010, GRASS_DEEP)
        # five fat petals as one star, then a round heart
        a = np.arange(10) / 10 * 2 * np.pi + i
        k = np.where(np.arange(10) % 2 == 0, 1.0, 0.52) * r
        V = np.vstack([np.stack([x + np.cos(a) * k, y + np.sin(a) * k, h + k * 0.30], 1), [[x, y, h - 0.014]], [[x, y, h + 0.018]]])
        F = np.array([t for j in range(10) for t in ((10, (j + 1) % 10, j), (11, j, (j + 1) % 10))])
        m.add(V, outward(V, F), rgb(colour), collide=0)
        c, b = np.array([x, y, h + 0.018]), r * 0.30
        V = c + np.array([(b, 0, 0), (-b * 0.5, b * 0.87, 0), (-b * 0.5, -b * 0.87, 0), (0, 0, b), (0, 0, -b)])
        F = np.array([(0, 1, 3), (1, 2, 3), (2, 0, 3), (1, 0, 4), (2, 1, 4), (0, 2, 4)])
        m.add(V, outward(V, F), rgb(heart), collide=0)
    export(m)


def farm_flower_a():
    flowers("farm_flower_a", [(0, 0, 0.27, 0.075), (0.12, 0.05, 0.19, 0.062), (-0.09, 0.09, 0.21, 0.066)], "#ff5fa8", MUSTARD)


def farm_flower_b():
    flowers("farm_flower_b", [(0, 0, 0.17, 0.055), (0.10, -0.03, 0.12, 0.050), (-0.07, 0.08, 0.13, 0.050), (-0.05, -0.10, 0.10, 0.046)], CREAM, CORAL)


def farm_pebbles():
    m = Model("farm_pebbles")
    lump(m, (0, 0, 0.0), 0.13, ROCK, 7, 0.62)
    lump(m, (0.18, 0.05, 0.0), 0.085, ROCK_LIGHT, 6, 0.66, 0.4)
    lump(m, (-0.05, 0.17, 0.0), 0.065, ROCK_LIGHT, 6, 0.6, 0.9)
    export(m)


def farm_bush():
    m = Model("farm_bush")
    lump(m, (0, 0, 0.10), 0.34, GRASS_DEEP, 7, 0.95)
    lump(m, (0.30, 0.08, 0.06), 0.22, "#3fae48", 6, 0.95, 0.4)
    lump(m, (-0.24, 0.16, 0.06), 0.24, "#3fae48", 6, 0.9, 0.9)
    for x, y, z in ((0.10, -0.24, 0.30), (-0.16, -0.10, 0.41), (0.34, 0.02, 0.27)):
        V = np.vstack([np.eye(3), -np.eye(3)]) * 0.055 + np.array([x, y, z])
        F = np.array([(0, 1, 2), (1, 3, 2), (3, 4, 2), (4, 0, 2), (1, 0, 5), (3, 1, 5), (4, 3, 5), (0, 4, 5)])
        m.add(V, outward(V, F), rgb("#ff8a5c"), collide=0)
    export(m)


def farm_bed():
    """1.6 x 1.0 m planting bed. The soil top is about 0.33 m up; plants go at x -0.45, 0, 0.45."""
    m = Model("farm_bed")
    for s in (-1, 1):
        for z, d, c in ((0.09, 0.012, WOOD), (0.27, 0.0, WOOD_LIGHT)):
            m.add_solid(lambda P: box(P, (0.01 * s, s * (0.46 + d), z), (0.76, 0.05, 0.088), 0.03, rot("y", 0.8 * s)), (-0.9, s * 0.46 - 0.15, z - 0.17), (0.9, s * 0.46 + 0.15, z + 0.17), 0.03, 90, c)
            m.add_solid(lambda P: box(P, (s * (0.735 + d), 0, z), (0.05, 0.43, 0.088), 0.03, rot("x", 0.9 * s)), (s * 0.735 - 0.15, -0.6, z - 0.17), (s * 0.735 + 0.15, 0.6, z + 0.17), 0.03, 80, c)
        for t in (-1, 1):
            h = 0.47 + 0.03 * s * t
            m.add_solid(lambda P: smax(box(P, (s * 0.745, t * 0.465, h / 2 - 0.06), (0.075, 0.075, h / 2 + 0.06), 0.03), P[:, 2] - h + 0.03 + 0.4 * np.hypot(P[:, 0] - s * 0.745, P[:, 1] - t * 0.465), 0.02),
                        (s * 0.745 - 0.17, t * 0.465 - 0.17, -0.2), (s * 0.745 + 0.17, t * 0.465 + 0.17, h + 0.1), 0.03, 90, WOOD_DARK, [(lambda P: P[:, 2] - h + 0.10, TEAL)])

    def soil(P):
        row = 0.032 * np.cos(P[:, 1] / 0.29 * 2 * np.pi)
        edge = np.maximum(np.abs(P[:, 0]) / 0.72, np.abs(P[:, 1]) / 0.44)
        top = 0.295 + row + 0.03 * (1 - edge ** 4)
        return smax(box(P, (0, 0, 0.15), (0.71, 0.43, 0.25), 0.02), P[:, 2] - top, 0.02)
    m.add_solid(soil, (-0.8, -0.5, -0.2), (0.8, 0.5, 0.5), 0.03, 420, SOIL_DARK, [(lambda P: np.minimum(np.cos(P[:, 1] / 0.29 * 2 * np.pi) - 0.35, P[:, 2] - 0.22) * 0.05, SOIL)])
    export(m, collision=True)


def boulder(name, stones, tris):
    m = Model(name)
    def f(P):
        d = None
        for c, r, seed, t, flat in stones:
            e = rock(P, c, r, seed, 13, 0.045, rot("z", t), flat)
            d = e if d is None else smin(d, e, 0.10)
        return smax(d, -(P[:, 2] + 0.25), 0.06)
    top = lambda P: normal(f, P, 0.07)[:, 2] - 0.78
    foot = lambda P: 0.12 + 0.06 * zigzag(7 * around(P)) - P[:, 2]
    size = max(max(np.abs(c[:2])) + max(r) for c, r, *_ in stones) * 1.25
    high = max(c[2] + r[2] for c, r, *_ in stones) * 1.2 + 0.2
    m.add_solid(f, (-size, -size, -0.5), (size, size, high), size / 34, tris, ROCK, [(top, ROCK_LIGHT), (foot, GRASS_DEEP)], eps=0.04)
    export(m, collision=True)


def farm_rock_a():
    boulder("farm_rock_a", [((0, 0, 0.42), (0.85, 0.70, 0.72), 21, 20, 0.80), ((0.80, 0.34, 0.16), (0.55, 0.48, 0.42), 28, 60, 0.8)], 420)


def farm_rock_b():
    boulder("farm_rock_b", [((0, 0, 0.95), (1.05, 0.90, 1.45), 25, 15, 0.86), ((-0.95, 0.35, 0.45), (0.75, 0.70, 0.80), 26, 80, 0.75), ((0.75, -0.65, 0.25), (0.60, 0.55, 0.50), 27, 10, 0.75)], 750)


# ---------------------------------------------------------------- where the dressing goes, laid out by hand
# (name, x, z, turn, scale) in Godot metres; the height comes from the island's own ground.
DRESSING = """
tuft_wide -5.6 4.9 10 1.2 | tuft -5.2 5.6 80 1 | flower_a -6.1 5.4 30 1.1 | tuft -6.5 3.2 0 1.1 | flower_b -6.9 4.0 60 1.2 | pebbles -6.9 2.2 20 1.2
tuft -4.6 -2.4 40 1 | tuft_wide -5.2 -2.9 0 1.2 | flower_b -4.9 -3.6 15 1.1 | pebbles -6.6 -2.1 70 1 | flower_a -7.6 -3.4 0 1.2 | tuft_wide -8.3 -4.0 50 1.3
tuft 5.0 -2.8 25 1.1 | tuft_wide 5.6 -3.5 80 1.2 | flower_a 5.4 -4.2 10 1.1 | pebbles 4.9 2.1 0 1 | flower_b 7.1 -2.4 45 1.2 | tuft 7.7 -2.0 90 1
tuft_wide 2.6 9.3 0 1.2 | flower_a 3.2 10.0 35 1.2 | tuft 2.0 11.0 70 1.1 | flower_b -2.6 11.2 20 1.3 | tuft_wide -3.2 12.1 0 1.4 | tuft -1.2 14.2 60 1.2 | flower_a 1.0 14.6 0 1.2 | pebbles -4.0 9.2 40 1.3
bush -7.0 11.2 0 1.3 | bush -13.8 6.0 120 1.5 | bush -12.4 11.4 60 1.2 | flower_a -6.6 10.0 0 1.2 | tuft_wide -7.6 9.7 30 1.3 | flower_b -13.4 4.6 80 1.2 | tuft -8.0 12.4 10 1.2
bush 10.6 11.6 40 1.4 | tuft_wide 8.1 11.2 0 1.4 | flower_b 7.6 8.9 25 1.2 | tuft 10.3 8.6 50 1.1 | pebbles 9.7 11.3 0 1.4 | flower_a 11.2 9.2 0 1.2
bush 14.9 6.6 0 1.4 | tuft 12.3 6.3 20 1.2 | flower_a 14.6 3.6 60 1.2 | pebbles 12.4 3.6 80 1.5 | tuft_wide 14.4 1.2 0 1.4 | bush 14.6 -4.0 90 1.2 | flower_b 13.4 -5.3 0 1.3 | tuft_wide 10.9 -8.4 45 1.4
bush 6.2 -12.0 10 1.3 | tuft 9.2 -12.4 0 1.2 | flower_a 5.8 -10.6 70 1.3 | pebbles 7.0 -11.9 30 1.4 | tuft_wide 2.6 -11.2 0 1.4 | flower_b 1.4 -12.3 55 1.3 | tuft 0.6 -14.0 0 1.2 | tuft_wide -2.6 -12.0 20 1.3
bush -9.8 -12.2 0 1.3 | bush -5.3 -12.6 80 1.1 | flower_a -5.6 -9.6 15 1.2 | tuft -8.4 -8.4 0 1.1 | pebbles -9.6 -10.0 60 1.2 | flower_b -9.8 -8.6 0 1.2
bush -15.2 -4.2 30 1.3 | tuft_wide -12.6 -4.2 0 1.4 | flower_a -12.2 -6.2 40 1.3 | tuft -14.4 -6.6 75 1.2 | pebbles -12.6 -5.6 0 1.3 | tuft -13.6 1.6 0 1.2 | flower_b -14.0 0.4 30 1.3 | tuft_wide -11.8 2.2 60 1.3
tuft -1.4 10.6 0 1.2 | tuft_wide 0.9 10.7 40 1.2 | flower_b 1.0 9.6 70 1.3 | tuft_wide -3.4 10.3 15 1.3 | flower_a -2.4 13.0 0 1.3 | tuft 3.0 12.6 30 1.3 | tuft_wide 4.4 11.4 0 1.4 | pebbles 1.9 12.9 50 1.3
flower_b 4.0 8.9 20 1.2 | tuft -4.6 10.9 45 1.2 | flower_a -4.9 12.3 10 1.2 | bush -6.0 13.6 30 1.2 | bush 5.6 14.0 0 1.2 | tuft_wide -1.9 7.4 0 1.1 | tuft 2.2 7.5 60 1.1 | flower_b -3.0 7.6 0 1.1
tuft 5.2 -0.3 20 1 | tuft_wide 5.9 -1.4 0 1.1 | tuft_wide -7.5 -0.9 80 1.2 | flower_b 0.5 -6.3 0 1.2 | tuft -1.6 -6.6 30 1.1 | tuft_wide 1.9 -5.9 0 1.2 | flower_a -2.4 -8.4 60 1.2 | tuft_wide 7.0 6.0 0 1.2
"""


def write_dressing():
    """art/farm_dressing.json: [model, x, y, z, turn, scale] in Godot metres."""
    import json
    rows = []
    for item in DRESSING.replace("\n", "|").split("|"):
        if item.strip():
            n, x, z, turn, k = item.split()
            y = float(ground_height(vec(float(x), -float(z), 0)[None])[0])
            rows.append(["farm_" + n, float(x), round(y - 0.02, 2), float(z), float(turn), float(k)])
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "farm_dressing.json"), "w") as f:
        f.write("[\n" + ",\n".join(json.dumps(r) for r in rows) + "\n]\n")
    print(len(rows), "dressing places written")


if __name__ == "__main__":
    write_dressing()
    run({f.__name__: f for f in (farm_island, farm_house, farm_fence, farm_tuft, farm_tuft_wide, farm_flower_a, farm_flower_b, farm_pebbles, farm_bush, farm_bed, farm_tree, farm_windmill, farm_windmill_blades, farm_rock_a, farm_rock_b)})
