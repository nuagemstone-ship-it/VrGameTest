"""Sliceable plants. Each is ONE closed mesh, standing on its origin (the vine hangs from it).

Run: python3 art/plants.py [name ...]
Stems are thick so a stump is always left. INSIDE holds the colours meant for cut faces: flesh, and a rind or ring.
"""
from common import *

INSIDE = {
    "mushroom_cap": ("#fff0cf", "#ff8f7a"), "mushroom_tower": ("#e9fff2", "#7fe3c8"), "mushroom_puff": ("#ffe066", "#b98cff"),
    "crop_glowbulb": ("#fff7a8", "#9be86a"), "crop_spiral": ("#ffb3d1", "#ff5fa2"), "crop_melon": ("#ff4f86", "#d8ffb0"),
    "crop_crystalroot": ("#ffb8f6", "#c43ad6"), "crop_vine": ("#d6f58a", "#ff9a3c"),
}


def around(P):
    return np.arctan2(P[:, 1], P[:, 0])


def ring(P):
    return np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2)


def plant(name, f, lo, hi, step, tris, base, *areas):
    m = Model(name)
    m.add_solid(f, lo, hi, step, tris, base, areas)
    export(m, sliceable=True)


def ground(d, P):
    """Flat foot just under the ground line."""
    return smax(d, -(P[:, 2] + 0.03), 0.015)


def mushroom_cap():
    tilt = rot("x", 9) @ rot("y", -7)
    stem = lambda P: tube(P, [(0, 0, -0.06, 0.112), (0.004, 0, 0.05, 0.100), (0.012, 0.004, 0.17, 0.072), (0.004, 0.012, 0.34, 0.070)], 0.02)
    skirt = lambda P: smax(sphere(P, (0.008, 0.006, 0.155), 0.125), -sphere(P, (0.008, 0.006, 0.085), 0.135), 0.02)

    def local(P):
        return (P - vec(0, 0, 0.32)) @ tilt

    # torn flakes: (direction round, height angle, size)
    flakes = [(0.3, 78, 0.085), (1.5, 48, 0.062), (2.9, 52, 0.075), (4.3, 46, 0.066), (5.5, 50, 0.052), (0.55, 26, 0.050),
              (2.1, 20, 0.044), (3.5, 19, 0.052), (4.95, 20, 0.046), (0.0, 44, 0.036)]
    spots = [(0.29 * np.cos(np.radians(e)) * np.cos(a), 0.29 * np.cos(np.radians(e)) * np.sin(a), 0.235 * np.sin(np.radians(e)), s) for a, e, s in flakes]

    def flake(P):
        q = local(P)
        d = np.max([s - length(q - vec(x, y, z)) for x, y, z, s in spots], 0)
        return d + 0.012 * noise(q, 0.045, 4)

    def cap(P):
        q = local(P)
        d = ellipsoid(q, (0, 0, 0), (0.30, 0.30, 0.245))
        d = smax(d, -ellipsoid(q, (0, 0, -0.13), (0.275, 0.275, 0.145)), 0.045)
        return smax(d, -(q[:, 2] + 0.055), 0.03)

    def under(P):  # gills
        q = local(P)
        return np.minimum(0.262 - ring(q), -0.010 - q[:, 2] - 0.10 * smooth(0.0, 0.09, 0.1 - ring(q)))

    gill = lambda P: np.minimum(under(P), np.cos(12 * around(local(P))) * ring(local(P)) / 12)
    is_stem = lambda P: np.minimum(cap(P), skirt(P)) - stem(P)
    is_skirt = lambda P: np.minimum(cap(P), stem(P)) - skirt(P)
    f = lambda P: ground(smin(smin(stem(P), skirt(P), 0.012), cap(P) - 0.011 * smooth(0, 0.012, flake(P)), 0.02), P)
    plant("mushroom_cap", f, (-0.36, -0.36, -0.05), (0.36, 0.36, 0.62), 0.012, 1050, "#f22d8a",
          (lambda P: 0.018 - np.abs(local(P)[:, 2] + 0.035) - 0.012 * np.cos(9 * around(P)), "#ff9b3d"),
          (flake, "#ffe04a"), (under, "#0fae9f"), (gill, "#5ff5cf", 0.8), (is_stem, "#ecc9b2"),
          (lambda P: np.minimum(is_stem(P), 0.055 + 0.018 * np.cos(5 * around(P)) - P[:, 2]), "#9a5fd0"), (is_skirt, "#fff0d8"))


def mushroom_tower():
    path = spline([(0, 0, -0.06, 0.105), (0.01, 0.01, 0.12, 0.082), (0.045, 0.0, 0.40, 0.070), (-0.02, 0.03, 0.70, 0.056), (0.015, 0.0, 0.93, 0.045)], 3)
    # shelves: (round angle, height, reach, radius, thickness)
    shelves = [(0.4, 0.27, 0.10, 0.225, 0.062), (2.75, 0.43, 0.10, 0.195, 0.056), (4.95, 0.59, 0.085, 0.165, 0.050), (0.9, 0.74, 0.07, 0.135, 0.046)]
    place = []
    for a, z, reach, r, t in shelves:
        i = np.abs(path[:, 2] - z).argmin()
        place.append((path[i, 0] + np.cos(a) * reach, path[i, 1] + np.sin(a) * reach, z, a, r, t))
    top = (0.02, 0.0, 0.92)

    def to_shelf(P, x, y, z, a):
        return (P - vec(x, y, z)) @ rot("z", np.degrees(a)) @ rot("y", -9)

    def shelf(P, x, y, z, a, r, t):
        q = to_shelf(P, x, y, z, a)
        d = ellipsoid(q, (0, 0, 0), (r, r * 1.05, t * 1.5))
        return smax(d, -(q[:, 2] + t * 0.35 - 0.075 * (r - ring(q))), 0.022)

    def crown(P):
        q = P - vec(*top)
        return smax(ellipsoid(q, (0, 0, 0), (0.125, 0.12, 0.135)), -(q[:, 2] + 0.02), 0.03)

    stem = lambda P: tube(P, path, 0.02)
    caps = lambda P: np.minimum(np.min([shelf(P, *s) for s in place], 0), crown(P))
    f = lambda P: ground(smin(stem(P), caps(P), 0.03), P)
    is_cap = lambda P: stem(P) - caps(P)

    def band(P, at, width):
        """Ring of colour round every cap. at: 0 middle, 1 rim."""
        parts = np.array([shelf(P, *s) for s in place] + [crown(P)])
        vals = [width - np.abs(ring(to_shelf(P, x, y, z, a)) / r - at) * r for x, y, z, a, r, t in place]
        vals.append(width - np.abs(ring(P - vec(*top)) / 0.125 - at) * 0.125)
        return np.minimum(np.array(vals)[parts.argmin(0), np.arange(len(P))], is_cap(P))

    def under(P):
        parts = np.array([shelf(P, *s) for s in place] + [crown(P)])
        vals = [np.minimum(-to_shelf(P, x, y, z, a)[:, 2] - t * 0.16, r * 0.93 - ring(to_shelf(P, x, y, z, a))) for x, y, z, a, r, t in place]
        vals.append(np.minimum(-(P[:, 2] - top[2]) - 0.004, 0.115 - ring(P - vec(*top))))
        return np.minimum(np.array(vals)[parts.argmin(0), np.arange(len(P))], is_cap(P))

    plant("mushroom_tower", f, (-0.40, -0.40, -0.05), (0.40, 0.40, 1.10), 0.012, 1150, "#c9a6ec",
          (lambda P: 0.10 + 0.03 * np.cos(4 * around(P) + 1) - P[:, 2], "#7c4bc4"), (is_cap, "#12a7a0"),
          (lambda P: band(P, 0.55, 0.018), "#0a7488"), (lambda P: band(P, 1.0, 0.026), "#c8f04f"),
          (under, "#ffd84d", 0.7))


def mushroom_puff():
    c = np.array([0, 0, 0.275])
    dirs = [d for d in directions(34, 5, 0.06) if -0.45 < d[2] < 0.84]
    knobs = [(c + d * 0.225 * np.array([1, 1, 0.92]), 0.040 + 0.012 * (i % 3) / 2) for i, d in enumerate(dirs)]
    body = lambda P: ellipsoid(P, c, (0.235, 0.235, 0.215))
    stub = lambda P: tube(P, [(0, 0, -0.06, 0.12), (0, 0, 0.03, 0.095), (0, 0, 0.12, 0.10)], 0.02)
    warts = lambda P: np.min([sphere(P, k, r) for k, r in knobs], 0)
    mouth = lambda P: sphere(P, (0.01, 0, 0.50), 0.068)
    lip = lambda P: torus(P, (0.01, 0, 0.482), 0.066, 0.024)
    f = lambda P: ground(smax(smin(smin(smin(body(P), stub(P), 0.05), warts(P), 0.022), lip(P), 0.02), -mouth(P), 0.012), P)
    tip = lambda P: np.max([r * 0.86 - length(P - k - (k - c) / 0.225 * 0.016) for k, r in knobs], 0)
    hole = lambda P: 0.071 - length(P - vec(0.01, 0, 0.50)) - 0.2 * np.maximum(P[:, 2] - 0.488, 0)
    plant("mushroom_puff", f, (-0.31, -0.31, -0.05), (0.31, 0.31, 0.57), 0.011, 1150, "#7a3fe0",
          (lambda P: 0.095 + 0.02 * np.cos(6 * around(P)) - P[:, 2], "#f3c9a5"), (tip, "#ffc533"),
          (lambda P: 0.010 - lip(P), "#ff6fae"), (hole, "#6ffbe6", 0.9))


def crop_glowbulb():
    stalk = lambda P: tube(P, spline([(0, 0, -0.06, 0.088), (0.0, 0, 0.10, 0.070), (0.03, 0.01, 0.27, 0.058), (0.012, 0, 0.45, 0.062)], 3), 0.02)
    leaves = []
    for i in range(5):
        a = i * 2 * np.pi / 5 + 0.3
        d = np.array([np.cos(a), np.sin(a), 0])
        s = 1.0 + 0.15 * (i % 2)
        leaves.append([(d[0] * k * s, d[1] * k * s, z, r) for k, z, r in ((0.05, 0.02, 0.045), (0.13, 0.075, 0.047), (0.20, 0.16, 0.030), (0.215, 0.215, 0.016))])
    leaf = lambda P: np.min([tube(P, l, 0.01) for l in leaves], 0)
    c = vec(0.012, 0, 0)

    def bulb(P):
        q = P - c
        d = smin(ellipsoid(q, (0, 0, 0.58), (0.185, 0.185, 0.175)), capsule(q, (0, 0, 0.66), (0.035, 0.0, 0.89), 0.105, 0.018), 0.10)
        return d + 0.012 * (1 - np.abs(np.cos(3.5 * around(q)))) * smooth(0.02, 0.10, ring(q))

    def cup(P):  # sepals holding the bulb
        q = P - c
        edge = 0.545 + 0.060 * np.cos(7 * around(q))
        return smax(ellipsoid(q, (0, 0, 0.575), (0.200, 0.200, 0.192)), q[:, 2] - edge, 0.014)

    is_cup = lambda P: np.minimum(bulb(P), stalk(P)) - cup(P)
    is_bulb = lambda P: np.minimum(np.minimum(cup(P), stalk(P)), leaf(P)) - bulb(P)
    is_leaf = lambda P: np.minimum(np.minimum(stalk(P), cup(P)), bulb(P)) - leaf(P)
    f = lambda P: ground(smin(smin(smin(stalk(P), leaf(P), 0.03), cup(P), 0.03), bulb(P), 0.008), P)
    tip = lambda P: np.minimum(is_bulb(P), P[:, 2] - 0.775 - 0.018 * np.cos(7 * around(P - c)))
    plant("crop_glowbulb", f, (-0.33, -0.33, -0.05), (0.33, 0.33, 0.95), 0.012, 1250, "#148a6c",
          (is_leaf, "#26b878"), (lambda P: np.minimum(is_leaf(P), P[:, 2] - 0.155), "#d6f25a"),
          (is_cup, "#0f7f7a"), (is_bulb, "#ffd83a", 0.6), (tip, "#ff6a3d", 0.6))


def crop_spiral():
    pts, ridge = [], []
    turns = 1.95
    for i in range(46):
        t = i / 45
        a = np.radians(-100) + t * turns * 2 * np.pi
        R = 0.255 * (1 - t) ** 0.92 + 0.018
        r = 0.083 * (1 - 0.58 * t)
        c = np.array([0.02 + R * np.cos(a), 0.05 * (t - 0.2), 0.42 + R * np.sin(a)])
        pts.append((*c, r))
        if i % 4 == 2 and t < 0.56:
            out = np.array([np.cos(a), 0, np.sin(a)])
            ridge.append((c + out * r * 0.86, 0.050 * (1 - 0.35 * t), out))
    pts = [(-0.02, 0, -0.06, 0.112), (-0.03, -0.005, 0.03, 0.100)] + pts
    coil = lambda P: tube(P, pts, 0.004)
    scales = lambda P: np.min([capsule(P, c, c + o * 0.028, r, r * 0.45) for c, r, o in ridge], 0)
    f = lambda P: ground(smin(coil(P), scales(P), 0.016), P)
    is_scale = lambda P: coil(P) - scales(P) - 0.004

    def stripe(P):  # pale stripe on both flat sides, following the coil
        d = None
        for a, b in zip(pts[2:], pts[3:]):
            for s in (-1, 1):
                e = capsule(P, (a[0], a[1] + s * a[3], a[2]), (b[0], b[1] + s * b[3], b[2]), a[3] * 0.34, b[3] * 0.34)
                d = e if d is None else np.minimum(d, e)
        return -d
    eye = lambda P: 0.075 - np.sqrt((P[:, 0] - 0.024) ** 2 + (P[:, 2] - 0.425) ** 2)
    plant("crop_spiral", f, (-0.42, -0.20, -0.05), (0.42, 0.20, 0.84), 0.011, 1300, "#0c7fa0",
          (stripe, "#2fd6c0"), (is_scale, "#ff4f96"), (lambda P: 0.05 + 0.012 * np.cos(7 * around(P)) - P[:, 2], "#7b3fc0"),
          (eye, "#fff06a", 0.7))


def crop_melon():
    c = vec(0, 0, 0.335)
    n = 9

    def body(P):
        q = P - c
        a = around(q) + 0.10 * np.sin(q[:, 2] * 9)
        d = ellipsoid(q, (0, 0, 0), (0.305, 0.295, 0.250))
        lobes = 0.020 * (1 - np.abs(np.cos(n / 2 * a)) ** 0.8) * smooth(0.0, 0.16, ring(q))
        return d + lobes + 0.045 * np.exp(-((ring(q) / 0.085) ** 2)) * (q[:, 2] > 0)

    stub = lambda P: tube(P, [(0, 0, -0.06, 0.115), (0, 0, 0.05, 0.092), (0, 0, 0.16, 0.10)], 0.02)
    stem = lambda P: tube(P, spline([(0, 0, 0.50, 0.050), (0.01, 0, 0.585, 0.036), (0.06, 0.012, 0.655, 0.033), (0.125, 0.02, 0.64, 0.036)], 3), 0.01)
    leaf = lambda P: np.min([ellipsoid((P - vec(0, 0, 0.585)) @ rot("z", a) @ rot("y", 14), (0.125, 0, 0), (0.135, 0.080, 0.032)) for a in (75, 185, 300)], 0)
    is_body = lambda P: np.minimum(np.minimum(stub(P), stem(P)), leaf(P)) - body(P)
    f = lambda P: ground(smin(smin(smin(body(P), stub(P), 0.05), leaf(P), 0.008), stem(P), 0.018), P)

    def stripe(P):
        q = P - c
        a = around(q) + 0.10 * np.sin(q[:, 2] * 9)
        zig = np.sin(q[:, 2] * 45)
        return np.minimum(is_body(P), (np.abs(np.cos(n / 2 * a)) - 0.70 + 0.09 * np.sign(zig) * np.abs(zig) ** 0.7) * 0.06)
    is_leaf = lambda P: np.minimum(np.minimum(stub(P), stem(P)), body(P)) - leaf(P)
    is_stem = lambda P: np.minimum(np.minimum(leaf(P), body(P)), stub(P)) - stem(P)
    plant("crop_melon", f, (-0.36, -0.36, -0.05), (0.36, 0.36, 0.74), 0.013, 1050, "#c98a3a",
          (is_body, "#0b5f78"), (stripe, "#3fe0a8"),
          (lambda P: np.minimum(is_body(P), 0.165 + 0.022 * np.cos(n * around(P)) - P[:, 2]), "#ffd447"),
          (is_leaf, "#7ecb2f"), (is_stem, "#e07a2f"))


def crop_crystalroot():
    # big soft-edged facets, wide shoulders, narrowing into the ground
    rng = np.random.default_rng(3)
    planes = []
    for tilt, dist, count, turn in [(-28, 0.150, 6, 0.0), (8, 0.205, 7, 0.4), (48, 0.190, 6, 0.1)]:
        for i in range(count):
            a = turn + i * 2 * np.pi / count + rng.uniform(-0.12, 0.12)
            e = np.radians(tilt + rng.uniform(-5, 5))
            planes.append((np.cos(a) * np.cos(e), np.sin(a) * np.cos(e), np.sin(e), dist * rng.uniform(0.95, 1.05)))
    planes = np.array(planes, F32)

    def body(P):
        m = (P - vec(0, 0, 0.23)) @ planes[:, :3].T - planes[:, 3]
        top = m.max(1)
        return top + 0.006 * np.log(np.exp((m - top[:, None]) / 0.006).sum(1))

    foot = lambda P: tube(P, [(0, 0, -0.06, 0.12), (0, 0, 0.06, 0.105), (0, 0, 0.14, 0.12)], 0.02)
    # crown of blunt crystals: (lean x, lean y, length, radius)
    crown = [(0.0, 0.01, 0.35, 0.062), (0.15, 0.04, 0.26, 0.050), (-0.09, 0.13, 0.27, 0.052), (-0.10, -0.11, 0.22, 0.048), (0.07, -0.14, 0.24, 0.046)]
    axes = []
    for x, y, l, r in crown:
        up = np.array([x, y, 0.36]) / np.linalg.norm([x, y, 0.36])
        side = np.cross(up, [0.3, 1, 0])
        side /= np.linalg.norm(side)
        axes.append((up.astype(F32), side.astype(F32), np.cross(up, side).astype(F32), vec(x * 0.35, y * 0.35, 0.34), l, r))

    def spike(P, up, side, other, at, l, r):
        q = P - at
        h, u, v = q @ up, q @ side, q @ other
        a = np.arange(5) * 2 * np.pi / 5
        flat = np.max([u * np.cos(k) + v * np.sin(k) for k in a], 0)
        point = np.max([(u * np.cos(k + 0.6) + v * np.sin(k + 0.6)) * 0.75 + h * 0.62 for k in a], 0)
        return smax(flat - r * (0.85 + 0.25 * h / l), point - l * 0.62, 0.006)
    each = lambda P: np.array([spike(P, *s) for s in axes])
    spikes = lambda P: each(P).min(0)
    f = lambda P: ground(smin(smin(body(P), foot(P), 0.03), smax(spikes(P), 0.28 - P[:, 2], 0.01), 0.010), P)
    is_spike = lambda P: np.minimum(np.minimum(body(P), foot(P)) - spikes(P), P[:, 2] - 0.27)

    def tips(P):
        high = np.array([(P - s[3]) @ s[0] - s[4] * 0.60 for s in axes])
        return np.minimum(high[each(P).argmin(0), np.arange(len(P))], is_spike(P))
    wave = lambda P: 0.02 * np.sign(np.sin(6 * around(P))) * np.abs(np.sin(6 * around(P))) ** 0.6
    plant("crop_crystalroot", f, (-0.33, -0.33, -0.05), (0.33, 0.33, 0.80), 0.010, 900, "#d63bc8",
          (lambda P: 0.16 + wave(P) - P[:, 2], "#7a35d8"), (lambda P: 0.055 + wave(P) * 0.6 - P[:, 2], "#ffd9a8"),
          (is_spike, "#39d5e8", 0.5), (tips, "#e2fff4", 0.5))


def crop_vine():
    line = spline([(0, 0, 0), (0.05, 0.03, -0.45), (-0.05, 0.05, -0.95), (0.04, -0.04, -1.45), (-0.02, 0.0, -1.95), (0.03, 0.02, -2.22)], 7)
    strands = []
    for s in (0, 1):
        pts = []
        for i, p in enumerate(line):
            t = i / (len(line) - 1)
            a = t * 2 * np.pi * 2.6 + s * np.pi
            off = 0.052 * (1 - 0.45 * t)
            pts.append((p[0] + off * np.cos(a), p[1] + off * np.sin(a), p[2], 0.067 * (1 - 0.38 * t)))
        strands.append(pts)
    # curled tip: a small spiral starting straight down from the end
    e = line[-1]
    curl = []
    for k in range(16):
        a, R = np.pi + k * 0.42, 0.105 * (1 - k / 22)
        curl.append((e[0] + 0.105 + R * np.cos(a), e[1], e[2] - 0.02 + R * np.sin(a), 0.052 - 0.0013 * k))
    # pods: (place on the line 0 to 1, angle, size)
    pods = []
    for t, a, s in ((0.24, 0.6, 1.0), (0.43, 3.4, 1.12), (0.62, 1.6, 0.95), (0.80, 4.9, 1.05)):
        p = line[int(t * (len(line) - 1))]
        d = np.array([np.cos(a), np.sin(a), 0])
        pods.append((p + d * 0.06, p + d * 0.175 + [0, 0, -0.06], p + d * 0.195 + [0, 0, -0.22], s))
    knob = [(line[int(t * (len(line) - 1))] + np.array([np.cos(a), np.sin(a), 0]) * 0.085, a) for t, a in ((0.14, 3.6), (0.34, 5.6), (0.53, 5.2), (0.71, 2.4))]
    one = lambda P: tube(P, strands[0], 0.01)
    two = lambda P: tube(P, strands[1], 0.01)
    tail = lambda P: tube(P, curl, 0.01)
    pod = lambda P: np.min([smin(sphere(P, b, 0.105 * s), capsule(P, b, c, 0.085 * s, 0.022), 0.03) for _, b, c, s in pods], 0)
    neck = lambda P: np.min([capsule(P, a, b, 0.045) for a, b, _, _ in pods], 0)
    leaf = lambda P: np.min([capsule(P, k, k + np.array([np.cos(a) * 0.085, np.sin(a) * 0.11, 0.085]), 0.050, 0.014) for k, a in knob], 0)
    vine = lambda P: np.minimum(np.minimum(one(P), two(P)), np.minimum(tail(P), neck(P)))
    f = lambda P: smax(smin(smin(smin(smin(one(P), two(P), 0.012), tail(P), 0.03), neck(P), 0.03), np.minimum(pod(P), leaf(P)), 0.014), P[:, 2], 0.012)
    is_pod = lambda P: np.minimum(vine(P), leaf(P)) - pod(P)
    is_leaf = lambda P: np.minimum(vine(P), pod(P)) - leaf(P)
    tips = lambda P: np.minimum(is_pod(P), np.max([np.minimum(b[2] - 0.075 - P[:, 2], 0.16 - length(P - vec(*c))) for _, b, c, _ in pods], 0))
    plant("crop_vine", f, (-0.36, -0.36, -2.55), (0.36, 0.36, 0.05), 0.013, 1450, "#1c9a5b",
          (lambda P: one(P) - two(P), "#0f6f6a"), (is_leaf, "#c4ee4c"), (is_pod, "#ff7a2e", 0.45), (tips, "#ffe05a", 0.45))


if __name__ == "__main__":
    run({f.__name__: f for f in (mushroom_cap, mushroom_tower, mushroom_puff, crop_glowbulb, crop_spiral, crop_melon, crop_crystalroot, crop_vine)})
