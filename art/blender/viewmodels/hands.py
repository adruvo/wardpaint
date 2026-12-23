"""The painter's bare hand and linen sleeve, with bones for the forearm, the hand and three
joints in every finger. One smooth weathered hand (hand_mesh.py) with cold-reddened knuckles
and nails, and a blueprint-dyed sleeve gathered at the wrist with the red embroidered cuff.

A hand is built in its own frame: the wrist at the origin, fingers along +y, the back of the
hand towards +z; a right hand has its thumb towards -x. A placement (a "hand frame") maps that
frame into armature space. The forearm points from a shoulder anchor to the wrist and keeps
its length, so the sleeve follows the hand wherever it goes.
"""

import math

from mathutils import Matrix, Vector

from viewmodels import hand_mesh
from viewmodels import shapes as sh
from viewmodels.motion import ease, turn

FOREARM = 0.27
# Palm half thickness and how far from the wrist a held rod crosses the palm.
PALM = 0.016
GRIP_REACH = 0.072
# How much the forearm lines up with the hand by default (0: it always comes from the shoulder).
WRIST_FOLLOW = 0.6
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


def wrap(side, centre, axis, back, radius, tilt=0.0):
    """A hand frame closing around a rod: the rod (centre, axis towards where the thumb points)
    lies across the palm under the finger roots, the back of the hand looks towards `back`.
    tilt turns the hand about the back's normal (positive: fingers lean towards the axis)."""
    along = Vector(axis).normalized()
    up = Vector(back)
    up = (up - along * up.dot(along)).normalized()
    sign = -1.0 if side == "r" else 1.0
    fingers = up.cross(along * sign)
    fingers = Matrix.Rotation(math.radians(tilt) * -sign, 3, up) @ fingers
    wrist = Vector(centre) + up * (PALM + radius) - fingers * GRIP_REACH
    return frame(wrist, fingers, up)


def _columns(x, y, z, at):
    result = Matrix.Identity(4)
    for row in range(3):
        result[row][0], result[row][1], result[row][2], result[row][3] = x[row], y[row], z[row], at[row]
    return result


class Hand:
    def __init__(self, side, place, anchor, rig, parent="root", follow=WRIST_FOLLOW):
        """side: "r" or "l". place: the hand frame at rest. anchor: the shoulder point in
        armature space the forearm comes from. follow: how much the forearm lines up with the
        hand instead of coming straight from the anchor."""
        self.side = side
        self.follow = follow
        self.mirror = Matrix.Diagonal((-1.0 if side == "l" else 1.0, 1.0, 1.0, 1.0))
        self.place = place
        self.anchor = Vector(anchor)
        self.rig = rig
        self.name = "hand_" + side
        self.forearm = "forearm_" + side
        wrist = place.translation
        self.elbow = wrist - self._forearm_way(place) * FOREARM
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

    def _forearm_way(self, hand_frame):
        """Where the forearm runs towards the wrist: between the line from the shoulder and
        the line of the hand, so the wrist bends only part of the way."""
        from_shoulder = (hand_frame.translation - self.anchor).normalized()
        along_hand = hand_frame.col[1].xyz.normalized()
        return (from_shoulder * (1 - self.follow) + along_hand * self.follow).normalized()

    def _local(self):
        return self.place @ self.mirror

    def _at(self, point):
        return self._local() @ Vector(point)

    def _way(self, direction):
        return (self._local().to_3x3() @ Vector(direction)).normalized()

    def skin(self, skin):
        """The hand (one smooth surface), the nails, the sleeve and the embroidered cuff."""
        local = self._local()
        elbow = (local.inverted() @ self.elbow).normalized()
        hand, groups = hand_mesh.build(FINGERS, THUMB_BASE, THUMB_WAY, THUMB, self.finger,
                                       lambda joint: self.finger("thumb", joint), elbow)
        bones = [{"hand": self.name, "forearm": self.forearm}.get(name, name) for name in groups]
        skin.add_weighted(hand, bones, local, ("skin",))
        for finger, (x, y, lengths, radius) in FINGERS.items():
            tip = Vector((x, y + lengths[0] + lengths[1], 0.0))
            skin.add(_nail(radius, lengths[2]), self.finger(finger, 2), local @ Matrix.Translation(tip), ("nail",))
        thumb_tip = THUMB_BASE + THUMB_WAY * (THUMB[0] + THUMB[1])
        place = local @ Matrix.Translation(thumb_tip) @ sh.aim((0, 0, 0), THUMB_WAY, THUMB_UP)
        skin.add(_nail(0.0125, THUMB[2]), self.finger("thumb", 2), place, ("nail",))
        sleeve_place = sh.aim(self.place.translation, self.place.translation + (self.place.translation - self.elbow), self.up)
        skin.add(_sleeve(), self.forearm, sleeve_place @ Matrix.Diagonal((1.0, 1.0, 0.86, 1.0)), ("sleeve",))
        band = sh.lathe([(0.0505, -0.074), (0.0525, -0.07), (0.0525, -0.036), (0.0505, -0.032),
                         (0.038, -0.032), (0.038, -0.06)], 20, edge_rows=(0, 2, 3, 4), squash=(1.0, 0.86))
        _band_uv(band, -0.07)
        skin.add(band, self.forearm, sleeve_place, ("cuff", "sleeve"))

    def pose(self, pose, hand_frame, curls, spread=0.0):
        """Puts the hand at a hand frame (armature space) with finger curls in degrees:
        curls[finger] = (base, middle, tip); thumb the same."""
        wrist = hand_frame.translation
        elbow = wrist - self._forearm_way(hand_frame) * FOREARM
        up = hand_frame.col[2].xyz
        rest = sh.aim(self.elbow, self.place.translation, self.up)
        pose.world(self.forearm, sh.aim(elbow, wrist, up) @ rest.inverted())
        pose.world(self.name, hand_frame @ self.place.inverted())
        for finger in (*FINGERS, "thumb"):
            angles = curls.get(finger, (0, 0, 0))
            for joint in range(3):
                fan = spread * {"index": -1, "middle": -0.3, "ring": 0.4, "pinky": 1}.get(finger, 0) if joint == 0 else 0
                pose.local(self.finger(finger, joint), turn((-angles[joint], 0, fan)))


def _nail(radius, length):
    """The nail on the back of a finger's last joint: a low rounded plate, its free edge
    just short of the tip."""
    plate = sh.loft([(0.0, radius * 0.62, radius * 0.12, 0.0), (length * 0.55, radius * 0.7, radius * 0.14, 0.0),
                     (length * 0.86, radius * 0.6, radius * 0.11, -radius * 0.04)], 12, 3.2, (0.002, 0.003))
    return _placed(plate, sh.frame((0, length * 0.12, radius * 0.86), (-7, 0, 0)))


def _sleeve():
    """The blueprint-dyed linen sleeve: wide at the elbow, gathered into folds at the cuff."""
    rows = [(-0.5, 0.068), (-0.36, 0.066), (-0.25, 0.062), (-0.16, 0.058), (-0.11, 0.056), (-0.075, 0.053), (-0.06, 0.05)]
    sides = 20
    piece = sh.lathe([(r, y) for y, r in rows], sides)
    for vert in piece.verts:
        y = vert.co.y
        around = math.atan2(vert.co.z, vert.co.x)
        gather = max(0.0, min(1.0, (y + 0.25) / 0.19))
        fold = math.sin(around * 5 + y * 30) * 0.0035 + math.sin(around * 3 - y * 18) * 0.0025
        vert.co.x *= 1 + fold / 0.06 * (0.4 + gather)
        vert.co.z *= 1 + fold / 0.06 * (0.4 + gather)
    return piece


def _placed(piece, place):
    piece.transform(place)
    return piece


def _band_uv(piece, low):
    """The cuff picture: twice around the sleeve, the band's width once."""
    uv = piece.loops.layers.uv.verify()
    for face in piece.faces:
        for loop in face.loops:
            co = loop.vert.co
            around = (math.atan2(co.z, co.x) / (2 * math.pi)) % 1.0
            loop[uv].uv = (around * 2.0, (co.y - low) / 0.028)
        us = [loop[uv].uv.x for loop in face.loops]
        if max(us) - min(us) > 1.0:
            for loop in face.loops:
                if loop[uv].uv.x < 1.0:
                    loop[uv].uv.x += 2.0


GRIPS = {
    "fist": {"index": (75, 80, 45), "middle": (80, 85, 45), "ring": (82, 85, 45), "pinky": (85, 80, 40), "thumb": (60, 40, 25)},
    "trigger": {"index": (35, 45, 20), "middle": (80, 85, 45), "ring": (82, 85, 45), "pinky": (85, 80, 40), "thumb": (65, 35, 25)},
    "thumb_push": {"index": (35, 45, 20), "middle": (80, 85, 45), "ring": (82, 85, 45), "pinky": (85, 80, 40), "thumb": (15, 5, 0)},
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
