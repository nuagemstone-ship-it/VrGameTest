"""The harvest knife.

Run: python3 art/tools.py
Held at its origin and points along +Y in Blender (-Z in Godot).
"""
from common import *

STEEL, STEEL_DARK, EDGE = rgb("#7fb4c4"), rgb("#3f6f8c"), rgb("#e8fbff")
BRASS, WOOD, WOOD_DARK = rgb("#f2a93b"), rgb("#b5602c"), rgb("#7a3a24")
WRAP, WRAP_DARK = rgb("#1fa39a"), rgb("#0f6f78")


def knife():
    m = Model("knife")
    # Blade: spine curve and edge curve, a sickle-like belly that hooks forward.
    spine = spline([(0.060, 0.016), (0.095, 0.024), (0.130, 0.027), (0.165, 0.020), (0.198, 0.001), (0.222, -0.030)], 4)
    edge = spline([(0.060, -0.013), (0.085, -0.030), (0.118, -0.036), (0.152, -0.034), (0.186, -0.036), (0.220, -0.038)], 4)
    rings, tone = [], []
    n = len(spine)
    # across the blade, from spine (0) to edge (1): (position, half thickness)
    lanes = [(0.0, 0.0022), (0.05, 0.0037), (0.20, 0.0039), (0.215, 0.0039), (0.62, 0.0034), (0.635, 0.0032), (0.95, 0.0010)]
    for i in range(n):
        s, e = spine[i], edge[i]
        w = 1 - 0.45 * smooth(0.6, 1.0, i / (n - 1))
        at = lambda t, x: (x * w, s[0] + (e[0] - s[0]) * t, s[1] + (e[1] - s[1]) * t)
        ring = [at(t, x) for t, x in lanes] + [at(1.0, 0)] + [at(t, -x) for t, x in reversed(lanes)]
        rings.append(ring)
        col = [STEEL_DARK, STEEL_DARK, STEEL_DARK, STEEL, STEEL, EDGE, EDGE, EDGE]
        tone += col + col[:-1][::-1]
    V, F = loop_solid(rings)
    C = np.array(tone + [STEEL_DARK, EDGE])
    m.add(V, F, C)
    # Brass collar, wooden core, wrapped cord, brass-capped pommel with a flare to stop the hand
    oval = 0.78
    def turned(profile, color, sides=16):
        rings = []
        for y, r, z in profile:
            a = np.arange(sides) / sides * 2 * np.pi
            rings.append(np.stack([np.cos(a) * r * oval, np.full(sides, y), z + np.sin(a) * r], 1))
        V, F = loop_solid(rings)
        m.add(V, F, color)
    turned([(0.050, 0.013, 0.001), (0.0515, 0.0195, 0.001), (0.055, 0.0215, 0.001), (0.063, 0.0215, 0.001), (0.0665, 0.0195, 0.001), (0.068, 0.013, 0.001)], BRASS)
    turned([(-0.066, 0.010, -0.002), (-0.064, 0.0150, -0.002), (0.052, 0.0150, 0.001), (0.056, 0.0140, 0.001)], WOOD_DARK)
    turned([(-0.090, 0.008, -0.006), (-0.0885, 0.0165, -0.006), (-0.082, 0.0215, -0.005), (-0.072, 0.0200, -0.004), (-0.062, 0.0150, -0.003), (-0.060, 0.010, -0.003)], WOOD)
    # cord: fat turns, each leaning a little
    turns = 9
    for k in range(turns):
        y = -0.053 + k * 0.0117
        r = 0.0178 + 0.0022 * np.sin((k + 0.5) / turns * np.pi)
        rings = []
        for u in np.arange(14) / 14 * 2 * np.pi:
            c, s = np.cos(u), np.sin(u)
            ctr = np.array([c * r * 0.80, y + 0.0032 * c, s * r - 0.001])
            out = np.array([c, 0, s])
            rings.append([ctr + out * 0.0042 * np.cos(q) + np.array([0, 1, 0]) * 0.0062 * np.sin(q) for q in np.arange(6) / 6 * 2 * np.pi])
        rings = np.array(rings)
        V = rings.reshape(-1, 3)
        F = np.array([t for i in range(14) for j in range(6) for t in (
            (i * 6 + j, i * 6 + (j + 1) % 6, ((i + 1) % 14) * 6 + (j + 1) % 6), (i * 6 + j, ((i + 1) % 14) * 6 + (j + 1) % 6, ((i + 1) % 14) * 6 + j))])
        m.add(V, outward(V, F), WRAP if k % 3 else WRAP_DARK)
    export(m)


if __name__ == "__main__":
    run({"knife": knife})
