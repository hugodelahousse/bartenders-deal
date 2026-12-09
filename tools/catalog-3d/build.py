"""Build catalog items in Blender: USDZ model + studio render per item.

Run through tools/catalog-3d/build.sh, which calls:
  blender -b --factory-startup --python build.py -- [--no-render] [--no-usdz] ids...
"""
import json, math, os, sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
SPECS = os.path.join(HERE, "models.json")
LABELS = os.path.join(HERE, "labels")
STRAW = os.path.join(HERE, "textures/straw.jpg")
USDZ_DIR = os.path.join(ROOT, "Assets/catalog-3d")
RENDERS = os.path.join(ROOT, "artifacts/catalog-3d/renders")
PAINT_TEX = os.path.join(ROOT, "artifacts/catalog-3d/paint-tex")
SEGMENTS = 36
GLASS = 0.0028

CAM_FOCAL = 70.0


def spec_for(iid, specs):
    s = dict(specs["_styles"][specs[iid]["style"]]) if "style" in specs[iid] else {}
    s.update(specs[iid])
    return s


def catmull(points, n=40):
    pts = [points[0]] + points + [points[-1]]
    out = []
    for i in range(1, len(pts) - 2):
        p0, p1, p2, p3 = (Vector(p) for p in pts[i - 1:i + 3])
        for k in range(n // (len(points) - 1)):
            t = k / (n // (len(points) - 1))
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(Vector(points[-1]))
    return [(max(p.x, 0.0), max(p.y, 0.0005)) for p in out]  # (z, r)


def radius_at(profile, z):
    for (z0, r0), (z1, r1) in zip(profile, profile[1:]):
        if z0 <= z <= z1:
            return r0 if z1 == z0 else r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return profile[-1][1]


def lathe(name, rings, close_bottom=True, close_top=False, arc=360.0, uv_repeat=1.0, uv=None, ripple=None, punt=0.0, segments=SEGMENTS):
    """rings: [(z, r)] bottom to top. arc < 360 makes an open band centered on -Y (the front)."""
    full = arc >= 360.0
    segs = segments if full else max(8, int(segments * arc / 360.0))
    cols = segs if full else segs + 1
    verts, faces = [], []
    a0 = -math.radians(arc) / 2
    for z, r in rings:
        for j in range(cols):
            a = a0 + math.radians(arc) * j / segs
            rr = r * (1 + ripple[1] * math.cos(ripple[0] * a)) if ripple else r
            verts.append((rr * math.sin(a), -rr * math.cos(a), z))
    for i in range(len(rings) - 1):
        for j in range(segs):
            j2 = (j + 1) % cols
            faces.append((i * cols + j, i * cols + j2, (i + 1) * cols + j2, (i + 1) * cols + j))
    if close_bottom:
        verts.append((0, 0, rings[0][0] + punt))
        c = len(verts) - 1
        faces += [(c, (j + 1) % cols, j) for j in range(segs)]
    if close_top:
        verts.append((0, 0, rings[-1][0]))
        c = len(verts) - 1
        base = (len(rings) - 1) * cols
        faces += [(c, base + j, base + (j + 1) % cols) for j in range(segs)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    if uv:
        layer = mesh.uv_layers.new(name="UVMap")
        z0, z1 = rings[0][0], rings[-1][0]
        for poly in mesh.polygons:
            for li in poly.loop_indices:
                vi = mesh.loops[li].vertex_index
                if vi >= len(rings) * cols:
                    layer.data[li].uv = (0.5, 0.5)
                    continue
                i, j = divmod(vi, cols)
                u = j / segs
                if full and j == 0 and any(mesh.loops[l].vertex_index % cols == segs - 1 for l in poly.loop_indices):
                    u = 1.0
                layer.data[li].uv = (u * uv_repeat, (rings[i][0] - z0) / max(z1 - z0, 1e-6) * uv[1])
    mesh.validate()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    for p in mesh.polygons:
        p.use_smooth = True
    return obj


def cylinder(name, r, z0, z1, mat):
    obj = lathe(name, [(z0, r), (z1, r)], close_bottom=True, close_top=True)
    bev = obj.modifiers.new("bevel", "BEVEL")
    bev.width, bev.segments = min(0.0012, r * 0.15), 2
    obj.data.materials.append(mat)
    return obj


def facets(m, scale, tilt, jitter):
    """#13 'painted planes': Voronoi cells each get a flat tilted normal and a value shift, like broad brush facets."""
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    coord = nt.nodes.new("ShaderNodeTexCoord")
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.inputs["Scale"].default_value = scale
    vor.inputs["Randomness"].default_value = 0.85
    nt.links.new(coord.outputs["Object"], vor.inputs["Vector"])
    centered = nt.nodes.new("ShaderNodeVectorMath")
    centered.operation = "SUBTRACT"
    centered.inputs[1].default_value = (0.5, 0.5, 0.5)
    nt.links.new(vor.outputs["Color"], centered.inputs[0])
    scaled = nt.nodes.new("ShaderNodeVectorMath")
    scaled.operation = "SCALE"
    scaled.inputs["Scale"].default_value = tilt
    nt.links.new(centered.outputs[0], scaled.inputs[0])
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    add = nt.nodes.new("ShaderNodeVectorMath")
    add.operation = "ADD"
    nt.links.new(geo.outputs["Normal"], add.inputs[0])
    nt.links.new(scaled.outputs[0], add.inputs[1])
    norm = nt.nodes.new("ShaderNodeVectorMath")
    norm.operation = "NORMALIZE"
    nt.links.new(add.outputs[0], norm.inputs[0])
    nt.links.new(norm.outputs[0], bsdf.inputs["Normal"])
    if jitter:
        bw = nt.nodes.new("ShaderNodeRGBToBW")
        nt.links.new(vor.outputs["Color"], bw.inputs[0])
        rng = nt.nodes.new("ShaderNodeMapRange")
        rng.inputs["To Min"].default_value = 1 - jitter
        rng.inputs["To Max"].default_value = 1 + jitter
        nt.links.new(bw.outputs[0], rng.inputs["Value"])
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
        mix.inputs["Factor"].default_value = 1.0
        src = bsdf.inputs["Base Color"].links[0].from_socket if bsdf.inputs["Base Color"].is_linked else None
        if src:
            nt.links.new(src, mix.inputs["A"])
        else:
            mix.inputs["A"].default_value = bsdf.inputs["Base Color"].default_value
        nt.links.new(rng.outputs[0], mix.inputs["B"])
        nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    return m


def bump(m, image, strength):
    nt = m.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(image, check_existing=True)
    b = nt.nodes.new("ShaderNodeBump")
    b.inputs["Strength"].default_value = strength
    b.inputs["Distance"].default_value = 0.004
    nt.links.new(tex.outputs["Color"], b.inputs["Height"])
    nt.links.new(b.outputs["Normal"], nt.nodes["Principled BSDF"].inputs["Normal"])


def principled(name, color, rough=0.5, metal=0.0, transmission=0.0, ior=1.45, image=None, repeat=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Transmission Weight"].default_value = transmission
    bsdf.inputs["IOR"].default_value = ior
    if image:
        tex = m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(image, check_existing=True)
        m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        m.node_tree.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    return m


def ellipsoid(center, radii, segments=12, rings=7):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, location=center)
    obj = bpy.context.object
    obj.scale = radii
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def stem(start, end, radius, tip=None):
    axis = Vector(end) - Vector(start)
    obj = lathe("stem", [(0, radius), (axis.length, tip or radius)], close_top=True, segments=8)
    obj.location = start
    obj.rotation_euler = axis.to_track_quat("Z", "Y").to_euler()
    return obj


def leaf(start, end, width, serrated=False):
    start, end = Vector(start), Vector(end)
    axis = end - start
    side = axis.cross(Vector((0, -1, 0))).normalized()
    if side.length < 0.1:
        side = Vector((1, 0, 0))
    rows = 10 if serrated else 6
    verts = [start]
    for i in range(1, rows):
        t = i / rows
        span = width * math.sin(math.pi * t) ** 0.85 * (0.8 if serrated and i % 2 else 1)
        mid = start + t * axis
        fold = Vector((0, width * math.sin(math.pi * t) * 0.36, 0))
        verts.extend((mid - span * side + fold, mid - fold, mid + span * side + fold))
    verts.append(end)
    tip = len(verts) - 1
    faces = [(0, 2, 1), (0, 3, 2)]
    for i in range(1, tip - 3, 3):
        faces.extend(((i, i + 1, i + 4, i + 3), (i + 1, i + 2, i + 5, i + 4)))
    faces.extend(((tip - 3, tip - 2, tip), (tip - 2, tip - 1, tip)))
    mesh = bpy.data.meshes.new("leaf")
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new("leaf", mesh)
    bpy.context.collection.objects.link(obj)
    obj.modifiers.new("leaf thickness", "SOLIDIFY").thickness = min(0.00045, width * 0.09)
    return obj


def combine(name, objects, material):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        for mod in list(obj.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        obj.data.materials.append(material)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    obj = objects[0]
    obj.name = name
    obj.data.transform(obj.matrix_world)
    obj.matrix_world = Matrix.Identity(4)
    return obj


def bounds(parts):
    bpy.context.view_layer.update()
    coords = [p.matrix_world @ v.co for p in parts for v in p.data.vertices]
    return (Vector(tuple(min(v[i] for v in coords) for i in range(3))),
            Vector(tuple(max(v[i] for v in coords) for i in range(3))))


def fruit(s, add):
    d, h = s["size"]
    r = d / 2
    kind = s["produce"]
    is_citrus = kind == "citrus"
    peel, flesh, accent = s["colors"]
    contour = [(0, 0.28), (0.10, 0.64), (0.26, 0.88), (0.53, 1), (0.76, 0.92),
               (0.92, 0.60), (1, 0.22)]
    if s.get("pointed"):
        contour = [(0, 0.12), (0.08, 0.40), (0.23, 0.82), (0.49, 1), (0.75, 0.85),
                   (0.92, 0.45), (1, 0.14)]
    whole = []
    for x, y, scale in [(-0.36, 0.14, 1)] + ([(0.30, 0.32, 0.84)] if s.get("count", 1) == 2 else []):
        obj = lathe("fruit", catmull([(z * h * scale, a * r * scale) for z, a in contour], 30),
                    close_top=True, segments=24, ripple=(7, 0.022))
        obj.location = (x * d, y * d, 0)
        whole.append(obj)
    wheel = s.get("wheel", False)
    slice_h = h * (0.20 if wheel else 0.44)
    center = (0.43 * d, -0.33 * d, 0)
    slice_r = r * (0.89 if wheel else 0.81)
    cut = lathe("cut rind", [(0, slice_r * (0.88 if wheel else 0.42)),
                            (slice_h * 0.20, slice_r * (0.99 if wheel else 0.65)),
                            (slice_h * 0.86, slice_r), (slice_h, slice_r * 0.97)],
                close_top=True, segments=28)
    cut.location = center
    whole.append(cut)
    add("rind", peel, whole, 0.46)
    if is_citrus:
        pith = lathe("pith", [(slice_h, slice_r * 0.9), (slice_h + d * 0.007, slice_r * 0.9)],
                     close_top=True, segments=28)
        pith.location = center
        add("pith", accent, [pith], 0.7)
        wedges = []
        for i in range(10):
            a = math.tau * i / 10
            obj = ellipsoid((center[0] + 0.44 * slice_r * math.cos(a),
                             center[1] + 0.44 * slice_r * math.sin(a), slice_h + d * 0.009),
                            (0.36 * slice_r, 0.12 * slice_r, d * 0.015), segments=10, rings=5)
            obj.rotation_euler.z = a
            wedges.append(obj)
        add("segments", flesh, wedges, 0.42)
        if s.get("leaf"):
            start = (-0.36 * d, 0.14 * d, h)
            add("leaf", (0.10, 0.24, 0.045),
                [leaf(start, (start[0] + 0.36 * d, start[1] + 0.06 * d, h + 0.12 * d), 0.105 * d)])
    else:
        pulp = ellipsoid((center[0], center[1], slice_h), (0.89 * slice_r, 0.89 * slice_r, d * 0.055), 24)
        add("pulp", flesh, [pulp], 0.4)
        seeds = []
        for i in range(19):
            a = i * 2.399963
            f = 0.79 * math.sqrt((i + 0.5) / 19)
            seeds.append(ellipsoid((center[0] + f * slice_r * math.cos(a),
                                    center[1] + f * slice_r * math.sin(a),
                                    slice_h + d * 0.055 * math.sqrt(1 - (f / 0.89) ** 2)),
                                   (d * 0.019, d * 0.012, d * 0.009), 8, 4))
        add("seeds", accent, seeds, 0.52)


def pineapple(s, add):
    d, h = s["size"]
    skin, flesh, green = s["colors"]
    body = lathe("pineapple", catmull([(h * t, d * r) for t, r in
                 [(0, 0.26), (0.035, 0.40), (0.14, 0.49), (0.42, 0.50), (0.60, 0.39), (0.64, 0.26)]], n=35),
                 close_top=True)
    rind = body.data.color_attributes.new(name="rind", type="FLOAT_COLOR", domain="POINT")
    for v in body.data.vertices:
        a = math.atan2(v.co.y, v.co.x)
        row = v.co.z / h * 13
        eye = math.cos(9 * a + math.pi * row) * math.cos(math.pi * row)
        v.co.x *= 1 + 0.065 * eye
        v.co.y *= 1 + 0.065 * eye
        rind.data[v.index].color = (*(c * (0.66 + 0.34 * eye) for c in skin), 1)
    body.location.x = -0.15 * d
    material = add("rind", skin, [body])
    nt = material.node_tree
    color = nt.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "rind"
    nt.links.new(color.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    crown = []
    for i in range(13):
        a = i * 2.399963
        reach = d * (0.55 - 0.022 * i)
        crown.append(leaf((-0.15 * d, 0, 0.57 * h),
                          (-0.15 * d + reach * math.cos(a), reach * math.sin(a), h * (0.79 + 0.016 * i)),
                          0.105 * d))
    add("crown", green, crown)
    wedge = lathe("wedge", [(0, d * 0.40), (h * 0.12, d * 0.34)], arc=66, segments=28)
    # Close the two radial sides and the top of the open wedge.
    verts = [tuple(v.co) for v in wedge.data.vertices]
    wedge_verts = len(verts) - 1
    cols = wedge_verts // 2
    faces = [tuple(f.vertices) for f in wedge.data.polygons]
    verts.append((0, 0, h * 0.12))
    faces += [(wedge_verts, len(verts) - 1, cols, 0),
              (cols - 1, wedge_verts - 1, len(verts) - 1, wedge_verts)]
    faces += [(len(verts) - 1, cols + i, cols + i + 1) for i in range(cols - 1)]
    wedge.data.clear_geometry()
    wedge.data.from_pydata(verts, [], faces)
    wedge.location = (d * 0.48, -0.01, 0)
    wedge.rotation_euler.z = -0.38
    add("wedge", flesh, [wedge])


def clusters(s, add):
    d, h = s["size"]
    if s["produce"] == "grapes":
        grape, twig = s["colors"]
        grapes, branches = [], []
        for row, count in enumerate((4, 5, 5, 4)):
            z = h * (0.15 + row * 0.17)
            spread = d * (0.30 if row in (1, 2) else 0.26)
            for i in range(count):
                a = math.tau * i / count + row * 1.08
                center = (spread * math.cos(a) + row * 0.045 * d, spread * math.sin(a) * 0.69, z)
                grapes.append(ellipsoid(center, (d * 0.135, d * 0.127, h * 0.15)))
                branches.append(stem((row * 0.045 * d, 0, z + 0.13 * h), center, d * 0.011))
        branches.append(stem((0, 0, 0.21 * h), (0.24 * d, 0, h), 0.023 * d, 0.012 * d))
        add("grapes", grape, grapes, 0.38)
        add("stems", twig, branches)
        return
    raspberry, blackberry, blueberry, ceramic = s["colors"]
    dish = lathe("dish", [(0, 0.31*d), (0.07*h, 0.41*d), (0.23*h, 0.50*d), (0.28*h, 0.50*d),
                          (0.27*h, 0.46*d), (0.11*h, 0.34*d), (0.10*h, 0.16*d)],
                 close_top=True, segments=32)
    add("dish", ceramic, [dish], 0.67)
    for k, (name, color) in enumerate(zip(("raspberries", "blackberries", "blueberries"),
                                          (raspberry, blackberry, blueberry))):
        pieces = []
        for i in range(4 if k < 2 else 7):
            if k == 2:
                a, spread, z = i * math.tau / 7 + 0.23, 0.34 * d, 0.245 * h
            elif i == 3:
                a, spread, z = k * math.pi, 0.08 * d, 0.62 * h
            else:
                a, spread, z = (2 * i + k) * math.tau / 6, 0.21 * d, 0.31 * h
            x, y = spread * math.cos(a), spread * math.sin(a)
            if k == 2:
                pieces.append(ellipsoid((x, y, z), (0.072*d, 0.068*d, 0.13*h)))
                continue
            pieces.append(ellipsoid((x, y, z), (0.073*d, 0.073*d, 0.19*h)))
            for j in range(17):
                f = 1 - 2 * (j + 0.5) / 17
                b = j * 2.399963
                r = 0.070 * d * math.sqrt(1 - f ** 2)
                pieces.append(ellipsoid((x + r * math.cos(b), y + r * math.sin(b), z + 0.145*h*f),
                                        (d * 0.038, d * 0.038, h * 0.067), 8, 4))
        add(name, color, pieces, 0.49)


def greens(s, add):
    d, h = s["size"]
    kind = s["produce"]
    greens_color, stems_color = s["colors"]
    stalks, leaves = [], []
    if kind == "basil":
        for i in range(6):
            a = i * 2.399963
            end = (0.30*d*math.cos(a), 0.30*d*math.sin(a), h * (0.21 + 0.064*i))
            stalks.append(stem((0, 0, 0.035*h), end, 0.011*d))
            for j in (-1, 1):
                leaves.append(leaf(Vector(end) * 0.67,
                                   (end[0] + j*0.19*d, end[1] + 0.09*d, end[2] if j == 1 else 0.03*h),
                                   0.14*d))
            leaves.append(leaf(Vector(end) * 0.72, Vector(end) * 1.22, 0.13*d))
    else:
        celery = kind == "celery"
        glass_h = h * (0.31 if celery else 0.34)
        radius = (0.26 if celery else 0.30) * d
        glass = lathe("glass", [(0, 0.81*radius), (0.04*glass_h, 0.87*radius), (glass_h, radius),
                               (glass_h, radius*0.91), (0.10*glass_h, 0.81*radius)],
                      close_top=True, segments=28)
        water = lathe("water", [(0.10*glass_h, 0.80*radius), (0.64*glass_h, 0.86*radius)],
                      close_top=True, segments=28)
        add("glass", (0.88, 0.97, 0.94), [glass], 0.10, transmission=1, ior=1.47)
        add("liquid", (0.85, 0.94, 0.91), [water], 0.12, transmission=1, ior=1.34)
        for i in range(3 if celery else 5):
            a = i * 2.399963 + 0.5
            x, y = math.cos(a), math.sin(a)
            end = Vector((0.36*d*x, 0.27*d*y, h * (1 - i * 0.052)))
            start = Vector((0.09*d*x, 0.08*d*y, 0.06*h))
            if celery:
                axis = end - start
                stalk = lathe("stalk", [(0, 0.064*d), (0.36*axis.length, 0.062*d),
                                       (0.8*axis.length, 0.046*d), (axis.length, 0.022*d)],
                              close_top=True, ripple=(5, 0.18), segments=20)
                stalk.location = start
                stalk.rotation_euler = axis.to_track_quat("Z", "Y").to_euler()
                stalk.scale.y = 0.57
            else:
                stalk = stem(start, end, 0.016*d, 0.008*d)
            stalks.append(stalk)
            for j in range(3):
                at = start.lerp(end, (0.76 if celery else 0.43) + j * (0.10 if celery else 0.17))
                for sign in (-1, 1):
                    side = Vector((math.cos(a + sign), math.sin(a + sign), 0))
                    tip = at + d * (0.20 if celery else 0.34) * side + Vector((0, 0, 0.10*h))
                    leaves.append(leaf(at, tip, d * (0.063 if celery else 0.105), serrated=True))
    add("stalks", stems_color, stalks)
    add("leaves", greens_color, leaves, 0.66)


def roots(s, add):
    d, h = s["size"]
    ginger = s["produce"] == "ginger"
    main, cut, stem_color = s["colors"]
    pieces, cut_faces, stems = [], [], []
    positions = ([(-0.11, 0.15, turn) for turn in (-0.83, 0.12, 0.90)] if ginger
                 else [(-0.10, 0.14, -0.30), (-0.19, -0.09, -0.65)])
    for i, (x, y, turn) in enumerate(positions):
        length = d * ((0.53 if ginger else 0.59) - i * 0.047)
        rr = h * (0.24 if ginger else 0.19)
        rings = [(length * t, rr * (a if ginger else b)) for t, a, b in
                 [(0, 0.58, 0.04), (0.07, 0.94, 0.18), (0.23, 1, 0.44), (0.46, 0.87, 0.74),
                  (0.70, 0.96, 1), (0.92, 0.79, 0.88), (1, 0.36, 0.54)]]
        obj = lathe("root" if ginger else "pepper", catmull(rings, 24), close_top=True, segments=18)
        for v in obj.data.vertices:
            t = v.co.z / length
            v.co.x += d * (0.095 if ginger else 0.21) * t * t
            v.co.y *= 1 + (0.095 if ginger else 0.05) * math.sin(t * 46)
        obj.rotation_euler = (math.pi / 2 - (0.43 if ginger else 0.09), 0, turn)
        obj.location = (x*d, y*d, 0)
        pieces.append(obj)
        if not ginger:
            obj.location.z -= bounds([obj])[0].z
            bpy.context.view_layer.update()
            start = obj.matrix_world @ Vector((0.21*d, 0, length))
            stems.append(stem(start, start + Vector((0.07*d, -0.035*d, 0.25*h)), 0.015*d, 0.009*d))
    if ginger:
        floor = bounds(pieces)[0].z
        for obj in pieces:
            obj.location.z -= floor
    for i in range(3):
        x, y = d * (0.15 + 0.12 * i), d * (-0.33 + 0.052 * i)
        radius = h * (0.21 if ginger else 0.18)
        obj = lathe("slice", [(0, radius), (0.11*h, radius),
                              (0.11*h, radius * (0.92 if ginger else 0.68)),
                              (0.012*h, radius * (0.92 if ginger else 0.68))],
                    close_bottom=ginger, segments=18)
        obj.location = (x, y, 0)
        pieces.append(obj)
        if ginger:
            cut_faces.append(ellipsoid((x, y, 0.105*h), (0.90*radius, 0.90*radius, 0.022*h), 16, 5))
        else:
            cut_faces.append(ellipsoid((x + 0.70*radius, y, 0.073*h),
                                       (0.24*radius, 0.32*radius, 0.03*h), 8, 5))
    add("root" if ginger else "peppers", main, pieces, 0.63 if ginger else 0.39)
    add("cut", cut, cut_faces)
    if stems:
        add("stems", stem_color, stems)


PRODUCE = {"citrus": fruit, "passion-fruit": fruit, "pineapple": pineapple,
           "berries": clusters, "grapes": clusters, "mint": greens, "basil": greens,
           "celery": greens, "ginger": roots, "chili": roots}


def build_produce(iid, s):
    parts = []

    def add(name, color, objects, rough=0.58, **kwargs):
        mat = principled(f"{iid}.{name}", color, rough=rough, **kwargs)
        parts.append(combine(name, objects, mat))
        return mat

    PRODUCE[s["produce"]](s, add)
    lo, hi = bounds(parts)
    width = hi.x - lo.x
    tag_width = s.get("tag_width", 0.34 * width)
    tilt = math.radians(63)
    tag_height = tag_width / 1.5
    bpy.ops.mesh.primitive_plane_add(size=1)
    tag = bpy.context.object
    tag.scale = (tag_width, tag_height, 1)
    tag.rotation_euler = (tilt, 0, math.radians(-7))
    tag.location = (hi.x - tag_width * 0.48, lo.y - tag_height * 0.31, 0.5 * tag_height * math.sin(tilt))
    image = os.path.join(LABELS, f"{iid}.jpg")
    parts.append(combine("label", [tag], principled(f"{iid}.label", (1, 1, 1), rough=0.86, image=image)))
    return parts


def build(iid, s):
    if "produce" in s:
        return build_produce(iid, s)
    profile = catmull(s["profile"])
    top_z, top_r = profile[-1]
    parts = []

    glass = principled(f"{iid}.glass", s.get("glass", [0.95, 0.95, 0.95]), rough=0.03, transmission=1.0, ior=1.47)
    facets(glass, 22.0, 0.35, 0.0)
    outer = lathe("glass", profile, punt=s.get("punt", 0.008))
    outer.data.materials.append(glass)
    solid = outer.modifiers.new("thickness", "SOLIDIFY")
    solid.thickness, solid.offset = GLASS, -1
    parts.append(outer)

    liq = s["liquid"]
    shoulder_z = max(z for z, r in profile if r >= 0.92 * profile[len(profile) // 3][1])
    fill_z = GLASS * 1.5 + (shoulder_z + (top_z - shoulder_z) * 0.35 - GLASS * 1.5) * liq.get("fill", 1.0)
    inner = [(z, r - GLASS * 1.2) for z, r in profile if GLASS * 1.5 <= z <= fill_z]
    inner = [(GLASS * 1.5, inner[0][1])] + inner + [(fill_z, radius_at(profile, fill_z) - GLASS * 1.2)]
    lm = principled(f"{iid}.liquid", liq["color"], rough=0.02, transmission=1.0 - liq.get("opacity", 0), ior=1.34)
    if liq.get("density", 0) > 1:
        vol = lm.node_tree.nodes.new("ShaderNodeVolumeAbsorption")
        vol.inputs["Color"].default_value = (*liq["color"], 1)
        vol.inputs["Density"].default_value = liq["density"]
        lm.node_tree.links.new(vol.outputs[0], lm.node_tree.nodes["Material Output"].inputs["Volume"])
    facets(lm, 18.0, 0.3, 0.2)
    liquid = lathe("liquid", inner, close_bottom=True, close_top=True)
    liquid.data.materials.append(lm)
    parts.append(liquid)

    lab = s.get("label")
    label_png = os.path.join(LABELS, f"{iid}.jpg")
    if lab and lab.get("kind", "wrap") == "wrap":
        off = lab.get("offset", 0.0006)
        zs = [lab["z0"] + (lab["z1"] - lab["z0"]) * k / 40 for k in range(41)]
        r_cyl = max(radius_at(profile, z) for z in zs) + off
        if "arc" not in lab:
            img = bpy.data.images.load(label_png, check_existing=True)
            lab["arc"] = math.degrees((lab["z1"] - lab["z0"]) * img.size[0] / img.size[1] / r_cyl)
        rings = [(z, r_cyl if lab.get("cylinder") else radius_at(profile, z) + off) for z in zs]
        band = lathe("label", rings, close_bottom=False, arc=lab.get("arc", 120), uv_repeat=lab.get("repeat", 1), uv=(1, 1))
        band.data.materials.append(principled(f"{iid}.label", (1, 1, 1), rough=0.75, image=label_png))
        band.modifiers.new("paper", "SOLIDIFY").thickness = 0.0003
        parts.append(band)
    elif lab and lab.get("kind") == "tag":
        w = lab.get("width", 0.05)
        bpy.ops.mesh.primitive_plane_add(size=1)
        tag = bpy.context.active_object
        tag.name = "label"
        tag.scale = (w, w / 1.5, 1)
        tag.rotation_euler = (math.radians(90), 0, math.radians(-8))
        rz = radius_at(profile, lab["z"])
        tag.location = (rz + w * 0.42, -rz - 0.01, lab["z"] - 0.012)
        tag.rotation_euler.y = math.radians(-18)
        tag.data.materials.append(principled(f"{iid}.label", (1, 1, 1), rough=0.8, image=label_png))
        parts.append(tag)
        twine = principled(f"{iid}.twine", (0.55, 0.42, 0.26), rough=0.9)
        bpy.ops.mesh.primitive_torus_add(major_radius=rz + 0.0015, minor_radius=0.0012, location=(0, 0, lab["z"]))
        ring = bpy.context.active_object
        ring.name = "twine"
        ring.data.materials.append(twine)
        parts.append(ring)

    sl = s.get("sleeve")
    if sl:
        zs = [sl["z0"] + (sl["z1"] - sl["z0"]) * k / 30 for k in range(31)]
        rings = [(z, radius_at(profile, z) + 0.003) for z in zs]
        circ = 2 * math.pi * rings[0][1]
        sleeve = lathe("sleeve", rings, close_bottom=False, uv_repeat=8, uv=(1, (sl["z1"] - sl["z0"]) / (circ / 8)))
        straw = principled(f"{iid}.straw", (1, 1, 1), rough=0.85, image=STRAW)
        bump(straw, STRAW, 1.0)
        sleeve.data.materials.append(straw)
        sleeve.modifiers.new("thickness", "SOLIDIFY").thickness = 0.002
        parts.append(sleeve)

    nk = s.get("neck")
    if nk:
        zs = [nk["z0"] + (nk["z1"] - nk["z0"]) * k / 12 for k in range(13)]
        rmid = radius_at(profile, (nk["z0"] + nk["z1"]) / 2)
        arc = 360 if nk.get("band") else math.degrees(nk.get("width", 0.008) / rmid)
        strip = lathe("neck", [(z, radius_at(profile, z) + 0.0005) for z in zs], close_bottom=False, arc=arc)
        strip.data.materials.append(principled(f"{iid}.neck", nk["color"], rough=0.6))
        parts.append(strip)

    c = s.get("closure", {"type": "cork"})
    h = c.get("height", 0.024)
    col = c.get("color", [0.6, 0.45, 0.3])
    cork = principled(f"{iid}.cork", (0.62, 0.47, 0.32), rough=0.9)
    t = c["type"]
    if t in ("cork", "cork-cap"):
        parts.append(cylinder("cork", top_r * 0.82, top_z - 0.006, top_z + (0.006 if t == "cork-cap" else 0.016), cork))
    if t == "cork-cap":
        parts.append(cylinder("cap", top_r * 1.3, top_z + 0.006, top_z + 0.026, principled(f"{iid}.cap", col, rough=0.55)))
    if t == "screw":
        cap = lathe("cap", [(top_z + 0.003 - h, top_r * 1.1), (top_z + 0.004 - h, top_r * 1.14)] + [(top_z + 0.003 - h + (h - 0.004) * k / 6, top_r * 1.14) for k in range(1, 7)] + [(top_z + 0.002, top_r * 1.1)], close_top=True, ripple=(48, 0.025))
        cap.data.materials.append(principled(f"{iid}.cap", col, rough=0.3, metal=1.0))
        parts.append(cap)
    if t == "dasher":
        parts.append(cylinder("cap", top_r * 1.3, top_z - 0.55 * h, top_z + 0.45 * h, principled(f"{iid}.cap", col, rough=0.35)))
    if t == "wax":
        parts.append(cylinder("wax", top_r * 1.18, top_z - 0.03, top_z + 0.006, principled(f"{iid}.wax", col, rough=0.25)))
    if t == "foil":
        zs = [top_z - h + h * k / 20 for k in range(21)]
        foil = lathe("foil", [(z, radius_at(profile, z) + 0.0008) for z in zs] + [(top_z + 0.004, top_r + 0.0008)], close_bottom=False, close_top=True)
        fm = principled(f"{iid}.foil", col, rough=0.3, metal=0.9)
        facets(fm, 260.0, 0.35, 0.15)
        foil.data.materials.append(fm)
        parts.append(foil)

    for p in parts:
        bpy.context.view_layer.objects.active = p
        for m in list(p.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    return parts


def studio(height, produce_bounds=None):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 64 if produce_bounds else 128
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 16
    scene.cycles.transmission_bounces = 16
    scene.render.resolution_x, scene.render.resolution_y = 1024, 1536
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Punchy"
    scene.world = bpy.data.worlds.new("black")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0, 0, 0, 1)

    # #13 framing: base at 84% of the frame, top of the bottle at ~14%.
    frame_h = max(height, 0.17) / 0.70
    dist = frame_h * CAM_FOCAL / 36.0
    cam = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    cam.data.lens, cam.data.sensor_fit, cam.data.sensor_height = CAM_FOCAL, "VERTICAL", 36
    cam.location = (0.06 * dist, -dist, 0.34 * frame_h)
    cam.rotation_euler = (math.radians(90), 0, math.atan2(0.06 * dist, dist))
    if produce_bounds:
        lo, hi = produce_bounds
        center, size = (lo + hi) / 2, hi - lo
        down = math.radians(20)
        frame_h = max(0.15, (size.x + 0.06 * size.y) / (0.64 * 2 / 3),
                      (size.z * math.cos(down) + size.y * math.sin(down)) / 0.50)
        dist = frame_h * CAM_FOCAL / 36
        target = center + Vector((0, 0, 0.085 * frame_h))
        view = Vector((0.06, -math.cos(down), math.sin(down))).normalized()
        cam.location = target + dist * view
        cam.rotation_euler = (-view).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam

    bpy.ops.mesh.primitive_plane_add(size=3, location=(0, 0, -0.0005))
    floor = bpy.context.active_object
    floor.name = "_floor"
    walnut = principled("walnut", (0.05, 0.028, 0.016), rough=0.65)
    walnut.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0.05
    nt = walnut.node_tree
    coord, grad, ramp = (nt.nodes.new(t) for t in ("ShaderNodeTexCoord", "ShaderNodeTexGradient", "ShaderNodeValToRGB"))
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (1 / 0.14, 1 / 0.14, 1)
    grad.gradient_type = "SPHERICAL"
    ramp.color_ramp.elements[0].color = (0, 0, 0, 1)
    ramp.color_ramp.elements[1].color = (0.09, 0.04, 0.015, 1)
    nt.links.new(coord.outputs["Object"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], grad.inputs["Vector"])
    nt.links.new(grad.outputs["Color"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    floor.data.materials.append(walnut)

    def light(name, kind, loc, color, energy, size=None, spot=None):
        l = bpy.data.lights.new(name, kind)
        l.color, l.energy = color, energy
        if size:
            l.size = size
        if spot:
            l.spot_size, l.spot_blend = math.radians(spot), 0.6
        o = bpy.data.objects.new(name, l)
        o.location = loc
        d = Vector((0, 0, height / 2)) - Vector(loc)
        o.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(o)

    light("_key", "AREA", (-0.55, -0.45, 0.6), (1.0, 0.68, 0.4), 42 if produce_bounds else 55, size=0.25)
    light("_fill", "AREA", (0.6, -0.3, 0.2), (0.35, 0.55, 0.62), 6, size=0.6)
    light("_rim", "AREA", (0.25, 0.6, 0.4), (1.0, 0.8, 0.6), 20 if produce_bounds else 30, size=0.15)
    light("_pool", "SPOT", (0.0, -0.05, 0.9), (1.0, 0.7, 0.45), 14, spot=12)
    light("_cool", "AREA", (0.45, 0.35, 0.35), (0.3, 0.55, 0.68), 22, size=0.2)
    paint_pass(scene, 4 if produce_bounds else 12)


def paint_pass(scene, radius):
    """2D renders only: Kuwahara brush smear (#13 painterly finish)."""
    scene.use_nodes = True
    nt = scene.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    rl = nt.nodes.new("CompositorNodeRLayers")
    kuw = nt.nodes.new("CompositorNodeKuwahara")
    kuw.variation = "ANISOTROPIC"
    kuw.use_high_precision = True
    kuw.uniformity, kuw.sharpness, kuw.eccentricity = 4, 0.6, 1.2
    if "Size" in kuw.inputs:
        kuw.inputs["Size"].default_value = radius
    else:
        kuw.size = radius
    out = nt.nodes.new("CompositorNodeComposite")
    nt.links.new(rl.outputs["Image"], kuw.inputs["Image"])
    nt.links.new(kuw.outputs["Image"], out.inputs["Image"])


def vignette(path, produce):
    """Oval falloff to black so every frame edge passes the #13 edge check."""
    import numpy as np
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    y, x = np.mgrid[0:h, 0:w]
    if produce:
        d = (((x + 0.5) / w - 0.5) ** 4 + ((y + 0.5) / h - 0.5) ** 4) ** 0.25 / 0.49
        start = 0.72
    else:
        d = np.sqrt(((x + 0.5) / w - 0.5) ** 2 / 0.42 ** 2 + ((y + 0.5) / h - 0.52) ** 2 / 0.46 ** 2)
        start = 0.62
    k = np.clip((1 - d) / (1 - start), 0.0, 1.0)
    px[..., :3] *= (k * k * (3 - 2 * k))[..., None]
    img.pixels = px.ravel()
    img.save()
    bpy.data.images.remove(img)


def paint_material(nt, tex, alpha=False):
    """Run one baked texture through the Kuwahara brush pass (compositor only, no scene render).
    Opaque parts are saved as JPEG to keep the USDZ small; only glass needs PNG alpha."""
    scene = bpy.context.scene
    tree = scene.node_tree
    tree.nodes["paint_src"].image = tex
    scene.render.resolution_x, scene.render.resolution_y = tex.size
    fmt = scene.render.image_settings
    if alpha:
        fmt.file_format, fmt.color_mode = "PNG", "RGBA"
    else:
        fmt.file_format, fmt.color_mode, fmt.quality = "JPEG", "RGB", 88
    scene.render.filepath = os.path.join(PAINT_TEX, tex.name + (".png" if alpha else ".jpg"))
    bpy.ops.render.render(write_still=True)
    return bpy.data.images.load(scene.render.filepath)


def pixels(img):
    import numpy as np
    w, h = img.size
    return np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)


def premultiply(img, alpha=None):
    """RealityKit adds emissiveColor at full strength regardless of opacity, so scale the painted color
    by its opacity (the texture's own alpha, or a constant) or see-through parts glow milky white."""
    import numpy as np
    px = pixels(img)
    px[..., :3] *= px[..., 3:4] if alpha is None else alpha
    img.pixels = px.ravel()
    img.save()


def light_reference(lights):
    import numpy as np
    lum = np.concatenate([pixels(i)[..., :3].mean(-1).ravel() for i in lights])
    lum = lum[lum > 1e-4]
    return float(np.percentile(lum, 98)) if lum.size else 1.0


SHADOW = (0.1, 0.16, 0.24)
MID = (0.6, 0.53, 0.5)
WARM = (1.2, 0.98, 0.74)


def warm_cool(albedo, light, lref, glass_floor=None, glass_glint=0.9):
    """#13 light split: map baked light intensity onto a cool-shadow -> warm-highlight ramp and
    multiply it into the albedo, then store as an sRGB texture (glass: alpha follows the light)."""
    import numpy as np
    a = pixels(albedo)
    t = np.clip(pixels(light)[..., :3].mean(-1) / lref, 0, 1) ** 1.6
    t = 0.6 * np.round(t * 5) / 5 + 0.4 * t  # posterize into broad painted value planes
    lo = np.clip(t / 0.4, 0, 1)[..., None]
    hi = np.clip((t - 0.4) / 0.6, 0, 1)[..., None]
    ramp = np.array(SHADOW) * (1 - lo) + np.array(MID) * lo
    ramp = ramp * (1 - hi) + np.array(WARM) * hi
    rgb = np.clip(a[..., :3] * ramp, 0, 1)
    rgb = np.where(rgb <= 0.0031308, rgb * 12.92, 1.055 * rgb ** (1 / 2.4) - 0.055)
    out = np.ones_like(a)
    out[..., :3] = rgb
    if glass_floor is not None:
        out[..., 3] = np.clip(glass_floor + glass_glint * np.clip((t - 0.62) / 0.38, 0, 1) ** 1.5, 0, 1)
    img = bpy.data.images.new(albedo.name.replace(".albedo", ""), *albedo.size, alpha=True)
    img.pixels = out.ravel()
    return img


def bake_paint(iid, s, parts, size=512):
    """Bake the faceted, warm-key/cool-fill studio shading into each part's own texture so the USDZ
    looks painted from every angle in RealityKit (which has no custom shaders), then brush it."""
    scene = bpy.context.scene
    scene.cycles.samples = 48
    bg = scene.world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.015, 0.022, 0.03, 1)
    key = bpy.data.objects["_key"].data
    key.size, key.energy = 0.08, key.energy * 1.4
    bpy.data.objects["_rim"].data.energy *= 0.25  # keep the far side in cool shadow
    os.makedirs(PAINT_TEX, exist_ok=True)
    baked = []
    for o in parts:
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        for mod in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
        paint_uv = o.data.uv_layers.new(name="paint")
        o.data.uv_layers.active = paint_uv
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.004)
        bpy.ops.object.mode_set(mode="OBJECT")
        mat = o.active_material
        nt = mat.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        rough, metal = bsdf.inputs["Roughness"].default_value, bsdf.inputs["Metallic"].default_value
        bsdf.inputs["Transmission Weight"].default_value = 0.0
        bsdf.inputs["Metallic"].default_value = 0.0
        if not bsdf.inputs["Normal"].is_linked:
            facets(mat, 90.0, 0.2, 0.06)
        img = bpy.data.images.new(f"{iid}.{o.name}.albedo", size, size, float_buffer=True)
        light = bpy.data.images.new(f"{iid}.{o.name}.light", size, size, float_buffer=True)
        uvn = nt.nodes.new("ShaderNodeUVMap")
        uvn.uv_map = "paint"
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        nt.links.new(uvn.outputs["UV"], tex.inputs["Vector"])
        nt.nodes.active = tex
        for other in parts:
            see_glass = other is o or other.name != "glass"
            other.visible_shadow = other.visible_diffuse = see_glass
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, margin=16, use_clear=True)
        tex.image = light
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"DIRECT", "INDIRECT"}, margin=16, use_clear=True)
        baked.append((o, img, light, rough, metal))
    lref = light_reference([b[2] for b in baked])

    scene.use_nodes = True
    tree = scene.node_tree
    for n in list(tree.nodes):
        tree.nodes.remove(n)
    src = tree.nodes.new("CompositorNodeImage")
    src.name = "paint_src"
    kuw = tree.nodes.new("CompositorNodeKuwahara")
    kuw.variation = "ANISOTROPIC"
    kuw.uniformity, kuw.sharpness, kuw.eccentricity = 4, 0.6, 1.2
    if "Size" in kuw.inputs:
        kuw.inputs["Size"].default_value = 4
    else:
        kuw.size = 4
    out = tree.nodes.new("CompositorNodeComposite")
    tree.links.new(src.outputs["Image"], kuw.inputs["Image"])
    tree.links.new(kuw.outputs["Image"], out.inputs["Image"])
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform, scene.view_settings.look = "Standard", "None"

    liquid = s.get("liquid", {})
    see_through = liquid.get("opacity", 0) < 0.5 and liquid.get("density", 0) < 5
    glass_rgb = s.get("glass", [0.95, 0.95, 0.95])
    tinted = min(glass_rgb) < 0.6
    for o, albedo, light, rough, metal in baked:
        glass_floor = None
        glass_glint = 0.9
        if o.name == "glass":
            glass_floor, glass_glint = (0.10, 0.48) if "produce" in s else (0.5 if tinted else 0.03, 0.9)
        img = warm_cool(albedo, light, lref, glass_floor, glass_glint)
        painted = paint_material(tree, img, alpha=o.name == "glass")
        for uv in [u for u in o.data.uv_layers if u.name != "paint"]:
            o.data.uv_layers.remove(uv)
        o.data.uv_layers["paint"].name = "UVMap"
        m = principled(f"{iid}.{o.name}.paint", (1, 1, 1), rough=max(rough, 0.55), metal=metal * 0.3)
        b = m.node_tree.nodes["Principled BSDF"]
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = painted
        # USDPreviewSurface drops Emission Strength, so the baked look lives entirely in emissiveColor
        # over a near-black diffuse: it reads as painted under any RealityKit lighting.
        b.inputs["Base Color"].default_value = (0.02, 0.02, 0.02, 1)
        b.inputs["Specular IOR Level"].default_value = 0.1 if o.name == "glass" else 0.05
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = 1.0
        alpha = {"glass": 0.5, "liquid": 0.25 if see_through else 1.0}.get(o.name, 1.0)
        if alpha < 1:
            premultiply(painted, None if o.name == "glass" else alpha)
        if o.name == "glass":
            m.node_tree.links.new(t.outputs["Alpha"], b.inputs["Alpha"])
        else:
            b.inputs["Alpha"].default_value = alpha
        if alpha < 1:
            m.blend_method = "BLEND"
        o.data.materials.clear()
        o.data.materials.append(m)


def export_usdz(iid, parts):
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    os.makedirs(USDZ_DIR, exist_ok=True)
    out = os.path.join(USDZ_DIR, f"{iid}.usdz")
    bpy.ops.wm.usd_export(filepath=out, selected_objects_only=True, export_materials=True,
                          generate_preview_surface=True, export_textures=True, overwrite_textures=True,
                          export_animation=False, export_cameras=False, export_lights=False,
                          convert_orientation=True, convert_world_material=False,
                          export_global_forward_selection="NEGATIVE_Z",
                          export_global_up_selection="Y")
    return out


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    render = "--no-render" not in argv
    usdz = "--no-usdz" not in argv
    ids = [a for a in argv if not a.startswith("--")]
    specs = json.load(open(SPECS))
    ids = ids or [k for k in specs if not k.startswith("_")]
    os.makedirs(RENDERS, exist_ok=True)
    for iid in ids:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        spec = spec_for(iid, specs)
        parts = build(iid, spec)
        produce_bounds = bounds(parts) if "produce" in spec else None
        studio(produce_bounds[1].z if produce_bounds else max(v.co.z for p in parts for v in p.data.vertices),
               produce_bounds)
        if render:
            bpy.context.scene.render.filepath = os.path.join(RENDERS, f"{iid}.png")
            bpy.ops.render.render(write_still=True)
            vignette(bpy.context.scene.render.filepath, produce_bounds is not None)
            print("render", os.path.relpath(bpy.context.scene.render.filepath, ROOT), flush=True)
        if usdz:
            bake_paint(iid, spec, parts)
            print("usdz", os.path.relpath(export_usdz(iid, parts), ROOT), flush=True)


main()
