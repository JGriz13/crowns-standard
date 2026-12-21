"""Renders a Commander's portrait: a posed head-and-shoulders bust of a base character wearing gear
built with forge.py, lit like a painting. Materials are rendered live (no baking needed).

Used by tools/blender/commanders.py.
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
from forge import *
import forge

HEROES = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets", "models", "heroes")


def live_material(kind, tint):
    """forge's procedural surface, wired to a Principled BSDF for a straight render. Masked areas take the tint."""
    N, socks = build_material(kind)
    p = N.t.nodes.new("ShaderNodeBsdfPrincipled")
    col = socks["color"]
    mask = socks["mask"]
    if not (isinstance(mask, (int, float)) and mask == 0):
        tinted = N.t.nodes.new("ShaderNodeMix"); tinted.data_type = "RGBA"; tinted.blend_type = "MULTIPLY"
        N.set(tinted.inputs[0], 1.0); N.set(tinted.inputs[6], col); N.set(tinted.inputs[7], tuple(min(1.0, t * 1.9) for t in tint))
        col = N.mix(mask, col, tinted.outputs[2])
    N.set(p.inputs["Base Color"], col)
    sep = N.t.nodes.new("ShaderNodeSeparateXYZ")
    N.set(sep.inputs[0], socks["orm"])
    N.t.links.new(sep.outputs[1], p.inputs["Roughness"])
    N.t.links.new(sep.outputs[2], p.inputs["Metallic"])
    nl = N.bsdf.inputs["Normal"].links
    if nl:
        N.t.links.new(nl[0].from_socket, p.inputs["Normal"])
    for l in list(N.out.inputs[0].links):
        N.t.links.remove(l)
    N.t.links.new(p.outputs[0], N.out.inputs[0])
    return p


def glow_material(name, color, strength=6.0):
    m = bpy.data.materials.new(name); m.use_nodes = True
    g = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
    g.inputs["Base Color"].default_value = g.inputs["Emission Color"].default_value = tuple(color) + (1,)
    g.inputs["Emission Strength"].default_value = strength
    return m


def dress(body, tint):
    """Link every built part into the scene (mirrored ones twice) and bind it to the skeleton."""
    scene = bpy.context.scene.collection
    out = []
    for ob, group, mirror in PARTS:
        for flip in ([False, True] if mirror else [False]):
            o = ob.copy(); o.data = ob.data.copy()
            scene.objects.link(o)
            if flip:
                bm = bmesh.new(); bm.from_mesh(o.data)
                for v in bm.verts:
                    v.co.x = -v.co.x
                bmesh.ops.reverse_faces(bm, faces=bm.faces)
                bm.to_mesh(o.data); bm.free()
                for vg in o.vertex_groups:
                    if vg.name.endswith("_l"):
                        vg.name = vg.name[:-2] + "_swap"
                    elif vg.name.endswith("_r"):
                        vg.name = vg.name[:-2] + "_l"
                for vg in o.vertex_groups:
                    if vg.name.endswith("_swap"):
                        vg.name = vg.name[:-5] + "_r"
            if group[0] == "body":
                o.parent = body.arm
                o.modifiers.new("arm", "ARMATURE").object = body.arm
            out.append(o)
    for k in KINDS + ["cloth"]:
        if k in bpy.data.materials:
            live_material(k, tint)
    return out


def take(body, file, keep, color=None, texture=None):
    """Import meshes from a base-character file onto our skeleton."""
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(HEROES, file + ".gltf"))
    got = []
    for o in [x for x in bpy.data.objects if x not in old]:
        if o.type == "MESH" and keep(o.name.split(".")[0]):
            o.parent = body.arm
            for m in o.modifiers:
                if m.type == "ARMATURE":
                    m.object = body.arm
            if (color or texture) and o.data.materials:
                m = o.data.materials[0] = o.data.materials[0].copy()
                for x in m.node_tree.nodes:
                    if x.type == "TEX_IMAGE" and x.image.colorspace_settings.name == "sRGB":
                        if texture:
                            x.image = bpy.data.images.load(os.path.join(HEROES, texture + ".png"))
                        if color:
                            mul = m.node_tree.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"
                            mul.inputs[0].default_value = 1.0
                            mul.inputs[7].default_value = tuple(color) + (1,)
                            for l in list(x.outputs[0].links):
                                to = l.to_socket
                                m.node_tree.links.new(x.outputs[0], mul.inputs[6])
                                m.node_tree.links.new(mul.outputs[2], to)
            got.append(o)
    for o in [x for x in bpy.data.objects if x not in old and x not in got]:
        bpy.data.objects.remove(o, do_unlink=True)
    return got


def skin(body, sex, tone):
    """The body's own skin texture: Light or Dark."""
    m = body.mesh.data.materials[0]
    for x in m.node_tree.nodes:
        if x.type == "TEX_IMAGE" and x.image.colorspace_settings.name == "sRGB":
            f = os.path.join(HEROES, "T_Superhero_%s_%s.png" % (sex, tone))
            x.image = bpy.data.images.load(f if os.path.exists(f) else f[:-4] + "_BaseColor.png")


def pose(body, clip="Idle_Loop", frame=12, tweak=None):
    """Borrow a frame of an animation clip from the animation library. tweak: {bone: (x, y, z) degrees} added on top."""
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(HEROES, "UAL1_Standard.glb"))
    act = bpy.data.actions[clip]
    for o in [x for x in bpy.data.objects if x not in old]:
        bpy.data.objects.remove(o, do_unlink=True)
    ad = body.arm.animation_data_create()
    ad.action = act
    if hasattr(ad, "action_slot") and act.slots:
        ad.action_slot = act.slots[0]
    bpy.context.scene.frame_set(frame)
    if tweak:
        # Bake the frame into the pose, then add the tweaks.
        mats = {b.name: b.matrix_basis.copy() for b in body.arm.pose.bones}
        ad.action = None
        for b in body.arm.pose.bones:
            b.matrix_basis = mats[b.name]
        for name, (x, y, z) in tweak.items():
            b = body.arm.pose.bones[name]
            b.rotation_mode = "XYZ"
            q = b.matrix_basis.to_quaternion()
            from mathutils import Euler
            r = Euler((math.radians(x), math.radians(y), math.radians(z)), "XYZ").to_quaternion()
            b.rotation_mode = "QUATERNION"
            b.rotation_quaternion = q @ r
    bpy.context.view_layer.update()


def head_point(body):
    b = body.arm.pose.bones["Head"]
    return body.arm.matrix_world @ b.head, body.arm.matrix_world @ b.tail


def stage(body, out, tint, backdrop, turn=22.0, lift=0.05, dist=1.22, lens=50, aim_drop=0.075, res=(640, 800), samples=96, key=(1.0, 0.86, 0.70)):
    """Camera, lights and backdrop around the posed bust; renders out.png."""
    sc = bpy.context.scene
    h0, h1 = head_point(body)
    look = h0 + Vector((0, 0, 0.04 - aim_drop))
    a = math.radians(turn)
    fwd = Vector((math.sin(a), -math.cos(a), 0))        # character faces -Y in Blender
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    cam.data.lens = lens
    cam.location = look + fwd * dist + Vector((0, 0, lift))
    cam.rotation_euler = (look - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam

    def light(name, kind, energy, color, at, size=1.0):
        l = bpy.data.lights.new(name, kind); l.energy = energy; l.color = color
        if kind == "AREA":
            l.size = size
        o = bpy.data.objects.new(name, l); sc.collection.objects.link(o)
        o.location = at
        o.rotation_euler = (h0 - at).to_track_quat("-Z", "Y").to_euler()
        return o
    side = Vector((math.cos(a), math.sin(a), 0))
    light("key", "AREA", 42, key, h0 + fwd * 1.2 + side * 0.9 + Vector((0, 0, 0.8)), 0.9)
    light("fill", "AREA", 9, (0.75, 0.82, 1.0), h0 + fwd * 1.4 - side * 1.2 + Vector((0, 0, -0.1)), 1.5)
    light("rim", "AREA", 70, tuple(min(1.0, 0.35 + c) for c in tint), h0 - fwd * 0.9 - side * 0.7 + Vector((0, 0, 0.5)), 0.6)
    light("rim2", "AREA", 30, tuple(min(1.0, 0.35 + c) for c in tint), h0 - fwd * 0.9 + side * 0.8 + Vector((0, 0, 0.2)), 0.6)

    # A painted backdrop: mottled, darker towards the edges, a soft halo behind the head.
    bg = bpy.data.objects.new("backdrop", bpy.data.meshes.new("backdrop"))
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=1.6)
    bm.to_mesh(bg.data); bm.free()
    sc.collection.objects.link(bg)
    bg.location = look - fwd * 1.1
    bg.rotation_euler = (fwd).to_track_quat("Z", "Y").to_euler()
    m = bpy.data.materials.new("backdrop"); m.use_nodes = True
    t = m.node_tree; t.nodes.clear()
    o = t.nodes.new("ShaderNodeOutputMaterial")
    e = t.nodes.new("ShaderNodeEmission")
    tc = t.nodes.new("ShaderNodeTexCoord")
    nz = t.nodes.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = 3.5; nz.inputs["Detail"].default_value = 8; nz.inputs["Roughness"].default_value = 0.62
    t.links.new(tc.outputs["Object"], nz.inputs["Vector"])
    ramp = t.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.3; ramp.color_ramp.elements[0].color = tuple(c * 0.35 for c in backdrop) + (1,)
    ramp.color_ramp.elements[1].position = 0.75; ramp.color_ramp.elements[1].color = tuple(backdrop) + (1,)
    t.links.new(nz.outputs["Fac"], ramp.inputs[0])
    # Halo: brighter near the head's spot on the plane.
    grad = t.nodes.new("ShaderNodeTexGradient"); grad.gradient_type = "SPHERICAL"
    mp = t.nodes.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (0.9, 0.9, 0.9)
    mp.inputs["Location"].default_value = (0.0, -0.08, 0)
    t.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    t.links.new(mp.outputs[0], grad.inputs[0])
    mul = t.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"
    mul.inputs[0].default_value = 1.0
    t.links.new(ramp.outputs[0], mul.inputs[6])
    hal = t.nodes.new("ShaderNodeMapRange"); hal.inputs[3].default_value = 0.35; hal.inputs[4].default_value = 1.6
    t.links.new(grad.outputs[1], hal.inputs[0])
    t.links.new(hal.outputs[0], mul.inputs[7])
    t.links.new(mul.outputs[2], e.inputs[0])
    e.inputs[1].default_value = 1.0
    t.links.new(e.outputs[0], o.inputs[0])
    bg.data.materials.append(m)
    bg.visible_shadow = False

    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.02, 0.02, 0.025, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.6

    sc.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for d in ("OPTIX", "CUDA"):
        try:
            prefs.compute_device_type = d
            prefs.get_devices()
            for x in prefs.devices:
                x.use = x.type == d
            sc.cycles.device = "GPU"
            break
        except TypeError:
            pass
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)
    print("rendered", out)
