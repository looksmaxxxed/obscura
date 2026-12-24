"""Obscura: The Chapel of the Unnumbered. Original, dependency-free Blender source.

Build:
  Blender --background --factory-startup --python-exit-code 1 --python art/chapel.py
Optional local art preview (never exported):
  ... --python art/chapel.py -- --preview /absolute/path/chapel-preview.png

All construction coordinates below are the runtime contract: X right, Y up,
+Z towards the player. Conversion to Blender happens only in mesh()/marker().
The embedded painted maps are generated here, not fetched from an asset library.
"""

import argparse
from array import array
import json
import math
from pathlib import Path
import random
import struct
import sys

import bpy
from mathutils import Quaternion, Vector


ROOT = Path(__file__).resolve().parents[1]
RNG = random.Random(132709)
TAU = math.tau
BATCHES = {}
MATERIALS = []
FLAMES = []
SOCKET_X = (-.390, -.130, .130, .390)
SOCKET_Z = (-.180, .180)
SOCKET_SIZE = (.235, .325)
DECK_CENTRES = ((.650, .040), (.890, .040))
CARD_SIZE = (.200, .290)
# Flat seats for ritual_props.gd: centre X/Z and half-extents, including clearance.
PROP_FOOTPRINTS = ((-.765, .190, .127, .127), (-.765, -.165, .140, .140))


def xyz(p):
    return (p[0], -p[2], p[1])


def paint_image(name, size, kind):
    """A small tileable hand-inked grain map; pure stdlib and Blender pixels."""
    image = bpy.data.images.new(name, width=size, height=size)
    pixels = array("f")
    rng = random.Random(542 if kind == "wood" else 871)
    def field(x, y, seed):
        def at(a,b):
            v = math.sin(a*127.1+b*311.7+seed*74.7)*43758.5453
            return (v-math.floor(v))*2-1
        ix,iy = math.floor(x),math.floor(y)
        fx,fy = x-ix,y-iy
        fx,fy = fx*fx*(3-2*fx),fy*fy*(3-2*fy)
        return ((at(ix,iy)*(1-fx)+at(ix+1,iy)*fx)*(1-fy)+
                (at(ix,iy+1)*(1-fx)+at(ix+1,iy+1)*fx)*fy)
    stone_tiles = [(.30,.277,.235),(.25,.232,.194),(.37,.334,.274),(.215,.204,.18),
                   (.29,.265,.219),(.34,.306,.251),(.245,.23,.205),(.32,.288,.227),
                   (.277,.253,.215),(.36,.323,.263),(.23,.222,.205),(.29,.259,.214),
                   (.32,.301,.267),(.247,.229,.191),(.35,.312,.25),(.285,.271,.243)]
    cracks = {}
    for tile in range(16):
        crng = random.Random(700 + tile)
        paths = []
        if tile % 3 != 1:
            x, y = crng.uniform(.15,.80), crng.choice([.0,1.0])
            for k in range(4):
                nx, ny = x + crng.uniform(-.13,.13), y + (.10 if y < .5 else -.10)
                paths.append((x,y,nx,ny))
                x,y = nx,ny
        cracks[tile] = paths
    for j in range(size):
        v = j / size
        for i in range(size):
            u = i / size
            noise = rng.uniform(-1, 1)
            if kind == "wood":
                warp = .010 * math.sin(TAU * u * 3) + .005 * math.sin(TAU * (u * 9 + v * 3))
                knot = 0.0
                for ku, kv in ((.22, .31), (.71, .76), (.91, .16)):
                    dx = min(abs(u - ku), 1 - abs(u - ku))
                    dy = min(abs(v - kv), 1 - abs(v - kv))
                    rr = math.sqrt((dx * .36) ** 2 + dy ** 2)
                    knot += math.exp(-rr * 41) * math.cos(rr * 580)
                    warp += .009 * math.exp(-rr * 17) * math.sin((u - ku) * 29)
                grain = math.sin(TAU * (v + warp) * 113)
                fine = math.sin(TAU * (v + warp * .3) * 211)
                ink = max(0, grain) ** 13
                wash = .09 * math.sin(TAU * v * 9) + .04 * math.sin(TAU * (u * 5 + v))
                # Brush-dragged warmer fibres, water rings and deep latewood.
                scrape = max(0, math.sin(TAU*(v*67+warp*21)))**31
                scrape *= max(0, math.sin(TAU*(u*11+v*3)))**4
                t = .77 + wash + .045 * noise + .18 * knot - .36 * ink + .025 * fine
                col = (.35 * t + scrape*.065, .207 * t + scrape*.039, .106 * t + scrape*.018)
            else:
                # Sixteen independently drawn face tiles, each with border wear,
                # masonry fractures, cool mineral bloom and dragged dry-brush marks.
                tile_size = size // 4
                tx, ty = i // tile_size, j // tile_size
                tile = ty*4+tx
                x, y = (i%tile_size)/(tile_size-1), (j%tile_size)/(tile_size-1)
                wash = (field(x*3,y*3,tile)+.5*field(x*8,y*8,tile+30)+
                        .23*field(x*23,y*23,tile+71))
                coarse = field(x*31,y*31,tile+50)
                edge = min(x,y,1-x,1-y)
                soot = .19 * math.exp(-edge*36)
                chipped = .0
                if edge < .045 and coarse > .28:
                    chipped = .10 + coarse*.09
                fracture = 0.0
                for ax,ay,bx,by in cracks[tile]:
                    dx,dy = bx-ax,by-ay
                    tt = max(0,min(1,((x-ax)*dx+(y-ay)*dy)/(dx*dx+dy*dy)))
                    dd = math.hypot(x-ax-tt*dx,y-ay-tt*dy)
                    fracture = max(fracture, .40*math.exp(-dd*430))
                stroke = max(0,math.sin((y+x*.08)*TAU*63))**16
                stroke *= max(0,field(x*21,y*3,tile+90)-.25)
                mineral = max(0,wash-.5)*.045
                t = .92 + wash*.065 + coarse*.027 + noise*.06 - soot - fracture + chipped
                base = stone_tiles[tile]
                linear = tuple(c*t + mineral + stroke*.022 for c in base)
                col = tuple(1.055*max(0,c)**(1/2.4)-.055 for c in linear)
            pixels.extend((*col, 1.0))
    image.pixels.foreach_set(pixels)
    image.pack()
    return image


def material(name, color, rough=.85, metal=0, image=None):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = rough
    shader.inputs["Metallic"].default_value = metal
    if image:
        tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = image
        mat.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    MATERIALS.append(mat)
    return len(MATERIALS) - 1


class Batch:
    def __init__(self, name):
        self.name = name
        self.vertices = []
        self.faces = []
        self.materials = []
        self.uvs = []

    def add(self, verts, faces, mat, uv=None):
        start = len(self.vertices)
        self.vertices.extend(verts)
        for f in faces:
            self.faces.append(tuple(start + v for v in f))
            self.materials.append(mat)
            if uv:
                self.uvs.append([uv(verts[k]) for k in f])
            else:
                # Box projection without generated-coordinate shader nodes.
                a, b, c = (Vector(verts[k]) for k in f[:3])
                n = (b - a).cross(c - a)
                axis = max(range(3), key=lambda k: abs(n[k]))
                axes = ((2, 1), (0, 2), (0, 1))[axis]
                if mat in STONES[:4] + STONES[5:]:
                    # Individual stone faces use a painted atlas, never a repeated
                    # world-space noise shader; all six stone shades share one map.
                    tile = RNG.randrange(16)
                    values = [(verts[k][axes[0]], verts[k][axes[1]]) for k in f]
                    lo = [min(v[j] for v in values) for j in (0,1)]
                    span = [max(v[j] for v in values)-lo[j] for j in (0,1)]
                    self.uvs.append([((tile%4+.012+.976*(v[0]-lo[0])/max(span[0],.0001))/4,
                                      (tile//4+.012+.976*(v[1]-lo[1])/max(span[1],.0001))/4)
                                     for v in values])
                else:
                    self.uvs.append([(verts[k][axes[0]] * .67,
                                      verts[k][axes[1]] * .67) for k in f])

    def finish(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata([xyz(v) for v in self.vertices], [], self.faces)
        mesh.materials.clear()
        for mat in MATERIALS:
            mesh.materials.append(mat)
        for poly, mat_id in zip(mesh.polygons, self.materials):
            poly.material_index = mat_id
        uv = mesh.uv_layers.new(name="PaintedUV")
        for poly, face_uv in zip(mesh.polygons, self.uvs):
            for idx, value in zip(poly.loop_indices, face_uv):
                uv.data[idx].uv = value
        mesh.update()
        # Every primitive is a closed shell; normals are reconciled once per batch.
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        obj.select_set(False)
        return obj


def batch(name):
    if name not in BATCHES:
        BATCHES[name] = Batch(name)
    return BATCHES[name]


def box(name, p, size, mat, bevel=0, yaw=0, uv=None):
    x, y, z = size
    b = min(bevel, min(size) * .44)
    # Octagonal horizontal rings and sloping top/bottom edges.
    def ring(sx, sz, cut, yy):
        return [(-sx + cut, yy, -sz), (sx - cut, yy, -sz),
                (sx, yy, -sz + cut), (sx, yy, sz - cut),
                (sx - cut, yy, sz), (-sx + cut, yy, sz),
                (-sx, yy, sz - cut), (-sx, yy, -sz + cut)]
    if b:
        rings = [ring(x / 2 - b, z / 2 - b, b * .24, -y / 2),
                 ring(x / 2, z / 2, b, -y / 2 + b),
                 ring(x / 2, z / 2, b, y / 2 - b),
                 ring(x / 2 - b, z / 2 - b, b * .24, y / 2)]
    else:
        rings = [ring(x / 2, z / 2, min(x, z) * .0001, -y / 2),
                 ring(x / 2, z / 2, min(x, z) * .0001, y / 2)]
    verts = []
    co, si = math.cos(yaw), math.sin(yaw)
    for r in rings:
        for vx, vy, vz in r:
            if name in ("Chapel_RearMasonry","Chapel_SideMasonry","Chapel_Flagstones"):
                vx += RNG.uniform(-.007,.007)
                vy += RNG.uniform(-.005,.005)
                vz += RNG.uniform(-.007,.007)
            verts.append((p[0] + co * vx - si * vz,
                          p[1] + vy, p[2] + si * vx + co * vz))
    faces = [tuple(reversed(range(8))), tuple(range(len(verts) - 8, len(verts)))]
    for r in range(len(rings) - 1):
        for k in range(8):
            q = r * 8 + k
            faces.append((q, r * 8 + (k + 1) % 8,
                          (r + 1) * 8 + (k + 1) % 8, q + 8))
    batch(name).add(verts, faces, mat, uv)


def ellipsoid(name, p, scale, mat, sides=10, rings=6):
    verts = []
    for j in range(rings + 1):
        phi = .001 + (math.pi - .002) * j / rings
        for i in range(sides):
            t = TAU * i / sides
            verts.append((p[0] + scale[0] * math.sin(phi) * math.cos(t),
                          p[1] + scale[1] * math.cos(phi),
                          p[2] + scale[2] * math.sin(phi) * math.sin(t)))
    faces = []
    for j in range(rings):
        for i in range(sides):
            a = j * sides + i
            b = j * sides + (i + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    faces += [tuple(reversed(range(sides))),
              tuple(range(rings * sides, (rings + 1) * sides))]
    batch(name).add(verts, faces, mat)


def tube(name, points, radius, mat, sides=6, radii=None, cap=True, closed=False, normal=None):
    if closed:
        # A periodic planar sweep: one shared seam, cyclic tangents and one fixed
        # plane normal. Do not silently reinterpret other legacy open sweeps.
        points = [Vector(p) for p in points]
        if (points[0]-points[-1]).length < 1e-8:
            points.pop()
        normal = Vector(normal).normalized()
        verts, faces = [], []
        for i,p in enumerate(points):
            tangent = (points[(i+1)%len(points)]-points[i-1]).normalized()
            radial = tangent.cross(normal).normalized()
            r = radii[i] if radii else radius
            for k in range(sides):
                angle = TAU*k/sides
                verts.append(tuple(p+r*(radial*math.cos(angle)+normal*math.sin(angle))))
        for i in range(len(points)):
            for k in range(sides):
                faces.append((i*sides+k,i*sides+(k+1)%sides,
                              ((i+1)%len(points))*sides+(k+1)%sides,
                              ((i+1)%len(points))*sides+k))
        batch(name).add(verts,faces,mat)
        return
    verts = []
    for i, point in enumerate(points):
        tangent = Vector(points[min(i + 1, len(points) - 1)]) - Vector(points[max(0, i - 1)])
        tangent.normalize()
        if normal is None:
            ref = Vector((0, 1, 0)) if abs(tangent.y) < .93 else Vector((1, 0, 0))
            u = tangent.cross(ref).normalized()
            v = tangent.cross(u).normalized()
        else:
            v = Vector(normal).normalized()
            u = tangent.cross(v).normalized()
        r = radii[i] if radii else radius
        for k in range(sides):
            t = TAU * k / sides
            verts.append(tuple(Vector(point) + r * (u * math.cos(t) + v * math.sin(t))))
    faces = []
    for i in range(len(points) - 1):
        for k in range(sides):
            a = i * sides + k
            faces.append((a, i * sides + (k + 1) % sides,
                          (i + 1) * sides + (k + 1) % sides, a + sides))
    if cap:
        faces += [tuple(reversed(range(sides))),
                  tuple(range((len(points) - 1) * sides, len(points) * sides))]
    batch(name).add(verts, faces, mat)


def lathe(name, p, profile, mat, sides=12):
    verts = []
    for radius, height in profile:
        for i in range(sides):
            t = TAU * i / sides
            verts.append((p[0] + radius * math.cos(t), p[1] + height,
                          p[2] + radius * math.sin(t)))
    faces = []
    for j in range(len(profile) - 1):
        for k in range(sides):
            a = j * sides + k
            faces.append((a, j * sides + (k + 1) % sides,
                          (j + 1) * sides + (k + 1) % sides, a + sides))
    faces += [tuple(reversed(range(sides))),
              tuple(range((len(profile) - 1) * sides, len(profile) * sides))]
    batch(name).add(verts, faces, mat)


def line(name, a, b, width, mat):
    tube(name, [a, b], width, mat, sides=4)


def smooth_path(points, steps=12):
    points = [Vector(p) for p in points]
    result = []
    for i,(b,c) in enumerate(zip(points,points[1:])):
        a = points[max(0,i-1)]
        d = points[min(len(points)-1,i+2)]
        for j in range(steps):
            t = j/steps
            result.append((2*b+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+
                           (-a+3*b-3*c+d)*t*t*t)*.5)
    return result+[points[-1]]


def settle_link(core, wire, normal, surface):
    """Seat a swept polygon on the actual boards/ink relief, including seams."""
    from mathutils.bvhtree import BVHTree
    verts,faces = [],[]
    normal = normal.normalized()
    for i,p in enumerate(core):
        tangent = (core[(i+1)%len(core)]-core[i-1]).normalized()
        radial = tangent.cross(normal).normalized()
        for k in range(8):
            angle = TAU*k/8
            verts.append(p+wire*(radial*math.cos(angle)+normal*math.sin(angle)))
    for i in range(len(core)):
        for k in range(8):
            faces.append((i*8+k,i*8+(k+1)%8,((i+1)%len(core))*8+(k+1)%8,
                          ((i+1)%len(core))*8+k))
    heights = []
    for v in verts:
        hit,_,_,_ = surface.ray_cast(Vector((v.x,2,v.z)),Vector((0,-1,0)),3)
        if hit is not None:
            heights.append(hit.y-v.y)
    if not heights:
        return core
    height = max(heights)
    def intersects(dy):
        return bool(BVHTree.FromPolygons([v+Vector((0,dy,0)) for v in verts],faces).overlap(surface))
    if intersects(height+.00001):
        low,high = height,height+.0002
        while intersects(high):
            high += .0002
        for _ in range(12):
            middle = (low+high)*.5
            if intersects(middle):
                low = middle
            else:
                high = middle
        height = high
    return [p+Vector((0,height+.00008,0)) for p in core]


def chain(name, points, mat, spacing=.074, wire=.009, end_names=None, frame_up=(0,1,0),
          minor=.032, major=.052, angles=None, surface=None, last_size=None,
          first_size=None, first_angle=None, relax_angles=None, capsule=False, poses=None):
    """Uniform arc-length pitch and transported frames (default +/-45° planes).

    Fixed end eyes are part of the same topologically continuous chain, not
    unconnected decorations. Each returned polygon is its link's closed core.
    """
    points = [Vector(p) for p in points]
    distances = [0.0]
    for a,b in zip(points,points[1:]):
        distances.append(distances[-1]+(b-a).length)
    intervals = max(2,round(distances[-1]/spacing))
    centres, segment = [], 0
    for i in range(intervals+1):
        distance = distances[-1]*i/intervals
        while segment < len(points)-2 and distances[segment+1] < distance:
            segment += 1
        f = (distance-distances[segment])/(distances[segment+1]-distances[segment])
        centres.append(points[segment].lerp(points[segment+1],f))
    previous, up, cores = None, Vector(frame_up), []
    for i,centre in enumerate(centres):
        tangent = (centres[min(i+1,intervals)]-centres[max(0,i-1)]).normalized()
        if previous is not None:
            up = previous.rotation_difference(tangent) @ up
        up = (up-tangent*up.dot(tangent)).normalized()
        across = tangent.cross(up).normalized()
        angle = (math.radians(angles[i%2]) if angles is not None
                 else math.pi/4 if i%2 else -math.pi/4)
        if i==0 and first_angle is not None:
            angle = math.radians(first_angle)
        if relax_angles is not None:
            # Twist the unsupported tail gradually; a sudden change from a
            # seated standing ring to a lower hanging neighbour would collide.
            start,end = relax_angles
            fraction = max(0,min(1,(centre.z-start)/(end-start)))
            angle = angle*(1-fraction)+math.copysign(math.pi/4,angle)*fraction
        plane = across*math.cos(angle)+up*math.sin(angle)
        a,b,r = last_size if last_size and i==intervals else (major,minor,wire)
        if i==0 and first_size:
            a,b,r = first_size
        normal = tangent.cross(plane)
        if capsule:
            # Round-ended forged eyes retain a broad opening in a compact outline.
            core, h = [], a-b
            for k in range(32):
                s = (4*h+TAU*b)*k/32
                if s < h:
                    u,v = -s,b
                elif s < h+math.pi*b:
                    t = (s-h)/b+math.pi/2
                    u,v = -h+b*math.cos(t),b*math.sin(t)
                elif s < 3*h+math.pi*b:
                    u,v = s-2*h-math.pi*b,-b
                elif s < 3*h+TAU*b:
                    t = (s-3*h-math.pi*b)/b-math.pi/2
                    u,v = h+b*math.cos(t),b*math.sin(t)
                else:
                    u,v = 4*h+TAU*b-s,b
                core.append(centre+tangent*u+plane*v)
        else:
            core = [centre+tangent*a*math.cos(TAU*k/32)+
                    plane*b*math.sin(TAU*k/32) for k in range(32)]
        if poses is not None:
            yaw,twist,pitch = (math.radians(v) for v in poses[i])
            axis = -tangent
            across_axis = axis.cross(Vector((0,1,0))).normalized()
            rotation = (Quaternion(Vector((0,1,0)),yaw) @
                        Quaternion(across_axis,pitch) @ Quaternion(axis,twist))
            core = [centre+rotation@(p-centre) for p in core]
            normal = rotation@normal
        if surface is not None and i<intervals:
            core = settle_link(core,r,normal,surface)
        target = name
        if end_names:
            target = end_names[0] if i==0 else end_names[1] if i==intervals else name
        tube(target,core,r,mat,8,cap=False,closed=True,normal=normal)
        cores.append(core)
        previous = tangent
    return cores


def pointed(t, width, spring):
    """Exact two-centre equilateral pointed arch, from foot to crown."""
    if t <= .5:
        angle = math.pi - t * 2 * math.pi / 3
        return (width + 2 * width * math.cos(angle),
                spring + 2 * width * math.sin(angle))
    angle = math.pi / 3 - (t - .5) * 2 * math.pi / 3
    return (-width + 2 * width * math.cos(angle),
            spring + 2 * width * math.sin(angle))


def arch(cx, z, width, spring, band, depth, palette, count=22, side=False):
    def pos(x, y, zz):
        return (cx + x, y, z + zz) if not side else (cx + zz, y, z + x)
    for i in range(count):
        t0, t1 = (i + .045) / count, (i + .955) / count
        corners = []
        for zz in (-depth / 2, depth / 2):
            for w, t in ((width, t0), (width, t1),
                         (width + band, t1), (width + band, t0)):
                x, y = pointed(t, w, spring)
                corners.append(pos(x, y, zz))
        batch("Chapel_Voussoirs").add(corners, [(0, 3, 2, 1), (4, 5, 6, 7),
            (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)],
            RNG.choice(palette))
    # A proud, tapering crown stone separate from its radial neighbours.
    peak = spring + math.sqrt(3) * width
    if not side:
        box("Chapel_Keystones", (cx, peak + band * .66, z + depth * .58),
            (band * 1.15, band * 1.55, depth * 1.18), palette[-1], band * .09)


def marker(p):
    name = f"Flame_{len(FLAMES) + 1:02d}"
    obj = bpy.data.objects.new(name, None)
    obj.location = xyz(p)
    obj.empty_display_size = .025
    obj["purpose"] = "flame_base"
    bpy.context.collection.objects.link(obj)
    FLAMES.append((name, p))


def candle(p, radius, height, stand=0):
    x, y, z = p
    if stand:
        lathe("Table_CastBrass", p, [
            (.105, 0), (.11, .018), (.086, .032), (.04, .055),
            (.022, .08), (.019, stand - .055), (.052, stand - .041),
            (.068, stand - .018), (.071, stand), (.047, stand + .012)], BRASS, 14)
    base = y + stand
    lathe("Candles_IvoryWax", (x, base, z), [
        (radius * 1.08, 0), (radius, .012), (radius * .98, height * .78),
        (radius * 1.03, height - .018), (radius * .94, height),
        (radius * .58, height - .012), (radius * .15, height - .009)], WAX, 12)
    # Unequal thick ridges, runnels, teardrops and the burnt, recessed bowl.
    for i in range(7):
        t = TAU * i / 7 + RNG.uniform(-.24, .24)
        rr = radius * 1.012
        run = height * RNG.uniform(.18, .77)
        a = (x + rr * math.cos(t), base + height - .013, z + rr * math.sin(t))
        b = (a[0], base + height - run, a[2])
        tube("Candles_WaxRunnels", [a, ((a[0]+b[0])/2, (a[1]+b[1])/2, a[2]), b],
             radius * .15, WAX_LIT, sides=6, radii=[radius*.14, radius*.19, radius*.09])
        ellipsoid("Candles_WaxRunnels", b, (radius * .16, radius * .25, radius * .16), WAX_LIT, 7, 4)
    lathe("Candles_BurntBowls", (x, base + height - .010, z),
          [(radius * .52, 0), (radius * .18, .002)], WAX_DARK, 12)
    tube("Candles_CharredWicks", [(x, base + height - .006, z),
         (x + .003, base + height + .014, z)], .0032, INK, sides=5)
    marker((x + .003, base + height + .012, z))


def glyph(cx, y, cz, scale=1, mat=None):
    """Original sigil: a split lozenge with two unclosed witness strokes."""
    mat = BRASS_DULL if mat is None else mat
    for a, b in [((0, -.046), (.031, 0)), ((.031, 0), (0, .046)),
                 ((0, .046), (-.031, 0)), ((-.031, 0), (0, -.046)),
                 ((-.05, -.018), (-.05, .025)), ((.05, -.025), (.05, .018)),
                 ((-.016, 0), (.016, 0))]:
        line("Table_EngravedSigns", (cx + a[0] * scale, y, cz + a[1] * scale),
             (cx + b[0] * scale, y, cz + b[1] * scale), .0015 * scale, mat)


def lane_engraving(cx):
    """Flush brass cuts tie the two opposed sockets to the same witness mark."""
    def cut(a, b, width=.0018):
        length = math.hypot(b[0]-a[0], b[1]-a[1])
        yaw = math.atan2(b[1]-a[1], b[0]-a[0])
        centre = (cx+(a[0]+b[0])/2, .78002, (a[1]+b[1])/2)
        box("Table_LaneEngraving", centre, (length, .00004, width+.002), INK, yaw=yaw)
        box("Table_LaneBrass", (centre[0], .78015, centre[2]),
            (length, .0002, width), BRASS, yaw=yaw)
    diamond = [(0,-.011),(.013,0),(0,.011),(-.013,0),(0,-.011)]
    for a,b in zip(diamond,diamond[1:]):
        cut(a,b)
    for side in (-1,1):
        cut((side*.022,-.0075),(side*.022,.0075),.0014)


def build_table():
    # Underside, apron and four heavy trestle legs.
    box("Table_Underframe", (0, .657, 0), (2.50, .14, 1.58), WOOD_DARK, .025)
    for x in (-1.04, 1.04):
        for z in (-.62, .62):
            box("Table_Underframe", (x, .33, z), (.16, .64, .18), WOOD_DARK, .026)
            box("Table_CastBrass", (x, .16, z), (.172, .065, .192), BRASS_DULL, .009)
        box("Table_Underframe", (x, .17, 0), (.20, .14, 1.53), WOOD, .025)
    box("Table_Underframe", (0, .30, 0), (2.22, .13, .14), WOOD, .015)
    # Seven unequal-width planks; the cutouts are real openings in the top.
    # A shallow black, wood-sided floor sits 6 mm below the 0.78 m tabletop.
    holes = [((x - SOCKET_SIZE[0]/2, x + SOCKET_SIZE[0]/2),
              (z - SOCKET_SIZE[1]/2, z + SOCKET_SIZE[1]/2))
             for x in SOCKET_X for z in SOCKET_Z]
    z_edges = [-.86, -.626, -.386, -.142, .102, .354, .612, .86]
    for board in range(7):
        lo, hi = z_edges[board], z_edges[board + 1]
        # Rectangular subdivision preserves all eight recesses without booleans.
        cuts_x = sorted(set([-1.32, 1.32] + [v for h in holes for v in h[0]]))
        cuts_z = sorted(set([lo, hi] + [v for h in holes for v in h[1] if lo < v < hi]))
        for a, b in zip(cuts_x[:-1], cuts_x[1:]):
            for c, d in zip(cuts_z[:-1], cuts_z[1:]):
                mid = ((a + b) / 2, (c + d) / 2)
                in_hole = any(hx[0] < mid[0] < hx[1] and hz[0] < mid[1] < hz[1]
                              for hx, hz in holes)
                if not in_hole:
                    # Adjacent subdivision cells meet; only board joints are dark seams.
                    left = .002 if a == -1.32 else 0
                    right = .002 if b == 1.32 else 0
                    front = .0015 if c == lo else 0
                    back = .0015 if d == hi else 0
                    box("Table_SevenCutPlanks", ((a+b+left-right)/2, .735, (c+d+front-back)/2),
                        (b-a-left-right, .09, d-c-front-back), WOOD, 0,
                        uv=lambda p, n=board: (p[0]*.37+n*.043,p[2]*.67+n*.137))
    # Chamfered outside rail, deliberately below the playing surface.
    for z in (-.852, .852):
        box("Table_BevelledRim", (0, .737, z), (2.64, .075, .016), WOOD_LIGHT, .006)
    for x in (-1.312, 1.312):
        box("Table_BevelledRim", (x, .737, 0), (.016, .075, 1.704), WOOD_LIGHT, .006)
    for idx, (hx, hz) in enumerate(holes):
        cx, cz = sum(hx)/2, sum(hz)/2
        box("Table_RecessFloors", (cx, .768, cz),
            (SOCKET_SIZE[0], .012, SOCKET_SIZE[1]), WOOD_DARK, .002)
        # A thin inset brass/black keyline, no raised card rails.
        for z in (hz[0] + .003, hz[1] - .003):
            box("Table_RecessInlay", (cx, .7752, z), (.224, .0014, .0018), BRASS_DULL)
        for x in (hx[0] + .003, hx[1] - .003):
            box("Table_RecessInlay", (x, .7752, cz), (.0018, .0014, .314), BRASS_DULL)
        # Bright, short mitred corners catch the fire without becoming card rails.
        for sx in (-1,1):
            for sz in (-1,1):
                x, z = cx+sx*.110, cz+sz*.155
                box("Table_RecessInlay", (x-sx*.009, .77525, z),
                    (.020, .0015, .003), BRASS)
                box("Table_RecessInlay", (x, .77525, z-sz*.011),
                    (.003, .0015, .024), BRASS)
        lane = idx//2
        for k in range(lane+1):
            box("Table_RecessInlay", (cx+(k-lane/2)*.006, .7752,
                cz-math.copysign(.146,cz)), (.002, .0012, .009), BRASS)
    for cx in SOCKET_X:
        lane_engraving(cx)
    # Sparse scraped grain on top, excluding the quiet central playing field.
    quiet = [(-.54,.54,-.37,.37)] + [
        (cx-CARD_SIZE[0]/2-.008,cx+CARD_SIZE[0]/2+.008,
         cz-CARD_SIZE[1]/2-.008,cz+CARD_SIZE[1]/2+.008)
        for cx,cz in DECK_CENTRES] + [
        (cx-hx,cx+hx,cz-hz,cz+hz) for cx,cz,hx,hz in PROP_FOOTPRINTS] + [
        (-1.08, -.84, .31, .55)]  # Keep raised grain clear of the near-left candle and wax.
    for i in range(180):
        z = RNG.uniform(-.82, .82)
        x = RNG.uniform(-1.26, 1.20)
        length = RNG.uniform(.025, .24)
        if abs(z) < .54 and abs(x) < .61:
            continue
        end = (min(1.28, x+length), .78065, z + RNG.uniform(-.002, .002))
        width = RNG.uniform(.00035, .00105)
        mat = RNG.choice([GRAIN, GRAIN, WOOD_LIGHT])
        # Consume the original draws before clipping; candle wax and chapel stone
        # must not change when a fibre is excluded from a newly reserved footprint.
        if any(x-width < right and end[0]+width > left and
               min(z,end[2])-width < front and max(z,end[2])+width > back
               for left,right,back,front in quiet):
            continue
        line("Table_HandInkedFibres", (x, .78055, z),
             end, width, mat)
    for x, z, length in [(-1.1, .41, .32), (.73, .55, .4), (-.77, -.67, .42),
                           (.69, -.48, .30), (-1.17, -.22, .24)]:
        if any(x-.003 < right and x+length+.003 > left and
               z-.006 < front and z+.012 > back for left,right,back,front in quiet):
            continue
        points = [(x + length*t/7, .7808, z + math.sin(t*2.7)*.003) for t in range(8)]
        tube("Table_SplitGrain", points, .002, INK, sides=4)
        line("Table_SplitGrain", (x+length*.47,.7809,z),
             (x+length*.65,.7809,z+.009),.0011,INK)
    for x,z in [(.96,.49),(-.89,-.42),(-.69,.57),(1.18,-.25)]:
        if any(x-.052 < right and x+.052 > left and
               z-.013 < front and z+.013 > back
               for left,right,back,front in quiet):
            continue
        for r in range(4):
            points = []
            for k in range(20):
                t = -.15 + (TAU-.4)*k/19
                points.append((x+math.cos(t)*(.018+r*.011),.7809,
                               z+math.sin(t)*(.003+r*.003)))
            tube("Table_HandInkedFibres",points,.0008,
                 GRAIN if r%2 else WOOD_LIGHT,sides=4)
    # Four hammered corner saddles, rivets, and engraved divergent branches.
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx*1.14, sz*.70
            box("Table_CornerSaddles", (x, .784, z), (.23, .008, .22), BRASS_DULL, .014)
            box("Table_CornerSaddles", (sx*1.314, .722, z), (.015, .118, .22), BRASS_DULL, .006)
            glyph(x, .789, z, .95, INK)
            for dx in (-.082, .082):
                for dz in (-.075, .075):
                    lathe("Table_HammeredRivets", (x+dx, .788, z+dz),
                          [(.010, 0), (.010, .004), (.006, .007)], BRASS, 7)
            for k in range(5):
                xx, zz = x + sx*(.074-k*.012), z + sz*(.02+k*.012)
                line("Table_EngravedSigns", (xx, .789, zz), (xx-sx*.022, .789, zz+sz*.011), .0012, INK)
    # Side witnesses stop short of the two runtime deck footprints.
    for x in (-.67, .67):
        for z in (-.40, .40):
            glyph(x, .782, z, .47)
    # Main candles have exact contractual flame positions.
    candle((-.960, .780, .43), .040, .185, .233)
    candle((.857, .780, -.31), .037, .172, .156)
    # Melted puddles: asymmetrical, extremely low geometry, well outside cards.
    for cx, cz in [(-.967, .43), (.86, -.31)]:
        for k in range(6):
            t = RNG.uniform(0, TAU)
            ellipsoid("Table_WaxSpills", (cx + math.cos(t)*.077, .783, cz+math.sin(t)*.068),
                      (.027, .003, .021), WAX_DARK, 9, 4)
    # Reserve the retired prop's RNG span so unrelated chapel geometry and wax
    # remain byte-for-byte stable; actual cards and both decks belong to runtime.
    for _ in range(22):  # Eleven layers, one yaw and one lateral jitter each.
        RNG.random()
    # A forged upright staple on two raised feet, not an inclined ring passing
    # through a plate. The plate's open front channel clears the first link.
    restraint_iron = material("Warm burnished restraint iron",(.16,.137,.111),.39,.76)
    bar_radius = .016  # 32 mm forged bar, including the first and cuff-end rings.
    staple_half_width = .076
    staple_rise = .015
    # Seated rotations keep the small, thick eyes clear on the original course.
    link_poses = [(10,30,0),(-25,-5,-15),(-15,10,10),(10,10,10),
                  (10,0,-10),(30,-30,20),(20,0,-20),(-10,10,-20),
                  (-10,20,0),(25,-20,10),(20,-20,0),(0,0,0)]
    # Keep the original route and cuff height; individual links seat on the wood.
    rest_y = .78+.008+.036/math.sqrt(2)+.0005
    course = [(.660,.593),(.665,.645),(.695,.690),(.700,.735),
              (.660,.785),(.550,.835),(.470,.890)]
    from mathutils.bvhtree import BVHTree
    support_vertices,support_faces = [],[]
    for name in ("Table_SevenCutPlanks","Table_BevelledRim","Table_HandInkedFibres",
                 "Table_SplitGrain","Table_EngravedSigns"):
        part = BATCHES[name]
        start = len(support_vertices)
        support_vertices.extend(part.vertices)
        support_faces.extend(tuple(start+i for i in f) for f in part.faces)
    surface = BVHTree.FromPolygons(support_vertices,support_faces)
    for sx in (-1, 1):
        # Translate the complete restraint, including its plate, eyes and cuff.
        # Leave the rectangular scroll/end caps clear and pass in front of the book.
        offset = Vector((sx*.120+(-.012 if sx<0 else 0),0,.032))
        anchor_shift = .306  # Axis z=.608; plate front z=.630, ahead of the closed book.
        x = sx*.66+offset.x
        # A compact channel and smaller collars clear the thick eye and old rivets.
        outline = [(-.092,.201),(.092,.201),(.092,.292),(.044,.292),
                   (.044,.267),(.036,.267),(.036,.215),(-.036,.215),
                   (-.036,.267),(-.044,.267),(-.044,.292),(-.092,.292)]
        inset = [(-.090,.203),(.090,.203),(.090,.290),(.045,.290),
                 (.045,.267),(.037,.267),(.037,.213),(-.037,.213),
                 (-.037,.267),(-.045,.267),(-.045,.290),(-.090,.290)]
        corners = len(outline)
        vertices = [(x+dx,y,z+offset.z+anchor_shift)
                    for y,ring in ((.780,inset),(.782,outline),(.796,outline),(.798,inset))
                    for dx,z in ring]
        faces = [tuple(reversed(range(corners))),tuple(range(corners*3,corners*4))]
        for layer in range(3):
            for i in range(corners):
                faces.append((layer*corners+i,layer*corners+(i+1)%corners,
                              (layer+1)*corners+(i+1)%corners,(layer+1)*corners+i))
        batch("Table_IronAnchors").add(vertices,faces,restraint_iron)
        for side in (-1,1):
            # Hollow collars sit ON the plate. Only the hidden leg end welds
            # into the bottom of its bore; no part of the arch enters the plate.
            lathe("Table_IronAnchors",(x+side*staple_half_width,.798,.270+offset.z+anchor_shift),
                  [(.012,0),(.012,.003),(.012,.006),(.012,.020),
                   (.0102,.020),(.0102,.011),(.001,.011)],restraint_iron,16)
        arch = [(x-staple_half_width,.808,.270+offset.z+anchor_shift)]
        for i in range(25):
            angle = math.pi*(1-i/24)
            arch.append((x+staple_half_width*math.cos(angle),.826+staple_rise*math.sin(angle),.270+offset.z+anchor_shift))
        arch.append((x+staple_half_width,.808,.270+offset.z+anchor_shift))
        tube("Table_IronAnchors",arch,.009,restraint_iron,8,normal=(0,0,1))
        for dx in (-.060,.060):
            for z in (.213,.259):
                lathe("Table_ShacklePins", (x+dx,.798,z+offset.z+anchor_shift),
                      [(.0065,0),(.007,.003),(.0045,.006)], BRASS, 8)
        path = smooth_path([Vector((sx*cx,rest_y,cz))+offset for cx,cz in course])
        bend_radius = .170
        for i in range(1,33):
            angle = math.pi*.5*i/32
            path.append(Vector((sx*.47,rest_y-bend_radius+bend_radius*math.cos(angle),
                                .890+bend_radius*math.sin(angle)))+offset)
        eye_y, cuff_z = rest_y-bend_radius-.070,.890+bend_radius+offset.z
        path.append(Vector((sx*.47+offset.x,eye_y,cuff_z)))
        # 144 x 112 mm outer eyes (formerly 136 x 104), with the full 32 mm bar.
        chain("Table_ForegroundChains",path,restraint_iron,spacing=.0703,
              wire=bar_radius,minor=.040,major=.056,angles=(sx*45,-sx*45),surface=surface,
              first_size=(.054,.040,bar_radius),first_angle=sx*90,
              relax_angles=(.780,.930),
              last_size=(.052,.036,bar_radius),capsule=True,
              poses=[(-sx*yaw,-sx*twist,pitch) for yaw,twist,pitch in link_poses],
              end_names=("Table_ForegroundChains","Table_OpenShackles"))
        # Wide iron cuffs hang naturally below the near edge, with the same clear
        # openings as the links, broad bands, a hinge and brass-riveted lock face.
        cuff_x,cuff_y = sx*.47+offset.x,eye_y-.137
        verts = []
        for k in range(21):
            t = -.24+(TAU-.58)*k/20
            for rx,ry,dz in [(.107,.087,-.034),(.081,.061,-.034),
                             (.081,.061,.034),(.107,.087,.034)]:
                verts.append((cuff_x+rx*math.cos(t),cuff_y+ry*math.sin(t),cuff_z+dz))
        faces = [(3,2,1,0),(80,81,82,83)]
        for k in range(20):
            for j in range(4):
                faces.append((k*4+j,k*4+(j+1)%4,(k+1)*4+(j+1)%4,(k+1)*4+j))
        batch("Table_OpenShackles").add(verts,faces,restraint_iron)
        box("Table_OpenShackles", (cuff_x-.103,cuff_y,cuff_z),
            (.039,.051,.080),restraint_iron,.007)
        box("Table_OpenShackles", (cuff_x+.097,cuff_y-.017,cuff_z),
            (.045,.058,.075),restraint_iron,.007)
        box("Table_ShacklePins", (cuff_x+.098,cuff_y-.017,cuff_z+.040),
            (.031,.041,.009),BRASS_DULL,.003)
        ellipsoid("Table_ShacklePins", (cuff_x+.098,cuff_y-.012,cuff_z+.046),
                  (.004,.004,.002),INK,8,4)
        line("Table_ShacklePins", (cuff_x+.098,cuff_y-.014,cuff_z+.046),
             (cuff_x+.098,cuff_y-.025,cuff_z+.046),.0017,INK)
        for t in (.8,2.1,3.8,5.1):
            ellipsoid("Table_ShacklePins",
                      (cuff_x+.094*math.cos(t),cuff_y+.074*math.sin(t),cuff_z+.036),
                      (.007,.007,.004),BRASS,8,4)


def build_chapel():
    # Deep mortar envelope; masonry is separate and deliberately irregular.
    box("Chapel_Mortar", (0, 3.25, -6.70), (6.6, 6.5, .30), MORTAR)
    for sx in (-1, 1):
        box("Chapel_Mortar", (sx*3.20, 2.65, -2.80), (.32,5.3,8.0), MORTAR)
    box("Chapel_Foundation", (0,-.10,-2.5), (7,.18,10.0), MORTAR)
    # A closed, dark barrel vault above the three pointed transverse arches.
    # The player never sees an open grey world through the top of the chapel.
    for j in range(18):
        x0,x1 = -3.2+6.4*j/18,-3.2+6.4*(j+1)/18
        y0 = 4.38+1.58*math.sqrt(max(0,1-(x0/3.2)**2))
        y1 = 4.38+1.58*math.sqrt(max(0,1-(x1/3.2)**2))
        verts = [(x0,y0,1.7),(x1,y1,1.7),(x1,y1,-6.7),(x0,y0,-6.7),
                 (x0,y0+.20,1.7),(x1,y1+.20,1.7),(x1,y1+.20,-6.7),(x0,y0+.20,-6.7)]
        batch("Chapel_StoneVault").add(verts,[(0,1,2,3),(4,7,6,5),(0,4,5,1),
            (1,5,6,2),(2,6,7,3),(3,7,4,0)],STONES[3])
    for z in (-.58,-2.42,-4.18,-6.19):
        points = []
        for i in range(33):
            x = -3.18+6.36*i/32
            y = 4.37+1.58*math.sqrt(max(0,1-(x/3.2)**2))
            points.append((x,y-.025,z))
        tube("Chapel_VaultRibs",points,.059,STONES[1],sides=7)
    # Broad uneven flagstones, chips, incised seams, mineral veins.
    for row in range(13):
        z = 1.6-row*.64
        for col in range(10):
            x = -3.1+col*.66 + (row%2)*.16
            box("Chapel_Flagstones", (x, -.026+RNG.uniform(-.007,.007), z),
                (.63+RNG.uniform(-.025,.015), .065, .608+RNG.uniform(-.02,.015)),
                RNG.choice(STONES[:4]+STONES[5:]), .022, RNG.uniform(-.012,.012))
            if RNG.random() < .18:
                line("Chapel_FloorScars", (x-.20,.010,z-.21), (x+.13,.010,z+.12), .004, MORTAR)
    for row in range(18):
        y = .18+row*.36
        for col in range(10):
            x = -3.05+col*.66 + (row%2)*.30
            box("Chapel_RearMasonry", (x,y,-6.49+RNG.uniform(-.022,.025)),
                (.62+RNG.uniform(-.03,.02), .322+RNG.uniform(-.02,.012), .26),
                RNG.choice(STONES[:4]+STONES[5:]), RNG.uniform(.018,.035), RNG.uniform(-.012,.012))
        for sx in (-1,1):
            for col in range(12):
                z = 1.15-col*.66-(row%2)*.30
                box("Chapel_SideMasonry", (sx*(3.04+RNG.uniform(-.02,.02)),y,z),
                    (.24,.322+RNG.uniform(-.02,.015),.62+RNG.uniform(-.02,.02)),
                    RNG.choice(STONES[:4]+STONES[5:]), .025, RNG.uniform(-.009,.009))
    # Fallen fragments and a few thin laminar chips gather at wall bases.
    for sx in (-1,1):
        for k in range(30):
            x,z = sx*RNG.uniform(2.58,2.88),RNG.uniform(-6.15,.85)
            box("Chapel_FallenRubble",(x,RNG.uniform(.015,.035),z),
                (RNG.uniform(.035,.13),RNG.uniform(.025,.075),RNG.uniform(.04,.13)),
                RNG.choice(STONES[:4]+STONES[5:]),.01,RNG.uniform(-math.pi,math.pi))
    # Three nested structural planes: a vaulted nave, apse arch and distant blind niche.
    for width,spring,z in [(1.74,2.24,-2.42),(1.43,2.10,-4.18),(.86,1.93,-6.19)]:
        arch(0,z,width,spring,.23,.33,TRIM_STONES,24)
        arch(0,z+.19,width-.065,spring-.015,.057,.12,TRIM_STONES,24)
        for sx in (-1,1):
            x = sx*(width+.08)
            box("Chapel_ColumnBases", (x,.14,z+.06), (.50,.28,.54), STONES[2], .035)
            box("Chapel_ColumnBases", (x,.32,z+.06), (.38,.12,.43), TRIM_STONES[1], .016)
            lathe("Chapel_TallPiers", (x,.37,z+.06), [
                (.18,0),(.18,.10),(.132,.17),(.126,spring-.69),
                (.17,spring-.63),(.195,spring-.54),(.195,spring-.38)], STONES[1],10)
            for dx,dz in [(-.12,.07),(.12,.07),(0,.17)]:
                lathe("Chapel_ClusteredRibs", (x+dx,.38,z+dz), [
                    (.062,0),(.062,.075),(.043,.13),(.043,spring-.56),
                    (.068,spring-.48),(.071,spring-.38)], TRIM_STONES[1],8)
            box("Chapel_Capitals", (x,spring-.055,z+.06), (.47,.16,.47), TRIM_STONES[2], .024)
            for j in range(4):
                # Geometric crockets, chipped rather than ornate imported decoration.
                ellipsoid("Chapel_CapitalCrockets", (x+(j-1.5)*.085,spring-.09,z+.30),
                          (.057,.091,.045), TRIM_STONES[j%3],6,4)
    # Side blind arcades seen obliquely from the player's chair.
    for sx in (-1,1):
        for z in (-.45,-2.8,-5.20):
            arch(sx*2.86,z,.77,1.65,.16,.15,TRIM_STONES,18,side=True)
            for dz in (-.80,.80):
                lathe("Chapel_SidePilasters", (sx*2.86,.13,z+dz),
                      [(.17,0),(.17,.14),(.09,.24),(.09,1.43),(.16,1.52)], STONES[3],8)
    # Broken wall saints in shadow: faceless heads, eroded drapery, missing limbs.
    for sx,z in [(-1,-2.56),(1,-2.72),(-1,-5.31),(1,-5.41)]:
        x = sx*2.35
        box("Chapel_EffigyPedestals", (x,.42,z), (.54,.84,.48), STONES[2], .037)
        box("Chapel_EffigyPedestals", (x,.89,z), (.68,.13,.61), TRIM_STONES[1], .025)
        # The robe is a jagged stone tent, not a featureless cylinder.
        verts = []
        for ring,(yy,rx,rz) in enumerate([(.94,.26,.17),(1.25,.21,.15),
                                         (1.75,.15,.13),(1.92,.22,.13),(2.03,.12,.10)]):
            for k in range(12):
                t = TAU*k/12
                fold = 1 + (.16 if k%2 else -.13)
                verts.append((x+math.cos(t)*rx*fold, yy+RNG.uniform(-.018,.018),
                              z+math.sin(t)*rz*fold))
        faces = []
        for j in range(4):
            for k in range(12):
                a = j*12+k
                faces.append((a,j*12+(k+1)%12,(j+1)*12+(k+1)%12,a+12))
        faces.extend([tuple(reversed(range(12))),tuple(range(48,60))])
        batch("Chapel_BrokenFacelessSaints").add(verts,faces,STONES[2])
        ellipsoid("Chapel_BrokenFacelessSaints", (x,2.19,z+.018), (.115,.172,.12), TRIM_STONES[0],9,6)
        # Smooth blank face plane with a brutal diagonal crack; no eyes or mouth.
        line("Chapel_EffigyScars", (x-.05,2.28,z+.124), (x+.027,2.10,z+.124), .006, MORTAR)
        tube("Chapel_BrokenFacelessSaints", [(x-sx*.20,1.89,z),(x-sx*.30,1.66,z+.06)],
             .075, STONES[1],7,radii=[.085,.057])
        # One empty wrist socket and pieces of the missing arm on the plinth.
        ellipsoid("Chapel_BrokenFragments", (x+sx*.17,.992,z+.18), (.074,.043,.09), STONES[1],7,4)
        for k in range(4):
            line("Chapel_EffigyScars", (x-.15+k*.10,1.03,z+.157),
                 (x-.09+k*.06,1.61,z+.142), .005, MORTAR)
    # Apse reliquary and eroded original sun-wheel relief, safely behind the figure.
    box("Chapel_ApseAltar", (0,.48,-5.78), (1.63,.93,.62), STONES[1], .045)
    box("Chapel_ApseAltar", (0,.99,-5.78), (1.83,.14,.77), TRIM_STONES[1], .035)
    for x in (-.57,0,.57):
        arch(x,-5.455,.14,.53,.034,.025,TRIM_STONES,12)
    ring_points = [(math.cos(t)*.57, 2.92+math.sin(t)*.57,-6.275)
                   for t in [TAU*i/40 for i in range(41)]]
    tube("Chapel_ErodedWheelRelief",ring_points,.048,TRIM_STONES[0],7,cap=False)
    for k in range(9):
        t = TAU*k/9+.2
        line("Chapel_ErodedWheelRelief", (math.cos(t)*.22,2.92+math.sin(t)*.22,-6.27),
             (math.cos(t)*.49,2.92+math.sin(t)*.49,-6.27),.027,TRIM_STONES[k%3])
    # Drooping chains break the otherwise rigid architecture, without crossing the mask.
    for sx in (-1,1):
        points = []
        for i in range(129):
            t = i/128
            points.append((sx*(1.80+1.04*t),2.65-.60*math.sin(math.pi*t),-2.03+.03*t))
        cores = chain("Chapel_SuspendedChains",points,IRON,frame_up=(0,0,1))
        # Fixed end eyes are welded to standoffs, not left floating beside the
        # stone. Only these weld joints intentionally overlap their support.
        box("Chapel_ChainMounts",(sx*1.80,2.65,-2.25),(.12,.12,.04),IRON,.009)
        point = min(cores[0],key=lambda p:p.z)
        tube("Chapel_ChainMounts",[point,(point.x,point.y,-2.258)],.012,IRON,8)
        box("Chapel_ChainMounts",(sx*2.928,2.65,-2.00),(.065,.12,.14),IRON,.009)
        point = max(cores[-1],key=lambda p:abs(p.x))
        tube("Chapel_ChainMounts",[point,(sx*2.947,point.y,point.z)],.012,IRON,8)
        # Tall candle racks, three uneven candles each, plus floor votive clusters.
        x,z = sx*2.0,-1.80
        lathe("Chapel_VotiveStands",(x,.015,z),[
            (.26,0),(.23,.055),(.12,.09),(.045,.17),(.038,.69),
            (.10,.72),(.23,.75),(.24,.775)],IRON,12)
        for dx,h in [(-.13,.14),(0,.23),(.13,.12)]:
            candle((x+dx,.79,z),.028,h)
        for dx,dz,h in [(-.13,-.04,.11),(.02,.08,.19),(.13,-.05,.15),(.20,.06,.085)]:
            candle((sx*2.61+dx,.02,-3.86+dz),.028,h)
        for dx,h in [(-.27,.15),(-.10,.10),(.13,.19),(.29,.12)]:
            candle((dx,1.065,-5.77+sx*.08),.024,h)
    # Small dry mineral runs and chipped masonry highlights, not extra scene nodes.
    for sx in (-1,1):
        for k in range(35):
            z = RNG.uniform(-5.9,.8)
            y = RNG.uniform(.5,3.8)
            line("Chapel_MineralStreaks",(sx*2.903,y,z),
                 (sx*2.901,y-RNG.uniform(.04,.31),z+.009),.004,STONES[4])


def verify_glb(path):
    data = path.read_bytes()
    magic, version, length = struct.unpack_from("<4sII",data)
    assert magic == b"glTF" and version == 2 and length == len(data)
    chunk_length, kind = struct.unpack_from("<II",data,12)
    assert kind == 0x4E4F534A
    gltf = json.loads(data[20:20+chunk_length])
    names = [n.get("name","") for n in gltf["nodes"]]
    assert len(names) == len(set(names)), "Duplicate exported node names"
    expected = {name: p for name,p in FLAMES}
    for node in gltf["nodes"]:
        name = node.get("name","")
        if name in expected:
            assert "mesh" not in node
            assert max(abs(a-b) for a,b in zip(node["translation"],expected[name])) < .00001
    assert set(expected).issubset(names)
    assert "cameras" not in gltf
    assert "KHR_lights_punctual" not in gltf.get("extensions",{})
    tris = sum(gltf["accessors"][p["indices"]]["count"]//3
               for m in gltf["meshes"] for p in m["primitives"])
    assert tris < 180000
    assert len(gltf["nodes"]) < 120
    assert len(gltf.get("images",[])) == 2
    table_mesh = next(n["mesh"] for n in gltf["nodes"] if n.get("name") == "Table_SevenCutPlanks")
    bounds = [gltf["accessors"][p["attributes"]["POSITION"]]
              for p in gltf["meshes"][table_mesh]["primitives"]]
    assert abs(max(p["max"][1] for p in bounds)-.78) < .000001
    assert abs(min(p["min"][1] for p in bounds)-.69) < .000001
    assert not {"Table_BlankCardDeck","Table_DeckCover"}.intersection(names)
    assert "Table_RitualBrass" not in names, "The retired chalice is still exported"
    assert all(SOCKET_SIZE[i] > CARD_SIZE[i] for i in (0,1))
    restraints = ("Table_IronAnchors","Table_ShacklePins",
                  "Table_ForegroundChains","Table_OpenShackles")
    # A conservative swept box also covers the full-width closed rolls, end rings
    # and the sheet's 0.12 rad withdrawal turn, not just its narrowed old corners.
    keepouts = {
        "rectangular_scroll_sweep": ((-.670,.760,-1.60),(.670,2.0,.670)),
        "closed_book": ((.640,.777,.230),(.900,.840,.525)),
        "battle_cards_and_decks": ((-.550,.775,-.520),(1.02,1.20,.230)),
    }
    for name in restraints:
        part = BATCHES[name]
        for face in part.faces:
            points = [part.vertices[i] for i in face]
            low = [min(p[axis] for p in points) for axis in range(3)]
            high = [max(p[axis] for p in points) for axis in range(3)]
            for label,(minimum,maximum) in keepouts.items():
                assert not all(low[i] < maximum[i] and high[i] > minimum[i]
                               for i in range(3)), f"{name} enters {label}"
    print("CHAPEL_VERIFIED",json.dumps({
        "bytes":len(data),"nodes":len(gltf["nodes"]),"meshes":len(gltf["meshes"]),
        "triangles":tris,"materials":len(gltf["materials"]),
        "embedded_images":len(gltf["images"]),"flame_markers":expected,
        "table_top_y":.78,"socket_centres":[[x,z] for x in SOCKET_X for z in SOCKET_Z],
        "socket_size":SOCKET_SIZE,"socket_floor_y":.774,
        "pair_engraving_top_y":.78025,"deck_centres":DECK_CENTRES,
        "card_size":CARD_SIZE,"instrument_seats":PROP_FOOTPRINTS,
        "instrument_seat_y":.780,"restraint_keepouts":keepouts,
        "relief_top_y":{name:max(p[1] for p in BATCHES[name].vertices)
                        for name in ("Table_HandInkedFibres","Table_SplitGrain",
                                     "Table_EngravedSigns","Table_LaneBrass")}},ensure_ascii=False))


def preview(path):
    # Temporary Blender-only inspection setup. No lights or cameras enter the GLB.
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1440
    scene.render.resolution_y = 810
    scene.render.resolution_percentage = 100
    scene.world.color = (.10,.10,.10)
    # Enumerated properties are inspected rather than relying on localized names.
    formats = [i.identifier for i in scene.render.image_settings.bl_rna.properties["file_format"].enum_items]
    scene.render.image_settings.file_format = next(i for i in formats if i == "PNG")
    camera = bpy.data.cameras.new("ArtReviewCamera")
    obj = bpy.data.objects.new("ArtReviewCamera",camera)
    scene.collection.objects.link(obj)
    obj.location = xyz((0,1.50,1.48))
    target = Vector(xyz((0,1.03,-.36)))
    obj.rotation_euler = (target-obj.location).to_track_quat("-Z","Y").to_euler()
    camera.type = next(i.identifier for i in camera.bl_rna.properties["type"].enum_items if i.identifier == "PERSP")
    # 55 degree vertical FOV at the contractual 16:9 composition.
    camera.lens = 36 / (2 * math.tan(math.radians(55/2)) * (16/9))
    scene.camera = obj
    for name,p in FLAMES:
        data = bpy.data.lights.new("Review_"+name,type="POINT")
        data.energy = 8 if p[1] > .7 else 4
        data.color = (1,.48,.16)
        data.shadow_soft_size = .07
        light = bpy.data.objects.new(data.name,data)
        scene.collection.objects.link(light)
        light.location = xyz((p[0],p[1]+.025,p[2]))
    def area(name,p,target,power,color,size):
        data = bpy.data.lights.new(name,type="AREA")
        data.energy, data.color, data.shape, data.size = power,color,"DISK",size
        obj = bpy.data.objects.new(name,data)
        scene.collection.objects.link(obj)
        obj.location = xyz(p)
        obj.rotation_euler = (Vector(xyz(target))-obj.location).to_track_quat("-Z","Y").to_euler()
    area("ReviewCoolSky",(0,4.7,-2.8),(0,1,-1.8),150,(.30,.38,.48),4)
    area("ReviewTableBounce",(0,2.3,.8),(0,.7,-.15),45,(.72,.47,.29),3)
    area("ReviewApseRim",(0,3.7,-5.0),(0,1.8,-2.8),80,(.40,.43,.50),2)
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    obj = scene.camera
    obj.location = xyz((2.3,2.6,4.2))
    obj.rotation_euler = (Vector(xyz((0,1.4,-2.2)))-obj.location).to_track_quat("-Z","Y").to_euler()
    obj.data.lens = 15.5
    scene.render.filepath = str(path.with_name(path.stem+"-overview"+path.suffix))
    bpy.ops.render.render(write_still=True)


def main():
    global WOOD, WOOD_LIGHT, WOOD_DARK, GRAIN, INK, BRASS, BRASS_DULL, IRON
    global WAX, WAX_LIT, WAX_DARK
    global MORTAR, STONES, TRIM_STONES
    if not bpy.app.background:
        raise RuntimeError("Run chapel.py in background Blender with --factory-startup; the open scene is not touched.")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    wood_image = paint_image("Obscura_Original_InkedOak",512,"wood")
    stone_image = paint_image("Obscura_Original_ChalkAndSoot",512,"stone")
    WOOD = material("Ink-washed ancient oak",(.27,.16,.08),image=wood_image)
    WOOD_LIGHT = material("Raw scraped grain",(.255,.16,.083))
    WOOD_DARK = material("Oak endgrain and sockets",(.070,.039,.022))
    GRAIN = material("Drawn dark fibres",(.078,.039,.019))
    INK = material("Carved shadow",(.017,.012,.009))
    BRASS = material("Hammered warm brass",(.42,.255,.105),.48,.68)
    BRASS_DULL = material("Oxidised engraved brass",(.25,.158,.068),.67,.53)
    IRON = material("Scuffed forged iron",(.073,.068,.057),.63,.66)
    WAX = material("Old beeswax",(.64,.48,.26),.8)
    WAX_LIT = material("Pale wax runs",(.76,.60,.36),.79)
    WAX_DARK = material("Scorched ochre wax",(.30,.19,.075),.91)
    MORTAR = material("Cold recessed mortar",(.048,.043,.039))
    STONES = [
        material("Painted sandstone",(.30,.27,.23),image=stone_image),
        material("Umber stone",(.23,.208,.172),image=stone_image),
        material("Ash-grey worn stone",(.32,.288,.238),image=stone_image),
        material("Soot-dark stone",(.18,.166,.146),image=stone_image),
        material("Pale mineral scratches",(.37,.34,.28)),
        material("Ochre worn stone",(.268,.239,.189),image=stone_image)]
    TRIM_STONES = [STONES[0],STONES[2],STONES[5]]
    build_table()
    build_chapel()
    objects = [b.finish() for b in BATCHES.values()]
    for obj in objects:
        assert all(math.isfinite(v) for p in obj.data.vertices for v in p.co)
        obj["original_art"] = "Obscura / Chapel of the Unnumbered"
    tabletop = bpy.data.objects["Table_SevenCutPlanks"]
    floors = bpy.data.objects["Table_RecessFloors"]
    for x in SOCKET_X:
        for z in SOCKET_Z:
            for dx in (-SOCKET_SIZE[0]/2+.001,0,SOCKET_SIZE[0]/2-.001):
                for dz in (-SOCKET_SIZE[1]/2+.001,0,SOCKET_SIZE[1]/2-.001):
                    ray = Vector(xyz((x+dx,2,z+dz)))
                    hit, *_ = tabletop.ray_cast(ray,Vector((0,0,-1)))
                    assert not hit, "A socket has been closed by tabletop geometry"
            hit,p,*_ = floors.ray_cast(Vector(xyz((x,2,z))),Vector((0,0,-1)))
            assert hit and abs(p.z-.774) < .000001, "Socket floor violates contract"
            # Both sides of every lip establish the actual .235 x .325 opening.
            for axis,half in ((0,SOCKET_SIZE[0]/2),(2,SOCKET_SIZE[1]/2)):
                for side in (-1,1):
                    for inset in (-.0001,.0001):
                        point = [x,2,z]
                        point[axis] += side*(half+inset)
                        hit,*_ = tabletop.ray_cast(Vector(xyz(point)),Vector((0,0,-1)))
                        assert hit == (inset > 0), "Socket aperture violates contract"
    for x,z in [(0,0),(-.26,-.18),(.26,.18),(-.58,.1),(.58,.1),(-1.1,0),(1.1,0)]:
        hit, p, *_ = tabletop.ray_cast(Vector(xyz((x,2,z))),Vector((0,0,-1)))
        assert hit and abs(p.z-.78) < .000001, "Table surface violates contract"
    for name in ("Table_EngravedSigns","Table_HandInkedFibres","Table_SplitGrain",
                 "Table_LaneEngraving","Table_LaneBrass"):
        part = BATCHES[name]
        for face in part.faces:
            points = [part.vertices[i] for i in face]
            for cx,cz in DECK_CENTRES:
                overlap = (min(p[0] for p in points) < cx+CARD_SIZE[0]/2 and
                           max(p[0] for p in points) > cx-CARD_SIZE[0]/2 and
                           min(p[2] for p in points) < cz+CARD_SIZE[1]/2 and
                           max(p[2] for p in points) > cz-CARD_SIZE[1]/2)
                assert not overlap, "Table ornament enters a runtime deck footprint"
            for cx,cz,hx,hz in PROP_FOOTPRINTS:
                overlap = (min(p[0] for p in points) < cx+hx and
                           max(p[0] for p in points) > cx-hx and
                           min(p[2] for p in points) < cz+hz and
                           max(p[2] for p in points) > cz-hz)
                assert not overlap, "Raised grain or a mark enters an instrument seat"
    for cx,cz,hx,hz in PROP_FOOTPRINTS:
        for dx in (-hx,0,hx):
            for dz in (-hz,0,hz):
                hit,p,*_ = tabletop.ray_cast(Vector(xyz((cx+dx,2,cz+dz))),Vector((0,0,-1)))
                assert hit and abs(p.z-.780) < .000001, "Instrument seat is not level"
    bpy.context.scene.unit_settings.system = next(
        i.identifier for i in bpy.context.scene.unit_settings.bl_rna.properties["system"].enum_items
        if i.identifier == "METRIC")
    bpy.context.scene.unit_settings.scale_length = 1
    target = ROOT / "assets" / "chapel.glb"
    target.parent.mkdir(parents=True,exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(target),export_format="GLB",export_yup=True,
        export_materials="EXPORT",export_extras=True,export_animations=False,
        export_cameras=False,export_lights=False,export_apply=True)
    verify_glb(target)
    args = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview",type=Path)
    options = parser.parse_args(args)
    if options.preview:
        options.preview.parent.mkdir(parents=True,exist_ok=True)
        preview(options.preview)


if __name__ == "__main__":
    main()
