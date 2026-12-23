"""Vertex grids for the striga's face and cloth: faces between rows of vertices, smooth
normals worked out from the neighbours (so folds and cheekbones catch the light), and the
egg-shaped rings of a lofted body for cloth laid over it."""

import math

from . import geometry as g


def sheet(mesh, grid, uvs, material, skip=None, flip=False):
    """Faces between rows of vertex indices; `uvs[i][j]` per vertex; `skip(i, j)` leaves a
    face out (openings). A closed ring repeats its first vertex position at the end, so the
    texture runs on across the seam."""
    for i in range(len(grid) - 1):
        for j in range(len(grid[0]) - 1):
            if skip is not None and skip(i, j):
                continue
            corners = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
            if flip:
                corners.reverse()
            mesh.face(tuple(grid[a][b] for a, b in corners), tuple(uvs[a][b] for a, b in corners), material)


def grid_normals(mesh, grid):
    """Smooth normals of a vertex grid from its neighbours, each turned to the side of the
    rough normal its vertex was made with. A row whose ends meet wraps round."""
    rows = len(grid)
    columns = len(grid[0])
    for i in range(rows):
        closed = (mesh.co[grid[i][0]] - mesh.co[grid[i][-1]]).length < 1e-6
        for j in range(columns):
            down = mesh.co[grid[min(rows - 1, i + 1)][j]] - mesh.co[grid[max(0, i - 1)][j]]
            if closed:
                after = grid[i][1] if j == columns - 1 else grid[i][j + 1]
                before = grid[i][-2] if j == 0 else grid[i][j - 1]
            else:
                after = grid[i][min(columns - 1, j + 1)]
                before = grid[i][max(0, j - 1)]
            normal = down.cross(mesh.co[after] - mesh.co[before])
            if normal.length < 1e-9:
                continue
            normal.normalize()
            rough = mesh.normals[grid[i][j]]
            if rough is not None and normal.dot(rough) < 0.0:
                normal = -normal
            mesh.normals[grid[i][j]] = normal


def ring_point(centers, sections, index, degrees, grow=0.0):
    """A point on ring `index` of a loft through `centers` with egg `sections` (as in
    `geometry.loft`: 0 degrees the right side, 90 the ring's up side), pushed `grow` metres
    further out; and its outward direction."""
    before = centers[max(0, index - 1)]
    after = centers[min(len(centers) - 1, index + 1)]
    across, up = g.frame((after - before).normalized())
    half, top, bottom = sections[index]
    a = math.radians(degrees)
    lift = top if math.sin(a) >= 0 else bottom
    out = (across * (math.cos(a) / half) + up * (math.sin(a) / lift)).normalized()
    point = centers[index] + across * (half * math.cos(a)) + up * (lift * math.sin(a)) + out * grow
    return point, out


def push_out(point, centers, sections, clearance):
    """`point` moved straight out of a loft of egg rings (as `ring_point`) until it is
    `clearance` metres outside it, for cloth laid over a body; unchanged if already outside.
    Each segment also claims points a little past its ends, so none slip through at a bend."""
    for i in range(len(centers) - 1):
        a, b = centers[i], centers[i + 1]
        axis = b - a
        t = (point - a).dot(axis) / axis.length_squared
        if not -0.3 <= t <= 1.3:
            continue
        t = max(0.0, min(1.0, t))
        centre = a + axis * t
        half, top, bottom = (p + (q - p) * t for p, q in zip(sections[i], sections[i + 1]))
        across, up = g.frame(axis.normalized())
        offset = point - centre
        offset -= axis.normalized() * offset.dot(axis.normalized())
        x, y = offset.dot(across), offset.dot(up)
        lift = top if y >= 0 else bottom
        reach = math.hypot(x, y)
        if reach < 1e-9:
            continue
        egg = 1.0 / math.sqrt((x / reach / half) ** 2 + (y / reach / lift) ** 2)
        if reach < egg + clearance:
            point = point + offset * ((egg + clearance) / reach - 1.0)
    return point
