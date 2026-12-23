"""Side outlines of weapon parts, shared by the meshes (shotgun.py, revolver.py, rifle.py) and
the engraving drawn to fit them (materials.py). Points are (forward, up) in metres in the gun
frame, life size.
"""

# The bar lock plate: a straight front against the action bar, a rounded belly and a long
# tail that tapers up to a point in the stock.
LOCK_PLATE = (
    (-0.002, 0.011), (-0.002, -0.022), (-0.008, -0.029), (-0.03, -0.031), (-0.06, -0.03),
    (-0.085, -0.026), (-0.105, -0.019), (-0.122, -0.01), (-0.134, -0.002), (-0.139, 0.003),
    (-0.131, 0.007), (-0.112, 0.008), (-0.085, 0.011), (-0.06, 0.013), (-0.03, 0.013), (-0.01, 0.012),
)

# An outside hammer, fallen onto its striker, around its pivot: a round boss, a swan neck
# rising forward to a flat striking nose, and a spur to the rear for the thumb.
HAMMER = (
    (-0.0057, -0.0033), (0.0, -0.007), (0.0061, -0.0033), (0.009, 0.0033), (0.0164, 0.0078),
    (0.0238, 0.007), (0.0295, 0.0049), (0.0328, 0.0086), (0.0303, 0.0143), (0.023, 0.0184),
    (0.0139, 0.0197), (0.0066, 0.018), (-0.0033, 0.0221), (-0.0139, 0.0262), (-0.0205, 0.0262),
    (-0.0197, 0.0221), (-0.0107, 0.0172), (-0.0041, 0.0123), (-0.0074, 0.0049),
)

# The pepperbox's brass frame seen from the side: a flat front against the barrel cluster, a
# top strap carrying the bar hammer, a rounded belly over the trigger and a tang that runs
# back into the grip.
PEPPERBOX_FRAME = (
    (-0.001, 0.0152), (-0.001, -0.013), (-0.004, -0.0165), (-0.012, -0.0185), (-0.026, -0.0185),
    (-0.036, -0.016), (-0.046, -0.012), (-0.055, -0.006), (-0.06, 0.002), (-0.057, 0.008),
    (-0.048, 0.0128), (-0.03, 0.0148), (-0.012, 0.0152),
)

# The bar hammer around its pivot, resting on the top cap: a round boss, a straight bar with a
# sight notch on top and a nose that drops onto the cap. No spur: only the trigger cocks it.
BAR_HAMMER = (
    (-0.0055, -0.003), (0.0, -0.0056), (0.0055, -0.003), (0.014, 0.0015), (0.028, 0.0055),
    (0.038, 0.0088), (0.0412, 0.0094), (0.0466, 0.0094), (0.0482, 0.0122), (0.0478, 0.0165),
    (0.0445, 0.0178), (0.03, 0.0152), (0.0165, 0.0118), (0.0145, 0.0098), (0.0125, 0.0114),
    (0.006, 0.0088), (-0.003, 0.006), (-0.0068, 0.0026),
)

# The bear rifle's flat left side plate on the round receiver: square at the front ring, a
# straight top and bottom and a tail that sweeps down into the wrist.
RIFLE_SIDE = (
    (-0.004, 0.0085), (-0.004, -0.0095), (-0.06, -0.0105), (-0.12, -0.0105), (-0.15, -0.012),
    (-0.172, -0.0175), (-0.181, -0.0145), (-0.168, -0.006), (-0.15, 0.0035), (-0.12, 0.0085),
    (-0.06, 0.009),
)

# The floorplate seen from below (forward, right): a long plate with its ends drawn to blunt
# points.
RIFLE_FLOOR = (
    (0.0, 0.0), (-0.006, 0.0068), (-0.02, 0.0095), (-0.08, 0.0095), (-0.094, 0.0075), (-0.1, 0.0),
    (-0.094, -0.0075), (-0.08, -0.0095), (-0.02, -0.0095), (-0.006, -0.0068),
)

# The big blade of the front sight on its ramp, seen from the side.
FRONT_SIGHT = (
    (-0.016, 0.0), (0.012, 0.0), (0.012, 0.0045), (0.004, 0.0062), (0.0035, 0.0125), (0.0005, 0.0132),
    (-0.002, 0.0062), (-0.016, 0.0022),
)

# The folding leaf of the rear sight standing up, with a V notch.
REAR_LEAF = (
    (-0.009, 0.0), (0.009, 0.0), (0.0085, 0.0075), (0.0065, 0.0095), (0.0018, 0.0095), (0.0, 0.0062),
    (-0.0018, 0.0095), (-0.0065, 0.0095), (-0.0085, 0.0075),
)


def bounds(outline):
    """(low forward, low up, width, height) of an outline."""
    xs, zs = [p[0] for p in outline], [p[1] for p in outline]
    return min(xs), min(zs), max(xs) - min(xs), max(zs) - min(zs)


def in_texture(outline):
    """The outline in 0..1 texture coordinates over its own bounds (as shapes.prism maps a
    carved face) and the aspect (width over height) of that picture."""
    x0, z0, width, height = bounds(outline)
    return [((x - x0) / width, (z - z0) / height) for x, z in outline], width / height
