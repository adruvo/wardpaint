"""The wolf's fur: blade shaped clumps lying along the body, combed back and down, that give
the outline its ragged winter coat. Each clump takes the normal of the skin it grows from
(so the coat lights as one mass) and a colour from the zone ramp; clumps on the back and
shoulders have frosted tips. Back clumps are partly bound to the hackle bones, which the
wind-up raises."""

import math

from mathutils import Vector

from . import geometry as g
from .wolf_model import FUR

BACK = Vector((0.0, -1.0, 0.0))
DOWN = Vector((0.0, 0.0, -1.0))
FROST_TIP = 0.975
HACKLES = (("hackles_1", -0.42, 0.0), ("hackles_2", 0.0, 0.38))


def zone(normal, co):
    """v of the fur ramp: 0 belly, 0.42 flanks, 0.85 the back, above 0.9 frost on the
    back and shoulders."""
    v = 0.42 + 0.43 * normal.z
    if normal.z > 0.8 and -0.45 < co.y < 0.42:
        v += (normal.z - 0.8) * 0.5
    return max(0.02, min(0.96, v))


def frosted(normal, co):
    return normal.z > 0.55 and -0.45 < co.y < 0.42


def hackled(point, weights):
    """Tip weights of a back clump over a hackle bone (partly bound to it), or None."""
    for bone, low, high in HACKLES:
        if low < point.y < high:
            share = 0.6 * math.sin(math.pi * (point.y - low) / (high - low))
            tip = {name: w * (1.0 - share) for name, w in weights.items()}
            tip[bone] = share
            return tip
    return None


class Fur:
    density = 1.0  # scales the clump count of every scatter

    def __init__(self, mesh, rng):
        self.mesh = mesh
        self.rng = rng

    def clump(self, point, normal, comb, length, width, weights, tip_weights=None):
        rng = self.rng
        direction = (comb + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * 0.18).normalized()
        flat = normal.cross(direction)
        u = rng.random()
        v = zone(normal, point)
        tip_v = FROST_TIP if frosted(normal, point) and rng.random() < 0.75 else min(0.96, v + 0.05)
        g.spike(self.mesh, point - normal * 0.008, direction, length, width, FUR, (u, v), (u + length * 3.0, tip_v),
                flat=flat, sides=4, thickness=0.3, weights=weights, normal=normal, tip_weights=tip_weights)

    def scatter(self, surface, count, rings, angles, comb, length, width, segments, tips=None):
        """`comb(point, normal)` gives the direction, `tips(point, weights)` the tip weights."""
        rng = self.rng
        for _ in range(round(count * self.density)):
            point, normal, _ = surface.at(rng.uniform(*rings), rng.uniform(*angles))
            weights = g.weights_at(point, segments, 3.0)
            tip = tips(point, weights) if tips else None
            self.clump(point, normal, comb(point, normal), rng.uniform(*length), rng.uniform(*width), weights, tip)

    def body(self, surface, segments):
        def ridge_length(point):
            return 1.3 if -0.05 < point.y < 0.38 else 1.0

        rng = self.rng
        for _ in range(170):
            point, normal, _ = surface.at(rng.uniform(0.5, 10.5), rng.uniform(0.19, 0.31))
            weights = g.weights_at(point, segments, 3.0)
            scale = ridge_length(point)
            self.clump(point, normal, BACK + normal * 0.42, rng.uniform(0.07, 0.12) * scale,
                       rng.uniform(0.03, 0.045), weights, hackled(point, weights))
        self.scatter(surface, 170, (7.6, 10.8), (0.0, 1.0), lambda p, n: BACK * 0.7 + n * 0.8 + DOWN * 0.35,
                     (0.12, 0.22), (0.035, 0.055), segments)
        self.scatter(surface, 230, (0.5, 9.0), (0.0, 1.0), lambda p, n: BACK + DOWN * 0.4 + n * 0.3,
                     (0.05, 0.09), (0.03, 0.045), segments)
        self.scatter(surface, 80, (2.5, 8.5), (0.68, 0.82), lambda p, n: DOWN + BACK * 0.6,
                     (0.07, 0.13), (0.03, 0.045), segments)
        self.scatter(surface, 60, (0.3, 3.2), (-0.15, 0.15), lambda p, n: BACK + DOWN * 0.8 + n * 0.3,
                     (0.08, 0.13), (0.035, 0.05), segments)
        self.scatter(surface, 60, (0.3, 3.2), (0.35, 0.65), lambda p, n: BACK + DOWN * 0.8 + n * 0.3,
                     (0.08, 0.13), (0.035, 0.05), segments)

    def head(self, surface, segments):
        self.scatter(surface, 50, (0.0, 2.0), (-0.2, 0.18), lambda p, n: BACK * 0.8 + n * 0.9 + DOWN * 0.2,
                     (0.07, 0.14), (0.03, 0.045), segments)
        self.scatter(surface, 50, (0.0, 2.0), (0.32, 0.7), lambda p, n: BACK * 0.8 + n * 0.9 + DOWN * 0.2,
                     (0.07, 0.14), (0.03, 0.045), segments)
        self.scatter(surface, 24, (0.5, 3.0), (0.2, 0.3), lambda p, n: BACK + n * 0.4,
                     (0.04, 0.07), (0.025, 0.035), segments)

    def leg(self, surface, segments, kind):
        if kind == "front":
            self.scatter(surface, 60, (0.0, 3.0), (0.0, 1.0), lambda p, n: DOWN + BACK * 0.5 + n * 0.3,
                         (0.06, 0.11), (0.025, 0.04), segments)
            self.scatter(surface, 20, (2.5, 4.2), (0.6, 0.9), lambda p, n: BACK + DOWN * 0.6,
                         (0.04, 0.07), (0.02, 0.03), segments)
        else:
            self.scatter(surface, 60, (0.0, 2.6), (0.55, 0.95), lambda p, n: DOWN + BACK * 0.7 + n * 0.3,
                         (0.08, 0.14), (0.03, 0.045), segments)
            self.scatter(surface, 20, (0.0, 2.0), (0.05, 0.45), lambda p, n: DOWN + BACK * 0.4 + n * 0.3,
                         (0.05, 0.09), (0.03, 0.04), segments)

    def tail(self, surface, segments):
        def along(point, normal):
            return (surface.points[-1][0] - surface.points[0][0]).normalized() + normal * 0.6

        self.scatter(surface, 140, (0.3, 4.9), (0.0, 1.0), along, (0.07, 0.15), (0.03, 0.045), segments)
