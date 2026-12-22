"""The painter's gloved hand and wool sleeve, with bones for the forearm, the hand and three
joints in every finger.

A hand is built in its own frame: the wrist at the origin, fingers along +y, the back of the
hand towards +z; a right hand has its thumb towards -x. A placement (a "hand frame") maps that
frame into armature space. The forearm points from a shoulder anchor to the wrist and keeps
its length, so the sleeve follows the hand wherever it goes.
"""

import math

from mathutils import Matrix, Vector

from viewmodels import shapes as sh
from viewmodels.motion import ease, turn

FOREARM = 0.27
# finger: (knuckle x, knuckle y, segment lengths, base radius)
FINGERS = {
    "index": (-0.027, 0.088, (0.043, 0.026, 0.022), 0.0104),
    "middle": (-0.008, 0.093, (0.047, 0.029, 0.023), 0.0106),
    "ring": (0.011, 0.09, (0.044, 0.027, 0.022), 0.0102),
    "pinky": (0.028, 0.082, (0.034, 0.021, 0.019), 0.0094),
}
THUMB_BASE = Vector((-0.027, 0.03, -0.012))
THUMB_WAY = Vector((-0.62, 0.72, -0.3)).normalized()
THUMB_UP = Vector((-0.55, -0.1, 0.83))
THUMB = (0.033, 0.028, 0.024)


def frame(wrist, fingers, back):
    """A hand frame from the wrist position, where the fingers point and where the back of
    the hand looks."""
    way = Vector(fingers).normalized()
    back = Vector(back)
    up = (back - way * back.dot(way)).normalized()
    side = way.cross(up)
    return _columns(side, way, up, wrist)


def _columns(x, y, z, at):
    result = Matrix.Identity(4)
    for row in range(3):
        result[row][0], result[row][1], result[row][2], result[row][3] = x[row], y[row], z[row], at[row]
    return result


class Hand:
    def __init__(self, side, place, anchor, rig, parent="root"):
        """side: "r" or "l". place: the hand frame at rest. anchor: the shoulder point in
        armature space the forearm comes from."""
        self.side = side
        self.mirror = Matrix.Diagonal((-1.0 if side == "l" else 1.0, 1.0, 1.0, 1.0))
        self.place = place
        self.anchor = Vector(anchor)
        self.rig = rig
        self.name = "hand_" + side
        self.forearm = "forearm_" + side
        wrist = place.translation
        way = (wrist - self.anchor).normalized()
        self.elbow = wrist - way * FOREARM
        self.up = place.col[2].xyz
        rig.bone(self.forearm, self.elbow, wrist, parent, self.up)
        rig.bone(self.name, wrist, self._at((0, 0.08, 0)), self.forearm, self._way((0, 0, 1)))
        for finger, (x, y, lengths, _) in FINGERS.items():
            start = Vector((x, y, 0))
            parent_bone = self.name
            for joint, length in enumerate(lengths):
                bone = self.finger(finger, joint)
                end = start + Vector((0, length, 0))
                rig.bone(bone, self._at(start), self._at(end), parent_bone, self._way((0, 0, 1)))
                start, parent_bone = end, bone
        start = THUMB_BASE.copy()
        parent_bone = self.name
        for joint, length in enumerate(THUMB):
            bone = self.finger("thumb", joint)
            end = start + THUMB_WAY * length
            rig.bone(bone, self._at(start), self._at(end), parent_bone, self._way(THUMB_UP))
            start, parent_bone = end, bone

    def finger(self, finger, joint):
        return f"{finger}_{self.side}_{joint + 1}"

    def _local(self):
        return self.place @ self.mirror

    def _at(self, point):
        return self._local() @ Vector(point)

    def _way(self, direction):
        return (self._local().to_3x3() @ Vector(direction)).normalized()

    def skin(self, skin):
        """Glove, sleeve and the embroidered cuff onto the skin."""
        local = self._local()
        palm = sh.box((0.084, 0.094, 0.03), bevel=0.013, segments=3)
        for vert in palm.verts:
            narrow = 0.86 + 0.14 * (vert.co.y + 0.047) / 0.094
            vert.co.x *= narrow
            if vert.co.z > 0:
                vert.co.z += 0.004 * math.cos(vert.co.x * 30)
        skin.add(palm, self.name, local @ sh.frame((0.0, 0.047, -0.003)), ("glove",))
        skin.add(sh.ellipsoid((0.02, 0.034, 0.015)), self.name, local @ sh.frame((-0.026, 0.035, -0.012), (0, 0, -20)))
        cuff = sh.lathe([(0.0, -0.045), (0.034, -0.045), (0.034, -0.01), (0.037, 0.008), (0.0, 0.022)],
                        16, squash=(1.0, 0.74))
        skin.add(cuff, self.name, local, ("glove",))
        for finger, (x, y, lengths, radius) in FINGERS.items():
            start = Vector((x, y, -0.002))
            for joint, length in enumerate(lengths):
                r0 = radius * (1 - 0.08 * joint)
                rod = sh.capsule(length, r0, r0 * 0.93, sides=10, caps=2, squash=(1.0, 0.88))
                skin.add(rod, self.finger(finger, joint), local @ Matrix.Translation(start), ("glove",))
                start = start + Vector((0, length, 0))
        start = THUMB_BASE.copy()
        thumb_frame = sh.aim((0, 0, 0), THUMB_WAY, THUMB_UP)
        for joint, length in enumerate(THUMB):
            r0 = 0.0135 * (1 - 0.1 * joint)
            rod = sh.capsule(length, r0, r0 * 0.92, sides=10, caps=2, squash=(1.0, 0.85))
            skin.add(rod, self.finger("thumb", joint), local @ Matrix.Translation(start) @ thumb_frame, ("glove",))
            start = start + THUMB_WAY * length
        sleeve_place = sh.aim(self.place.translation, self.place.translation + (self.place.translation - self.elbow), self.up)
        sleeve = sh.tube([(0, -0.5, 0), (0, -0.27, 0), (0, -0.12, 0), (0, -0.045, 0)],
                         (0.062, 0.056, 0.047, 0.045), 16)
        skin.add(sleeve, self.forearm, sleeve_place @ Matrix.Diagonal((1.0, 1.0, 0.86, 1.0)), ("sleeve",))
        band = sh.lathe([(0.0465, -0.046), (0.0485, -0.042), (0.0485, -0.014), (0.0465, -0.01),
                         (0.04, -0.01), (0.04, -0.035)], 16, edge_rows=(0, 2, 3, 4), squash=(1.0, 0.86))
        _band_uv(band)
        skin.add(band, self.forearm, sleeve_place, ("cuff", "sleeve"))

    def pose(self, pose, hand_frame, curls, spread=0.0):
        """Puts the hand at a hand frame (armature space) with finger curls in degrees:
        curls[finger] = (base, middle, tip); thumb the same."""
        wrist = hand_frame.translation
        way = (wrist - self.anchor).normalized()
        elbow = wrist - way * FOREARM
        up = hand_frame.col[2].xyz
        rest = sh.aim(self.elbow, self.place.translation, self.up)
        pose.world(self.forearm, sh.aim(elbow, wrist, up) @ rest.inverted())
        pose.world(self.name, hand_frame @ self.place.inverted())
        for finger in (*FINGERS, "thumb"):
            angles = curls.get(finger, (0, 0, 0))
            for joint in range(3):
                fan = spread * {"index": -1, "middle": -0.3, "ring": 0.4, "pinky": 1}.get(finger, 0) if joint == 0 else 0
                pose.local(self.finger(finger, joint), turn((-angles[joint], 0, fan)))


def _band_uv(piece):
    """The cuff picture: twice around the sleeve, the band's width once."""
    uv = piece.loops.layers.uv.verify()
    for face in piece.faces:
        for loop in face.loops:
            co = loop.vert.co
            around = (math.atan2(co.z, co.x) / (2 * math.pi)) % 1.0
            loop[uv].uv = (around * 2.0, (co.y + 0.042) / 0.028)
        us = [loop[uv].uv.x for loop in face.loops]
        if max(us) - min(us) > 1.0:
            for loop in face.loops:
                if loop[uv].uv.x < 1.0:
                    loop[uv].uv.x += 2.0


GRIPS = {
    "fist": {"index": (75, 80, 45), "middle": (80, 85, 45), "ring": (82, 85, 45), "pinky": (85, 80, 40), "thumb": (35, 25, 15)},
    "trigger": {"index": (35, 45, 20), "middle": (80, 85, 45), "ring": (82, 85, 45), "pinky": (85, 80, 40), "thumb": (65, 35, 25)},
    "cradle": {"index": (55, 70, 40), "middle": (62, 72, 40), "ring": (66, 72, 40), "pinky": (70, 72, 40), "thumb": (-25, 15, 20)},
    "pinch": {"index": (30, 40, 25), "middle": (40, 50, 30), "ring": (55, 65, 40), "pinky": (65, 70, 40), "thumb": (-20, 20, 15)},
    "open": {"index": (10, 10, 5), "middle": (12, 10, 5), "ring": (15, 12, 6), "pinky": (18, 14, 8), "thumb": (5, 5, 5)},
}


def blend(a, b, f):
    """Finger curls between two grips."""
    return {k: tuple(x + (y - x) * f for x, y in zip(a[k], b[k])) for k in a}


class Grips:
    """Keys of (time, grip name, easing) for the fingers."""

    def __init__(self, *keys):
        self.keys = [(k[0], GRIPS[k[1]], k[2] if len(k) > 2 else "smooth") for k in keys]

    def __call__(self, t):
        keys = self.keys
        if t <= keys[0][0]:
            return keys[0][1]
        for (t0, a, _), (t1, b, kind) in zip(keys, keys[1:]):
            if t <= t1:
                return blend(a, b, ease(kind, (t - t0) / (t1 - t0)))
        return keys[-1][1]
