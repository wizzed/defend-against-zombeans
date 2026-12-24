"""The group photo for the Steam page: players, zombeans and all four bosses as best buddies, from the game's own models.
  blender -b --factory-startup -P tools/steam/buddies.py -- <repo> <out folder> <shot,shot|all> [samples] [scale]
Shots are the pictures the Steam sizes are cut from, see SHOTS and cut.py. Characters look along +Y, the camera stands there."""
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, Matrix, Euler
A = sys.argv[sys.argv.index("--") + 1:]; ROOT, OUT, WANT = A[0], A[1], A[2]; SAMPLES = int(A[3]) if len(A) > 3 else 48; SCALE = float(A[4]) if len(A) > 4 else 1.0
R = math.radians; rnd = random.Random(5)
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene

# ---------------------------------------------------------------- materials: the game's four, by name
def mat(name, rough=.62, metal=0.0, glow=0.0, coat=0.0):
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree; b = n.nodes["Principled BSDF"]; c = n.nodes.new("ShaderNodeVertexColor"); c.layer_name = "Color"
    n.links.new(c.outputs["Color"], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    if glow: n.links.new(c.outputs["Color"], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = glow
    if not glow and not metal: b.inputs["Subsurface Weight"].default_value = .0; b.inputs["Coat Weight"].default_value = coat; b.inputs["Coat Roughness"].default_value = .35
    return m
MATS = {"M_vcol": mat("vcol", coat=.12), "M_glow": mat("glow", glow=1.6), "M_metal": mat("metal", .35, .55), "M_glass": mat("glass", .15, coat=.5)}

def load(path):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f"{ROOT}/assets/meshes/{path}.glb"); new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.type == "MESH":
            for s in o.material_slots: s.material = MATS.get((s.material.name if s.material else "M_vcol").split(".")[0], MATS["M_vcol"])
        o.rotation_mode = "XYZ"
    return new
def group(objs, loc, yaw=0.0, s=1.0, lean=(0, 0)):
    """yaw 0 looks at the camera (+Y)."""
    e = bpy.data.objects.new("grp", None); sc.collection.objects.link(e)
    for o in objs:
        if o.parent is None: o.parent = e
    e.location = loc; e.rotation_euler = (R(lean[0]), R(lean[1]), R(yaw)); e.scale = (s, s, s); return e
def part(objs, name): return next(o for o in objs if o.name.split(".")[0] == name)

# ---------------------------------------------------------------- who is in the picture
def player(loc, yaw=0, face="happy", scarf=None, body=None, hands=((-.52, .12, 1.0), (.52, .12, 1.0)), lean=(0, 0), s=1.0, gun=None, gun_rot=(0, 0, 0)):
    o = load("characters/player")
    for x in o:
        n = x.name.split(".")[0]
        if n.startswith("Face_") and n != "Face_" + face: bpy.data.objects.remove(x)
    o = [x for x in bpy.data.objects if x in set(o)] if False else [x for x in o if _alive(x)]
    part(o, "HandL").location = hands[0]; part(o, "HandR").location = hands[1]
    for n, c in (("Scarf", scarf), ):
        if c: _dye(part(o, n), c)
    if body: _dye(part(o, "Body"), body, keep=.0, only=None)
    if gun:
        g = load("weapons/" + gun); e = group(g, hands[1], 0, 1.0); e.rotation_euler = [R(a) for a in gun_rot]; o.append(e)
    return group(o, loc, yaw, s, lean)
def _alive(x):
    try: x.name; return True
    except ReferenceError: return False
def _dye(o, hexcol, keep=0.0, only=None):
    c = Vector([(int(hexcol[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)]); a = o.data.color_attributes[0]
    lum = [max(d.color[0], d.color[1], d.color[2]) for d in a.data]; top = max(lum) or 1
    for d, l in zip(a.data, lum): k = .35 + .65 * l / top; d.color = (c.x * k, c.y * k, c.z * k, 1)

SHOULDER = {"shambler": (.52, .93), "runner": (.40, .92), "bloater": (.98, 1.75), "heavy": (1.1, 2.6), "apex": (1.25, 2.2)}
def zed(kind, loc, yaw=0, s=1.0, left=(0, 0), right=(0, 0), calm=True, gear=(), lean=(0, 0)):
    """left and right: (forward, outward) in degrees, how far that arm is lifted. left is the picture's right."""
    o = load("zombies/" + kind); m = next(x for x in o if x.type == "MESH"); bm = bmesh.new(); bm.from_mesh(m.data); uv = bm.loops.layers.uv.active
    pid = lambda f: int(f.loops[0][uv].uv.x * 16); out = {5 if calm else 6, 8, 9} - set(gear)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if pid(f) in out], context="FACES")
    sx, sz = SHOULDER[kind]
    for v in bm.verts:
        p = {int(l[uv].uv.x * 16) for l in v.link_loops}
        for k, sg, (fw, up) in ((1, -1, right), (2, 1, left)):
            if k in p: q = Vector((sx * sg, 0, sz)); v.co = Matrix.Rotation(R(-up * sg), 3, "Y") @ Matrix.Rotation(R(fw), 3, "X") @ (v.co - q) + q
    bm.to_mesh(m.data); bm.free(); return group(o, loc, yaw, s, lean)
def boss(kind, loc, yaw=0, s=.5, pose={}, lean=(0, 0)):
    o = load("boss/" + kind)
    for n, r in pose.items(): x = part(o, n); x.rotation_euler = [a + R(b) for a, b in zip(x.rotation_euler, r)]
    return group(o, loc, yaw, s, lean)
def prop(path, loc, yaw=0, s=1.0): return group(load(path), loc, yaw, s)

exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "buddies_scene.py"), encoding="utf8").read())
