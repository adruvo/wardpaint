"""The salt pot sling: a shepherd's sling of red and white braided wool with a leather pouch
that holds a clay salt pot. The right hand holds both cords near the right of the screen (a
finger loop round the middle finger, the release knot above the thumb, a tasselled tail); the
pouch hangs below it and sways in front of the eye, a bit below the middle. The left hand
fetches a new pot from below the screen and seats it in the pouch.

Everything is placed straight in armature space. The pouch swings as a pendulum about the
line LONG through the bottom of the fist (EXIT): pouch_frame() gives the pouch's frame for a
swing forward (phi) and to the side (psi) in degrees.
"""

import math
from types import SimpleNamespace

import bmesh
from mathutils import Matrix, Vector

from viewmodels import cords, salt_pot
from viewmodels import shapes as sh
from viewmodels.hands import Hand, frame, wrap
from viewmodels.motion import move
from viewmodels.rig import Rig, Skin, point

GRIP = Vector((0.15, 0.47, 0.04))
# The cords run up through the fist along WAY; they leave its little-finger side at EXIT.
WAY = Vector((0.05, 0.12, 1.0)).normalized()
HAND_R = wrap("r", GRIP, WAY, (1.0, 0.25, 0.1), 0.0085, 0)
EXIT = GRIP - WAY * 0.048
TOP = GRIP + WAY * 0.036
RANCHOR = Vector((0.32, -0.25, -0.42))
LANCHOR = Vector((-0.04, 0.06, -0.72))
# The pouch: its long axis (the line between the two cord ends), the pot's centre at rest.
LONG = Vector((1.0, 0.45, 0.0)).normalized()
ACROSS = Vector((0, 0, 1)).cross(LONG)
CENTRE = EXIT + Vector((0.0, 0.0, -0.105))
POUCH = Matrix((LONG, ACROSS, Vector((0, 0, 1)))).transposed().to_4x4()
POUCH.translation = CENTRE
# In the pouch's frame: the hinge of each end flap and the eye a cord is tied to; the pot sits
# a little above the bottom of the cup.
HINGE = Vector((0.03, 0.0, -0.042))
EYE = Vector((0.077, 0.0, 0.012))
POT = POUCH @ Matrix.Translation((0.0, 0.0, 0.012))
CORD = 0.0032
# The left hand holding a pot by its shoulder, as it seats the pot in the resting pouch.
SEAT_L = frame(CENTRE + Vector((-0.088, -0.012, 0.056)), (0.75, -0.25, -0.6), (-0.5, -0.2, 0.85))
LOAD = SEAT_L.inverted() @ POT
# The left hand waits below the screen, out of the picture, when it is not loading.
LEFT_REST = Matrix.Translation((-0.16, -0.06, -0.42)) @ SEAT_L
# Where the pot leaves the pouch: the time of release in the fire clip and the pose then.
RELEASE = 0.05
RELEASE_HAND = (-0.008, 0.06, 0.03, 30.0, -5.0, -8.0)
RELEASE_PHI = 112.0
THROW = Vector((-0.25, 1.0, 0.5)).normalized()


def hand_motion(offset):
    """The right hand's motion from its rest: an offset and a turn about the grip."""
    return move(offset[:3], offset[3:6], GRIP)


def pouch_frame(motion, phi, psi):
    """The pouch frame when the hand has moved by `motion` and the pouch swings forward by phi
    and to the side by psi degrees about the bottom of the fist."""
    pivot = motion @ EXIT
    swing = Matrix.Rotation(math.radians(phi), 4, LONG) @ Matrix.Rotation(math.radians(psi), 4, ACROSS)
    return Matrix.Translation(pivot) @ swing @ Matrix.Translation(-EXIT) @ POUCH


def cord_ends(motion, pouch, flaps=(None, None)):
    """(start in the fist, end at the pouch's eye) of both cords; flaps are the posed frames of
    the two end flaps relative to their rest (None: at rest)."""
    ends = []
    for index, side in enumerate((1, -1)):
        eye = Vector((EYE.x * side, EYE.y, EYE.z))
        tip = pouch @ eye if flaps[index] is None else flaps[index] @ (POUCH @ eye)
        ends.append((motion @ (EXIT + LONG * 0.003 * side), tip))
    return ends


def cord_points(start, end, pouch, bow, lag):
    """A cord's curve: bowed outwards along the pouch's long axis and trailing by lag along
    the swing."""
    out = pouch.col[0].xyz * (0.006 * (1 if (end - start).dot(pouch.col[0].xyz) > 0 else -1)) * bow
    return cords.curve(start, end, out, pouch.col[1].xyz * lag)


def _sheet(rows, thickness):
    """A leather piece from a grid of points (rows across the piece): two faces and a rim."""
    piece = bmesh.new()
    uv = piece.loops.layers.uv.verify()
    count = len(rows[0])
    top = [[piece.verts.new(p) for p in row] for row in rows]
    normals = []
    for i, row in enumerate(rows):
        line = []
        for j, p in enumerate(row):
            a = rows[min(i + 1, len(rows) - 1)][j] - rows[max(i - 1, 0)][j]
            b = row[min(j + 1, count - 1)] - row[max(j - 1, 0)]
            line.append(a.cross(b).normalized())
        normals.append(line)
    bottom = [[piece.verts.new(p - n * thickness) for p, n in zip(row, nrow)] for row, nrow in zip(rows, normals)]
    for i in range(len(rows) - 1):
        for j in range(count - 1):
            for layer, flip in ((top, False), (bottom, True)):
                quad = [layer[i][j], layer[i + 1][j], layer[i + 1][j + 1], layer[i][j + 1]]
                face = piece.faces.new(quad[::-1] if flip else quad)
                for loop, (di, dj) in zip(face.loops, ((0, 0), (1, 0), (1, 1), (0, 1))[::-1] if flip else
                                          ((0, 0), (1, 0), (1, 1), (0, 1))):
                    loop[uv].uv = ((i + di) * 0.012, (j + dj) * 0.012)
    rim = [(i, 0) for i in range(len(rows))] + [(len(rows) - 1, j) for j in range(1, count)] + \
          [(i, count - 1) for i in range(len(rows) - 2, -1, -1)] + [(0, j) for j in range(count - 2, 0, -1)]
    for (i0, j0), (i1, j1) in zip(rim, rim[1:] + rim[:1]):
        face = piece.faces.new([top[i0][j0], bottom[i0][j0], bottom[i1][j1], top[i1][j1]])
        face.material_index = sh.EDGE
    bmesh.ops.recalc_face_normals(piece, faces=piece.faces)
    return piece


def _pouch_rows():
    """The pouch in its own frame: a cup of leather round the bottom of the pot that runs out
    into two narrowing straps up to the eyes."""
    radius = salt_pot.BELLY + 0.004
    rows = []
    for i in range(19):
        s = -1 + 2 * i / 18
        row = []
        for j in range(7):
            w = -1 + 2 * j / 6
            cup = abs(s) / 0.72
            if cup <= 1:
                a = math.radians(72) * s / 0.72
                b = math.radians(58) * w * (1 - 0.25 * cup)
                row.append(Vector((radius * math.sin(a) * math.cos(b), radius * math.sin(b),
                                   -radius * math.cos(a) * math.cos(b))))
            else:
                t = (abs(s) - 0.72) / 0.28
                a, b = math.radians(72), math.radians(58) * w * 0.75
                edge = Vector((radius * math.sin(a) * math.cos(b) * math.copysign(1, s), radius * math.sin(b),
                               -radius * math.cos(a) * math.cos(b)))
                tip = Vector((EYE.x * math.copysign(1, s), w * 0.0055, EYE.z))
                bend = Vector((0.004 * math.copysign(1, s), 0, -0.006)) * math.sin(t * math.pi)
                row.append(edge.lerp(tip, t) + bend)
        rows.append(row)
    return rows


def _pouch(skin):
    piece = _sheet(_pouch_rows(), 0.0028)
    layer = piece.verts.layers.deform.verify()
    for vert in piece.verts:
        x = vert.co.x
        wing = min(max((abs(x) - HINGE.x + 0.008) / 0.016, 0.0), 1.0)
        vert[layer][0] = 1 - wing
        if wing > 0:
            vert[layer][1 if x > 0 else 2] = wing
    skin.add_weighted(piece, ["pouch", "pouch_1", "pouch_2"], POUCH, ("sling_leather", "sling_leather_edge"))
    for index, side in enumerate((1, -1)):
        eye = sh.lathe([(0.0032, -0.0016), (0.0052, -0.0016), (0.0052, 0.0016), (0.0032, 0.0016)], 12)
        skin.add(eye, f"pouch_{index + 1}", POUCH @ sh.frame((EYE.x * side, 0, EYE.z - 0.002)), ("brass",))


def _hold(skin, right, rig):
    """What the right hand holds: the cords up through the fist, the release knot above the
    thumb with a tasselled tail, and the finger loop round the middle finger."""
    for side in (1, -1):
        inside = sh.tube([EXIT + LONG * 0.003 * side - WAY * 0.004, TOP + LONG * 0.002 * side], (CORD, CORD), 8)
        skin.add(inside, right.name, None, ("braid",))
    skin.add(sh.ellipsoid((0.0062, 0.0075, 0.0062), 12, 6), right.name, sh.aim(TOP, TOP + WAY) @ sh.frame((0, 0.004, 0)),
             ("braid",))
    out = HAND_R.col[2].xyz
    tail = [TOP + WAY * 0.008, TOP + WAY * 0.014 + out * 0.01, TOP + WAY * 0.006 + out * 0.024,
            TOP - WAY * 0.016 + out * 0.03, TOP - WAY * 0.04 + out * 0.028]
    skin.add(sh.tube(tail, (CORD, CORD, CORD, CORD * 0.95, CORD * 0.9), 8), right.name, None, ("braid",))
    end = tail[-1]
    tassel = sh.lathe([(0.0, 0.0), (0.0042, 0.0), (0.0048, 0.004), (0.0062, 0.018), (0.0066, 0.024), (0.0, 0.0245)], 12)
    skin.add(tassel, right.name, sh.aim(end, end - WAY * 0.02 + out * 0.004), ("twine",))
    finger = rig.rest(right.finger("middle", 0))
    loop = sh.lathe([(0.0118, -0.0028), (0.0146, -0.0028), (0.0146, 0.0028), (0.0118, 0.0028)], 16)
    skin.add(loop, right.finger("middle", 0), finger @ sh.frame((0, 0.016, 0)), ("braid",))


def build():
    rig = Rig("sling")
    rig.bone("root", (0, 0, 0), (0, 0.1, 0))
    right = Hand("r", HAND_R, RANCHOR, rig, "root", follow=0.2)
    rig.bone("pouch", CENTRE, CENTRE + Vector((0, 0, 0.05)), "root", ACROSS)
    for index, side in enumerate((1, -1)):
        hinge = POUCH @ Vector((HINGE.x * side, HINGE.y, HINGE.z))
        rig.bone(f"pouch_{index + 1}", hinge, POUCH @ Vector((EYE.x * side, EYE.y, EYE.z)), "pouch", ACROSS)
    rig.bone("pot", POT.translation, POT @ Vector((0, 0, 0.05)), "pouch", ACROSS)
    for index, (start, end) in enumerate(cord_ends(Matrix.Identity(4), POUCH)):
        cords.add_bones(rig, f"cord_{index + 1}", cord_points(start, end, POUCH, 1.0, 0.0), ACROSS)
    left = Hand("l", LEFT_REST, LANCHOR, rig, follow=0.3)
    load = left.place @ LOAD
    rig.bone("load", load.translation, load @ Vector((0, 0, 0.05)), left.name, load.col[1].xyz)
    rig.build()
    skin = Skin("sling_mesh")
    _pouch(skin)
    salt_pot.pieces(skin, "pot", POT)
    salt_pot.pieces(skin, "load", load)
    for index, (start, end) in enumerate(cord_ends(Matrix.Identity(4), POUCH)):
        cords.add(skin, f"cord_{index + 1}", cord_points(start, end, POUCH, 1.0, 0.0), CORD, ("braid",))
    _hold(skin, right, rig)
    right.skin(skin)
    left.skin(skin)
    triangles = skin.triangles()
    skin.build(rig)
    release = pouch_frame(hand_motion(RELEASE_HAND), RELEASE_PHI, 0.0) @ POUCH.inverted() @ POT
    point("muzzle", rig, "root", sh.aim(release.translation, release.translation + THROW, (0, 0, 1)))
    return SimpleNamespace(rig=rig, right=right, left=left, triangles=triangles)
