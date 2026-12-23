"""Solid pieces as bmesh objects, built around their own origin with texture coordinates in
metres. Face material index 0 is the main surface, 1 the worn edge (bevels, rims), 2 a third
surface where a piece names one (a carved face, a cuff band).
"""

import math

import bmesh
from mathutils import Matrix, Vector

MAIN, EDGE, THIRD = 0, 1, 2


def frame(at=(0, 0, 0), turn=(0, 0, 0)):
    """A placement: turn in degrees about x, then y, then z, then a move."""
    x, y, z = (math.radians(a) for a in turn)
    spin = Matrix.Rotation(z, 4, "Z") @ Matrix.Rotation(y, 4, "Y") @ Matrix.Rotation(x, 4, "X")
    return Matrix.Translation(at) @ spin


def aim(start, end, up=(0, 0, 1)):
    """A placement at `start` whose +y runs to `end` and whose +z leans to `up`."""
    start, end = Vector(start), Vector(end)
    ahead = (end - start).normalized()
    side = ahead.cross(Vector(up))
    if side.length < 1e-6:
        side = ahead.orthogonal()
    side.normalize()
    top = side.cross(ahead)
    turn = Matrix((side, ahead, top)).transposed().to_4x4()
    return Matrix.Translation(start) @ turn


def box(size, bevel=0.004, segments=2):
    """A box centred on the origin; its bevel faces are worn edges."""
    piece = bmesh.new()
    bmesh.ops.create_cube(piece, size=1.0)
    bmesh.ops.scale(piece, vec=size, verts=piece.verts)
    if bevel > 0:
        made = bmesh.ops.bevel(
            piece, geom=piece.edges[:], offset=min(bevel, min(size) * 0.45), segments=segments,
            profile=0.6, affect="EDGES", clamp_overlap=True,
        )
        for face in made["faces"]:
            face.material_index = EDGE
    _box_uv(piece)
    return piece


def lathe(profile, sides=16, edge_rows=(), third_rows=(), squash=(1.0, 1.0)):
    """Turns (radius, y) points around +y. Radius 0 closes an end. Rows listed in edge_rows
    (index of the band between point i and i + 1) are worn edges, third_rows the third surface.
    Texture: u around the piece in metres, v along it in metres."""
    piece = bmesh.new()
    uv = piece.loops.layers.uv.verify()
    rings, run = [], [0.0]
    for index, (radius, y) in enumerate(profile):
        if index:
            before = profile[index - 1]
            run.append(run[-1] + math.hypot(radius - before[0], y - before[1]))
        if radius < 1e-7:
            rings.append([piece.verts.new((0, y, 0))])
            continue
        rings.append([
            piece.verts.new((
                math.cos(2 * math.pi * s / sides) * radius * squash[0], y,
                math.sin(2 * math.pi * s / sides) * radius * squash[1]))
            for s in range(sides)
        ])
    around = max(p[0] for p in profile) * 2 * math.pi
    for index in range(len(rings) - 1):
        low, high = rings[index], rings[index + 1]
        for s in range(sides):
            after = (s + 1) % sides
            corners = [
                (low[s % len(low)], s, index), (high[s % len(high)], s, index + 1),
                (high[after % len(high)], s + 1, index + 1), (low[after % len(low)], s + 1, index),
            ]
            unique = []
            for corner in corners:
                if corner[0] not in [u[0] for u in unique]:
                    unique.append(corner)
            if len(unique) < 3:
                continue
            face = piece.faces.new([u[0] for u in unique])
            face.material_index = EDGE if index in edge_rows else THIRD if index in third_rows else MAIN
            for loop, corner in zip(face.loops, unique):
                loop[uv].uv = (corner[1] / sides * around, run[corner[2]])
    return piece


def capsule(length, r0, r1=None, sides=10, caps=3, squash=(1.0, 1.0)):
    """A tapered rod from y = 0 to y = length with round ends."""
    r1 = r0 if r1 is None else r1
    profile = [(0.0, -r0)]
    for step in range(1, caps + 1):
        a = math.pi / 2 * step / caps
        profile.append((math.sin(a) * r0, -math.cos(a) * r0))
    for step in range(caps - 1, -1, -1):
        a = math.pi / 2 * step / caps
        profile.append((math.sin(a) * r1, length + math.cos(a) * r1))
    return lathe(profile, sides, squash=squash)


def ellipsoid(radii, sides=12, rings=7):
    """An egg shape: radii along x, y, z."""
    profile = [(math.sin(math.pi * r / rings), -math.cos(math.pi * r / rings)) for r in range(rings + 1)]
    piece = lathe([(max(a, 0.0), b) for a, b in profile], sides)
    bmesh.ops.scale(piece, vec=radii, verts=piece.verts)
    return piece


def tube(points, radii, sides=12, edge_rows=(), third_rows=(), up=(0, 0, 1)):
    """A rod along a path of points, one radius per point, closed at both ends."""
    points = [Vector(p) for p in points]
    piece = bmesh.new()
    uv = piece.loops.layers.uv.verify()
    rings, runs, run = [], [], 0.0
    for index, point in enumerate(points):
        ahead = (points[min(index + 1, len(points) - 1)] - points[max(index - 1, 0)]).normalized()
        side = ahead.cross(Vector(up))
        if side.length < 1e-6:
            side = ahead.orthogonal()
        side.normalize()
        top = side.cross(ahead)
        if index:
            run += (point - points[index - 1]).length
        runs.append(run)
        rings.append([
            piece.verts.new(point + (side * math.cos(a) + top * math.sin(a)) * radii[index])
            for a in (2 * math.pi * s / sides for s in range(sides))
        ])
    around = 2 * math.pi * max(radii)
    for index in range(len(rings) - 1):
        for s in range(sides):
            after = (s + 1) % sides
            face = piece.faces.new([rings[index][s], rings[index + 1][s], rings[index + 1][after], rings[index][after]])
            face.material_index = EDGE if index in edge_rows else THIRD if index in third_rows else MAIN
            marks = [(s, runs[index]), (s, runs[index + 1]), (s + 1, runs[index + 1]), (s + 1, runs[index])]
            for loop, (u, v) in zip(face.loops, marks):
                loop[uv].uv = (u / sides * around, v)
    for ring in (rings[0], rings[-1][::-1]):
        cap = piece.faces.new(ring)
        cap.material_index = EDGE
        for loop in cap.loops:
            loop[uv].uv = (loop.vert.co.x, loop.vert.co.z)
    return piece


def loft(sections, sides=16, power=2.6, domes=(0.0, 0.0)):
    """A soft slab along +y through (y, half width, half thickness, z offset) sections: each
    ring a superellipse (power 2 an ellipse, higher squarer), the ends closed by domes that
    reach `domes` beyond the first and last section."""
    piece = bmesh.new()
    uv = piece.loops.layers.uv.verify()
    rings = []
    for y, half_width, half_thickness, z in sections:
        ring = []
        for step in range(sides):
            a = 2 * math.pi * step / sides
            c, s = math.cos(a), math.sin(a)
            x = half_width * math.copysign(abs(c) ** (2 / power), c)
            ring.append(piece.verts.new((x, y, z + half_thickness * math.copysign(abs(s) ** (2 / power), s))))
        rings.append(ring)
    around = 2 * math.pi * max(sec[1] for sec in sections)
    for index in range(len(rings) - 1):
        for step in range(sides):
            after = (step + 1) % sides
            face = piece.faces.new([rings[index][step], rings[index + 1][step], rings[index + 1][after], rings[index][after]])
            marks = [(step, sections[index][0]), (step, sections[index + 1][0]),
                     (step + 1, sections[index + 1][0]), (step + 1, sections[index][0])]
            for loop, (u, v) in zip(face.loops, marks):
                loop[uv].uv = (u / sides * around, v)
    for ring, section, dome, way in ((rings[0], sections[0], domes[0], -1), (rings[-1], sections[-1], domes[1], 1)):
        tip = piece.verts.new((0, section[0] + dome * way, section[3]))
        for step in range(sides):
            corners = [ring[step], ring[(step + 1) % sides], tip]
            face = piece.faces.new(corners if way > 0 else corners[::-1])
            for loop in face.loops:
                loop[uv].uv = (loop.vert.co.x, loop.vert.co.y)
    bmesh.ops.recalc_face_normals(piece, faces=piece.faces)
    return piece


def prism(outline, depth, bevel=0.0, carved=False):
    """An outline of (x, z) points pushed `depth` along y, centred. With carved, the two flat
    faces are the third surface, mapped once over the outline's bounds (a picture on them)."""
    piece = bmesh.new()
    front = [piece.verts.new((x, -depth / 2, z)) for x, z in outline]
    face = piece.faces.new(front)
    made = bmesh.ops.extrude_face_region(piece, geom=[face])
    moved = [v for v in made["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.translate(piece, vec=(0, depth, 0), verts=moved)
    bmesh.ops.recalc_face_normals(piece, faces=piece.faces)
    flats = {f for f in piece.faces if abs(f.normal.y) > 0.99}
    if bevel > 0:
        done = bmesh.ops.bevel(piece, geom=piece.edges[:], offset=bevel, segments=2,
                               profile=0.6, affect="EDGES", clamp_overlap=True)
        for f in done["faces"]:
            f.material_index = EDGE
    _box_uv(piece)
    if carved:
        uv = piece.loops.layers.uv.verify()
        xs, zs = [p[0] for p in outline], [p[1] for p in outline]
        for f in piece.faces:
            if abs(f.normal.y) > 0.99 and f.material_index == MAIN and (f in flats or bevel > 0):
                f.material_index = THIRD
                for loop in f.loops:
                    u = (loop.vert.co.x - min(xs)) / (max(xs) - min(xs))
                    loop[uv].uv = (u if f.normal.y < 0 else 1 - u, (loop.vert.co.z - min(zs)) / (max(zs) - min(zs)))
    return piece


def _box_uv(piece):
    """Box projection in metres; v (the grain of wood and brushed metal) runs along the
    longest side of the piece, as on turned and lofted pieces."""
    uv = piece.loops.layers.uv.verify()
    low = [min(v.co[i] for v in piece.verts) for i in range(3)]
    size = [max(v.co[i] for v in piece.verts) - low[i] for i in range(3)]
    piece.normal_update()
    for face in piece.faces:
        normal = [abs(c) for c in face.normal]
        flat = normal.index(max(normal))
        axes = [i for i in range(3) if i != flat]
        if size[axes[0]] > size[axes[1]]:
            axes.reverse()
        for loop in face.loops:
            loop[uv].uv = (loop.vert.co[axes[0]], loop.vert.co[axes[1]])
