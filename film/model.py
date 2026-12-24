"""Builds the laptop, the studio and the light groups in Blender's Python module.

Each light belongs to a group, so one render gives a separate picture per
light. The compositor then plays the lights against the gestures.
"""
import math
import os

import bpy  # first: it provides bmesh and mathutils
import bmesh
from mathutils import Matrix, Vector

import laptop_spec as S

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, "tex")
GROUPS = ["top", "rim", "front", "screen", "keys", "edge"]


# ---------------------------------------------------------------- helpers
def rounded_rect(w, h, r, cx=0.0, cy=0.0, n=14, power=2.35):
    """Corner points of a rounded rectangle; `power` above 2 gives the softer, continuous corner."""
    pts = []
    for sx, sy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        ox, oy = cx + sx * (w / 2 - r), cy + sy * (h / 2 - r)
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            c, s = math.cos(a), math.sin(a)
            pts.append((ox + r * math.copysign(abs(c) ** (2 / power), c), oy + r * math.copysign(abs(s) ** (2 / power), s)))
    return pts


def plate(name, loops, z0, z1, bevel, mat, res=3, smooth=30):
    """An extruded plate with holes and rounded edges, from z0 up to z1. First loop is the outline."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "2D"
    cu.fill_mode = "BOTH"
    for pts in loops:
        sp = cu.splines.new("POLY")
        sp.points.add(len(pts) - 1)
        for p, (x, y) in zip(sp.points, pts):
            p.co = (x, y, 0, 1)
        sp.use_cyclic_u = True
    cu.extrude = (z1 - z0) / 2 - bevel
    cu.bevel_depth = bevel
    cu.bevel_resolution = res
    cu.offset = -bevel
    ob = bpy.data.objects.new(name, cu)
    bpy.context.collection.objects.link(ob)
    ob.location.z = (z0 + z1) / 2
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.location.z = (z0 + z1) / 2
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.clear()
    me.materials.append(mat)
    if hasattr(me, "set_sharp_from_angle"):
        me.set_sharp_from_angle(angle=math.radians(smooth))
    return ob


def planar_uv(ob, x0, y0, w, h):
    """UVs straight down, in object space."""
    me = ob.data
    uv = me.uv_layers.new(name="plan") if "plan" not in me.uv_layers else me.uv_layers["plan"]
    for loop in me.loops:
        co = me.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = ((co.x + ob.location.x - x0) / w, (co.y + ob.location.y - y0) / h)


def cut(ob, cutter):
    m = ob.modifiers.new("cut", "BOOLEAN")
    m.operation, m.object, m.solver = "DIFFERENCE", cutter, "EXACT"
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    ob.modifiers.clear()
    ob.data = me
    bpy.data.objects.remove(cutter)
    for p in me.polygons:
        p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(28))


def capsule(name, length, r, loc, scale=(1, 1, 1), axis="X"):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=20, radius=r)
    for v in bm.verts:
        v.co = Vector((v.co.z, v.co.x, v.co.y)) if axis == "X" else Vector((v.co.y, v.co.z, v.co.x))
    k = 0 if axis == "X" else 1
    for v in bm.verts:
        if abs(v.co[k]) > 1e-6:
            v.co[k] += math.copysign(length / 2 - r, v.co[k])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location, ob.scale = loc, scale
    bpy.context.collection.objects.link(ob)
    return ob


# ---------------------------------------------------------------- materials
class Nodes:
    def __init__(self, name):
        self.mat = bpy.data.materials.new(name)
        self.tree = self.mat.node_tree
        self.b = next(n for n in self.tree.nodes if n.type == "BSDF_PRINCIPLED")

    def set(self, **kw):
        for k, v in kw.items():
            self.b.inputs[k.replace("_", " ")].default_value = v
        return self

    def add(self, kind, **kw):
        n = self.tree.nodes.new(kind)
        for k, v in kw.items():
            setattr(n, k, v)
        return n

    def link(self, a, b):
        self.tree.links.new(a, b)

    def math(self, op, a, b=None, c=None):
        n = self.add("ShaderNodeMath", operation=op)
        for i, v in enumerate((a, b, c)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                self.link(v, n.inputs[i])
        return n.outputs[0]

    def noise(self, scale, detail=2.0, rough=0.5, coord="Object"):
        c = self.add("ShaderNodeTexCoord")
        n = self.add("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        self.link(c.outputs[coord], n.inputs["Vector"])
        return n.outputs["Fac"] if "Fac" in n.outputs else n.outputs[0]

    def image(self, path, uv="plan", interp="Cubic"):
        t = self.add("ShaderNodeTexImage", interpolation=interp, extension="CLIP")
        t.image = bpy.data.images.load(path, check_existing=True)
        t.image.colorspace_settings.name = "Non-Color"
        u = self.add("ShaderNodeUVMap", uv_map=uv)
        self.link(u.outputs[0], t.inputs[0])
        return t.outputs["Color"]

    def bump(self, height, strength, distance):
        n = self.add("ShaderNodeBump")
        n.inputs["Strength"].default_value = strength
        n.inputs["Distance"].default_value = distance
        self.link(height, n.inputs["Height"])
        self.link(n.outputs[0], self.b.inputs["Normal"])


def aluminium(name="aluminium", base=(0.25, 0.255, 0.27), rough=0.34):
    """Bead-blasted, dark anodised aluminium: metallic, a fine tooth, no colour of its own."""
    m = Nodes(name).set(Base_Color=(*base, 1), Metallic=1.0, Roughness=rough)
    tooth = m.noise(95, 3, 0.7)
    m.bump(tooth, 0.16, 0.004)
    broad = m.noise(0.35, 2)
    m.link(m.math("MULTIPLY_ADD", broad, 0.05, rough - 0.025), m.b.inputs["Roughness"])
    return m.mat


def glass_pad():
    """The trackpad: etched dark glass. Faint wear in the gloss keeps it from looking like plastic."""
    m = Nodes("pad").set(Base_Color=(0.020, 0.021, 0.023, 1), Metallic=0.0, Specular_IOR_Level=0.55, IOR=1.5)
    smear = m.noise(0.9, 5, 0.62)
    fine = m.noise(7.0, 4, 0.6)
    v = m.math("ADD", m.math("MULTIPLY", smear, 0.06), m.math("MULTIPLY", fine, 0.03))
    m.link(m.math("ADD", v, 0.17), m.b.inputs["Roughness"])
    return m.mat


def keycap():
    m = Nodes("keycap").set(Metallic=0.0, Specular_IOR_Level=0.42, IOR=1.46)
    m.link(m.math("MULTIPLY_ADD", m.noise(3.0, 4, 0.6), 0.14, 0.34), m.b.inputs["Roughness"])
    img = m.image(os.path.join(TEX, "legends.png"))
    # Unlit, a legend is pale grey ink. Lit legends are drawn by the compositor at full size.
    mix = m.add("ShaderNodeMix", data_type="RGBA")
    mix.inputs[6].default_value = (0.0085, 0.0085, 0.0092, 1)
    mix.inputs[7].default_value = (0.42, 0.42, 0.43, 1)
    m.link(img, mix.inputs[0])
    m.link(mix.outputs[2], m.b.inputs["Base Color"])
    m.bump(m.noise(60, 2, 0.6), 0.06, 0.003)
    return m.mat


def flat(name, color, rough, metallic=0.0, spec=0.5):
    return Nodes(name).set(Base_Color=(*color, 1), Roughness=rough, Metallic=metallic, Specular_IOR_Level=spec).mat


def grille_mat():
    m = Nodes("grille").set(Metallic=1.0, Roughness=0.38)
    img = m.image(os.path.join(TEX, "grille.png"))
    mix = m.add("ShaderNodeMix", data_type="RGBA")
    mix.inputs[6].default_value = (0.25, 0.255, 0.27, 1)
    mix.inputs[7].default_value = (0.0015, 0.0015, 0.0015, 1)
    m.link(img, mix.inputs[0])
    m.link(mix.outputs[2], m.b.inputs["Base Color"])
    m.link(m.math("SUBTRACT", 1.0, img), m.b.inputs["Metallic"])
    return m.mat


def lamp(name, color, strength, one_sided=False):
    """A plain emitter that the camera doesn't see: the compositor draws the visible part."""
    m = bpy.data.materials.new(name)
    t = m.node_tree
    t.nodes.clear()
    out, em = t.nodes.new("ShaderNodeOutputMaterial"), t.nodes.new("ShaderNodeEmission")
    em.inputs[0].default_value = (*color, 1)
    em.inputs[1].default_value = strength
    if one_sided:  # dark from behind, or the glass it hangs in front of would mirror it
        geo, mix, clear = (t.nodes.new(f"ShaderNode{k}") for k in ("NewGeometry", "MixShader", "BsdfTransparent"))
        t.links.new(geo.outputs["Backfacing"], mix.inputs[0])
        t.links.new(em.outputs[0], mix.inputs[1])
        t.links.new(clear.outputs[0], mix.inputs[2])
        t.links.new(mix.outputs[0], out.inputs[0])
    else:
        t.links.new(em.outputs[0], out.inputs[0])
    return m


# ---------------------------------------------------------------- the laptop
def build_laptop():
    alu = aluminium()
    alu_lid = aluminium("aluminium lid")
    black = flat("black", (0.004, 0.004, 0.0045), 0.42)
    gasket = flat("gasket", (0.006, 0.006, 0.006), 0.55)

    body = plate("body", [
        rounded_rect(S.W, S.D, S.CORNER_R),
        rounded_rect(S.PAD_W + 0.055, S.PAD_H + 0.055, S.PAD_R + 0.03, *S.PAD_C),
        rounded_rect(S.WELL_W, S.WELL_H, S.WELL_R, *S.WELL_C),
    ], -S.BASE_H, 0.0, 0.045, alu, res=4)
    # The scoop in the front edge, where a thumb lifts the lid.
    cut(body, capsule("scoop", 5.4, 0.42, (0, -S.D / 2 - 0.10, 0.14), (1, 1.0, 0.9)))
    # Ports: two USB-C and the power port on the left, HDMI, USB-C and a card slot on the right.
    for side, ports in ((-1, ((8.2, 1.35, .30), (5.9, .90, .27), (4.2, .90, .27))), (1, ((8.0, 1.5, .42), (5.6, .90, .27), (3.2, 2.5, .22)))):
        for y, length, h in ports:
            c = capsule("port", length, h / 2, (side * S.W / 2, y, -0.52), axis="Y")
            c.scale.x = 4.0
            cut(body, c)
    under = plate("under", [rounded_rect(S.W - 0.02, S.D - 0.02, S.CORNER_R)], -S.BASE_H - 0.001, -S.BASE_H + 0.02, 0.005, alu)
    plate("belly", [rounded_rect(S.W - 1.6, S.D - 1.6, S.CORNER_R)], -S.BASE_H - 0.05, -S.BASE_H, 0.02, black)
    plate("inside", [rounded_rect(S.W - 1.2, S.D - 1.2, 0.8)], -0.62, S.WELL_Z - 0.06, 0.01, black)

    pad = plate("pad", [rounded_rect(S.PAD_W, S.PAD_H, S.PAD_R, *S.PAD_C)], -0.22, S.PAD_Z, 0.022, glass_pad(), res=3)

    well = plate("well", [rounded_rect(S.WELL_W + 0.2, S.WELL_H + 0.2, S.WELL_R, *S.WELL_C)], S.WELL_Z - 0.05, S.WELL_Z, 0.005,
                 flat("well", (0.010, 0.010, 0.0105), 0.5))
    cap = keycap()
    x0, y0 = S.WELL_C[0] - S.WELL_W / 2, S.WELL_C[1] - S.WELL_H / 2
    for i, (label, _s, a, b, c, d) in enumerate(S.keys()):
        w, h = c - a, d - b
        r = min(0.21, h * 0.3)
        k = plate(f"key {i}", [rounded_rect(w, h, r, (a + c) / 2, (b + d) / 2, n=7)], S.KEY_TOP - 0.13, S.KEY_TOP, 0.028, cap, res=2)
        planar_uv(k, x0, y0, S.WELL_W, S.WELL_H)
        if label == "id":  # the fingerprint sensor: a polished ring set into its key
            plate("sensor", [rounded_rect(1.12, 1.12, 0.559, (a + c) / 2, (b + d) / 2, n=16, power=2.0)],
                  S.KEY_TOP - 0.02, S.KEY_TOP + 0.006, 0.006, flat("sensor", (0.012, 0.012, 0.013), 0.12))

    gm = grille_mat()
    for sx in (-1, 1):
        w, h = 1.15, 10.6
        cx = sx * (S.WELL_W / 2 + 0.36 + w / 2)
        me = bpy.data.meshes.new("grille")
        z = 0.0008
        me.from_pydata([(cx - w / 2, S.WELL_C[1] - h / 2, z), (cx + w / 2, S.WELL_C[1] - h / 2, z),
                        (cx + w / 2, S.WELL_C[1] + h / 2, z), (cx - w / 2, S.WELL_C[1] + h / 2, z)], [], [(0, 1, 2, 3)])
        uv = me.uv_layers.new(name="plan")
        for loop, c in zip(uv.data, ((0, 0), (1, 0), (1, 1), (0, 1))):
            loop.uv = c
        g = bpy.data.objects.new("grille", me)
        me.materials.append(gm)
        bpy.context.collection.objects.link(g)

    # Hinge cover and barrel
    plate("hinge cover", [rounded_rect(24.6, 0.86, 0.2, 0, 10.36)], -0.3, 0.012, 0.01, black)
    bpy.ops.mesh.primitive_cylinder_add(radius=0.30, depth=24.4, location=(0, S.HINGE[1] + 0.06, 0.05), rotation=(0, math.pi / 2, 0), vertices=48)
    barrel = bpy.context.object
    barrel.data.materials.append(black)
    for p in barrel.data.polygons:
        p.use_smooth = True
    barrel.data.set_sharp_from_angle(angle=0.6)

    # The lid, modelled closed with the hinge line at its parent's origin.
    hinge = bpy.data.objects.new("lid", None)
    bpy.context.collection.objects.link(hinge)
    hinge.location = S.HINGE
    cy = -S.LID_D / 2 + 0.28
    parts = [plate("lid shell", [rounded_rect(S.W, S.LID_D + 0.56, S.CORNER_R, 0, cy)], 0.0, S.LID_T, 0.10, alu_lid, res=5)]
    parts.append(plate("lid gasket", [rounded_rect(S.W - 0.18, S.LID_D + 0.30, S.CORNER_R - 0.08, 0, cy)], -0.022, 0.02, 0.008, gasket))
    gl = Nodes("screen glass").set(Base_Color=(0.0022, 0.0022, 0.0026, 1), Roughness=0.045, Specular_IOR_Level=0.32, IOR=1.5)
    parts.append(plate("screen glass", [rounded_rect(S.W - 0.34, S.LID_D + 0.12, S.CORNER_R - 0.16, 0, cy)], -0.034, 0.01, 0.006, gl.mat))
    # The panel that throws the display's light on the deck.
    me = bpy.data.meshes.new("screen lamp")
    w, h = S.DISP_W / 2, S.DISP_H / 2
    nx, ny = 6, 4
    verts, faces = [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            verts.append((-w + 2 * w * i / nx, -S.DISP_C - h + 2 * h * j / ny, -0.06))
    for j in range(ny):
        for i in range(nx):
            a = j * (nx + 1) + i
            faces.append((a, a + nx + 1, a + nx + 2, a + 1))  # facing the deck when closed
    me.from_pydata(verts, [], faces)
    lampob = bpy.data.objects.new("screen lamp", me)
    bpy.context.collection.objects.link(lampob)
    me.materials.append(lamp("screen lamp", (1, 1, 1), 1.0, one_sided=True))
    lampob.visible_camera = False
    lampob.visible_shadow = False
    lampob.lightgroup = "screen"
    parts.append(lampob)
    for ob in parts:
        loc = ob.location.copy()
        ob.parent = hinge
        ob.location = loc

    edge_lamps()
    keyboard_lamp()
    return hinge


def strip(name, x0, y0, x1, y1, z, group, strength, n=16):
    me = bpy.data.meshes.new(name)
    horizontal = (x1 - x0) > (y1 - y0)
    verts, faces = [], []
    for i in range(n + 1):
        t = i / n
        if horizontal:
            x = x0 + (x1 - x0) * t
            verts += [(x, y0, z), (x, y1, z)]
        else:
            y = y0 + (y1 - y0) * t
            verts += [(x0, y, z), (x1, y, z)]
    for i in range(n):
        a = 2 * i
        faces.append((a, a + 1, a + 3, a + 2))
    me.from_pydata(verts, [], faces)
    ob = bpy.data.objects.new(name, me)
    me.materials.append(lamp(name, (1, 1, 1), strength))
    ob.visible_camera = False
    ob.visible_shadow = False
    ob.lightgroup = group
    bpy.context.collection.objects.link(ob)
    return ob


EDGE = dict(inset=0.30, width=0.17, pad=1.05)  # bar centre from the glass edge, its width, gap at the corners (cm)


def link_to(name, skip):
    """A collection of every solid part but `skip`, for lights that shouldn't touch it."""
    lit = bpy.data.collections.new(name)
    for ob in bpy.data.objects:
        if ob.type == "MESH" and ob.name != skip:
            lit.objects.link(ob)
    return lit


def edge_lamps():
    """A thin line of light just above each lit edge, for the spill on glass and metal."""
    cx, cy = S.PAD_C
    hw, hh, i, w, p = S.PAD_W / 2, S.PAD_H / 2, EDGE["inset"], EDGE["width"] / 2, EDGE["pad"]
    z, e = 0.05, 14.0
    strip("eR", cx + hw - i - w, cy - hh + p, cx + hw - i + w, cy + hh - p, z, "edge", e)
    strip("eL", cx - hw + i - w, cy - hh + p, cx - hw + i + w, cy + hh - p, z, "edge", e)
    strip("eT", cx - hw + p, cy + hh - i - w, cx + hw - p, cy + hh - i + w, z, "edge", e)
    strip("eB", cx - hw + p, cy - hh + i - w, cx + hw - p, cy - hh + i + w, z, "edge", e)


def unlink_pad():
    """Keeps the edge lamps off the glass itself, whose lit bars the compositor draws, so they aren't seen twice."""
    lit = link_to("all but the glass", "pad")
    for e in "RLTB":
        bpy.data.objects["e" + e].light_linking.receiver_collection = lit


def keyboard_lamp():
    """The backlight: a lit tile under each cap, so light only leaks out around the key."""
    verts, faces = [], []
    z, grow = S.WELL_Z + 0.012, 0.012
    for _label, _s, x0, y0, x1, y1 in S.keys():
        a = len(verts)
        verts += [(x0 - grow, y0 - grow, z), (x1 + grow, y0 - grow, z), (x1 + grow, y1 + grow, z), (x0 - grow, y1 + grow, z)]
        faces.append((a, a + 1, a + 2, a + 3))
    me = bpy.data.meshes.new("backlight")
    me.from_pydata(verts, [], faces)
    me.materials.append(lamp("backlight", (1.0, 0.985, 0.96), 1.0))
    ob = bpy.data.objects.new("backlight", me)
    ob.lightgroup = "keys"
    bpy.context.collection.objects.link(ob)


# ---------------------------------------------------------------- the studio
def softbox(name, loc, target, sx, sy, power, group, spread=180):
    li = bpy.data.lights.new(name, "AREA")
    li.shape, li.size, li.size_y, li.energy = "RECTANGLE", sx, sy, power
    li.spread = math.radians(spread)
    soft_edges(li)
    ob = bpy.data.objects.new(name, li)
    ob.location = loc
    ob.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    ob.lightgroup = group
    ob.visible_camera = False
    bpy.context.collection.objects.link(ob)
    return ob


def soft_edges(li):
    """Fades a softbox towards its rim, as a real diffuser does, so its reflection has no hard edge."""
    li.use_nodes = True
    t = li.node_tree
    em = next(n for n in t.nodes if n.type == "EMISSION")
    geo, sep = t.nodes.new("ShaderNodeNewGeometry"), t.nodes.new("ShaderNodeSeparateXYZ")
    t.links.new(geo.outputs["Parametric"], sep.inputs[0])

    def op(kind, a, b):
        n = t.nodes.new("ShaderNodeMath")
        n.operation = kind
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                t.links.new(v, n.inputs[i])
        return n.outputs[0]

    falls = []
    for axis in (0, 1):  # 4u(1-u) is 1 in the middle and 0 at the rim
        u = sep.outputs[axis]
        falls.append(op("MULTIPLY", 4.0, op("MULTIPLY", u, op("SUBTRACT", 1.0, u))))
    t.links.new(op("POWER", op("MULTIPLY", falls[0], falls[1]), 1.2), em.inputs[1])


def build_studio():
    unlink_pad()
    floor = flat("floor", (0.022, 0.022, 0.024), 0.42, spec=0.45)
    bpy.ops.mesh.primitive_plane_add(size=900, location=(0, 0, S.FLOOR_Z))
    bpy.context.object.name = "floor"
    bpy.context.object.data.materials.append(floor)
    off_floor = link_to("all but the floor", "floor")
    # A long box above and behind: the broad gradient along the deck and the glass.
    softbox("top", (0, 46, 52), (0, 0, 0), 70, 16, 26000, "top")
    # Two tall strips behind, one each side: the bright lines on every edge.
    softbox("rim L", (-58, 26, 20), (0, 0, 2), 6, 60, 15000, "rim")
    softbox("rim R", (62, 14, 24), (0, 0, 2), 5, 60, 13000, "rim")
    # Low, wide and weak from the front, so blacks keep their shape.
    softbox("fill", (-26, -60, 40), (0, 0, 0), 60, 40, 800, "rim")
    # Low strips in front, one each side, so the machine's front face never falls to black.
    softbox("front R", (40, -58, 5), (0, -11, -0.6), 46, 9, 3000, "rim")
    softbox("front L", (-46, -52, 5), (0, -11, -0.6), 40, 9, 1900, "rim")
    # The opening's own light: one hard, thin strip that draws the seam and the chamfers.
    softbox("seam", (30, -62, 16), (0, -11, 0), 70, 1.6, 16000, "front")
    for name in ("rim L", "rim R", "front R", "front L", "seam"):   # they shape the metal; on the floor they'd read as lamps
        bpy.data.objects[name].light_linking.receiver_collection = off_floor
    horizon()
    # A little light from everywhere above, so metal always has something to mirror.
    world = bpy.data.worlds.new("air")
    bpy.context.scene.world = world
    t = world.node_tree
    bg = next(n for n in t.nodes if n.type == "BACKGROUND")
    co, sep, ramp = (t.nodes.new(k) for k in ("ShaderNodeTexCoord", "ShaderNodeSeparateXYZ", "ShaderNodeMapRange"))
    t.links.new(co.outputs["Generated"], sep.inputs[0])
    t.links.new(sep.outputs[2], ramp.inputs[0])
    for k, v in enumerate((0.05, 1.0, 0.0, 0.075), 1):
        ramp.inputs[k].default_value = v
    t.links.new(ramp.outputs[0], bg.inputs[1])
    bg.inputs[0].default_value = (0.92, 0.96, 1.0, 1)
    world.cycles_visibility.camera = False
    world.lightgroup = "top"


def horizon():
    """A wide, soft glow behind the machine: it draws the lid's outline and runs along every flat surface."""
    m = bpy.data.materials.new("horizon")
    t = m.node_tree
    t.nodes.clear()
    new = t.nodes.new
    out, em, geo, sep = new("ShaderNodeOutputMaterial"), new("ShaderNodeEmission"), new("ShaderNodeTexCoord"), new("ShaderNodeSeparateXYZ")
    path = new("ShaderNodeLightPath")
    t.links.new(geo.outputs["UV"], sep.inputs[0])

    def op(kind, a, b=0.0):
        n = new("ShaderNodeMath")
        n.operation = kind
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                t.links.new(v, n.inputs[i])
        return n.outputs[0]

    side = op("SUBTRACT", op("MULTIPLY", sep.outputs[0], 2.0), 1.0)
    fall = op("MULTIPLY", op("EXPONENT", op("MULTIPLY", op("MULTIPLY", side, side), -5.0)), op("EXPONENT", op("MULTIPLY", sep.outputs[1], -4.5)))
    seen = op("SUBTRACT", 1.0, op("MULTIPLY", path.outputs["Is Camera Ray"], 0.80))
    t.links.new(op("MULTIPLY", op("MULTIPLY", fall, seen), 0.62), em.inputs[1])
    em.inputs[0].default_value = (0.90, 0.95, 1.0, 1)
    t.links.new(em.outputs[0], out.inputs[0])
    me = bpy.data.meshes.new("horizon")
    y, w, h = 150, 330, 95
    me.from_pydata([(-w, y, S.FLOOR_Z), (w, y, S.FLOOR_Z), (w, y, h), (-w, y, h)], [], [(0, 1, 2, 3)])
    uv = me.uv_layers.new(name="uv")
    for l, c in zip(uv.data, ((0, 0), (1, 0), (1, 1), (0, 1))):
        l.uv = c
    me.materials.append(m)
    ob = bpy.data.objects.new("horizon", me)
    ob.lightgroup = "rim"
    bpy.context.collection.objects.link(ob)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import addon_utils
    addon_utils.enable("cycles")
    bpy.context.scene.render.engine = "CYCLES"
    vl = bpy.context.view_layer
    for g in GROUPS:
        vl.lightgroups.add(name=g)
    hinge = build_laptop()
    build_studio()
    return hinge


if __name__ == "__main__":
    build()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "laptop.blend"))
    print("objects", len(bpy.data.objects))
