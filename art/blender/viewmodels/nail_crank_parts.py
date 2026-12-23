"""The pieces of the nail crank, each laid into the skin in the gun frame (x right, y along the
barrel, z up, origin in the middle of the box body): the dovetailed walnut box, its riveted
iron straps, the smithed barrel, the brass drum full of nails on its brackets, the engraved
gear cover, the crank with its turned knob and the carved pistol grip.
"""

import math

from mathutils import Matrix, Vector

from viewmodels import shapes as sh

# Half sizes of the box body.
BODY = Vector((0.04, 0.11, 0.0375))
STRAPS = (-0.086, 0.068)
# The rounding of the box's edges; the flat faces start this far in.
INSET = 0.0045
STRAP = 0.018
BARREL = (0.11, 0.312)
BORE_Z = -0.004
# The drum: axis along y on top of the body, ten chambers of two nails each.
DRUM_Z = 0.072
DRUM_R = 0.027
DRUM_Y = (-0.078, 0.058)
CHAMBERS = 10
NAIL = 0.064
# The crank: its axis meets the left side of the body at CRANK; the knob sits ARM from the
# axis; KNOB is how far out from the cover the knob starts and how long it is.
CRANK = Vector((-0.0455, -0.046, -0.012))
ARM = 0.058
KNOB = (0.0245, 0.0714)
COVER = 0.031
COVER_AT = Vector((-0.04, 0.03, 0.002))
GRIP_TOP = Vector((0.0, -0.074, -0.035))
GRIP_WAY = Vector((0.0, -0.36, -1.0)).normalized()
WOOD = ("walnut", "walnut_edge")
IRON = ("smith_iron", "iron_edge", "scorched")
BRASS = ("aged_brass", "brass", "sun_cover")


def circle(radius, count=32, start=0.0):
    return [(math.cos(start + 2 * math.pi * k / count) * radius, math.sin(start + 2 * math.pi * k / count) * radius)
            for k in range(count)]


def facing(at, normal, spin=0.0):
    """A placement at `at` whose +y looks along `normal` (for lathes and rivet domes)."""
    normal = Vector(normal)
    up = Vector((0, 0, 1)) if abs(normal.z) < 0.9 else Vector((0, 1, 0))
    return sh.aim(at, Vector(at) + normal, up) @ Matrix.Rotation(math.radians(spin), 4, "Y")


def rivet(skin, bone, place, size=0.0032):
    skin.add(sh.ellipsoid((size, size * 0.55, size), 10, 4), bone, place, ("iron_edge",))


def body(skin, gun):
    """The walnut box. Its four upright faces carry a thin face each whose picture shows the
    through dovetails at the corners: the end grain of the tails on the back and front, the
    pins on the sides (materials "box_end" and "box_side")."""
    skin.add(sh.box(tuple(BODY * 2), INSET, 3), "gun", gun, WOOD)
    flat = BODY - Vector((INSET, INSET, INSET))
    end = [(-flat.x, -flat.z), (flat.x, -flat.z), (flat.x, flat.z), (-flat.x, flat.z)]
    side = [(-flat.y, -flat.z), (flat.y, -flat.z), (flat.y, flat.z), (-flat.y, flat.z)]
    for way in (-1, 1):
        skin.add(sh.prism(end, 0.0006, carved=True), "gun", gun @ sh.frame((0, (BODY.y - 0.0002) * way, 0)),
                 ("walnut", "walnut_edge", "box_end"))
        skin.add(sh.prism(side, 0.0006, carved=True), "gun", gun @ sh.frame(((BODY.x - 0.0002) * way, 0, 0), (0, 0, 90)),
                 ("walnut", "walnut_edge", "box_side"))


def back_panel(skin, gun):
    """A chip-carved walnut panel set into the back of the box, the face the eye sees most."""
    outline = [(-0.0215, -0.0265), (0.0215, -0.0265), (0.0215, 0.0265), (-0.0215, 0.0265)]
    skin.add(sh.prism(outline, 0.002, 0.0006, carved=True), "gun", gun @ sh.frame((0, -BODY.y - 0.0004, 0)),
             ("walnut", "walnut_edge", "back_panel"))


def straps(skin, gun):
    """Two forged iron bands round the box, each with rivets on every face."""
    thick = 0.0026
    for y in STRAPS:
        for x, z, size in ((0, BODY.z + thick / 2, (BODY.x * 2 + thick * 2, STRAP, thick)),
                           (0, -BODY.z - thick / 2, (BODY.x * 2 + thick * 2, STRAP, thick)),
                           (-BODY.x - thick / 2, 0, (thick, STRAP, BODY.z * 2 + thick * 2)),
                           (BODY.x + thick / 2, 0, (thick, STRAP, BODY.z * 2 + thick * 2))):
            skin.add(sh.box(size, 0.0009), "gun", gun @ sh.frame((x, y, z)), IRON)
        out = BODY + Vector((thick, 0, thick))
        for at, normal in (((-out.x, y, 0.022), (-1, 0, 0)), ((-out.x, y, -0.022), (-1, 0, 0)),
                           ((out.x, y, 0.022), (1, 0, 0)), ((out.x, y, -0.022), (1, 0, 0)),
                           ((-0.025, y, out.z), (0, 0, 1)), ((0.025, y, out.z), (0, 0, 1))):
            rivet(skin, "gun", gun @ facing(at, normal))


def barrel(skin, gun):
    """A short smithed barrel: a thick breech reinforce, a forge-welded band, and a muzzle
    that flares into a lip blackened by the shots; a square riveted flange on the box."""
    y0, y1 = BARREL
    profile = [(0.0, y0 - 0.01), (0.0215, y0 - 0.01), (0.0215, y0 + 0.028), (0.0196, y0 + 0.033),
               (0.0172, y0 + 0.042), (0.0164, y0 + 0.095), (0.0177, y0 + 0.099), (0.0177, y0 + 0.108),
               (0.0164, y0 + 0.112), (0.0158, y1 - 0.04), (0.0168, y1 - 0.026), (0.0198, y1 - 0.01),
               (0.0226, y1 - 0.003), (0.0222, y1), (0.0098, y1), (0.0085, y1 - 0.03), (0.0, y1 - 0.03)]
    skin.add(sh.lathe(profile, 20, edge_rows=(2, 6, 8), third_rows=(10, 11, 12, 13, 14, 15)), "gun",
             gun @ sh.frame((0, 0, BORE_Z)), IRON)
    flange = [(-0.023, -0.027), (0.023, -0.027), (0.027, -0.023), (0.027, 0.023), (0.023, 0.027), (-0.023, 0.027),
              (-0.027, 0.023), (-0.027, -0.023)]
    skin.add(sh.prism(flange, 0.005, 0.0012), "gun", gun @ sh.frame((0, BODY.y + 0.0025, BORE_Z)), IRON)
    for x, z in ((-0.02, -0.02), (0.02, -0.02), (-0.02, 0.02), (0.02, 0.02)):
        rivet(skin, "gun", gun @ facing((x, BODY.y + 0.005, BORE_Z + z), (0, 1, 0)), 0.0034)


def nail():
    """A square forged nail along +y: a hammered rose head at y = 0, the shank tapering to a
    chisel point."""
    profile = [(0.0, -0.0032), (0.0042, -0.0032), (0.0062, -0.0016), (0.0062, 0.0), (0.0034, 0.0),
               (0.0031, 0.012), (0.0022, NAIL - 0.012), (0.0006, NAIL), (0.0, NAIL)]
    return sh.lathe(profile, 4)


def drum(skin, gun):
    """The brass drum (bone "drum") on its two iron brackets: an engraved back plate, a
    ratchet wheel at the front, brass staves with slot windows between them and two square
    nails in every chamber behind the windows."""
    axis = gun @ sh.frame((0, 0, DRUM_Z))
    back, front = DRUM_Y
    skin.add(sh.prism(circle(DRUM_R + 0.004), 0.007, 0.0012, carved=True), "drum",
             axis @ sh.frame((0, back - 0.0035, 0), (0, 0, 0)), BRASS)
    teeth = []
    for k in range(CHAMBERS):
        a = 2 * math.pi * k / CHAMBERS
        for reach, lag in ((DRUM_R + 0.0045, 0.0), (DRUM_R + 0.0005, 0.55)):
            teeth.append((math.cos(a + lag * 2 * math.pi / CHAMBERS) * reach, math.sin(a + lag * 2 * math.pi / CHAMBERS) * reach))
    skin.add(sh.prism(teeth, 0.006, 0.0008), "drum", axis @ sh.frame((0, front + 0.003, 0)), ("aged_brass", "brass"))
    skin.add(sh.lathe([(0.0, back), (DRUM_R - 0.0135, back), (DRUM_R - 0.0135, front), (0.0, front)], 20), "drum", axis, ("bore",))
    length = front - back
    for k in range(CHAMBERS):
        a = 2 * math.pi * (k + 0.5) / CHAMBERS
        place = axis @ sh.frame((math.cos(a) * DRUM_R, (back + front) / 2, math.sin(a) * DRUM_R),
                                (0, -math.degrees(a) + 90, 0))
        skin.add(sh.box((0.0076, length, 0.0034), 0.0011), "drum", place, ("aged_brass", "brass"))
        b = 2 * math.pi * k / CHAMBERS
        for start in (back + 0.006, back + 0.006 + NAIL + 0.002):
            spot = (math.cos(b) * (DRUM_R - 0.0075), start, math.sin(b) * (DRUM_R - 0.0075))
            skin.add(nail(), "drum", axis @ sh.frame(spot, (0, -math.degrees(b) + 45, 0)), ("nail_iron",))
    for y in (back - 0.011, front + 0.0095):
        bracket = [(-0.018, BODY.z - DRUM_Z), (0.018, BODY.z - DRUM_Z), (0.012, -0.012)] + \
                  [(math.cos(a) * 0.012, math.sin(a) * 0.012) for a in (math.radians(d) for d in range(-30, 211, 30))] + \
                  [(-0.012, -0.012)]
        skin.add(sh.prism(bracket, 0.006, 0.0012), "gun", axis @ sh.frame((0, y, 0)), IRON)
        cap = sh.lathe([(0.0, 0.0), (0.0062, 0.0), (0.0062, 0.002), (0.0042, 0.0034), (0.0, 0.0036)], 14, edge_rows=(1, 2))
        skin.add(cap, "gun", axis @ facing((0, y + (0.003 if y > 0 else -0.003), 0), (0, 1 if y > 0 else -1, 0)), ("brass",))
    y = front + 0.0075
    tip = DRUM_R + 0.004
    pawl = sh.tube([(0.004, y, 0.011), (tip * 0.36, y, tip * 0.78), (tip * 0.55, y, tip * 0.87)], (0.0024, 0.002, 0.0017), 8)
    skin.add(pawl, "gun", axis, IRON)


def cover(skin, gun):
    """The round brass cover over the gear train on the left side, engraved with the sun
    rose, held by six screws round its rim, and the riveted iron bearing plate the crank
    shaft enters the box through."""
    plate = gun @ sh.frame((-BODY.x - 0.0025, CRANK.y, CRANK.z), (0, 0, 90))
    skin.add(sh.prism(circle(0.016, 16), 0.005, 0.0012), "gun", plate, IRON)
    for k in range(4):
        a = 2 * math.pi * (k + 0.5) / 4
        at = Vector((-BODY.x - 0.0052, CRANK.y + math.cos(a) * 0.0115, CRANK.z + math.sin(a) * 0.0115))
        rivet(skin, "gun", gun @ facing(at, (-1, 0, 0)), 0.0022)
    centre = COVER_AT
    place = gun @ sh.frame(centre + Vector((-0.003, 0, 0)), (0, 0, 90))
    skin.add(sh.prism(circle(COVER), 0.006, 0.0015, carved=True), "gun", place, BRASS)
    for k in range(6):
        a = 2 * math.pi * (k + 0.5) / 6
        at = centre + Vector((-0.0062, math.cos(a) * (COVER - 0.0045), math.sin(a) * (COVER - 0.0045)))
        rivet(skin, "gun", gun @ facing(at, (-1, 0, 0)), 0.0024)


def crank_frame(gun, angle):
    """The crank's own frame (armature space): origin on the axis at the cover, +x along the
    arm towards the knob at `angle` degrees (0 forward, 90 up), +y out of the left side."""
    a = math.radians(angle)
    along = Vector((0, math.cos(a), math.sin(a)))
    out = Vector((-1, 0, 0))
    turn = Matrix((along, out, along.cross(out))).transposed().to_4x4()
    return gun @ Matrix.Translation(CRANK) @ turn


def crank(skin, frame):
    """The hand crank laid at a crank frame: a square nut on a round hub, a forged arm with
    a boss at each end, a brass collar and the turned wooden knob (its own bone "knob")."""
    hub = sh.lathe([(0.0, 0.0), (0.011, 0.0), (0.011, 0.004), (0.0085, 0.0055), (0.0085, 0.011), (0.0, 0.011)], 16,
                   edge_rows=(1, 2))
    skin.add(hub, "crank", frame, IRON)
    skin.add(sh.box((0.012, 0.004, 0.012), 0.0014), "crank", frame @ sh.frame((0, 0.0185, 0), (0, 45, 0)), IRON)
    arm = [(math.cos(a) * 0.0115, math.sin(a) * 0.0115) for a in (math.radians(d) for d in range(90, 271, 30))]
    arm += [(ARM * 0.5, -0.0058), (ARM, -0.0092)]
    arm += [(ARM + math.cos(a) * 0.0092, math.sin(a) * 0.0092) for a in (math.radians(d) for d in range(-60, 61, 30))]
    arm += [(ARM, 0.0092), (ARM * 0.5, 0.0058)]
    skin.add(sh.prism(arm, 0.0055, 0.0014), "crank", frame @ sh.frame((0, 0.0135, 0)), IRON)
    collar = sh.lathe([(0.0, 0.0), (0.0065, 0.0), (0.0075, 0.002), (0.0075, 0.005), (0.0055, 0.0065), (0.0, 0.0065)], 14)
    skin.add(collar, "knob", frame @ sh.frame((ARM, 0.0175, 0)), ("brass",))
    knob = sh.lathe([(0.0, 0.0), (0.0078, 0.0), (0.0106, 0.004), (0.0096, 0.011), (0.0118, 0.022),
                     (0.0126, 0.036), (0.0116, 0.052), (0.0098, 0.058), (0.0122, 0.063), (0.0112, 0.069),
                     (0.006, 0.0712), (0.0, KNOB[1])], 18, edge_rows=(7, 8))
    skin.add(knob, "knob", frame @ sh.frame((ARM, KNOB[0], 0)), ("knob_wood", "walnut_edge"))


def grip(skin, gun):
    """The carved pistol grip under the back of the box: swelling under the palm, a finger
    groove at the front, a forged iron cap with a ring at the butt."""
    place = gun @ sh.aim(GRIP_TOP, GRIP_TOP + GRIP_WAY, (0, 1, 0))
    wood = sh.loft([(-0.008, 0.017, 0.021, 0.0), (0.02, 0.0145, 0.018, 0.001), (0.045, 0.0152, 0.019, 0.0015),
                    (0.07, 0.0168, 0.0205, 0.0), (0.092, 0.0165, 0.02, -0.002), (0.104, 0.0155, 0.019, -0.002)],
                   18, 2.3, (0.0, 0.0))
    skin.add(wood, "gun", place, ("walnut_grip",))
    cap = sh.loft([(0.102, 0.0168, 0.0205, -0.002), (0.11, 0.0172, 0.021, -0.002), (0.114, 0.0145, 0.018, -0.002)],
                  18, 2.3, (0.0, 0.004))
    skin.add(cap, "gun", place, IRON)
    ring = sh.lathe([(0.0035, -0.0015), (0.0062, -0.0015), (0.0062, 0.0015), (0.0035, 0.0015)], 12)
    skin.add(ring, "gun", place @ sh.frame((0, 0.124, -0.01), (0, 0, 90)), IRON)
