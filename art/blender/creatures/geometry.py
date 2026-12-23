"""Mesh building: vertices with bone weights, lofted tubes, spikes, ribbons and rope rings,
then one Blender object skinned to the armature.

Every face carries per corner texture coordinates, so tubes share their seam vertices and
shade smooth. A vertex may carry its own normal: fur clumps and straw spikes take the
normal of the surface they grow from, so they light as one mass instead of as shards.
"""

import math

import bpy
from mathutils import Vector

X = Vector((1.0, 0.0, 0.0))
Y = Vector((0.0, 1.0, 0.0))
Z = Vector((0.0, 0.0, 1.0))


def frame(tangent, reference=X):
    """(side, up) across a tangent, side as close to `reference` (by default +X, the
    creature's right) as possible."""
    side = reference - tangent * reference.dot(tangent)
    if side.length < 0.2:
        side = Z.cross(tangent)
    side.normalize()
    return side, side.cross(tangent).normalized()


def weights_at(point, segments, sharp=4.0, keep=3):
    """Bone weights falling off with the distance to each bone segment."""
    scored = []
    for name, head, tail in segments:
        axis = tail - head
        along = max(0.0, min(1.0, (point - head).dot(axis) / max(axis.length_squared, 1e-9)))
        distance = (point - (head + axis * along)).length
        scored.append((1.0 / (distance + 0.02) ** sharp, name))
    scored.sort(reverse=True)
    kept = scored[:keep]
    total = sum(score for score, _ in kept)
    return {name: score / total for score, name in kept if score / total > 0.02}


def loft_point(rows, y, degrees):
    """A point on the egg section of a loft table (rows of y, centre height, half width,
    top, bottom; linear between rows) at y and an angle round it (0 = right side, 90 = top),
    and its outward direction."""
    centre, half, top, bottom = loft_section(rows, y)
    a = math.radians(degrees)
    lift = top if math.sin(a) >= 0 else bottom
    point = Vector((half * math.cos(a), y, centre + lift * math.sin(a)))
    out = Vector((math.cos(a) / max(half, 1e-3), 0.0, math.sin(a) / max(lift, 1e-3))).normalized()
    return point, out


def loft_section(rows, y):
    for first, second in zip(rows, rows[1:]):
        if first[0] <= y <= second[0]:
            s = (y - first[0]) / (second[0] - first[0])
            return [a + (b - a) * s for a, b in zip(first[1:], second[1:])]
    row = rows[0] if y < rows[0][0] else rows[-1]
    return list(row[1:])


class Surface:
    """The ring grid of a loft, to place spikes and tufts on it."""

    def __init__(self, points, normals, v_coords):
        self.points = points
        self.normals = normals
        self.v_coords = v_coords

    def at(self, ring, angle):
        """Position, normal and the ring parameter at a fractional ring and angle 0..1."""
        rings = len(self.points)
        sides = len(self.points[0])
        ring = max(0.0, min(rings - 1.001, ring))
        i = int(ring)
        fi = ring - i
        a = (angle % 1.0) * sides
        j = int(a) % sides
        fj = a - int(a)
        j2 = (j + 1) % sides

        def blend(grid):
            low = grid[i][j].lerp(grid[i][j2], fj)
            high = grid[i + 1][j].lerp(grid[i + 1][j2], fj)
            return low.lerp(high, fi)

        tangent = (self.points[i + 1][j] - self.points[i][j]).normalized()
        return blend(self.points), blend(self.normals).normalized(), tangent


class MeshData:
    def __init__(self):
        self.co = []
        self.normals = []
        self.weights = []
        self.faces = []
        self.materials = []

    def material(self, name):
        if name not in self.materials:
            self.materials.append(name)
        return self.materials.index(name)

    def vert(self, co, weights=None, normal=None):
        self.co.append(Vector(co))
        self.weights.append(dict(weights) if weights else {})
        self.normals.append(normal)
        return len(self.co) - 1

    def face(self, verts, uvs, material):
        self.faces.append((tuple(verts), tuple(tuple(uv) for uv in uvs), self.material(material)))

    def remap(self, first_face, uv, material=None):
        """Recomputes the materials (`material(centre, normal)` gives a name, or None to
        keep it) and then the texture coordinates (`uv(co, normal, material name)`) of the
        faces from `first_face` on."""
        for index in range(first_face, len(self.faces)):
            verts, uvs, slot = self.faces[index]
            if material is not None:
                centre = sum((self.co[v] for v in verts), Vector()) / len(verts)
                normal = sum(((self.normals[v] or Z) for v in verts), Vector()).normalized()
                name = material(centre, normal)
                slot = self.material(name) if name else slot
            uvs = tuple(uv(self.co[v], self.normals[v] or Z, self.materials[slot]) for v in verts)
            self.faces[index] = (verts, uvs, slot)

    def bind(self, start, segments, sharp=4.0, keep=3):
        """Weights for every vertex from `start` on that has none yet."""
        for index in range(start, len(self.co)):
            if not self.weights[index]:
                self.weights[index] = weights_at(self.co[index], segments, sharp, keep)

    def build(self, name, armature):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([tuple(c) for c in self.co], [], [f[0] for f in self.faces])
        layer = mesh.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", [c for f in self.faces for uv in f[1] for c in uv])
        mesh.polygons.foreach_set("material_index", [f[2] for f in self.faces])
        mesh.polygons.foreach_set("use_smooth", [True] * len(self.faces))
        for material in self.materials:
            mesh.materials.append(bpy.data.materials[material])
        mesh.update()
        normals = [tuple(n) if n is not None else tuple(v.normal) for n, v in zip(self.normals, mesh.vertices)]
        mesh.normals_split_custom_set_from_vertices(normals)
        item = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(item)
        groups = {}
        for index, weights in enumerate(self.weights):
            for bone, weight in weights.items():
                if bone not in groups:
                    groups[bone] = item.vertex_groups.new(name=bone)
                groups[bone].add([index], weight, "REPLACE")
        item.parent = armature
        item.modifiers.new("skin", "ARMATURE").object = armature
        return item


def loft(mesh, centers, sections, sides, material, u_span=(0.0, 1.0), v_scale=1.0, v_start=0.0,
         caps=(False, False), jitter=None, side=X):
    """A tube through `centers`. sections[i] = (half width, top, bottom): the ring is an egg
    whose upper half reaches `top` and lower half `bottom` along the ring's up direction.
    `jitter(i, j)` may return a radial scale for ragged rings; `side` turns the rings (the
    width lies along it). Returns the Surface."""
    count = len(centers)
    rings = []
    points = []
    v_coords = []
    travelled = v_start
    for i, centre in enumerate(centers):
        before = centers[max(0, i - 1)]
        after = centers[min(count - 1, i + 1)]
        across, up = frame((after - before).normalized(), side)
        if i > 0:
            travelled += (centre - centers[i - 1]).length * v_scale
        v_coords.append(travelled)
        half, top, bottom = sections[i]
        ring = []
        ring_points = []
        for j in range(sides):
            angle = 2.0 * math.pi * j / sides
            lift = math.sin(angle)
            scale = jitter(i, j) if jitter else 1.0
            point = centre + (across * half * math.cos(angle) + up * (top if lift >= 0 else bottom) * lift) * scale
            ring.append(mesh.vert(point))
            ring_points.append(point)
        rings.append(ring)
        points.append(ring_points)
    u0, u1 = u_span
    for i in range(count - 1):
        for j in range(sides):
            k = j + 1
            uv_a = u0 + (u1 - u0) * j / sides
            uv_b = u0 + (u1 - u0) * k / sides
            mesh.face((rings[i][j], rings[i + 1][j], rings[i + 1][k % sides], rings[i][k % sides]),
                      ((uv_a, v_coords[i]), (uv_a, v_coords[i + 1]), (uv_b, v_coords[i + 1]), (uv_b, v_coords[i])),
                      material)
    for end, ring, centre, v in ((0, rings[0], centers[0], v_coords[0]), (1, rings[-1], centers[-1], v_coords[-1])):
        if not caps[end]:
            continue
        middle = mesh.vert(centre)
        for j in range(sides):
            pair = (ring[j], ring[(j + 1) % sides]) if end else (ring[(j + 1) % sides], ring[j])
            mesh.face((pair[0], pair[1], middle), ((u0, v), (u1, v), ((u0 + u1) / 2, v + 0.05)), material)
    normals = []
    for i in range(count):
        row = []
        for j in range(sides):
            along = points[min(count - 1, i + 1)][j] - points[max(0, i - 1)][j]
            around = points[i][(j + 1) % sides] - points[i][j - 1]
            normal = along.cross(around)
            row.append(normal.normalized() if normal.length > 1e-9 else Z.copy())
            mesh.normals[rings[i][j]] = row[-1]
        normals.append(row)
    return Surface(points, normals, v_coords)


def spike(mesh, base, direction, length, width, material, uv_base, uv_tip, flat=None, sides=3,
          thickness=0.4, weights=None, normal=None, tip_weights=None):
    """A thin open pyramid from `base` along `direction`: a straw stalk or a fur clump.
    `flat` is the wide axis of the base; the other axis is `thickness` times as wide."""
    d = direction.normalized()
    wide = (flat if flat is not None else frame(d)[0]).copy()
    wide = (wide - d * wide.dot(d))
    wide = wide.normalized() if wide.length > 1e-6 else frame(d)[0]
    narrow = d.cross(wide)
    corners = []
    for k in range(sides):
        angle = 2.0 * math.pi * k / sides
        offset = wide * math.cos(angle) * width + narrow * math.sin(angle) * width * thickness
        corners.append(mesh.vert(base + offset, weights, normal))
    tip = mesh.vert(base + d * length, tip_weights or weights, normal)
    u, v = uv_base
    for k in range(sides):
        a = corners[k]
        b = corners[(k + 1) % sides]
        mesh.face((a, b, tip), ((u, v), (u + 0.02, v), uv_tip), material)
    return tip


def ribbon(mesh, points, side, widths, material, u_span, v_span, weights, normal=None):
    """A flat strip through `points` (top to bottom), `side` across it; torn at the end."""
    rows = []
    count = len(points)
    for i, point in enumerate(points):
        half = side * widths[i] * 0.5
        tear = (0.0, 0.0) if i < count - 1 else (-0.05, 0.04)
        left = mesh.vert(point - half + Z * tear[0], weights[i], normal)
        right = mesh.vert(point + half + Z * tear[1], weights[i], normal)
        rows.append((left, right))
    u0, u1 = u_span
    for i in range(count - 1):
        va = v_span[0] + (v_span[1] - v_span[0]) * i / (count - 1)
        vb = v_span[0] + (v_span[1] - v_span[0]) * (i + 1) / (count - 1)
        (a, b), (c, d) = rows[i], rows[i + 1]
        mesh.face((a, c, d, b), ((u0, va), (u0, vb), (u1, vb), (u1, va)), material)


def rope_ring(mesh, centre, axis, radius, thickness, material, u_span, weights=None,
              segments=10, sides=5, squash=(1.0, 1.0), side=X):
    """A rope tied around something: a thin torus around `axis` through `centre`, squashed
    along `side` (the reference of the ring's frame, as in `loft`) and across it."""
    axis = axis.normalized()
    side, up = frame(axis, side)
    rings = []
    for s in range(segments):
        angle = 2.0 * math.pi * s / segments
        out = side * math.cos(angle) * squash[0] + up * math.sin(angle) * squash[1]
        middle = centre + out * radius
        out_dir = out.normalized()
        ring = []
        for k in range(sides):
            turn = 2.0 * math.pi * k / sides
            point = middle + (out_dir * math.cos(turn) + axis * math.sin(turn)) * thickness
            ring.append(mesh.vert(point, weights))
        rings.append(ring)
    u0, u1 = u_span
    for s in range(segments):
        nxt = (s + 1) % segments
        va = s / segments * 4.0
        vb = (s + 1) / segments * 4.0
        for k in range(sides):
            k2 = (k + 1) % sides
            ua = u0 + (u1 - u0) * k / sides
            ub = u0 + (u1 - u0) * (k + 1) / sides
            mesh.face((rings[s][k], rings[s][k2], rings[nxt][k2], rings[nxt][k]),
                      ((ua, va), (ub, va), (ub, vb), (ua, vb)), material)
