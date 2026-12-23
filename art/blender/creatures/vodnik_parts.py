"""The vodník's things: the battered stovepipe hat, the belt with the three lidded soul pots
(the light of the souls leaks from under each lid), the iron hook on its rope and the pond
weed that hangs from the brim, the shoulders and the coat hem."""

import math

from mathutils import Vector

from . import geometry as g
from .vodnik_model import (BAND, BELT_HEIGHT, BRIM_WEED, CLAY, CORD, FELT, HAT, HAT_BASE, HOOK_END, HOOK_TOP,
                           POT, POT_HEIGHT, POT_RADIUS, POTS, SOULS, WEED, brim_point, radial, tail_points)

Z = Vector((0.0, 0.0, 1.0))
BRIM_RINGS = (0.15, 0.24, 0.33, 0.42)
BRIM_SIDES = 28


def _weigh(mesh, start, weights):
    for index in range(start, len(mesh.co)):
        mesh.weights[index] = dict(weights)


def hat(mesh, rng):
    """A wide brim that droops more at the back and waves where it was crushed, and a tall
    crown that leans back and to one side, dented at the front, with a rotten band."""
    start = len(mesh.co)
    grid = []
    for ring, radius in enumerate(BRIM_RINGS):
        row = []
        for j in range(BRIM_SIDES):
            azimuth = 360.0 * j / BRIM_SIDES
            out = radial(azimuth)
            share = (radius - BRIM_RINGS[0]) / (BRIM_RINGS[-1] - BRIM_RINGS[0])
            droop = share ** 1.4 * (0.05 + 0.1 * max(0.0, -out.y) + 0.03 * math.sin(math.radians(azimuth) * 3.0 + 0.6))
            row.append(mesh.vert(HAT_BASE + out * radius - Z * droop))
        grid.append(row)
    for i in range(len(BRIM_RINGS) - 1):
        for j in range(BRIM_SIDES):
            k = (j + 1) % BRIM_SIDES
            u0, u1 = FELT[0] + FELT[1] * j / BRIM_SIDES, FELT[0] + FELT[1] * (j + 1) / BRIM_SIDES
            mesh.face((grid[i][j], grid[i][k], grid[i + 1][k], grid[i + 1][j]),
                      ((u0, i * 0.3), (u1, i * 0.3), (u1, i * 0.3 + 0.3), (u0, i * 0.3 + 0.3)), HAT)
    for j in range(1, BRIM_SIDES, 3):
        edge = mesh.co[grid[-1][j]].copy()
        g.spike(mesh, edge + Z * 0.004, -Z, rng.uniform(0.03, 0.08), 0.014, HAT, (0.1, 0.5), (0.1, 0.9), sides=3,
                thickness=1.0)
    centers = [HAT_BASE + Vector((0.05 * t * t, -0.07 * t * t, 0.36 * t)) for t in (-0.05, 0.25, 0.5, 0.75, 1.0)]
    sections = [(0.16, 0.16, 0.158), (0.158, 0.165, 0.14), (0.168, 0.16, 0.118), (0.178, 0.17, 0.14),
                (0.19, 0.18, 0.17)]
    g.loft(mesh, centers, sections, 20, HAT, FELT, 1.5, caps=(False, True),
           jitter=lambda i, j: 1.0 + rng.uniform(-0.06, 0.06) * (i > 0))
    band = [HAT_BASE + Vector((0.0, -0.002, 0.012)), HAT_BASE + Vector((0.002, -0.005, 0.07))]
    g.loft(mesh, band, [(0.168, 0.166, 0.164), (0.17, 0.168, 0.158)], 20, HAT, BAND, 1.0)
    _weigh(mesh, start, {"hat": 1.0})


def belt_and_pots(mesh):
    start = len(mesh.co)
    g.rope_ring(mesh, Vector((0.0, 0.05, BELT_HEIGHT)), Z, 0.57, 0.035, HAT, BAND, segments=28, sides=6,
                squash=(1.0, 0.82))
    buckle = Vector((0.0, 0.53, BELT_HEIGHT))
    g.loft(mesh, [buckle - Vector((0, 0.01, 0)), buckle + Vector((0, 0.02, 0))],
           [(0.05, 0.045, 0.045), (0.045, 0.04, 0.04)], 4, POT, CORD, caps=(False, True))
    _weigh(mesh, start, {"hips": 1.0})
    for index, centre in enumerate(POTS):
        soul_pot(mesh, index, centre)


def soul_pot(mesh, index, centre):
    """A round clay pot tied to the belt, its lid bound on with cord; between pot and lid a
    thin ring of cold light, and inside the neck a glowing surface that shows once the lid is
    shot away (the game scales the lid bone to nothing)."""
    start = len(mesh.co)
    half = POT_HEIGHT * 0.5
    rings = ((-half, 0.045), (-half + 0.03, 0.08), (-0.02, POT_RADIUS), (0.04, 0.088), (0.08, 0.06),
             (0.1, 0.066), (half - 0.012, 0.07))
    g.loft(mesh, [centre + Z * h for h, _ in rings], [(r, r, r) for _, r in rings], 12, POT, CLAY, 3.0,
           caps=(True, False))
    for h, radius in ((0.0, POT_RADIUS * 1.02), (0.08, 0.062)):
        g.rope_ring(mesh, centre + Z * h, Z, radius, 0.008, POT, CORD, segments=14, sides=4)
    toward = Vector((-centre.x, -centre.y + 0.05, 0.0)).normalized()
    hanger = [centre + toward * 0.06 + Z * 0.08, centre + toward * 0.1 + Z * (BELT_HEIGHT - centre.z)]
    g.loft(mesh, hanger, [(0.01, 0.01, 0.01)] * 2, 4, POT, CORD)
    _weigh(mesh, start, {"hips": 1.0})
    glow = len(mesh.co)
    g.rope_ring(mesh, centre + Z * (half - 0.006), Z, 0.07, 0.009, SOULS, (0.0, 1.0), segments=14, sides=4)
    g.loft(mesh, [centre + Z * (half - 0.03), centre + Z * (half - 0.02)], [(0.062, 0.062, 0.062)] * 2, 12, SOULS,
           (0.0, 1.0), caps=(False, True))
    _weigh(mesh, glow, {"hips": 1.0})
    lid = len(mesh.co)
    dome = ((half - 0.005, 0.078), (half + 0.02, 0.072), (half + 0.04, 0.05), (half + 0.05, 0.022),
            (half + 0.07, 0.018))
    g.loft(mesh, [centre + Z * h for h, _ in dome], [(r, r, r) for _, r in dome], 12, POT, CLAY, 3.0,
           caps=(True, True))
    for turn in (0.0, 90.0):
        axis = radial(turn)
        g.rope_ring(mesh, centre + Z * (half - 0.01), axis, 0.072, 0.007, POT, CORD, segments=12, sides=4,
                    squash=(1.0, 0.8), side=Z)
    _weigh(mesh, lid, {f"pot_lid_{index}": 1.0})


def hook(mesh):
    """The rope from the right hand down to an iron gaff hook, and a coil of rope round the
    wrist: the hook he swings and throws."""
    start = len(mesh.co)
    rope = [HOOK_TOP.lerp(HOOK_END, t) for t in (0.0, 0.5, 1.0)]
    g.loft(mesh, rope, [(0.011, 0.011, 0.011)] * 3, 5, POT, CORD, 4.0)
    curve = [HOOK_END, HOOK_END + Vector((0, 0.0, -0.06)), HOOK_END + Vector((0, 0.02, -0.13)),
             HOOK_END + Vector((0, 0.08, -0.15)), HOOK_END + Vector((0, 0.12, -0.11)),
             HOOK_END + Vector((0, 0.125, -0.06))]
    g.loft(mesh, curve, [(0.016, 0.016, 0.016), (0.015, 0.015, 0.015), (0.014, 0.014, 0.014),
                         (0.012, 0.012, 0.012), (0.01, 0.01, 0.01), (0.004, 0.004, 0.004)], 6, HAT, FELT, 2.0,
           caps=(True, True))
    barb = HOOK_END + Vector((0, 0.12, -0.075))
    g.spike(mesh, barb, Vector((0, -0.6, -1.0)), 0.04, 0.01, HAT, (0.2, 0.2), (0.3, 0.4), sides=3, thickness=1.0)
    _weigh(mesh, start, {"hook": 1.0})
    coil = len(mesh.co)
    for k in range(3):
        g.rope_ring(mesh, HOOK_TOP + Vector((0.0, -0.06 + 0.012 * k, 0.12 + 0.012 * k)), Vector((0.1, 1.0, 0.3)),
                    0.09 - 0.008 * k, 0.012, POT, CORD, segments=12, sides=4)
    _weigh(mesh, coil, {"hand_r": 1.0})


def weed(mesh, skeleton, rng):
    """Strands of pond weed: hanging from the brim on their own spring bones, draped over the
    shoulders and caught in the coat hem."""
    for index, (azimuth, length) in enumerate(BRIM_WEED):
        top = brim_point(azimuth)
        out = radial(azimuth)
        points = [top + Vector((0.0, 0.0, -length * k / 4)) + out * 0.02 * k for k in range(5)]
        weights = [{"hat": 1.0}, {f"weed_{index}a": 1.0}, {f"weed_{index}a": 0.5, f"weed_{index}b": 0.5},
                   {f"weed_{index}b": 1.0}, {f"weed_{index}b": 1.0}]
        side = Vector((out.y, -out.x, 0.0))
        g.ribbon(mesh, points, side, [0.08, 0.11, 0.11, 0.09, 0.06], WEED, (0.0, 1.0), (0.0, 1.0), weights, out)
    for sign in (1.0, -1.0):
        for k in range(3):
            azimuth = sign * (70.0 + 35.0 * k)
            out = radial(azimuth)
            top = Vector((0.0, 0.03, 1.43)) + out * 0.47
            points = [top + out * (0.08 * t) + Vector((0, 0, -0.16 * t * t)) for t in (0.0, 0.5, 1.0, 1.5, 2.0)]
            weights = [g.weights_at(p, skeleton.segments(["chest", "shoulder_r" if sign > 0 else "shoulder_l"]))
                       for p in points]
            side = Vector((out.y, -out.x, 0.0))
            g.ribbon(mesh, points, side, [0.09, 0.12, 0.11, 0.09, 0.06], WEED, (0.0, 1.0),
                     (0.0, rng.uniform(0.6, 1.0)), weights, out)
    for sign, suffix in ((1.0, "_r"), (-1.0, "_l")):
        for letter, azimuth in (("c", 138.0), ("d", 168.0), ("b", 100.0)):
            _, middle, hem = tail_points(azimuth, sign)
            out = radial(azimuth * sign)
            top = middle.lerp(hem, 0.75) + out * 0.03
            points = [top + Vector((0, 0, -0.07 * k)) + out * 0.01 * k for k in range(4)]
            points = [Vector((p.x, p.y, max(p.z, 0.01))) for p in points]
            side = Vector((out.y, -out.x, 0.0))
            bone = f"coat_{letter}2{suffix}"
            g.ribbon(mesh, points, side, [0.1, 0.12, 0.09, 0.06], WEED, (0.0, 1.0), (0.2, 0.7),
                     [{bone: 1.0}] * 4, out)
