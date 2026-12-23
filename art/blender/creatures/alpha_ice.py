"""The alpha's ice: a crest of icicles frozen into the fur along the top of his neck and spine,
tallest over the shoulders so the outline rises into a pale hump, in clusters of a long
spike and a few shorter ones; icicles hanging from the sides of the crest and under the neck
ruff, sagging like ice that dripped from frozen fur; only a few small ones behind the skull,
so the ears stand clear. Each icicle is thin and tapers in a concave curve to a sharp tip; its
texture runs from a deep blue root to a near white tip (alpha_model.ice). The ice is rigid:
bound to the spine, chest and neck it rides the back as the wolf moves."""

import math

from mathutils import Vector

from . import geometry as g
from . import wolf_body
from .alpha_head import HEAD
from .alpha_model import ICE

UP = Vector((0.0, 0.0, 1.0))
DOWN = Vector((0.0, 0.0, -1.0))
BACK = Vector((0.0, -1.0, 0.0))
# Rings of an icicle: (share of the length, share of the root width). The long spike of a
# cluster gets one ring more, so it can sag in a curve.
TAPER = ((0.0, 1.0), (0.4, 0.5))
CURVED = ((0.0, 1.0), (0.35, 0.6), (0.7, 0.28))
SIDES = 5
# The crest along the ridge: (y from, y to, clusters, length of the long spike in a cluster).
CREST = ((-0.42, -0.14, 4, (0.05, 0.09)), (-0.14, 0.08, 4, (0.1, 0.16)), (0.08, 0.36, 6, (0.2, 0.3)),
         (0.36, 0.5, 3, (0.12, 0.2)), (0.5, 0.56, 1, (0.06, 0.08)))


def build(mesh, skeleton, rng):
    segments = skeleton.segments(["spine", "chest", "neck"])
    for low, high, count, lengths in CREST:
        for k in range(count):
            y = low + (high - low) * (k + rng.uniform(0.2, 0.8)) / count
            cluster(mesh, y, lengths, segments, rng)
    for _ in range(18):
        y = rng.uniform(-0.1, 0.48)
        side = rng.choice((1.0, -1.0))
        degrees = 90.0 + side * rng.uniform(-60.0, -30.0)
        hang(mesh, y, degrees, rng.uniform(0.07, 0.16), segments, rng)
    for _ in range(6):
        hang(mesh, rng.uniform(0.3, 0.46), rng.uniform(235.0, 305.0), rng.uniform(0.05, 0.1), segments, rng)


def cluster(mesh, y, lengths, segments, rng):
    """A long spike and one to three shorter ones round it, splayed back and to the sides."""
    rows = wolf_body.BODY if y < 0.5 else HEAD
    base, out = g.loft_point(rows, y, 90.0 + rng.uniform(-10.0, 10.0))
    weights = g.weights_at(base, segments, 3.0)
    longest = rng.uniform(*lengths)
    for k in range(1 + rng.randint(1, 3)):
        length = longest if k == 0 else longest * rng.uniform(0.35, 0.7)
        lean = Vector((rng.uniform(-0.6, 0.6) if k else rng.uniform(-0.2, 0.2), 0.0, 0.0))
        direction = (UP + BACK * rng.uniform(0.25, 0.9) + out * 0.2 + lean).normalized()
        offset = Vector((rng.uniform(-0.02, 0.02), rng.uniform(-0.025, 0.025), 0.0)) * (k > 0)
        # Long spikes sag back over their length like fur that froze while it was swept back.
        sag = rng.uniform(0.0, 0.3) * min(1.0, length / 0.2) * (k == 0)
        icicle(mesh, base + offset - out * 0.015, direction, length, length * rng.uniform(0.05, 0.075), sag, weights,
               CURVED if k == 0 else TAPER)


def hang(mesh, y, degrees, length, segments, rng):
    base, out = g.loft_point(wolf_body.BODY, y, degrees)
    direction = (DOWN + out * 0.25 + BACK * rng.uniform(0.0, 0.2)).normalized()
    icicle(mesh, base + out * 0.03, direction, length, length * rng.uniform(0.09, 0.13), 0.0,
           g.weights_at(base, segments, 3.0))


def icicle(mesh, root, direction, length, width, sag, weights, taper=TAPER):
    """Rings along a path that bends down by `sag` (a share of the length) towards the tip."""
    d = direction.normalized()
    across, up = g.frame(d)
    rings = []
    for share, scale in taper:
        centre = root + d * length * share + DOWN * sag * length * share * share
        ring = [mesh.vert(centre + (across * math.cos(a) + up * math.sin(a)) * width * scale, weights)
                for a in (2.0 * math.pi * (k + 0.5 * len(rings)) / SIDES for k in range(SIDES))]
        rings.append((ring, share))
    tip = mesh.vert(root + d * length + DOWN * sag * length, weights)
    for (low, v0), (high, v1) in zip(rings, rings[1:]):
        for k in range(SIDES):
            k2 = (k + 1) % SIDES
            u0, u1 = k / SIDES, (k + 1) / SIDES
            mesh.face((low[k], high[k], high[k2], low[k2]), ((u0, v0), (u0, v1), (u1, v1), (u1, v0)), ICE)
    last, v = rings[-1]
    for k in range(SIDES):
        mesh.face((last[(k + 1) % SIDES], last[k], tip), (((k + 1) / SIDES, v), (k / SIDES, v), (0.5, 1.0)), ICE)
