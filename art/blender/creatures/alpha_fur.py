"""The alpha's winter coat: wide, soft locks of fur instead of the wolf's blades. Each lock is
a card that leaves the skin, lies back along the body, sags under its own weight and splits
into two strands at the end; it takes the normal of the skin it grows from, so the coat
lights as one shaggy mass, and its texture streaks run along it (on the back the ends are
frosted). The neck and chest carry a long hanging mane, the skull short flat fur and
the cheeks a ruff combed back and out, which makes the head broad from the front. The back
locks lie low, so the icicle crest (alpha_ice) stands clear of them."""

from mathutils import Vector

from . import geometry as g
from .wolf_fur import BACK, DOWN, FROST_TIP, Fur, frosted, hackled, zone
from .wolf_model import FUR


def shade(normal, point):
    """v of the coat ramp for a lock: the wolf's zones, but the mane on the neck, chest and
    cheeks pales towards the belly colour, so a light ruff frames the darker face and saddle."""
    v = zone(normal, point)
    mane = max(0.0, min(1.0, (point.y - 0.12) / 0.2)) * (normal.z < 0.75)
    return v * (1.0 - 0.5 * mane)


class AlphaFur(Fur):
    density = 0.8

    def clump(self, point, normal, comb, length, width, weights, tip_weights=None):
        rng = self.rng
        jitter = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * 0.14
        direction = (comb + jitter).normalized()
        flat = normal.cross(direction)
        flat = flat.normalized() if flat.length > 1e-4 else g.frame(direction)[0]
        v = shade(normal, point)
        tip_v = FROST_TIP if frosted(normal, point) and rng.random() < 0.8 else min(0.96, v + 0.02)
        u = rng.random()
        base = point - normal * 0.008
        mid = base + direction * length * 0.5 + normal * length * 0.05
        fall = (direction + DOWN * rng.uniform(0.35, 0.8)).normalized()
        spread = rng.uniform(0.2, 0.4)
        ends = [mid + fall * length * rng.uniform(0.4, 0.56) + flat * width * s for s in (-spread, spread)]
        tip_normal = (normal + fall * 0.35).normalized()
        mesh = self.mesh
        tips = tip_weights or weights
        corners = ((base - flat * width * 0.32, weights, normal), (base + flat * width * 0.32, weights, normal),
                   (mid - flat * width * 0.5, weights, normal), (mid + normal * width * 0.06, tips, normal),
                   (mid + flat * width * 0.5, tips, normal), (ends[0], tips, tip_normal), (ends[1], tips, tip_normal))
        left, right, mid_left, centre, mid_right, end_left, end_right = (mesh.vert(*c) for c in corners)
        # Strands run along u, so u follows the lock and v crosses it (a few streaks wide).
        across = 0.014
        u_mid, u_tip = u + length * 1.5, u + length * 3.0
        v_mid = v + across * 0.5
        for verts, uvs in (((left, right, centre), ((u, v), (u, v + across), (u_mid, v_mid))),
                           ((left, centre, mid_left), ((u, v), (u_mid, v_mid), (u_mid, v))),
                           ((right, mid_right, centre), ((u, v + across), (u_mid, v + across), (u_mid, v_mid))),
                           ((mid_left, centre, end_left), ((u_mid, v), (u_mid, v_mid), (u_tip, tip_v))),
                           ((centre, mid_right, end_right), ((u_mid, v_mid), (u_mid, v + across), (u_tip, tip_v)))):
            self.face_out(verts, uvs, normal)

    def face_out(self, verts, uvs, normal):
        """A triangle wound so its face looks along the skin normal (a double sided material
        still shades the back of a card by its winding)."""
        a, b, c = (self.mesh.co[i] for i in verts)
        if (b - a).cross(c - a).dot(normal) < 0.0:
            verts, uvs = (verts[0], verts[2], verts[1]), (uvs[0], uvs[2], uvs[1])
        self.mesh.face(verts, uvs, FUR)

    def body(self, surface, segments):
        rng = self.rng
        for _ in range(round(130 * self.density)):
            point, normal, _ = surface.at(rng.uniform(0.5, 10.5), rng.uniform(0.18, 0.32))
            weights = g.weights_at(point, segments, 3.0)
            self.clump(point, normal, BACK + normal * 0.12, rng.uniform(0.08, 0.13), rng.uniform(0.04, 0.06),
                       weights, hackled(point, weights))
        # The mane: everywhere round the neck but the ridge, where the crest stands.
        self.scatter(surface, 290, (7.4, 10.9), (0.31, 1.19), lambda p, n: BACK * 0.6 + DOWN * 0.55 + n * 0.35,
                     (0.12, 0.24), (0.032, 0.05), segments)
        self.scatter(surface, 300, (0.5, 9.0), (0.0, 1.0), lambda p, n: BACK + DOWN * 0.45 + n * 0.15,
                     (0.09, 0.15), (0.045, 0.065), segments)
        self.scatter(surface, 70, (2.5, 8.5), (0.68, 0.82), lambda p, n: DOWN + BACK * 0.5,
                     (0.08, 0.15), (0.04, 0.055), segments)
        for angles in ((-0.15, 0.15), (0.35, 0.65)):
            self.scatter(surface, 45, (0.3, 3.2), angles, lambda p, n: BACK + DOWN * 0.8 + n * 0.2,
                         (0.08, 0.14), (0.04, 0.06), segments)

    def head(self, surface, segments):
        """Cheek ruff (rings 0 to 2, the sides), short fur on the skull behind the brow."""
        for angles, out in (((-0.2, 0.17), 1.0), ((0.33, 0.7), -1.0)):
            side = Vector((out, 0.0, 0.0))
            self.scatter(surface, 60, (0.0, 2.2), angles, lambda p, n, s=side: BACK * 0.8 + s * 0.6 + DOWN * 0.3,
                         (0.08, 0.15), (0.04, 0.06), segments)
        self.scatter(surface, 30, (0.0, 1.6), (0.17, 0.33), lambda p, n: BACK + n * 0.1,
                     (0.04, 0.07), (0.03, 0.045), segments)

    def leg(self, surface, segments, kind):
        """Shorter, sparser fur than the body: the legs are thin and stay sleek below the knee."""
        rings = (0.0, 2.6) if kind == "front" else (0.0, 2.2)
        self.scatter(surface, 52, rings, (0.0, 1.0), lambda p, n: DOWN + BACK * 0.6 + n * 0.2,
                     (0.05, 0.13), (0.028, 0.045), segments)
