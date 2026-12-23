"""Rendert die vom Spielcode exportierten Szenen (tools/lune/preview.luau) in Blender.

    python3 tools/blender/render_scene.py build/preview screenshots [szene ...]

Jedes Roblox-Teil wird 1:1 übernommen (Größe, CFrame, Farbe, Material, Lichter,
SurfaceGui-Texte). Roblox: Y oben, Blender: Z oben -> (x, y, z) -> (x, -z, y).
"""

import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

P3 = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))
P4 = P3.to_4x4()


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def lin(col):
    return tuple(srgb_to_linear(c) for c in col)


def rb_vec(v):
    return P3 @ Vector(v)


# ---------------------------------------------------------------------------
# Meshes
# ---------------------------------------------------------------------------
_meshes = {}


def unit_mesh(kind):
    if kind in _meshes:
        return _meshes[kind]
    if kind == "Block":
        bpy.ops.mesh.primitive_cube_add(size=1)
    elif kind == "Cylinder":
        bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.5, depth=1)
        obj = bpy.context.active_object
        # Roblox-Zylinder liegen auf der X-Achse
        obj.data.transform(Matrix.Rotation(math.radians(90), 4, "Y"))
    else:
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=0.5)
        bpy.ops.object.shade_smooth()
    obj = bpy.context.active_object
    mesh = obj.data
    mesh.name = "unit_" + kind
    bpy.data.objects.remove(obj)
    _meshes[kind] = mesh
    return mesh


# ---------------------------------------------------------------------------
# Materialien (eins pro Roblox-Material, Farbe kommt aus object.color)
# ---------------------------------------------------------------------------
_mats = {}

ROUGH = {
    "SmoothPlastic": 0.32, "Plastic": 0.55, "Wood": 0.62, "WoodPlanks": 0.7,
    "Marble": 0.18, "Slate": 0.8, "Concrete": 0.92, "Fabric": 0.95, "Carpet": 1.0,
    "Metal": 0.38, "DiamondPlate": 0.45, "CorrodedMetal": 0.85, "Glass": 0.05,
    "Leather": 0.5, "Plaster": 0.9, "Rubber": 0.9, "Cardboard": 0.95, "Basalt": 0.85,
    "Grass": 0.9, "Ground": 1.0,
}
METAL = {"Metal": 0.9, "DiamondPlate": 0.85, "CorrodedMetal": 0.45}
NOISE = {  # (Skala, Stärke der Farbvariation, Bump)
    "Wood": (2.5, 0.25, 0.05), "WoodPlanks": (1.2, 0.3, 0.12), "Concrete": (6, 0.22, 0.25),
    "Slate": (3, 0.3, 0.35), "Basalt": (2, 0.3, 0.4), "Fabric": (14, 0.12, 0.05),
    "Carpet": (18, 0.15, 0.08), "Marble": (0.8, 0.22, 0.0), "CorrodedMetal": (3, 0.5, 0.3),
    "Plaster": (5, 0.18, 0.12), "DiamondPlate": (9, 0.1, 0.25), "Ground": (4, 0.3, 0.3),
    "Cardboard": (8, 0.12, 0.05), "Leather": (10, 0.12, 0.05),
}


def material(name):
    if name in _mats:
        return _mats[name]
    mat = bpy.data.materials.new("rbx_" + name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes, links = nt.nodes, nt.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    info = nodes.new("ShaderNodeObjectInfo")
    if name == "Neon":
        em = nodes.new("ShaderNodeEmission")
        em.inputs["Strength"].default_value = 3.2
        links.new(info.outputs["Color"], em.inputs["Color"])
        mix = nodes.new("ShaderNodeMixShader")
        tr = nodes.new("ShaderNodeBsdfTransparent")
        links.new(info.outputs["Alpha"], mix.inputs["Fac"])
        links.new(tr.outputs[0], mix.inputs[1])
        links.new(em.outputs[0], mix.inputs[2])
        links.new(mix.outputs[0], out.inputs["Surface"])
    else:
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        bsdf.inputs["Roughness"].default_value = ROUGH.get(name, 0.5)
        bsdf.inputs["Metallic"].default_value = METAL.get(name, 0.0)
        color_src = info.outputs["Color"]
        if name in NOISE:
            scale, var, bump = NOISE[name]
            geo = nodes.new("ShaderNodeNewGeometry")
            noise = nodes.new("ShaderNodeTexNoise")
            noise.inputs["Scale"].default_value = scale
            noise.inputs["Detail"].default_value = 6
            links.new(geo.outputs["Position"], noise.inputs["Vector"])
            mix = nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = var * 2
            links.new(color_src, mix.inputs["A"])
            links.new(noise.outputs["Fac"], mix.inputs["B"])
            # Multiply mit ~0.5 dunkelt ab -> wieder aufhellen
            bright = nodes.new("ShaderNodeMix")
            bright.data_type = "RGBA"
            bright.blend_type = "MIX"
            bright.inputs["Factor"].default_value = 1 - var
            links.new(mix.outputs["Result"], bright.inputs["A"])
            links.new(color_src, bright.inputs["B"])
            color_src = bright.outputs["Result"]
            if name == "CorrodedMetal":
                rust = nodes.new("ShaderNodeMix")
                rust.data_type = "RGBA"
                rust.inputs["B"].default_value = (0.18, 0.06, 0.02, 1)
                links.new(noise.outputs["Fac"], rust.inputs["Factor"])
                links.new(color_src, rust.inputs["A"])
                color_src = rust.outputs["Result"]
            if bump > 0:
                bn = nodes.new("ShaderNodeBump")
                bn.inputs["Strength"].default_value = bump
                links.new(noise.outputs["Fac"], bn.inputs["Height"])
                links.new(bn.outputs["Normal"], bsdf.inputs["Normal"])
        links.new(color_src, bsdf.inputs["Base Color"])
        links.new(info.outputs["Alpha"], bsdf.inputs["Alpha"])
        if name == "Glass":
            bsdf.inputs["IOR"].default_value = 1.2
        out_shader = bsdf.outputs[0]
        links.new(out_shader, out.inputs["Surface"])
    mat.blend_method = "BLEND" if hasattr(mat, "blend_method") else None
    _mats[name] = mat
    return mat


def text_material(color, emissive):
    key = ("txt", tuple(round(c, 3) for c in color), emissive)
    if key in _mats:
        return _mats[key]
    mat = bpy.data.materials.new("txt")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*lin(color), 1)
    bsdf.inputs["Roughness"].default_value = 0.6
    if emissive:
        bsdf.inputs["Emission Color"].default_value = (*lin(color), 1)
        bsdf.inputs["Emission Strength"].default_value = 2.0
    _mats[key] = mat
    return mat


# ---------------------------------------------------------------------------
# Szene aufbauen
# ---------------------------------------------------------------------------
FACE_AXES = {
    # face: (normal, right, up) in Roblox-Lokalraum, Breite/Höhe-Indizes
    "Front": ((0, 0, -1), (-1, 0, 0), (0, 1, 0), 0, 1),
    "Back": ((0, 0, 1), (1, 0, 0), (0, 1, 0), 0, 1),
    "Left": ((-1, 0, 0), (0, 0, 1), (0, 1, 0), 2, 1),
    "Right": ((1, 0, 0), (0, 0, -1), (0, 1, 0), 2, 1),
    "Top": ((0, 1, 0), (1, 0, 0), (0, 0, -1), 0, 2),
    "Bottom": ((0, -1, 0), (1, 0, 0), (0, 0, 1), 0, 2),
}
LIGHT_FACE = {"Front": (0, 0, -1), "Back": (0, 0, 1), "Top": (0, 1, 0), "Bottom": (0, -1, 0), "Left": (-1, 0, 0), "Right": (1, 0, 0)}


def add_text(part, Rr, gui, coll):
    face = gui["face"]
    if face not in FACE_AXES:
        return
    n, right, up, wi, hi = FACE_AXES[face]
    size = part["sz"]
    w, h = size[wi], size[hi]
    text = gui["text"]
    if not text:
        return
    lines = text.split("\n")
    maxlen = max(len(l) for l in lines) or 1
    fsize = min(w / (maxlen * 0.62), h / (len(lines) * 1.25)) * 0.92
    if fsize <= 0.01:
        return
    curve = bpy.data.curves.new("txt", type="FONT")
    curve.body = text
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.size = fsize
    obj = bpy.data.objects.new("txt", curve)
    coll.objects.link(obj)
    Rn = Rr @ Vector(n)
    Rright = Rr @ Vector(right)
    Rup = Rr @ Vector(up)
    half = abs(Vector(n).dot(Vector(size))) / 2
    pos = Vector(part["p"]) + Rn * (half + 0.03)
    xb, yb, zb = P3 @ Rright, P3 @ Rup, P3 @ Rn
    M = Matrix((xb, yb, zb)).transposed().to_4x4()
    M.translation = P3 @ pos
    obj.matrix_world = M
    obj.data.materials.append(text_material(gui["c"], gui.get("li", 1) < 0.5))


def build_scene(scene_data):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _meshes.clear()
    _mats.clear()
    scene = bpy.context.scene
    coll = scene.collection
    lights_made = 0
    for part in scene_data["parts"]:
        t = part["t"]
        if t >= 0.99:
            # unsichtbar, aber Lichter trotzdem übernehmen
            pass
        r = part["r"]
        Rr = Matrix(((r[0], r[1], r[2]), (r[3], r[4], r[5]), (r[6], r[7], r[8])))
        pos = Vector(part["p"])
        if t < 0.99:
            shape = part["sh"]
            sz = list(part["sz"])
            if part.get("mesh") == "Sphere":
                kind = "Ball"
            elif shape == "Ball":
                kind = "Ball"
                d = min(sz)
                sz = [d, d, d]
            elif shape == "Cylinder":
                kind = "Cylinder"
                d = min(sz[1], sz[2])
                sz = [sz[0], d, d]
            else:
                kind = "Block"
            obj = bpy.data.objects.new(part["n"], unit_mesh(kind))
            Mr = Rr.to_4x4() @ Matrix.Diagonal((*sz, 1))
            Mr.translation = pos
            obj.matrix_world = P4 @ Mr @ P4.transposed()
            c = lin(part["c"])
            obj.color = (*c, 1 - t)
            mat_name = part["m"]
            if part.get("rf", 0) > 0.3:
                mat_name = "Glass" if mat_name == "Glass" else "Metal"
            obj.data.materials.append(material(mat_name)) if not obj.data.materials else None
            obj.material_slots[0].link = "OBJECT"
            obj.material_slots[0].material = material(mat_name)
            if mat_name == "Neon" or t > 0.05:
                obj.visible_shadow = mat_name != "Neon" and t < 0.5
            coll.objects.link(obj)
        if "gui" in part:
            add_text(part, Rr, part["gui"], coll)
        for L in part.get("lights", []):
            kind = "SPOT" if L["k"] == "SpotLight" else "POINT"
            ld = bpy.data.lights.new("L", kind)
            col = lin(L["c"])
            ld.color = col
            rng = max(L["rg"], 1)
            ld.energy = L["b"] * rng * rng * (1.6 if kind == "POINT" else 3.4)
            ld.shadow_soft_size = 0.25
            ld.use_shadow = bool(L.get("sh", True))
            if kind == "SPOT":
                ld.spot_size = math.radians(min(max(L.get("a") or 45, 5), 175))
                ld.spot_blend = 0.35
            lo = bpy.data.objects.new("L", ld)
            M = Matrix.Translation(P3 @ pos)
            if kind == "SPOT":
                d = P3 @ (Rr @ Vector(LIGHT_FACE.get(L.get("f") or "Front", (0, 0, -1))))
                q = d.to_track_quat("-Z", "Y")
                M = M @ q.to_matrix().to_4x4()
            lo.matrix_world = M
            coll.objects.link(lo)
            lights_made += 1
    return lights_made


def setup_render(scene_data, out_path, width, height, samples):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.cycles.transparent_max_bounces = 8
    scene.cycles.sample_clamp_indirect = 3.0
    scene.cycles.light_sampling_threshold = 0.01
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.filepath = out_path
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX" if "AgX" in [v.identifier for v in type(scene.view_settings).bl_rna.properties["view_transform"].enum_items] else "Filmic"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except TypeError:
        pass
    scene.view_settings.exposure = scene_data.get("exposure", 0.0)

    world = bpy.data.worlds.new("W")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    a = scene_data.get("ambient", 0.01)
    bg.inputs["Color"].default_value = (a * 0.9, a * 0.9, a * 1.1, 1)
    bg.inputs["Strength"].default_value = 1.0

    if scene_data.get("topLight"):
        sun = bpy.data.lights.new("Sun", "SUN")
        sun.energy = 1.2
        sun.color = (1.0, 0.85, 0.75)
        so = bpy.data.objects.new("Sun", sun)
        so.rotation_euler = (math.radians(25), math.radians(10), math.radians(30))
        scene.collection.objects.link(so)

    cam = scene_data["camera"]
    cd = bpy.data.cameras.new("Cam")
    cd.clip_start = 0.1
    cd.clip_end = 2000
    if cam.get("ortho"):
        cd.type = "ORTHO"
        cd.ortho_scale = cam["ortho"]
    else:
        # Roblox FieldOfView ist vertikal
        cd.sensor_fit = "VERTICAL"
        cd.angle_y = math.radians(cam.get("fov", 70))
    co = bpy.data.objects.new("Cam", cd)
    pos = P3 @ Vector(cam["pos"])
    tgt = P3 @ Vector(cam["target"])
    co.location = pos
    co.rotation_euler = (tgt - pos).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(co)
    scene.camera = co

    # leichter Bloom für Neon (Roblox hat auch Bloom)
    scene.use_nodes = True
    try:
        nt = scene.node_tree
        rl = nt.nodes.get("Render Layers") or nt.nodes.new("CompositorNodeRLayers")
        comp = nt.nodes.get("Composite") or nt.nodes.new("CompositorNodeComposite")
        glare = nt.nodes.new("CompositorNodeGlare")
        glare.glare_type = "BLOOM" if "BLOOM" in [e.identifier for e in glare.bl_rna.properties["glare_type"].enum_items] else "FOG_GLOW"
        glare.threshold = 1.2
        glare.size = 6
        nt.links.new(rl.outputs["Image"], glare.inputs["Image"])
        nt.links.new(glare.outputs["Image"], comp.inputs["Image"])
    except Exception as exc:  # Compositor-API ändert sich zwischen Versionen
        print("Bloom übersprungen:", exc)


def main():
    src = sys.argv[1]
    dst = sys.argv[2]
    only = sys.argv[3:]
    width = int(os.environ.get("RW", "1600"))
    height = int(os.environ.get("RH", "900"))
    samples = int(os.environ.get("RS", "48"))
    os.makedirs(dst, exist_ok=True)
    names = sorted(f[:-5] for f in os.listdir(src) if f.endswith(".json"))
    for name in names:
        if only and name not in only:
            continue
        with open(os.path.join(src, name + ".json")) as fh:
            data = json.load(fh)
        nl = build_scene(data)
        out = os.path.abspath(os.path.join(dst, name + ".png"))
        setup_render(data, out, width, height, samples)
        print(f"Rendere {name}: {len(data['parts'])} Teile, {nl} Lichter -> {out}", flush=True)
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
