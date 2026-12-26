"""The cave kit. Sizes follow docs/GAME_PLAN.md section 4.1.

Run: python3 art/cave.py [name ...] [--palette amber|teal|night|root|farm]
Without --palette every piece is made in each palette it is used in: <name>.glb is amber (layer 1),
<name>_teal.glb layer 2, <name>_night.glb layer 3 and <name>_root.glb the root chamber.
cave_petal_farm.glb is for the stone flower (gate 0).
Colours are the full, awake ones; the shader makes the sleeping look. Vertex alpha 0 glows.
"""
from common import *

PALETTES = {
    #         wall (base, dark, light), flat tops, small accents, glow, crystal (body, tip), wood (base, dark, light)
    "amber": dict(wall="#c9643f", dark="#8c3650", light="#ee9450", top="#ffc64a", glow="#ffe06a", crystal="#ff9d2b", tip="#fff0a0", wood="#a8486a", wood_dark="#6d2a5c", wood_light="#e0745f"),
    "teal": dict(wall="#1c8f99", dark="#155480", light="#34bfae", top="#9be84f", glow="#ff4fb0", crystal="#38dcf2", tip="#e0fff6", wood="#2f9a5c", wood_dark="#146058", wood_light="#8fd84f"),
    "night": dict(wall="#4d3fae", dark="#2c2178", light="#9350d8", top="#9adcff", glow="#bff4ff", crystal="#a99bff", tip="#eefcff", wood="#7a3fb8", wood_dark="#43218a", wood_light="#c07af0"),
    "root": dict(wall="#96476c", dark="#5c2a5e", light="#d0697c", top="#ffb35e", glow="#ffe3a0", crystal="#ffc93f", tip="#fff6cf", wood="#c25a48", wood_dark="#7f2f55", wood_light="#f29a58"),
    # the stone flower on the farm: the farm's own rock colours
    "farm": dict(wall="#7f77c9", dark="#54479c", light="#a9a6ea", top="#ff7f8e", glow="#ffe26b", crystal="#ff9d2b", tip="#fff0a0", wood="#c4662c", wood_dark="#6e3340", wood_light="#eb9a45"),
}
R_END = 6.12  # every shaft ring ends in this exact circle, so rings stack at any turn
RING = 72


def around(P):
    return np.arctan2(P[:, 1], P[:, 0])


def ring(P):
    return np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2)


def zigzag(x):
    return np.abs((x / np.pi) % 2 - 1) * 2 - 1


class Stones:
    """Packed boulders. Each: (place, half sizes, seed, turn, flat top or None, tone 0 to 2)."""

    def __init__(self, items, joint=0.05):
        self.items, self.joint = items, joint

    def d(self, P, tone=None, far=5.0):
        d = np.full(len(P), far, F32)
        for c, s, seed, turn, flat, t in self.items:
            if tone is None or t == tone:
                add_local(d, P, c, float(np.max(s)) * 1.3 + 0.7, lambda Q: rock(Q, c, s, seed, 13, 0.05, rot("z", turn), flat), self.joint if tone is None else 0)
        return d

    def is_tone(self, tone):
        """Above zero on the stones of this tone."""
        rest = [t for t in {i[5] for i in self.items} if t != tone]
        return lambda P: np.min([self.d(P, t) for t in rest], 0) - self.d(P, tone)


def ball(c, r, sides=7):
    """Small round bud, 56 triangles."""
    a = np.arange(sides) / sides * 2 * np.pi
    rings = [np.stack([np.cos(a + k * 0.45) * np.cos(t), np.sin(a + k * 0.45) * np.cos(t), np.full(sides, np.sin(t))], 1) for k, t in enumerate((-0.95, -0.3, 0.35, 1.0))]
    V = np.vstack(rings + [[[0, 0, -1]], [[0, 0, 1.0]]])
    return V * r + np.array(c), outward(V, grid_faces(4, sides))


def tops(f, level=0.80, h=0.10):
    return lambda P: normal(f, P, h)[:, 2] - level


# ---------------------------------------------------------------- shaft
def cave_shaft(p, variant):
    """10 m of wall, 12 m wide inside, origin at the bottom edge. Boulders reach at most 0.8 m in."""
    rng = np.random.default_rng(12)
    items = []
    rows = [0.95, 2.25, 3.55, 4.85, 6.15, 7.45, 8.85]
    for i, z in enumerate(rows):
        n = 13
        for j in range(n):
            a = (j + 0.5 * (i % 2)) / n * 2 * np.pi + rng.uniform(-0.09, 0.09)
            deep = rng.uniform(0.48, 0.78)
            if rng.random() < 0.13:
                continue  # a dark gap to reach into
            s = (rng.uniform(1.30, 1.75), deep, rng.uniform(0.58, 0.74))
            r = 6.25
            items.append((np.array([np.cos(a) * r, np.sin(a) * r, z + rng.uniform(-0.18, 0.18)]), s, int(rng.integers(1e6)), np.degrees(a) - 90, 0.80, int(rng.choice([0, 0, 1, 2]))))
    stones = Stones(items)
    # glowing buds tucked between the boulders
    buds = []
    for a, z, k in ((0.35, 1.6, 0), (1.45, 4.2, 1), (2.15, 7.0, 0), (2.95, 2.9, 1), (3.85, 5.5, 0), (4.55, 1.7, 1), (5.25, 8.1, 0), (5.85, 4.1, 1), (0.95, 8.2, 0)):
        for da, dz, r in ((0, 0, 0.21), (0.055, 0.20, 0.145), (-0.05, 0.17, 0.12)):
            buds.append(((np.cos(a + da) * 5.80, np.sin(a + da) * 5.80, z + dz), r))

    def wall(P):
        return R_END - ring(P)

    def rockface(P):
        z = P[:, 2]
        end = smooth(0.30, 0.75, z) * smooth(9.70, 9.25, z)
        d = smin(wall(P) + 0.10 * end, stones.d(P), 0.06)
        return d * end + wall(P) * (1 - end)

    def f(P):
        z = P[:, 2]
        return smax(smax(rockface(P), ring(P) - 7.3, 0), np.abs(z - 5) - 5.5, 0)
    V, F = solid(f, (-7.8, -7.8, -1.0), (7.8, 7.8, 11.0), 0.105, 9000)
    # keep the inside only, cut level just inside both ends
    for level, sign in ((0.18, 1), (9.82, -1)):
        V, F, above, _, _ = crisp(V, F, lambda P: (P[:, 2] - level) * sign)
        F = F[above]
    F = F[(ring(V)[F] < 7.0).all(1)]
    used = np.unique(F)
    back = np.zeros(len(V), int)
    back[used] = np.arange(len(used))
    V, F = V[used], back[F]
    locked, label = None, None
    is_wall = lambda P: stones.d(P) - np.abs(wall(P)) - 0.02
    level = tops(f, 0.72)
    areas = [(stones.is_tone(1), p["dark"]), (stones.is_tone(2), p["light"]), (is_wall, p["dark"]),
             (lambda P: np.minimum(level(P), -is_wall(P)), p["top"])]
    for i, a in enumerate(areas):
        V, F, above, locked, label = crisp(V, F, a[0], locked, label)
        label = np.where(above, i + 1, label)
    N = normal(f, V.astype(F32), 0.05)
    # sew each cut edge to the shared circle
    e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    have = set(map(tuple, e.tolist()))
    rim = np.array([x for x in e.tolist() if (x[1], x[0]) not in have])
    turn = np.arange(RING) / RING * 2 * np.pi
    for z in (0.0, 10.0):
        loop = np.unique(rim[np.abs(V[rim[:, 0], 2] - z) < 1.0])
        loop = loop[np.argsort(around(V[loop]) % (2 * np.pi))]
        la = around(V[loop]) % (2 * np.pi)
        base = len(V)
        V = np.vstack([V, np.stack([np.cos(turn) * R_END, np.sin(turn) * R_END, np.full(RING, z)], 1)])
        N = np.vstack([N, np.stack([-np.cos(turn), -np.sin(turn), np.zeros(RING)], 1)])
        i = j = 0
        new = []
        while i < len(loop) or j < RING:
            a = la[i + 1] if i + 1 < len(loop) else la[0] + 2 * np.pi
            b = turn[j + 1] if j + 1 < RING else 2 * np.pi
            u, v = loop[i % len(loop)], base + j % RING
            if j >= RING or (i < len(loop) and a <= b):
                t = (u, loop[(i + 1) % len(loop)], v)
                i += 1
            else:
                t = (u, base + (j + 1) % RING, v)
                j += 1
            new.append(t if z < 5 else t[::-1])
        new = np.array(new)
        # face the middle
        n = np.cross(V[new[:, 1]] - V[new[:, 0]], V[new[:, 2]] - V[new[:, 0]])
        m = V[new].mean(1)
        bad = (n[:, :2] * m[:, :2]).sum(1) > 0
        new[bad] = new[bad][:, ::-1]
        F = np.vstack([F, new])
        label = np.concatenate([label, np.full(len(new), 3)])
    tones = [(p["wall"], 0)] + [(a[1], a[2] if len(a) > 2 else 0) for a in areas]
    m = Model("cave_shaft")
    m.add(V, F, np.array([rgb(c) for c, _ in tones])[label], N, np.array([g for _, g in tones])[label], collide=0)
    # collision: the same wall with a thick back, closed top and bottom
    e = np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]])
    lo, hi = np.arange(len(V) - 2 * RING, len(V) - RING), np.arange(len(V) - RING, len(V))
    base = len(V)
    CV = np.vstack([V] + [np.stack([np.cos(turn) * 7.4, np.sin(turn) * 7.4, np.full(RING, z)], 1) for z in (0.0, 10.0)])
    a, b = np.arange(RING), (np.arange(RING) + 1) % RING
    ol, oh = base + a, base + RING + a
    CF = [F, np.stack([lo[a], ol[b], lo[b]], 1), np.stack([lo[a], ol[a], ol[b]], 1), np.stack([hi[a], hi[b], oh[b]], 1), np.stack([hi[a], oh[b], oh[a]], 1),
          np.stack([ol[a], oh[b], ol[b]], 1), np.stack([ol[a], oh[a], oh[b]], 1)]
    CV, CF = CV, np.vstack(CF)
    for c, r in buds:
        BV, BF = ball(c, r)
        m.add(BV, BF, rgb(p["glow"]), glow=0.9, collide=0)
        CF = np.vstack([CF, BF + len(CV)])
        CV = np.vstack([CV, BV])
    inner = ring(m.mesh()[0]).min()
    print(f"  shaft: innermost point {R_END - inner:.2f} m from the wall line, clear radius {inner:.2f} m")
    export(m, collision=(CV, CF), variant=variant)


# ---------------------------------------------------------------- floors and gates
def flagstones(seed, count, reach):
    """Cell pattern: returns a function giving (gap to the next stone, stone number)."""
    rng = np.random.default_rng(seed)
    i = np.arange(count) + 0.5
    r, a = np.sqrt(i / count) * reach, i * 2.399963
    pts = np.stack([np.cos(a) * r, np.sin(a) * r], 1) + rng.uniform(-0.20, 0.20, (count, 2)) * reach / np.sqrt(count)
    pts = pts.astype(F32)

    def cell(P):
        d = np.sqrt(((P[:, None, :2] - pts) ** 2).sum(-1))
        o = np.argsort(d, 1)[:, :2]
        k = np.arange(len(P))
        return d[k, o[:, 1]] - d[k, o[:, 0]], o[:, 0]
    return cell


def paving(p, cell, top, n):
    """Colour areas for a stone floor: dark joints, three stone tones, a few glowing joints."""
    on = lambda P: normal(top, P, 0.06)[:, 2] - 0.5
    gap = lambda P: np.minimum(on(P), cell(P)[0] * 0.5 - 0.05)
    tone = np.random.default_rng(n).choice([0, 0, 1, 2, 2], 400)
    pick_ = lambda t: (lambda P: np.minimum(gap(P), np.where(tone[cell(P)[1]] == t, 1.0, -1.0)))
    return [(gap, p["wall"]), (pick_(1), p["light"]), (pick_(2), p["top"])]


def cave_floor(p, variant):
    """Disc 12 m wide with its flat top at the origin."""
    cell = flagstones(4, 46, 6.2)

    def f(P):
        gap, _ = cell(P)
        top = P[:, 2] + 0.10 * (1 - smooth(0.02, 0.22, gap))
        return smax(smax(top, -1.0 - P[:, 2], 0.05), ring(P) - 6.35, 0.08)
    m = Model("cave_floor")
    m.add_solid(f, (-6.9, -6.9, -1.4), (6.9, 6.9, 0.4), 0.10, 3600, p["dark"], paving(p, cell, f, 2), eps=0.05)
    export(m, collision=True, variant=variant)


def cave_collar(p, variant):
    """Ring: hole 11 m, outside 26 m, 1 m thick, top at the origin. Knobs underneath to hang from."""
    cell = flagstones(9, 150, 13.4)
    hang = []
    rng = np.random.default_rng(5)
    for n, r in ((11, 6.6), (14, 8.2)):
        for i in range(n):
            a = (i + rng.uniform(-0.2, 0.2)) / n * 2 * np.pi
            hang.append((np.array([np.cos(a) * r, np.sin(a) * r, -0.98]), (0.52, 0.42, 0.34), int(rng.integers(1e6)), np.degrees(a), None, int(rng.integers(3))))
    stones = Stones(hang, 0.08)

    def slab(P):
        gap, _ = cell(P)
        r = ring(P)
        near = r < 9.6  # the part people can reach
        top = P[:, 2] + np.where(near, 0.08 * (1 - smooth(0.02, 0.22, gap)), 0)
        edge = 5.5 + 0.05 * zigzag(18 * around(P)) + 0.10 * np.abs(np.sin(P[:, 2] * np.pi / 0.5))
        return smax(smax(smax(top, -1.0 - P[:, 2] + 0.05 * zigzag(9 * around(P)), 0.06), edge - r, 0.08), r - 13.0, 0.05)
    f = lambda P: smin(slab(P), stones.d(P), 0.08)
    is_stone = lambda P: slab(P) - stones.d(P)
    inside = lambda P: 5.95 - ring(P)
    side = lambda P: np.minimum(inside(P), 0.55 - np.abs(normal(f, P, 0.06)[:, 2]))
    m = Model("cave_collar")
    m.add_solid(f, (-13.5, -13.5, -1.7), (13.5, 13.5, 0.4), 0.125, 6500, p["dark"],
                paving(p, cell, f, 7)[:2] + [(is_stone, p["light"]), (lambda P: np.minimum(is_stone(P), stones.is_tone(1)(P)), p["top"]), (side, p["light"]),
                                             (lambda P: np.minimum(side(P), 0.09 - np.abs(P[:, 2] + 0.5)), p["glow"], 0.9)], eps=0.05)
    export(m, collision=True, variant=variant)


def cave_petal(p, variant):
    """Gate petal: hinge along X at the origin, point 5.5 m forward, top at the origin's height. Ribs on both faces to climb."""
    half, L = 3.15, 5.5
    slope = half / np.hypot(half, L), L / np.hypot(half, L)

    def outline(P):  # distance to the triangle's edges, a hair smaller so six petals never touch
        x, y = np.abs(P[:, 0]), P[:, 1]
        return np.maximum((x - half) * slope[1] + y * slope[0], -y) + 0.02

    def arc(y0):  # curved ribs, like growth rings
        return lambda P: P[:, 1] - y0 + 0.16 * (P[:, 0] / (half * (1 - y0 / L) + 0.3)) ** 2 * 3
    rows = [0.75, 1.65, 2.5, 3.3, 4.05]

    def ribs(P):
        d = np.full(len(P), 9.0, F32)
        for y0 in rows:
            d = np.minimum(d, np.hypot(arc(y0)(P), (np.abs(P[:, 2] + 0.15) - 0.12)) - 0.125)
        return smax(d, outline(P) + 0.16, 0.05)
    spine = lambda P: smax(np.hypot(P[:, 0], np.abs(P[:, 2] + 0.15) - 0.07) - 0.20 * (1 - 0.55 * P[:, 1] / L), outline(P) + 0.22, 0.05)
    plate = lambda P: smax(outline(P), np.abs(P[:, 2] + 0.15) - 0.15, 0.09)
    f = lambda P: smin(smin(plate(P), ribs(P), 0.05), spine(P), 0.05)
    is_rib = lambda P: np.minimum(plate(P), spine(P)) - ribs(P)
    is_spine = lambda P: np.minimum(plate(P), ribs(P)) - spine(P)
    border = lambda P: outline(P) + 0.17
    m = Model("cave_petal")
    m.add_solid(f, (-3.6, -0.4, -0.8), (3.6, 6.0, 0.6), 0.06, 1900, p["wall"],
                [(lambda P: 2.05 - P[:, 1] - 0.5 * np.abs(P[:, 0]), p["dark"]), (border, p["light"]), (is_rib, p["top"]), (is_spine, p["glow"], 0.85)], eps=0.04)
    export(m, collision=True, variant=variant)


# ---------------------------------------------------------------- ledges
def ledge(name, p, variant, w, d, seed):
    """Half-round shelf. Origin on the wall at standing height, reaching d metres forward. A tail goes 0.7 m into the wall."""
    h = w / 2
    m = Model(name)

    def shape(P, grow=0.0):
        q = np.maximum(P[:, 1], 0) / d
        wob = 0.045 * zigzag(5 * np.arctan2(P[:, 0] / h, np.maximum(P[:, 1], 0) / d) + seed)
        return (np.sqrt((P[:, 0] / h) ** 2 + q ** 2) - 1 - wob) * min(h, d) - grow

    def slab(P):
        z = P[:, 2]
        k = smax(shape(P), z, 0.05)
        return smax(smax(k, -0.34 - z, 0.10), -0.7 - P[:, 1], 0.05)
    # stones holding it up: rounded holds for hands underneath
    items = []
    rng = np.random.default_rng(seed)
    n = 4 if w > 2 else 3
    for i in range(n):
        x = (i - (n - 1) / 2) / n * w * 0.95
        items.append((np.array([x, d * 0.16 - 0.1, -0.52 - 0.08 * (i % 2)]), (w / n * 0.62, d * 0.44, 0.34), int(rng.integers(1e6)), 0, None, i % 2))
    items.append((np.array([0.05 * w, -0.02, -0.86]), (w * 0.27, d * 0.32, 0.36), 7 + seed, 0, None, 1))
    items.append((np.array([-0.18 * w, d * 0.50, -0.40]), (w * 0.17, d * 0.24, 0.26), 17 + seed, 20, None, 0))
    items.append((np.array([0.20 * w, d * 0.55, -0.38]), (w * 0.16, d * 0.22, 0.25), 27 + seed, -20, None, 1))
    stones = Stones(items, 0.06)
    under = lambda P: smax(stones.d(P), -0.72 - P[:, 1], 0.05)
    f = lambda P: smin(slab(P), under(P), 0.05)
    is_slab = lambda P: under(P) - slab(P)
    moss = lambda P: np.minimum(is_slab(P), P[:, 2] + 0.10 + 0.05 * zigzag(11 * np.arctan2(P[:, 0] / h, P[:, 1] / d + 0.2)))
    inner = lambda P: np.minimum(P[:, 2] + 0.05, -(shape(P, -0.20)))
    m.add_solid(f, (-h - 0.35, -1.0, -1.45), (h + 0.35, d + 0.35, 0.3), 0.055, 1000 if w > 2 else 720, p["wall"],
                [(stones.is_tone(1), p["dark"]), (is_slab, p["light"]), (moss, p["top"])] + ([(inner, p["light"])] if w > 2 else []), eps=0.04)
    export(m, collision=True, variant=variant)


def cave_ledge_a(p, variant):
    ledge("cave_ledge_a", p, variant, 2.4, 1.6, 1)


def cave_ledge_b(p, variant):
    ledge("cave_ledge_b", p, variant, 1.6, 1.0, 2)


# ---------------------------------------------------------------- standing and hanging pieces
def cave_arch(p, variant):
    """5 m wide, 4 m high, standing on the origin, spanning X."""
    items = []
    for i in range(11):
        t = i / 10 * np.pi
        c = np.array([np.cos(t) * 1.90, 0.0, max(0.0, np.sin(t)) ** 0.85 * 3.30 + 0.05])
        big = 0.62 + 0.10 * np.abs(np.cos(t)) + 0.05 * (i % 2)
        items.append((c, (big * 0.98, big * 0.95, big * 0.98), 60 + i, i * 23, None, (0, 1, 0, 2)[i % 4]))
    stones = Stones(items, 0.05)
    f = lambda P: smax(stones.d(P), -(P[:, 2] + 0.25), 0.06)
    level = tops(f, 0.80)
    m = Model("cave_arch")
    m.add_solid(f, (-3.1, -1.3, -0.6), (3.1, 1.3, 4.6), 0.08, 1500, p["wall"],
                [(stones.is_tone(1), p["dark"]), (stones.is_tone(2), p["light"]), (lambda P: np.minimum(level(P), P[:, 2] - 1.0), p["top"])], eps=0.05)
    export(m, collision=True, variant=variant)


def cave_pillar(p, variant):
    """5 m high, 0.8 m radius, standing on the origin. Both ends are the same, so pillars stack."""
    drums = [0.0, 0.85, 1.55, 2.45, 3.20, 4.15, 5.0]

    def radius(P):
        z, a = np.clip(P[:, 2], 0, 5), around(P)
        i = np.clip(np.searchsorted(drums, z, "right") - 1, 0, 5)
        lo, hi = np.array(drums)[i], np.array(drums)[i + 1]
        k = (z - lo) / (hi - lo)
        side = 0.045 * zigzag((5 + i % 2) * (a + i * 0.7))
        belly = np.where(np.minimum(i, 5 - i) == 0, 0.80, 0.70 + 0.11 * (i % 2))
        return belly + side * smooth(0, 0.3, z) * smooth(5, 4.7, z) - 0.14 * (np.abs(2 * k - 1) ** 5), i
    f = lambda P: smax((ring(P) - radius(P)[0]) * 0.8, np.abs(P[:, 2] - 2.5) - 2.5, 0.03)
    which = lambda n: (lambda P: np.where(np.isin(radius(P)[1], n), 1.0, -1.0))
    level = tops(f, 0.55, 0.06)
    vine = lambda P: 0.10 - np.abs(((around(P) * 0.75 - P[:, 2] * 0.95 + np.pi * 0.75) % (np.pi * 1.5)) - np.pi * 0.75) * 0.55
    m = Model("cave_pillar")
    m.add_solid(f, (-1.2, -1.2, -0.4), (1.2, 1.2, 5.4), 0.07, 1700, p["wall"], [(which([1, 4]), p["dark"]), (which([2]), p["light"]), (level, p["top"]), (vine, p["glow"], 0.85)], eps=0.04)
    export(m, collision=True, variant=variant)


def cave_stalactite(p, variant):
    """Hangs 2 m down from the origin. Step-like rings to hold."""
    prof = [(0.15, 0.62), (-0.28, 0.60), (-0.62, 0.46), (-0.95, 0.40), (-1.25, 0.29), (-1.60, 0.21), (-2.0, 0.05)]

    def f(P):
        z = P[:, 2]
        k = np.interp(-z, [-a for a, _ in prof], [b for _, b in prof])
        steps = 0.075 * ((-z / 0.40) % 1) ** 2
        r = np.hypot(P[:, 0] - 0.05 * np.sin(z * 2), P[:, 1])
        return smax((r - k - steps * smooth(-1.9, -1.2, z) - 0.025 * zigzag(4 * around(P) + z)) * 0.8, np.maximum(z - 0.12, -2.0 - z), 0.05)
    band = lambda P: np.sin(-P[:, 2] / 0.40 * np.pi) * 0.12
    m = Model("cave_stalactite")
    m.add_solid(f, (-0.95, -0.95, -2.2), (0.95, 0.95, 0.4), 0.045, 620, p["wall"], [(band, p["dark"]), (lambda P: -1.55 - P[:, 2] + 0.06 * zigzag(4 * around(P)), p["glow"], 0.85)], eps=0.03)
    export(m, collision=True, variant=variant)


def cave_root(p, variant):
    """Hangs 4 m down from the origin, about 0.35 m thick: two strands wound together, with knuckles to grip."""
    line = spline([(0, 0, 0.10), (0.06, 0.04, -1.0), (-0.07, 0.0, -2.0), (0.05, -0.04, -3.0), (0.0, 0.0, -3.88)], 8)
    strands = []
    for s in (0, 1):
        pts = []
        for i, q in enumerate(line):
            t = i / (len(line) - 1)
            a = t * 2 * np.pi * 2.2 + s * np.pi
            pts.append((q[0] + 0.075 * np.cos(a) * (1 - 0.3 * t), q[1] + 0.075 * np.sin(a) * (1 - 0.3 * t), q[2], 0.110 * (1 - 0.22 * t)))
        strands.append(pts)
    knots = [(line[int(t * 32)], a, 0.155) for t, a in ((0.10, 0.5), (0.27, 3.6), (0.42, 1.4), (0.58, 5.0), (0.73, 2.6), (0.88, 0.2))]
    one, two = (lambda P: tube(P, strands[0], 0.01)), (lambda P: tube(P, strands[1], 0.01))
    knot = lambda P: np.min([sphere(P, c + np.array([np.cos(a), np.sin(a), 0]) * 0.10, r) for c, a, r in knots], 0)
    f = lambda P: smin(smin(one(P), two(P), 0.015), knot(P), 0.05)
    tip = lambda P: np.max([0.075 - length(P - vec(*(c + np.array([np.cos(a), np.sin(a), 0]) * 0.255))) for c, a, r in knots], 0)
    m = Model("cave_root")
    m.add_solid(f, (-0.5, -0.5, -4.2), (0.5, 0.5, 0.4), 0.035, 900, p["wood"],
                [(lambda P: one(P) - two(P), p["wood_dark"]), (lambda P: np.minimum(one(P), two(P)) - knot(P), p["wood_light"]), (tip, p["glow"], 0.85)], eps=0.025)
    export(m, collision=True, variant=variant)


def cave_crystal(p, variant):
    """1.5 m long, growing up from the origin, with two small ones at its foot. Flat sides to land a hand on when it lies down."""
    grown = [((0, 0, 1), 1.50, 0.26, (0, 0)), ((0.55, 0.18, 1), 0.72, 0.16, (0.14, 0.05)), ((-0.40, -0.45, 1), 0.60, 0.15, (-0.12, -0.13))]
    axes = []
    for up, l, r, at in grown:
        up = np.array(up, float) / np.linalg.norm(up)
        side = np.cross(up, [0.2, 1, 0.1])
        side /= np.linalg.norm(side)
        axes.append((up.astype(F32), side.astype(F32), np.cross(up, side).astype(F32), vec(*at, -0.12), l + 0.12, r))

    def prism(P, up, side, other, at, l, r):
        q = P - at
        h, u, v = q @ up, q @ side, q @ other
        a = np.arange(6) * np.pi / 3
        flat = np.max([u * np.cos(k) + v * np.sin(k) for k in a], 0)
        cut = np.max([(u * np.cos(k + 0.35) + v * np.sin(k + 0.35)) * 0.86 + (h - l) * 0.50 for k in a[::2]], 0)
        return smax(smax(flat - r * (0.80 + 0.22 * np.clip(h / l, 0, 1)), cut, 0.010), -h, 0.02)
    each = lambda P: np.array([prism(P, *s) for s in axes])
    foot = lambda P: rock(P, (0, 0, -0.04), (0.42, 0.40, 0.20), 3, 13, 0.05)
    f = lambda P: smin(each(P).min(0), foot(P), 0.02)
    is_foot = lambda P: each(P).min(0) - foot(P)
    tip = lambda P: np.minimum(np.array([(P - s[3]) @ s[0] - s[4] * 0.66 for s in axes])[each(P).argmin(0), np.arange(len(P))], -is_foot(P))
    m = Model("cave_crystal")
    m.add_solid(f, (-0.8, -0.8, -0.5), (0.8, 0.8, 1.75), 0.035, 420, p["crystal"], [(tip, p["tip"], 0.8), (is_foot, p["dark"])], eps=0.02, base_glow=0.6)
    export(m, collision=True, variant=variant)


# ---------------------------------------------------------------- the giant root
GR = ([0, 1.2, 3.0, 5.5, 7.5, 9.5, 11.5, 13.2, 14.0], [3.0, 2.95, 2.75, 2.70, 2.75, 2.35, 2.00, 1.65, 1.6])  # height, outside radius


def cave_giant_root(p, variant):
    """14 m high, 3 m radius at the foot, 1.6 m at the top: seven great strands wound round a glowing heart.
    Veins are amber low, teal in the middle and violet high, one third for each knot. The crown bud is its own model."""
    outside = lambda h: np.interp(h, *GR)
    strands = []
    for s in range(7):
        pts = []
        for i in range(24):
            h = -0.4 + i / 23 * 14.2
            a = s / 7 * 2 * np.pi + 1.75 * smooth(0, 14, h) * np.pi + 0.16 * np.sin(h * 0.9 + s * 1.9)
            r = 0.66 - 0.022 * h + 0.09 * np.sin(h * 1.1 + s * 2.3)
            c = outside(max(h, 0)) - r + 0.02
            pts.append((np.cos(a) * c, np.sin(a) * c, h, r))
        strands.append(pts)
    toes = []
    for s in range(7):
        a = s / 7 * 2 * np.pi - 0.05
        toes.append(spline([(np.cos(a) * 2.2, np.sin(a) * 2.2, 0.95, 0.60), (np.cos(a - 0.12) * 3.15, np.sin(a - 0.12) * 3.15, 0.28, 0.46), (np.cos(a - 0.3) * 4.0, np.sin(a - 0.3) * 4.0, -0.08, 0.24)], 3))
    wraps = []  # thinner roots winding the other way: ladders for the hands
    for s in range(3):
        pts = []
        for i in range(34):
            h = 0.5 + i / 33 * 12.6
            a = s / 3 * 2 * np.pi - 2.5 * h / 14 * np.pi
            pts.append((np.cos(a) * (outside(h) + 0.06), np.sin(a) * (outside(h) + 0.06), h, 0.20 - 0.004 * h))
        wraps.append(pts)
    each = lambda P: np.array([tube(P, s, 0.02) for s in strands])
    toe = lambda P: np.min([tube(P, t, 0.03) for t in toes], 0)
    wrap = lambda P: np.min([tube(P, w, 0.02) for w in wraps], 0)

    def heart(P):  # the swollen heart seen between the strands, and a core so nothing is hollow
        core = ring(P) - np.interp(P[:, 2], [0, 4, 6.5, 9, 14], [1.9, 1.95, 2.22, 1.75, 1.0])
        return smax(core * 0.9, np.abs(P[:, 2] - 6.75) - 6.9, 0.1)
    # little steps at the three knots so a bed sits well: (place, half sizes)
    steps = [((0, -3.05, 1.80), (0.95, 0.75, 0.24)), ((-2.15, 1.25, 6.30), (0.85, 0.80, 0.24)), ((1.75, 1.05, 10.80), (0.85, 0.75, 0.24))]
    step = lambda P: np.min([rock(P, c, s, 80 + i, 13, 0.05, rot("z", np.degrees(np.arctan2(c[1], c[0])) - 90), 0.75) for i, (c, s) in enumerate(steps)], 0)
    cup = lambda P: smax(torus(P, (0, 0, 13.78), 1.30, 0.36), P[:, 2] - 14.05, 0.06)  # rim that cradles the crown
    top = lambda P: smax(ring(P) - 1.25, np.abs(P[:, 2] - 13.3) - 0.62, 0.08)

    def f(P):
        e = np.sort(each(P), 0)
        d = smin(e[0], e[1], 0.10)
        d = smin(smin(d, toe(P), 0.20), heart(P), 0.10)
        d = smin(smin(d, wrap(P), 0.06), step(P), 0.10)
        d = smin(smin(d, cup(P), 0.12), top(P), 0.05)
        return smax(d, -(P[:, 2] + 0.35), 0.05)
    others = lambda P: np.minimum(np.minimum(each(P).min(0), toe(P)), np.minimum(np.minimum(wrap(P), step(P)), np.minimum(cup(P), top(P))))
    is_heart = lambda P: others(P) - heart(P)
    is_wrap = lambda P: np.minimum(np.minimum(each(P).min(0), heart(P)), np.minimum(toe(P), step(P))) - wrap(P)
    is_step = lambda P: np.minimum(np.minimum(each(P).min(0), heart(P)), wrap(P)) - step(P)
    is_cup = lambda P: np.minimum(np.minimum(each(P).min(0), wrap(P)), top(P)) - cup(P)
    is_top = lambda P: np.minimum(1.36 - ring(P), P[:, 2] - 13.70)
    dark = lambda P: np.where(np.isin(each(P).argmin(0), (1, 4)), 1.0, -1.0) * np.where(toe(P) < each(P).min(0), -1, 1)
    light = lambda P: np.where(np.isin(each(P).argmin(0), (2, 5)), 1.0, -1.0) * np.where(toe(P) < each(P).min(0), -1, 1)
    # veins run along the outer side of three strands
    def vein(P):
        d = None
        for s in (0, 3, 5):
            q = [(x * (1 + r * 0.98 / np.hypot(x, y)), y * (1 + r * 0.98 / np.hypot(x, y)), z, 0.115 + 0.035 * np.sin(z * 2.1)) for x, y, z, r in strands[s]]
            e = tube(P, q)
            d = e if d is None else np.minimum(d, e)
        return np.minimum(np.minimum(-d, -is_wrap(P)), 13.2 - P[:, 2])
    zone = lambda lo, hi, g: (lambda P: np.minimum(g(P), np.minimum(P[:, 2] - lo, hi - P[:, 2])))
    AMBER, TEAL, VIOLET = "#ffb52e", "#2ef0cf", "#a98bff"
    m = Model("cave_giant_root")
    m.add_solid(f, (-4.7, -4.7, -0.8), (4.7, 4.7, 14.6), 0.11, 13000, p["wood"],
                [(dark, p["wood_dark"]), (light, "#d8743f"), (is_wrap, p["wood_light"]), (is_step, p["light"]), (is_cup, p["wood_light"]), (is_top, p["top"]),
                 (is_heart, p["glow"], 0.9), (zone(-1, 4.3, is_heart), AMBER, 0.9), (zone(9.2, 20, is_heart), VIOLET, 0.9), (zone(4.3, 9.2, is_heart), TEAL, 0.9),
                 (zone(0.4, 4.3, vein), AMBER, 0.9), (zone(4.3, 9.2, vein), TEAL, 0.9), (zone(9.2, 13.2, vein), VIOLET, 0.9)], eps=0.06)
    export(m, collision=True, variant=variant)


def cave_crown_bud(p, variant):
    """The closed bud that sits on the giant root (place it 14 m up). Separate so it can open and lift off."""
    def body(P):
        z = P[:, 2]
        k = np.interp(z, [-0.2, 0.0, 0.5, 1.1, 1.7, 2.2, 2.5], [0.75, 1.0, 1.32, 1.25, 0.85, 0.36, 0.05])
        fold = 0.10 * np.abs(np.sin(3 * around(P) + z * 1.1)) ** 0.7
        return smax((ring(P) - k + 0.10 - fold) * 0.75, np.maximum(z - 2.42, -0.15 - z), 0.06)
    seam = lambda P: 0.16 - np.abs(np.sin(3 * around(P) + P[:, 2] * 1.1))
    leaf = lambda P: 0.62 + 0.30 * zigzag(6 * around(P) + 1) - P[:, 2]
    m = Model("cave_crown_bud")
    m.add_solid(body, (-1.6, -1.6, -0.5), (1.6, 1.6, 2.7), 0.07, 1300, "#f22d8a", [(lambda P: P[:, 2] - 1.55 - 0.12 * zigzag(6 * around(P)), "#ff8a3c"), (seam, "#fff0a0", 0.9), (leaf, p["wood_light"])], eps=0.04)
    export(m, collision=True, variant=variant)


def cave_sprouts(p, variant):
    """Five little glowing mushrooms to scatter on ledges and floors. No collision."""
    m = Model("cave_sprouts")
    a = np.arange(6) / 6 * 2 * np.pi
    for x, y, h, r in ((0, 0, 0.26, 0.085), (0.10, 0.05, 0.16, 0.062), (-0.09, 0.06, 0.19, 0.066), (0.02, -0.10, 0.12, 0.052)):
        lean = np.array([x, y, 0]) * 0.5
        circle = lambda k, z, on=1.0: np.stack([np.cos(a) * k + x + lean[0] * on, np.sin(a) * k + y + lean[1] * on, np.full(6, z)], 1)
        V = np.vstack([circle(r * 0.30, -0.03, 0)[::2], circle(r * 0.24, h - r * 0.4)[::2]])
        F = np.array([(0, 1, 4), (0, 4, 3), (1, 2, 5), (1, 5, 4), (2, 0, 3), (2, 3, 5), (0, 2, 1), (3, 4, 5)])
        m.add(V, outward(V, F), rgb(p["wood_light"]), collide=0)
        V = np.vstack([circle(r, h - r * 0.35), circle(r * 0.72, h + r * 0.35), [[x + lean[0], y + lean[1], h - r * 0.15]], [[x + lean[0], y + lean[1], h + r * 0.62]]])
        m.add(V, outward(V, grid_faces(2, 6)), rgb(p["glow"]), glow=0.85, collide=0)
    export(m, variant=variant)


ALL = ("amber", "teal", "night")
USED = {cave_shaft: ALL + ("root",), cave_floor: ("root",), cave_collar: ("teal", "night", "root"), cave_petal: ALL + ("root", "farm"), cave_ledge_a: ALL, cave_ledge_b: ALL,
        cave_arch: ("teal",), cave_pillar: ("teal", "root"), cave_stalactite: ALL, cave_root: ALL, cave_crystal: ALL + ("root",), cave_giant_root: ("root",), cave_crown_bud: ("root",), cave_sprouts: ALL + ("root",)}


def maker(piece, used):
    def make(palette=None):
        # the plain file name always exists: it is the first palette the piece is used in
        for name in [palette] if palette else used:
            piece(PALETTES[name], "" if name == used[0] else name)
    return make


if __name__ == "__main__":
    run({f.__name__: maker(f, used) for f, used in USED.items()})
