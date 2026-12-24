"""Obscura 0.2 — The Shroud Binder, an original funerary horror sculpture.

Blender 5.3.1, no external dependencies. Background only: construction clears
the current scene. Game coordinates throughout: X right, Y up, +Z viewer.

  /Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
      --threads 4 --python-exit-code 1 --python art/warden.py -- \
      --output /absolute/path/warden-original/warden.glb \
      --preview-dir /absolute/path/warden-original --portrait

Default output is assets/warden.glb; --output also selects the file for preview.
The editable art/warden_02.blend is
created ONLY if missing; neither an existing 0.2 blend nor art/warden.blend
is overwritten. Preview-only chapel, cameras and lights are added after export.
The old porcelain-mask construction has deliberately been removed.
"""

import argparse
import json
import math
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree


ROOT = Path(__file__).resolve().parents[1]
TAU = math.tau
HEAD_PIVOT = (-.025, 1.365, -1.205)
BODY_PIVOT = (.025, 1.085, -1.340)
FPS, DURATION = 24, 20
FIRST, LAST = 1, FPS * DURATION + 1


def xyz(p):
    return (p[0], -p[2], p[1])


def game(p):
    return (p[0], p[2], -p[1])


def lerp(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def gaussian(x, mean, width):
    return math.exp(-((x - mean) / width) ** 2)


def drape_path(points, steps=3):
    """Round the cloth's section changes while retaining the authored silhouette."""
    result = []
    for i in range(len(points) - 1):
        a, b = points[max(0, i - 1)], points[i]
        c, d = points[i + 1], points[min(len(points) - 1, i + 2)]
        for j in range(steps):
            t = j / steps
            result.append(tuple(.5 * (2 * q + (-p + r) * t +
                                (2 * p - 5 * q + 4 * r - s) * t * t +
                                (-p + 3 * q - 3 * r + s) * t ** 3)
                                for p, q, r, s in zip(a, b, c, d)))
    return result + [points[-1]]


def color(hex_color):
    def linear(c):
        return c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
    return tuple(linear(int(hex_color[i:i + 2], 16) / 255) for i in (0, 2, 4))


def material(name, hex_color, rough=.92, metal=0, emission=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    rgb = color(hex_color)
    shader.inputs["Base Color"].default_value = (*rgb, 1)
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    shader.inputs["Emission Color"].default_value = (0, 0, 0, 1)
    shader.inputs["Emission Strength"].default_value = 0
    if emission:
        shader.inputs["Emission Color"].default_value = (*rgb, 1)
        shader.inputs["Emission Strength"].default_value = emission
    mat.diffuse_color = (*rgb, 1)
    return mat


class Sculpture:
    """Hand-shaped polygon panels and sections, batched by animation ownership."""

    def __init__(self, name, mats):
        self.name, self.mats = name, mats
        self.v, self.f, self.mi, self.sm = [], [], [], []

    def vertex(self, point):
        self.v.append(tuple(point))
        return len(self.v) - 1

    def face(self, ids, mat=0, smooth=False):
        self.f.append(tuple(ids))
        self.mi.append(mat)
        self.sm.append(smooth)

    def patch(self, points, faces, mat=0, smooth=False):
        start = len(self.v)
        self.v.extend(tuple(p) for p in points)
        for face in faces:
            self.face([start + i for i in face], mat, smooth)

    def tube(self, points, radii, mat=0, sides=6, smooth=False, flatten=1):
        closed = math.dist(points[0], points[-1]) < 1e-7
        if closed:
            points = points[:-1]
            if isinstance(radii, (list, tuple)):
                radii = radii[:-1]
        loops = []
        for i, point in enumerate(points):
            before = (i - 1) % len(points) if closed else max(0, i - 1)
            after = (i + 1) % len(points) if closed else min(len(points) - 1, i + 1)
            tangent = (Vector(points[after]) - Vector(points[before])).normalized()
            ref = Vector((0, 1, 0))
            if abs(tangent.dot(ref)) > .94:
                ref = Vector((0, 0, 1))
            u = tangent.cross(ref).normalized()
            v = tangent.cross(u).normalized()
            radius = radii[i] if isinstance(radii, (list, tuple)) else radii
            loop = []
            for j in range(sides):
                angle = TAU * j / sides
                p = Vector(point) + radius * (u * math.cos(angle) +
                                              v * math.sin(angle) * flatten)
                loop.append(self.vertex(p))
            loops.append(loop)
        following = loops[1:] + loops[:1] if closed else loops[1:]
        for a, b in zip(loops, following):
            for j in range(sides):
                self.face((a[j], a[(j + 1) % sides],
                           b[(j + 1) % sides], b[j]), mat, smooth)
        if not closed:
            self.face(tuple(reversed(loops[0])), mat)
            self.face(loops[-1], mat)

    def object(self, parent, pivot=(0, 0, 0), transform=None):
        points = [transform(p) if transform else p for p in self.v]
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([xyz(tuple(a - b for a, b in zip(p, pivot)))
                         for p in points], [], self.f)
        for mat in self.mats:
            mesh.materials.append(mat)
        mesh.update()
        ob = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(ob)
        ob.parent = parent
        for poly, mat, smooth in zip(mesh.polygons, self.mi, self.sm):
            poly.material_index = mat
            poly.use_smooth = smooth
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        if self.name == "Warden02_WitheredFace":
            # Eyelids share the anatomical grid's exact cut boundary, not a
            # floating oval overlay. Weld it to share the sculpted skin normals.
            bpy.ops.mesh.remove_doubles(threshold=.000001)
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        ob.select_set(False)
        return ob


def empty(name, point, parent=None):
    ob = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(ob)
    ob.location = xyz(point)
    ob.parent = parent
    return ob


def head_space(p):
    """Head thrust forward, pitched down and canted away from the raised shoulder."""
    x, y, z = p
    roll, pitch = .145, .105
    x, y = x * math.cos(roll) - y * math.sin(roll), x * math.sin(roll) + y * math.cos(roll)
    y, z = y * math.cos(pitch) - z * math.sin(pitch), y * math.sin(pitch) + z * math.cos(pitch)
    return (x - .062, y + 1.555, z - 1.015)


def mouth_y(x):
    q = max(-1, min(1, (x + .008) / .050))
    return -.132 + (-.001 * q - .0015 * q * q) * gaussian(x, -.008, .065)


def skin_z(x, y):
    # Intersecting malar, maxillary and nasal planes replace the rounded bumps.
    # The cheek ridge runs obliquely into the temple; its underside falls away
    # into the buccal hollow instead of making a pair of spherical cheekbones.
    ax = abs(x)
    z = .021 - .39 * ax
    ridge_y = -.019 + .66 * (ax - .070)
    malar = max(0, 1 - abs(y - ridge_y) / (.024 if y > ridge_y else .055))
    malar *= max(0, min(1, (ax - .039) / .025, (.151 - ax) / .022))
    z += .049 * malar
    z -= .037 * max(0, 1 - abs(ax - .082) / .044) * max(0, 1 - abs(y + .087) / .067)
    z -= .036 * gaussian(ax, .063, .035) * gaussian(y, .064, .030)
    z -= .016 * max(0, 1 - abs(ax - .129) / .025) * gaussian(y, .078, .060)
    z += .018 * max(0, 1 - abs(ax - .060) / .053) * max(0, 1 - abs(y - .105) / .024)
    # A long knife-edged bridge, hooked tip and steep underside; no nose sphere.
    profile = [(-.100, .0, .020), (-.083, .032, .027), (-.065, .116, .023),
               (-.043, .109, .020), (.005, .087, .016), (.065, .060, .013),
               (.113, .014, .016), (.150, .0, .022)]
    for (ya, za, wa), (yb, zb, wb) in zip(profile, profile[1:]):
        if ya <= y <= yb:
            t = (y - ya) / (yb - ya)
            center = -.008 - .025 * max(0, -y)
            z += (za + (zb - za) * t) * max(0, 1 - abs(x - center) / (wa + (wb - wa) * t))
            break
    lip = y - mouth_y(x)
    z += .004 * gaussian(x, -.008, .039) * gaussian(lip, .008, .007)
    z -= .007 * gaussian(x, -.008, .048) * gaussian(lip, 0, .003)
    z += .005 * gaussian(x, -.008, .037) * gaussian(lip, -.009, .008)
    z += .022 * max(0, 1 - abs(x + .014) / .048) * max(0, 1 - abs(y + .180) / .037)
    fold_x = .030 + max(0, -.045 - y) * .30
    z -= .007 * gaussian(ax, fold_x, .009) * gaussian(y, -.090, .042)
    for side in (-1, 1):
        z -= .007 * gaussian(x, -.010 + side * .018, .005) * gaussian(y, -.074, .005)
    return z


def anatomy(skin):
    ys = [.215, .180, .145, .115, .091, .080, .069, .056, .043,
          .025, -.005, -.035, -.065, -.095, -.125, -.155, -.185, -.211]
    widths = [.079, .112, .137, .147, .146, .145, .144, .143, .143,
              .142, .140, .128, .108, .096, .087, .079, .056, .026]
    columns = [-1, -.86, -.74, -.62, -.53, -.44, -.33, -.23, -.13,
               0, .13, .23, .33, .44, .53, .62, .74, .86, 1]
    # Put sections on anatomical plane changes, not a dense smooth oval grid.
    # The mouth seam belongs to this surface, never to an overlaid decal.
    samples = sorted(set(ys + [.105, -.019, -.043, -.054, -.065, -.074, -.083,
                              -.112, -.126, -.130, -.134, -.138, -.145]),
                      reverse=True)
    samples = [a + (b - a) * j / math.ceil((a - b) / .016)
                for a, b in zip(samples, samples[1:])
               for j in range(math.ceil((a - b) / .016))] + [samples[-1]]
    dense_widths = []
    for y in samples:
        i = next(i for i in range(len(ys) - 1) if ys[i] >= y >= ys[i + 1])
        t = (ys[i] - y) / (ys[i] - ys[i + 1])
        dense_widths.append(widths[i] + (widths[i + 1] - widths[i]) * t)
    columns = sorted(set(columns + [-.18, -.08, -.055, .055, .08, .18]))
    rows = []
    for y, width in zip(samples, dense_widths):
        row = []
        for u in columns:
            if .043 < y < .080 and .23 < abs(u) < .62:
                row.append(None)
                continue
            x = u * width
            yy = y + .001 * math.sin(u * 8 + y * 30) * abs(u)
            yy += (mouth_y(x) + .132) * gaussian(y, -.132, .025)
            row.append(skin.vertex((x, yy, skin_z(x, yy))))
        rows.append(row)
    for row in range(len(rows) - 1):
        for i in range(len(columns) - 1):
            u = (columns[i] + columns[i + 1]) / 2
            x = u * (dense_widths[row] + dense_widths[row + 1]) / 2
            y = (samples[row] + samples[row + 1]) / 2
            if .043 < y < .080 and .23 < abs(u) < .62:
                continue  # Refined exact cut boundary is shared with the eyelids.
            ids = (rows[row][i], rows[row][i + 1],
                   rows[row + 1][i + 1], rows[row + 1][i])
            # Broad, anatomically placed discoloration, never checkerboard cells.
            mat = 1 if abs(x) > .125 and .09 < y < .18 else 0
            q = (x + .008) / .046
            if abs(q) < 1 and abs(y + .132) < .0007 + .002 * (1 - q * q):
                mat = 2
            if any(((x - (-.010 + side * .018)) / .0055) ** 2 +
                   ((y + .074) / .004) ** 2 < 1 for side in (-1, 1)):
                mat = 2
            skin.face(ids, mat, True)
    backs = []
    for row, (y, width) in enumerate(zip(samples, dense_widths)):
        loop = [rows[row][-1]]
        for i in range(1, 12):
            a = math.pi * i / 12
            loop.append(skin.vertex((width * math.cos(a), y,
                                     -.022 - .139 * math.sin(a))))
        loop.append(rows[row][0])
        backs.append(loop)
    for a, b in zip(backs, backs[1:]):
        for i in range(12):
            skin.face((a[i], a[i + 1], b[i + 1], b[i]), 0, True)
    skin.face(rows[0] + backs[0][1:-1], 0)
    skin.face(rows[-1] + backs[-1][1:-1], 0)
    boundaries = {}
    for side in (-1, 1):
        boundaries[side] = [
            skin.v[rows[j][i]] for j, y in enumerate(samples) for i, u in enumerate(columns)
            if side * u > 0 and
            ((y in (.080, .043) and .23 - 1e-8 <= abs(u) <= .62 + 1e-8) or
             (.043 < y < .080 and abs(abs(u) - .23) < 1e-8) or
             (.043 < y < .080 and abs(abs(u) - .62) < 1e-8))]
    return boundaries


def eyes(orbital, eyeballs, boundaries):
    for side, cy, radius in ((-1, .059, .0105), (1, .065, .0100)):
        cx = side * .062
        boundary = sorted(boundaries[side], key=lambda p: math.atan2(p[1] - cy, p[0] - cx))
        n = len(boundary)
        rings = []
        for t in (0, .58, 1):
            ring = []
            for outer in boundary:
                a = math.atan2(outer[1] - cy, outer[0] - cx)
                inner_x = cx + .024 * math.cos(a)
                inner_y = cy + .0090 * math.sin(a) * abs(math.sin(a)) ** .5
                inner_y += side * .05 * (inner_x - cx)
                inner = (inner_x, inner_y, -.0215)
                p = lerp(outer, inner, t)
                ring.append(orbital.vertex(p))
            rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for i in range(n):
                orbital.face((a[i], a[(i + 1) % n],
                              b[(i + 1) % n], b[i]), 0, True)
        # A black recess behind the lids; no flat luminous eye decals.
        n = 16
        dark = []
        for i in range(n):
            a = TAU * i / n
            dark.append(eyeballs.vertex((cx + .026 * math.cos(a),
                                          cy + .014 * math.sin(a), -.060)))
        pole = eyeballs.vertex((cx, cy, -.068))
        for i in range(n):
            eyeballs.face((dark[i], dark[(i + 1) % n], pole), 0)
        iris = []
        for r in (1, .72, .29):
            ring = []
            for i in range(n):
                a = TAU * i / n
                ring.append(eyeballs.vertex((cx + radius * r * math.cos(a),
                                             cy + radius * .88 * r * math.sin(a),
                                             -.034 + .0045 * (1 - r * r))))
            iris.append(ring)
        for row, (a, b) in enumerate(zip(iris, iris[1:])):
            for i in range(n):
                # Irregular dark radial iris fibres keep the amber living and dull.
                mat = 1 if row == 0 or i % 7 in (1, 2) else 2
                eyeballs.face((a[i], a[(i + 1) % n],
                               b[(i + 1) % n], b[i]), mat, True)
        # Pupil is real opaque geometry in front of the iris, visibly not emissive.
        pupil = []
        for i in range(n):
            a = TAU * i / n
            pupil.append(eyeballs.vertex((cx + .0016 * math.cos(a),
                                          cy + .0037 * math.sin(a), -.0288)))
        eyeballs.face(pupil, 0)


def shroud(hood, frays):
    border = [(-.229, -.244, .024), (-.265, -.060, .052),
              (-.249, .140, .091), (-.170, .260, .112),
              (-.066, .299, .116), (.072, .264, .107),
              (.206, .174, .083), (.239, .047, .058),
              (.213, -.134, .030), (.157, -.283, -.008),
              (-.030, -.305, -.020)]
    edge = []
    for a, b in zip(border, border[1:] + border[:1]):
        edge.extend(lerp(a, b, j / 2) for j in range(2))
    loops = []
    for row, (scale, depth, rise) in enumerate(
            ((1, 0, 0), (1.11, -.045, .008), (1.18, -.164, .034),
             (.94, -.310, .037), (.35, -.398, .020))):
        loop = []
        for i, (x, y, z) in enumerate(edge):
            fold = (.009 if i % 2 else -.005) * (1 if row < 2 else 1.8)
            loop.append(hood.vertex((x * scale + fold, y * scale + rise,
                                     z * (1 - row / 5) + depth)))
        loops.append(loop)
    n = len(edge)
    for row, (a, b) in enumerate(zip(loops, loops[1:])):
        for i in range(n):
            hood.face((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]),
                      1 if i % 9 == 0 else 0, False)
    hood.face(loops[-1], 0)
    inner = []
    for x, y, z in edge:
        inner.append(hood.vertex((x * .91, y * .92, z - .041)))
    for i in range(n):
        hood.face((loops[0][i], loops[0][(i + 1) % n],
                   inner[(i + 1) % n], inner[i]), 2, False)
    # Overhanging funeral veil. The hem is torn and oblique, never a neat oval rim.
    xs = [-.225, -.193, -.160, -.127, -.096, -.066, -.035, -.005,
          .028, .060, .092, .125, .158, .190, .218]
    top = [.180, .207, .236, .246, .257, .260, .257, .251,
           .245, .233, .222, .211, .191, .177, .158]
    hem = [.070, .091, .105, .135, .121, .146, .129, .151,
           .130, .145, .115, .121, .099, .071, .063]
    rows = []
    for j in range(4):
        t = j / 3
        row = []
        for i, x in enumerate(xs):
            y = top[i] * (1 - t) + hem[i] * t
            z = .135 * (1 - t) + (.098 + .014 * math.sin(i * 2.3)) * t
            z += (.012 if i % 3 == 0 else -.006) * math.sin(math.pi * t)
            row.append(hood.vertex((x + .006 * math.sin(i * 2 + t), y, z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(len(xs) - 1):
            hood.face((a[i], a[i + 1], b[i + 1], b[i]), 1 if i in (1, 4) else 0)
    # Unequal side veils clear the jaw; the left still hangs in torn strips.
    veil = [
        [(.172, .154, .075), (.224, .104, .063), (.224, -.096, .068),
         (.170, -.335, .033), (.158, -.246, .049), (.154, -.161, .058),
         (.163, -.091, .052)],
        [(-.237, .065, .057), (-.180, .050, .049), (-.163, -.138, .033),
         (-.146, -.283, .027), (-.179, -.244, .031), (-.207, -.315, .019),
         (-.226, -.176, .030)],
    ]
    for points in veil:
        # Fan triangulation uses a cloth fold centre, not a planar paper polygon.
        center = tuple(sum(p[k] for p in points) / len(points) for k in range(3))
        center = (center[0], center[1], center[2] + .013)
        hood.patch([center] + points,
                   [(0, i + 1, (i + 1) % len(points) + 1) for i in range(len(points))], 1)
    for i, x in enumerate(xs[:-1]):
        if i not in (2, 4):
            z = .098 + .014 * math.sin(i * 2.3)
            p = (x, hem[i] + .002, z)
            frays.tube([p, (x + .004, hem[i] - .018 - (i % 3) * .004, z - .007)],
                       [.0009, .00025], 0, 4)
    # Worn stitches bind only one side of the veil, with no clean graphic trim.
    for i in range(8):
        y = .096 - i * .037
        frays.tube([(.190, y, .069), (.201, y - .005, .068)], .0009, 0, 4)
    frays.tube([(-.207, -.121, .059), (-.197, -.244, .044),
                (-.181, -.346, .031)], [.0015, .0012, .0003], 0, 5)


def garment(body, cords):
    # A continuous bent torso: broad, high right scapula and a collapsed left.
    settings = [
        (.065, .39, .25, -1.39), (.34, .43, .28, -1.39),
        (.72, .41, .26, -1.35), (1.07, .43, .25, -1.32),
        (1.30, .54, .30, -1.35), (1.43, .58, .28, -1.38),
        (1.54, .39, .25, -1.42), (1.61, .18, .15, -1.44),
    ]
    loops, n = [], 48
    for row, (height, w, depth, center) in enumerate(settings):
        loop = []
        for i in range(n):
            a = TAU * i / n
            fold = .031 * math.cos(8 * a) + .012 * math.cos(16 * a)
            y = height + (.117 * math.cos(a) if row > 3 else .018 * math.cos(3 * a))
            if row == 0:
                y += .028 * math.sin(7 * a)
            z = center + (depth + fold) * math.sin(a)
            if row > 4:
                y += .050 * max(0, -math.sin(a))
            loop.append(body.vertex(((w + fold) * math.cos(a), y, z)))
        loops.append(loop)
    for row, (a, b) in enumerate(zip(loops, loops[1:])):
        for i in range(n):
            ids = (a[i], a[(i + 1) % n], b[(i + 1) % n], b[i])
            mat = 1 if i % 7 in (2, 3) else 0
            body.face(ids, mat)
    body.face(loops[-1], 0)
    # A broken, asymmetrical burial mantle makes the shoulder silhouette distinct.
    xs = [-.640, -.535, -.435, -.300, -.180, -.025, .160, .310, .460, .585, .655]
    heights = [1.29, 1.35, 1.40, 1.45, 1.43, 1.42, 1.54, 1.63, 1.59, 1.53, 1.44]
    zs = [-1.25, -1.14, -1.065, -.998, -.984, -1.046,
           -1.066, -1.106, -1.173, -1.256, -1.31]
    sections = []
    for i in range(len(xs) - 1):
        steps = 4 if i == 4 else 1
        for j in range(steps):
            t = j / steps
            sections.append((i + t, lerp((xs[i], heights[i], zs[i]),
                                        (xs[i + 1], heights[i + 1], zs[i + 1]), t)))
    sections.append((len(xs) - 1, (xs[-1], heights[-1], zs[-1])))
    rows = []
    for j in range(5):
        t = j / 4
        row = []
        for i, (x, height, depth) in sections:
            fall = (.22 + .075 * math.sin(i * 2.7 + .6)) * t
            if j == 4:
                fall += (.052 if int(i) % 3 == 1 else -.012)
            y = height - fall
            z = depth + .047 * t + .017 * math.sin(i * 2.1 + t * 1.7)
            row.append(body.vertex((x + .019 * t * math.sin(i * 3), y, z)))
        rows.append(row)
    for j, (a, b) in enumerate(zip(rows, rows[1:])):
        for i in range(len(sections) - 1):
            section = int(sections[i][0])
            if j == 3 and section in (0, 8):
                body.face((a[i], a[i + 1], b[i + 1]), 2)
            else:
                body.face((a[i], a[i + 1], b[i + 1], b[i]), 2 if section % 3 else 3)
    # Long overlapping winding sheets, with diagonal seams and shredded hems.
    for strip, center in enumerate((-.255, -.015, .225)):
        rows = []
        for row in range(8):
            t = row / 7
            y = 1.257 - t * 1.08
            cx = center + .065 * math.sin(t * 3 + strip) - .07 * t
            width = .20 + .03 * math.sin(t * 4 + strip)
            line = []
            for i in range(11):
                u = i / 10
                yy = y - .054 * u
                if row == 7:
                    yy += .035 * math.sin(i * 2.7 + strip)
                z = -1.025 + (.026 if i % 4 == 2 else -.010) + .020 * t
                z += strip * .003
                line.append(body.vertex((cx + (u - .5) * width, yy, z)))
            rows.append(line)
        for a, b in zip(rows, rows[1:]):
            for i in range(10):
                body.face((a[i], a[i + 1], b[i + 1], b[i]), 2 if i % 4 else 3)
        for i in (1, 3, 5, 8):
            x, y, z = body.v[rows[-1][i]]
            body.patch([(x - .008, y + .004, z), (x + .008, y + .005, z),
                        (x + .006, y - .061 - i * .002, z + .004)], [(0, 1, 2)], 3)
    # One small tally remains attached to the sheet. Runtime suspension is a
    # connected brass chain, not extra rings placed over the old diagonal ropes.
    cords.patch([(.141, .975, -.933), (.162, .977, -.933),
                 (.161, .941, -.933), (.147, .935, -.933)], [(0, 1, 2, 3)], 1)
    for i in range(3):
        cords.tube([(.146, .965 - i * .007, -.930),
                    (.155, .967 - i * .007, -.930)], .0007, 2, 4)
    # Cut a deep neck recess through both the shell and mantle. Moving only a
    # front collar patch leaves the closed torso intersecting the rear jaw.
    for i, (x, y, z) in enumerate(body.v):
        rise = min(1, max(0, (y - 1.235) / .045))
        neck = min(1, max(0, (.380 - abs(x + .045)) / .120))
        z += (min(z, -1.305) - z) * rise * neck
        # Clear the right palm's native fetch corridor (authored t=.49).
        # Only the lower front cloth changes; shoulder seams and hands stay put.
        palm_x = max(0, 1 - ((x - .350) / .160) ** 2) ** 2
        palm_y = max(0, 1 - ((y - 1.000) / .220) ** 2) ** 2
        front = min(1, max(0, (z + 1.310) / .120))
        body.v[i] = (x, y, z - .130 * palm_x * palm_y * front)


def sleeves(cloth, repairs):
    paths = [
        [(-.407, 1.348, -1.305, .187), (-.579, 1.223, -1.315, .177),
         (-.716, 1.073, -1.195, .150), (-.697, .958, -1.025, .129),
         (-.606, .857, -.894, .091)],
        [(.389, 1.530, -1.321, .196), (.607, 1.343, -1.314, .197),
         (.693, 1.173, -1.183, .157), (.603, 1.060, -.972, .127),
         (.538, .889, -.902, .079)],
    ]
    for hand, path in enumerate(paths):
        path = drape_path(path)
        loops, cuff, n = [], [], 36
        for row, (x, y, z, radius) in enumerate(path):
            before, after = path[max(0, row - 1)], path[min(len(path) - 1, row + 1)]
            tangent = (Vector(after[:3]) - Vector(before[:3])).normalized()
            u = tangent.cross(Vector((0, 1, 0))).normalized()
            v = tangent.cross(u).normalized()
            ring = []
            for i in range(n):
                a = TAU * i / n
                r = radius * (1 + .11 * math.sin(8 * a + row * .4) +
                              .035 * math.cos(13 * a - row * .33))
                q = Vector((x, y, z)) + r * (u * math.cos(a) + v * math.sin(a))
                if row == len(path) - 1:
                    q += tangent * (.015 * math.sin(11 * a) + .006 * math.cos(7 * a))
                if q.z > -.866:
                    q.y = max(.790, q.y)
                ring.append(cloth.vertex(q))
                if row == len(path) - 1:
                    cuff.append(tuple(q))
            loops.append(ring)
        for a, b in zip(loops, loops[1:]):
            for i in range(n):
                cloth.face((a[i], a[(i + 1) % n],
                            b[(i + 1) % n], b[i]), 1 if i % 9 == 0 else 0, True)
        center = Vector(path[-1][:3])
        inner = []
        for point in cuff:
            q = center + (Vector(point) - center) * .90 + Vector((0, 0, -.024))
            inner.append(cloth.vertex(q))
        for i in range(n):
            cloth.face((loops[-1][i], loops[-1][(i + 1) % n],
                        inner[(i + 1) % n], inner[i]), 2)
        cloth.face(inner, 2)
        for i in (1, 4, 8, 15, 23, 28, 32):
            x, y, z = cuff[i]
            if y > .823:
                cloth.patch([(x - .010, y, z), (x + .011, y - .002, z),
                              (x + .004, max(.789, y - .037), z + .018)],
                            [(0, 1, 2)], 1, True)
                repairs.tube([(x, y, z + .001),
                              (x + .004, max(.789, y - .030), z + .019)],
                             [.0011, .0003], 0, 4)
        # A stitched tear on only the raised right elbow.
        if hand == 1:
            for i in range(6):
                repairs.tube([(.726, 1.235 - i * .018, -1.035),
                              (.746, 1.228 - i * .018, -1.039)], .0010, 0, 4)


def hands(skin, nails):
    palm_sections = [
        [(-.602, .838, -.875, .021, .016), (-.590, .817, -.795, .028, .015),
         (-.580, .810, -.744, .044, .013), (-.577, .807, -.708, .049, .010)],
        [(.538, .860, -.877, .020, .015), (.530, .841, -.795, .027, .015),
         (.512, .830, -.748, .043, .013), (.504, .823, -.714, .048, .011)],
    ]
    finger_paths = [
        [[(-.539, .809, -.709), (-.536, .807, -.660), (-.541, .798, -.611), (-.548, .786, -.578)],
         [(-.566, .809, -.704), (-.570, .809, -.652), (-.577, .798, -.601), (-.584, .786, -.565)],
         [(-.594, .806, -.709), (-.602, .803, -.662), (-.610, .795, -.622), (-.617, .786, -.592)],
         [(-.616, .805, -.719), (-.630, .803, -.680), (-.639, .798, -.650), (-.644, .792, -.631)],
         [(-.542, .824, -.770), (-.505, .820, -.750), (-.484, .808, -.713), (-.495, .798, -.696)]],
        [[(.468, .825, -.714), (.460, .823, -.666), (.454, .803, -.627), (.461, .786, -.609)],
         [(.496, .827, -.707), (.492, .825, -.650), (.490, .803, -.606), (.498, .786, -.584)],
         [(.524, .825, -.715), (.526, .822, -.667), (.529, .803, -.631), (.535, .790, -.614)],
         [(.547, .825, -.726), (.559, .822, -.690), (.565, .810, -.662), (.561, .799, -.650)],
         [(.482, .841, -.779), (.445, .830, -.755), (.427, .813, -.719), (.434, .799, -.692)]],
    ]
    for hand, (sections, paths) in enumerate(zip(palm_sections, finger_paths)):
        rows = []
        for cx, cy, cz, width, height in sections:
            row = []
            for i in range(12):
                a = TAU * i / 12
                x = cx + width * math.cos(a)
                y = cy + height * math.sin(a) + (x - cx) * (.22 if hand else -.08)
                row.append(skin.vertex((x, y, cz)))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for i in range(12):
                skin.face((a[i], a[(i + 1) % 12],
                           b[(i + 1) % 12], b[i]), 0, True)
        skin.face(rows[-1], 0)
        for finger, path in enumerate(paths):
            if finger < 4:
                # Quiet convergence toward the playing area, not a radial fan.
                inward = .025 if hand == 0 else -.025
                path = [(x + inward * (joint / 3) ** 1.4, y, z)
                        for joint, (x, y, z) in enumerate(path)]
            points, radii = [], []
            for joint in range(3):
                for t, radius in ((0, .0105 - joint * .0014),
                                  (.23, .0086 - joint * .0013),
                                  (.78, .0077 - joint * .0012)):
                    points.append(lerp(path[joint], path[joint + 1], t))
                    radii.append(radius * (.82 if finger == 3 else 1))
            points.append(path[-1])
            radii.append(.0035)
            skin.tube(points, radii, 0, 8, True, .72)
            if finger < 4:
                start = sections[1][:3]
                end = path[0]
                tendon = [tuple(Vector(start) + Vector((0, .016, 0))),
                          tuple(Vector(lerp(start, end, .55)) + Vector((0, .015, 0))),
                          tuple(Vector(end) + Vector((0, .009, 0)))]
                skin.tube(tendon, [.0015, .0028, .0018], 1, 5, True)
            # Nail follows the last phalanx, including the vertical touching fingers.
            a, b = Vector(path[-2]), Vector(path[-1])
            tangent = (b - a).normalized()
            normal = Vector((0, 1, 0))
            if abs(tangent.dot(normal)) > .84:
                normal = Vector((0, 0, 1))
            normal = (normal - tangent * tangent.dot(normal)).normalized()
            u = tangent.cross(normal).normalized()
            start = a.lerp(b, .44) + normal * .0059
            end = a.lerp(b, 1.03) + normal * .0033
            width = .0046 if finger != 3 else .0035
            nails.patch([start - u * width, start + u * width,
                         end + u * width * .38, end - u * width * .38],
                        [(0, 1, 2), (0, 2, 3)], 0)
            for joint in (1, 2):
                x, y, z = path[joint]
                if hand == 0 or finger > 1:
                    skin.tube([(x - .005, y + .006, z - .001),
                               (x, y + .008, z + .001),
                               (x + .005, y + .006, z - .001)], .0006, 2, 4)


def build():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    wool = material("Warden02 | soot burial wool", "1D1B19")
    fold = material("Warden02 | worn raised weave", "28231E")
    sheet = material("Warden02 | rotted winding sheet", "29251E")
    sheet_fold = material("Warden02 | stained sheet folds", "30291F")
    lining = material("Warden02 | deep shroud lining", "090908", 1)
    hemp = material("Warden02 | old burial cords", "59462F")
    bronze = material("Warden02 | dull burial tally", "685331", .72, .55)
    skin = material("Warden02 | dry umber skin", "625F50", .91)
    mottle = material("Warden02 | withered temple discoloration", "514E40", .94)
    tendon = material("Warden02 | raised withered skin", "726049", .88)
    crease = material("Warden02 | collapsed skin creases", "211C15", .98)
    black = material("Warden02 | opaque pupils and recesses", "030302", .45)
    nail = material("Warden02 | dark keratin nails", "181612", .53)
    iris_edge = material("Warden02 | amber iris dark fibres", "62431F", .45, emission=.36)
    iris = material("Warden02 | living dim amber iris", "B17C34", .39, emission=1.10)
    root = empty("Warden", (0, 0, 0))
    root["design"] = "Original Obscura 0.2 — The Shroud Binder"
    root["coordinates"] = "metres, +Y up, face towards +Z"
    head = empty("WardenHead", HEAD_PIVOT, root)
    body = empty("WardenBody", BODY_PIVOT, root)
    arms = empty("WardenArms", (0, 0, 0), root)
    head["role"] = "Neck pivot; anatomical face, eyes, hood and torn veils follow"
    body["role"] = "Asymmetrical hunched torso, deliberately without arms"
    face = Sculpture("Warden02_WitheredFace", [skin, mottle, crease])
    gaze = Sculpture("Warden02_LivingEyes", [black, iris_edge, iris])
    hood = Sculpture("Warden02_TornShroud", [wool, fold, lining])
    threads = Sculpture("Warden02_VeilThreads", [hemp])
    torso = Sculpture("Warden02_HunchedBurialCloth", [wool, fold, sheet, sheet_fold])
    binding = Sculpture("Warden02_BurialBindings", [hemp, bronze, crease])
    sleeve = Sculpture("Warden02_UnequalSleeves", [wool, fold, lining])
    repairs = Sculpture("Warden02_SleeveRepairs", [hemp])
    hand = Sculpture("Warden02_DifferentHands", [skin, tendon, crease])
    nails = Sculpture("Warden02_DarkNails", [nail])
    boundaries = anatomy(face)
    eyes(face, gaze, boundaries)
    shroud(hood, threads)
    garment(torso, binding)
    sleeves(sleeve, repairs)
    hands(hand, nails)
    for shape in (face, gaze, hood, threads):
        shape.object(head, HEAD_PIVOT, head_space)
    for shape in (torso, binding):
        shape.object(body, BODY_PIVOT)
    for shape in (sleeve, repairs, hand, nails):
        shape.object(arms)


def validate():
    bpy.context.view_layer.update()
    meshes = [ob for ob in bpy.context.scene.objects if ob.type == "MESH"]
    assert len(meshes) == 10  # Mouth, nostrils and folds now belong to the skin.
    assert not [ob for ob in bpy.context.scene.objects if ob.type in {"LIGHT", "CAMERA"}]
    assert len(bpy.data.objects["WardenHead"].children) == 4
    assert len(bpy.data.objects["WardenBody"].children) == 2
    bounds, over_table = [], []
    for ob in meshes:
        assert len(ob.data.materials)
        for vertex in ob.data.vertices:
            x, y, z = game(ob.matrix_world @ vertex.co)
            assert all(math.isfinite(a) for a in (x, y, z))
            bounds.append((x, y, z))
            if ob.parent.name == "WardenArms":
                assert not (abs(x) < .58 and abs(z) < .54), (ob.name, x, y, z)
                if abs(x) < 1.32 and abs(z) < .86:
                    assert y >= .780, (ob.name, x, y, z)
                    over_table.append(y)
    eye = bpy.data.objects["Warden02_LivingEyes"]
    shaders = [next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
               for mat in eye.data.materials]
    emission = [max(shader.inputs["Emission Color"].default_value[:3]) *
                shader.inputs["Emission Strength"].default_value for shader in shaders]
    # glTF may fold strength into emissiveFactor and reimport it at strength=1.
    assert emission[0] == 0
    assert max(emission[1:]) > .2
    report = {
        "bounds_game": [[round(min(p[i] for p in bounds), 5) for i in range(3)],
                        [round(max(p[i] for p in bounds), 5) for i in range(3)]],
        "lowest_arm_vertex_over_table": round(min(over_table), 6),
        "card_field_intrusions": 0,
        "head_meshes": 4,
        "body_meshes_without_arms": 2,
        "emissive_iris_opaque_pupils": True,
    }
    print("WARDEN02_CONTRACT_PASS " + json.dumps(report))


def animate_idle():
    """One deliberate, held glance in a quiet 20-second breathing cycle."""
    scene = bpy.context.scene
    scene.name = "Idle"
    scene.render.fps = FPS
    scene.frame_start, scene.frame_end = FIRST, LAST
    head, body = bpy.data.objects["WardenHead"], bpy.data.objects["WardenBody"]
    head.rotation_mode = body.rotation_mode = "XYZ"

    def ease(t):
        t = min(1, max(0, t))
        return t * t * (3 - 2 * t)

    for frame in range(FIRST, LAST + 1, 6):
        scene.frame_set(frame)
        t = (frame - FIRST) / (LAST - FIRST)
        breath = math.sin(TAU * 3 * t)
        look = ease((t - .30) / .16) * (1 - ease((t - .65) / .21))
        head.location = Vector(xyz(HEAD_PIVOT)) + Vector(xyz((0, .0016 * breath, .002 * look)))
        head.rotation_euler = (.024 * look + .002 * breath, -.016 * look, .068 * look)
        body.location = Vector(xyz(BODY_PIVOT)) + Vector(xyz((0, .0028 * breath, 0)))
        body.rotation_euler = (.0025 * breath, 0, 0)
        body.scale = (1 + .004 * breath, 1 + .002 * breath, 1 + .006 * breath)
        for ob in (head, body):
            ob.keyframe_insert(data_path="location", frame=frame)
            ob.keyframe_insert(data_path="rotation_euler", frame=frame)
        body.keyframe_insert(data_path="scale", frame=frame)
    head.animation_data.action.name = "Idle Head"
    body.animation_data.action.name = "Idle Body"
    scene.frame_set(FIRST)


def verify_glb(path):
    """Verify the actual portable loop: only Head/Body transforms, no foreign data."""
    blob = path.read_bytes()
    size = struct.unpack_from("<I", blob, 12)[0]
    data = json.loads(blob[20:20 + size])
    assert len(data.get("animations", [])) == 1
    clip = data["animations"][0]
    clip["name"] = "Idle"
    encoded = json.dumps(data, separators=(",", ":"), ensure_ascii=True).encode()
    encoded += b" " * ((-len(encoded)) % 4)
    tail = blob[20 + size:]
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 20 + len(encoded) + len(tail)) +
                     struct.pack("<II", len(encoded), 0x4E4F534A) + encoded + tail)
    binary = tail[8:]

    def read(index):
        a = data["accessors"][index]
        view = data["bufferViews"][a["bufferView"]]
        width = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        assert a["componentType"] == 5126
        offset = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = view.get("byteStride", width * 4)
        return [struct.unpack_from("<" + "f" * width, binary, offset + i * stride)
                for i in range(a["count"])]

    error, duration, owners = 0, 0, set()
    for channel in clip["channels"]:
        owner = data["nodes"][channel["target"]["node"]]["name"]
        owners.add(owner)
        assert owner in ("WardenHead", "WardenBody")
        assert channel["target"]["path"] in ("translation", "rotation", "scale")
        sampler = clip["samplers"][channel["sampler"]]
        assert sampler.get("interpolation", "LINEAR") == "LINEAR"
        times, values = read(sampler["input"]), read(sampler["output"])
        error = max(error, max(abs(a - b) for a, b in zip(values[0], values[-1])))
        duration = max(duration, times[-1][0] - times[0][0])
    assert owners == {"WardenHead", "WardenBody"} and error < 1e-6
    assert abs(duration - DURATION) < .001
    assert not data.get("skins") and not data.get("images") and not data.get("textures")
    assert not data.get("cameras") and not data.get("extensions", {}).get("KHR_lights_punctual")
    assert not any(p.get("targets") for m in data["meshes"] for p in m["primitives"])
    primitives = [p for mesh in data["meshes"] for p in mesh["primitives"]]
    triangles = sum(data["accessors"][p["indices"]]["count"] // 3 for p in primitives)
    vertices = sum(data["accessors"][p["attributes"]["POSITION"]]["count"] for p in primitives)
    assert triangles <= 21245 and vertices <= 14582
    assert len(primitives) <= 25 and len(data["materials"]) <= 15
    for primitive in primitives:
        positions = [Vector(p) for p in read(primitive["attributes"]["POSITION"])]
        normals = read(primitive["attributes"]["NORMAL"])
        assert all(all(math.isfinite(a) for a in n) and
                   abs(sum(a * a for a in n) - 1) < .001 for n in normals)
        accessor = data["accessors"][primitive["indices"]]
        view = data["bufferViews"][accessor["bufferView"]]
        code = {5123: "H", 5125: "I"}[accessor["componentType"]]
        offset = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        indices = struct.unpack_from("<" + code * accessor["count"], binary, offset)
        assert max(indices) < len(positions) and len(indices) % 3 == 0
        for i in range(0, len(indices), 3):
            a, b, c = [positions[j] for j in indices[i:i + 3]]
            assert (b - a).cross(c - a).length_squared > 1e-20
    print("WARDEN02_GEOMETRY_PASS finite unit normals; indexed nondegenerate triangles")
    print("WARDEN02_GPU_BUDGET_PASS " + json.dumps({
        "vertices": vertices, "triangles": triangles, "surfaces": len(primitives),
        "materials": len(data["materials"]), "textures": 0, "lights": 0,
    }))
    print("WARDEN02_IDLE_PASS " + json.dumps({
        "clip": "Idle", "seconds": duration, "channels": len(clip["channels"]),
        "animated_nodes": sorted(owners), "endpoint_error": error,
        "skins": 0, "morphs": 0, "textures": 0,
    }))


def aim(ob, point):
    ob.rotation_euler = (Vector(xyz(point)) - ob.location).to_track_quat("-Z", "Y").to_euler()


def point_light(name, position, power, rgb, radius=.025):
    light = bpy.data.lights.new(name, "POINT")
    light.energy, light.color, light.shadow_soft_size = power, rgb, radius
    ob = bpy.data.objects.new(name, light)
    bpy.context.collection.objects.link(ob)
    ob.location = xyz(position)


def check_chapel_contacts(character, chapel):
    def bvh(ob):
        vertices = [ob.matrix_world @ v.co for v in ob.data.vertices]
        return BVHTree.FromPolygons(vertices, [tuple(p.vertices) for p in ob.data.polygons])
    hand_objects = [ob for ob in character if ob.type == "MESH" and
                    ob.parent and ob.parent.name == "WardenArms"]
    hand_trees = [(ob, bvh(ob)) for ob in hand_objects]
    contacts = []
    for ob in chapel:
        if ob.type != "MESH" or not ob.name.startswith(("Table_", "Candles_")):
            continue
        tree = bvh(ob)
        for hand, hand_tree in hand_trees:
            if hand_tree.overlap(tree):
                contacts.append((hand.name, ob.name))
    assert not contacts, contacts
    print("WARDEN02_CHAPEL_CONTACTS_PASS no sleeve/hand intersections with table or props")


def check_head_turn(character):
    """Pose check independent of preview rendering, also usable after GLB import."""
    head = bpy.data.objects["WardenHead"]
    old_mode, old_basis = head.rotation_mode, head.matrix_basis.copy()
    before = {ob.name: (ob.matrix_world @ ob.data.vertices[0].co).copy()
              for ob in head.children if ob.type == "MESH"}
    fixed = {ob.name: ob.matrix_world.copy() for ob in character
             if ob.type == "MESH" and ob.parent != head}
    modes = {item.identifier for item in head.bl_rna.properties["rotation_mode"].enum_items}
    assert "XYZ" in modes
    head.rotation_mode = "XYZ"
    head.rotation_euler.z += math.radians(7)
    bpy.context.view_layer.update()
    for name, old in before.items():
        ob = bpy.data.objects[name]
        assert ((ob.matrix_world @ ob.data.vertices[0].co) - old).length > .001
    for name, old in fixed.items():
        assert all(abs(a - b) < 1e-7 for ra, rb in zip(old, bpy.data.objects[name].matrix_world)
                   for a, b in zip(ra, rb))
    head.rotation_mode = old_mode
    head.matrix_basis = old_basis
    bpy.context.view_layer.update()
    print("WARDEN02_HEAD_TURN_PASS all four head meshes follow; torso and arms fixed")


def check_face_clearance():
    """Check skin against real cloth triangles through Idle and game head poses."""
    face = bpy.data.objects["Warden02_WitheredFace"]
    hood = bpy.data.objects["Warden02_TornShroud"]
    robe = bpy.data.objects["Warden02_HunchedBurialCloth"]
    head = bpy.data.objects["WardenHead"]
    body = bpy.data.objects["WardenBody"]
    scene = bpy.context.scene
    checks = 0

    def tree(ob, transform):
        return BVHTree.FromPolygons([transform @ v.co for v in ob.data.vertices],
                                   [tuple(p.vertices) for p in ob.data.polygons])

    # YXZ is the game's Euler order; conjugate its axes into Blender space.
    def pose(turn, position):
        x, y, z = turn
        return (Matrix.Translation(xyz(position)) @ Matrix.Rotation(y, 4, "Z") @
                Matrix.Rotation(x, 4, "X") @ Matrix.Rotation(-z, 4, "Y"))

    poses = [
        ("rest", (0, 0, 0), (0, 0, 0)),
        ("card_left", (.105, -.115, .0115), (0, -.001, .003)),
        ("card_right", (.105, .115, -.0115), (0, -.001, .003)),
        ("lean", (.028, 0, 0), (0, -.016, .055)),
        ("listen", (-.045, -.14, -.09), (0, .008, .014)),
        ("weigh", (.10, -.18, .015), (0, 0, 0)),
        ("sleeve", (.10, .12, .015), (0, 0, 0)),
        ("avert", (-.025, .27, -.04), (0, 0, 0)),
        ("departure", (-.035, -.32, -.025), (0, .006, .008)),
    ]
    for frame in range(FIRST, LAST + 1, 24):
        scene.frame_set(frame)
        bpy.context.view_layer.update()
        for label, turn, position in poses:
            offset = head.matrix_world @ pose(turn, position) @ head.matrix_world.inverted()
            skin_tree = tree(face, offset @ face.matrix_world)
            body_turn, body_position = (0, 0, 0), (0, 0, 0)
            if label.startswith("card_"):
                body_turn = (.105 * .05, turn[1] * .05, 0)
                body_position = (0, 0, .0015)
            elif label == "lean":
                body_turn, body_position = (.090, 0, 0), (0, -.0027, .030)
            body_offset = body.matrix_world @ pose(body_turn, body_position) @ body.matrix_world.inverted()
            for cloth in (hood, robe):
                cloth_pose = (offset if cloth == hood else body_offset) @ cloth.matrix_world
                overlaps = skin_tree.overlap(tree(cloth, cloth_pose))
                if overlaps:
                    hits = [game((offset @ face.matrix_world) @
                                 face.data.vertices[i].co)
                            for fi, _ in overlaps for i in face.data.polygons[fi].vertices]
                    print("WARDEN02_CLEARANCE_HITS", cloth.name,
                          [[min(p[k] for p in hits), max(p[k] for p in hits)] for k in range(3)])
                assert not overlaps, (frame, label, cloth.name, len(overlaps))
            checks += 1
    scene.frame_set(FIRST)
    bpy.context.view_layer.update()
    print("WARDEN02_FACE_CLEARANCE_PASS " + json.dumps({
        "idle_and_head_poses": checks, "skin_cloth_intersections": 0,
    }))


def preview(output, folder, portrait=False):
    folder.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    bpy.ops.import_scene.gltf(filepath=str(output))
    validate()
    character = set(bpy.context.scene.objects)
    check_head_turn(character)
    check_face_clearance()
    bpy.ops.import_scene.gltf(filepath=str(ROOT / "assets" / "chapel.glb"))
    chapel = set(bpy.context.scene.objects) - character
    bpy.context.view_layer.update()
    check_chapel_contacts(character, chapel)
    scene = bpy.context.scene
    try:
        scene.render.engine = "CYCLES"
    except TypeError as error:
        raise RuntimeError(f"Cycles unavailable; current={scene.render.engine}: {error}")
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 4
    scene.world.use_nodes = True
    bg = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (.05, .037, .025, 1)
    bg.inputs["Strength"].default_value = .015
    scene.view_settings.exposure = .35
    formats = {item.identifier for item in scene.render.image_settings.bl_rna.properties["file_format"].enum_items}
    assert "PNG" in formats
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_percentage = 100
    flames = [ob for ob in chapel if ob.name.startswith("Flame_")]
    for flame in flames:
        x, y, z = game(flame.matrix_world.translation)
        near_left = math.hypot(x + .813, z + .12) < .1
        near_right = math.hypot(x - .857, z + .31) < .1
        power = 9 if near_left else 7 if near_right else .45
        point_light("Preview candle " + flame.name, (x, y + .025, z),
                    power, (1, .54, .22))
    # Warm contour bounce from behind, never an area/spot aimed into the face.
    data = bpy.data.lights.new("Preview warm rear contour", "AREA")
    data.energy, data.color, data.size = 11, (1, .63, .30), .65
    ob = bpy.data.objects.new("Preview warm rear contour", data)
    bpy.context.collection.objects.link(ob)
    ob.location = xyz((.6, 2.02, -2.05))
    aim(ob, (0, 1.46, -1.22))
    cam_data = bpy.data.cameras.new("Preview gameplay")
    camera = bpy.data.objects.new("Preview gameplay", cam_data)
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    camera.location = xyz((0, 1.50, 1.48))
    aim(camera, (0, 1.03, -.36))
    cam_data.lens = 36 / (2 * math.tan(math.radians(55) / 2) * (16 / 9))
    scene.render.resolution_x, scene.render.resolution_y = 960, 540
    scene.frame_set(FIRST)
    scene.render.filepath = str(folder / "warden-gameplay.png")
    bpy.ops.render.render(write_still=True)
    if portrait:
        # Inspection fill is preview-only: expose the authored planes rather
        # than judging anatomy from the unlit half of the gameplay silhouette.
        data = bpy.data.lights.new("Preview sculpt inspection", "AREA")
        data.energy, data.color, data.size = 9, (.72, .80, 1), .55
        inspection = bpy.data.objects.new("Preview sculpt inspection", data)
        bpy.context.collection.objects.link(inspection)
        inspection.location = xyz((-.45, 1.94, -.30))
        aim(inspection, (-.06, 1.56, -1.02))
        camera.location = xyz((-.015, 1.625, .32))
        aim(camera, (-.080, 1.56, -1.00))
        cam_data.lens = 62
        scene.render.resolution_x, scene.render.resolution_y = 640, 760
        scene.frame_set(FIRST + (LAST - FIRST) // 2)
        scene.render.filepath = str(folder / "warden-portrait.png")
        bpy.ops.render.render(write_still=True)
    scene.frame_set(FIRST)


def main():
    if not bpy.app.background:
        raise RuntimeError("Run warden.py with --background; construction clears the scene")
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=ROOT / "assets" / "warden.glb")
    parser.add_argument("--preview-dir", type=Path)
    parser.add_argument("--portrait", action="store_true")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    build()
    validate()
    animate_idle()
    check_head_turn(set(bpy.context.scene.objects))
    check_face_clearance()
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1
    for ob in scene.objects:
        ob.select_set(True)
    out = args.output.resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB",
                              use_selection=True, export_yup=True, export_apply=True,
                              export_animations=True, export_cameras=False,
                              export_lights=False, export_extras=True, export_materials="EXPORT",
                              export_animation_mode="SCENE", export_anim_scene_split_object=False,
                              export_frame_range=True, export_frame_step=6,
                              export_force_sampling=True, export_morph=False)
    verify_glb(out)
    blend = ROOT / "art" / "warden_02.blend"
    if not blend.exists():
        bpy.ops.wm.save_as_mainfile(filepath=str(blend))
    meshes = [ob for ob in scene.objects if ob.type == "MESH"]
    print("WARDEN02_STATS " + json.dumps({
        "blender": bpy.app.version_string, "meshes": len(meshes),
        "vertices": sum(len(ob.data.vertices) for ob in meshes),
        "triangles": sum(sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob in meshes),
        "materials": len({m for ob in meshes for m in ob.data.materials}),
        "glb_bytes": out.stat().st_size,
        "head_pivot_game": HEAD_PIVOT, "body_pivot_game": BODY_PIVOT,
    }))
    if args.preview_dir:
        preview(out, args.preview_dir, args.portrait)


if __name__ == "__main__":
    main()
