"""The pictures on the villagers' houses: how beans and zombeans lived together, and how it ended.
  blender -b --factory-startup -P tools/photos/photos.py -- <repo> <out folder> <picture,picture|all> [samples] [scale]
Then python tools/photos/atlas.py puts them on one sheet. The cast and the light are those of tools/steam/buddies.py."""
import os, sys
_A = sys.argv[sys.argv.index("--") + 1:]; _S = _A[0] + "/tools/steam/"
_src = open(_S + "buddies.py", encoding="utf8").read(); exec(_src[:_src.rindex("exec(open(")])
_sc = open(_S + "buddies_scene.py", encoding="utf8").read(); exec(_sc[:_sc.index("# ---- front")]); exec(_sc[_sc.index("# ---- the place"):_sc.index("# ---- the camera")])
HOME = set(bpy.data.objects); SUNS = [o for o in HOME if o.type == "LIGHT"]; SKY = [tuple(e.color) for e in cr.color_ramp.elements]
def paint(o, col, rough=.7):
    q = bpy.data.materials.new("p"); q.use_nodes = True; b = q.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = [(int(col[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)] + [1]; b.inputs["Roughness"].default_value = rough; o.data.materials.append(q); return o
def block(loc, size, col, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=[R(a) for a in rot]); o = bpy.context.object; o.scale = size; md = o.modifiers.new("b", "BEVEL"); md.width = .04; md.segments = 3; return paint(o, col)
def drum(loc, r, h, col, rot=(0, 0, 0)): bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=h, vertices=40, location=loc, rotation=[R(a) for a in rot]); md = bpy.context.object.modifiers.new("b", "BEVEL"); md.width = .03; md.segments = 3; return paint(bpy.context.object, col)
def globe(loc, r, col): bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=40, ring_count=24, location=loc); bpy.ops.object.shade_smooth(); return paint(bpy.context.object, col)
def table(cx, cy, w, tip=0):
    if tip: block((cx, cy, .62), (w, .12, 1.1), "#a8713c", (tip, 0, 4)); [block((cx + sx * w * .42, cy - .35, .5 + sz * .35), (.12, .8, .12), "#7a4d28", (0, 0, 4)) for sx in (-1, 1) for sz in (-1, 1)]; return
    block((cx, cy, .82), (w, 1.1, .12), "#a8713c"); [block((cx + sx * w * .44, cy + sy * .4, .4), (.13, .13, .8), "#7a4d28") for sx in (-1, 1) for sy in (-1, 1)]; block((cx, cy, .89), (w * .96, .5, .02), "#fff3dd")
def cake(x, y, z, s=1.0): drum((x, y, z + .13 * s), .34 * s, .26 * s, "#f7b3c8"); drum((x, y, z + .36 * s), .23 * s, .2 * s, "#fff6ea"); globe((x, y, z + .52 * s), .07 * s, "#d8322c")
Z = dict(calm=True)

def friends():   # the first two
    player((.62, 0, 0), 14, "happy", hands=((-.52, .2, .72), (.55, .15, 1.35))); zed("shambler", (-.62, 0, 0), -14, 1.0, left=(0, 20), right=(0, 120), **Z)
    prop("props/flower_a", (1.7, .7, 0), 0, 1.5); prop("props/flower_b", (-1.8, .8, 0), 0, 1.5); prop("props/bush_a", (-3.4, -2.4, 0), 0, 1.2); prop("props/bench", (2.9, -2.2, 0), 200, 1.1); return (.2, 6.2, 1.4), (0, 0, .92), 52
def ball():   # catch on the lawn
    player((2.0, .1, 0), 60, "excited", scarf="#3aa0ff", hands=((-.45, .45, 1.3), (.45, .45, 1.3)), lean=(-6, 0)); zed("runner", (-2.0, .1, 0), -60, 1.0, left=(120, 20), right=(120, 20), **Z); zed("shambler", (-.5, -2.4, 0), -5, 1.0, left=(0, 140), right=(0, 140), **Z)
    player((.9, -2.5, 0), 5, "happy", scarf="#5fd35a", hands=((-.5, .1, 1.5), (.5, .1, 1.5))); globe((.1, .4, 2.25), .3, "#e8423a"); drum((.1, .4, 2.25), .306, .09, "#fff6ea", (20, 30, 0)); return (0, 7.6, 1.6), (0, 0, 1.3), 46
def building():   # the first roof
    prop("buildings/town_hall_l1", (-2.6, -5.6, 0), 12, .8); happy_ = zed("heavy", (1.9, -.6, 0), 14, .72, left=(0, 74), right=(0, 74), **Z); block((1.9, -.55, 2.02), (3.4, .34, .3), "#a8713c", (0, 4, 14)); block((1.9, -.62, 2.31), (3.0, .3, .28), "#c08a4e", (0, 1, 10))
    player((-.6, .5, 0), -16, "happy", hands=((-.55, .25, .9), (.55, .3, 1.45))); stick((0, .95, 1.3), (.1, 1.0, 1.95), .045, "#7a4d28"); block((.1, 1.0, 2.0), (.46, .22, .22), "#6d7681", (0, -9, -16)); zed("shambler", (-2.5, .3, 0), -22, 1.0, left=(60, 10), right=(60, 10), **Z); block((-2.3, .95, .95), (.9, .6, .5), "#c08a4e", (0, 0, -22))
    return (.3, 8.8, 1.8), (-.1, 0, 1.5), 42
def dinner():   # when the horn rang
    table(0, .1, 4.6); cake(0, .1, .9, 1.15)
    for x, k in ((-1.9, "a"), (1.9, "b")): drum((x, .25, .93), .26, .05, "#fff6ea"); globe((x, .25, 1.02), .13, "#e8a13a")
    for x in (-1.0, 1.0): drum((x, .3, .93), .26, .05, "#fff6ea"); globe((x, .3, 1.02), .13, "#7fbf4a")
    player((-1.55, -.95, .25), 0, "excited", hands=((-.5, .4, 1.0), (.5, .4, 1.0))); zed("shambler", (-.5, -.95, .25), 0, 1.0, left=(70, 0), right=(70, 0), **Z); player((.55, -.95, .25), 0, "happy", scarf="#c77bff", hands=((-.5, .4, 1.0), (.5, .4, 1.0))); zed("runner", (1.65, -.95, .25), 0, 1.0, left=(70, 0), right=(0, 130), **Z)
    zed("bloater", (3.0, -2.6, 0), 10, .85, left=(0, 110), right=(0, 90), **Z); prop("props/lantern_post", (-3.1, -1.9, 0), 0, 1.0); prop("props/bunting", (0, -3.0, 0), 0, 1.1); return (0, 7.4, 2.5), (.2, -.2, 1.28), 42
def ride():   # the big shy one
    happy(boss("colossus", (0, -7.5, -.2), 0, .28, {"ArmL": (0, 62, 0), "ArmR": (0, -62, 0)}), 1.2); player((2.0, -6.9, 6.35), 10, "excited", scarf="#ffc542", hands=((-.55, .2, 1.45), (.55, .2, 1.45))); zed("shambler", (-2.0, -6.9, 6.35), -10, 1.0, left=(0, 150), right=(0, 150), **Z)
    player((2.7, .2, 0), 200, "happy", hands=((-.55, .1, 1.5), (.52, .12, 1.0))); zed("runner", (-2.6, .2, 0), 160, 1.0, left=(0, 150), right=(0, 20), **Z); return (0, 9.5, 2.0), (0, -6, 3.7), 33
def gloom(sky=.45, sun_=.35):
    cr.color_ramp.elements[0].color = (.50, .42, .45, 1); cr.color_ramp.elements[1].color = (.12, .12, .22, 1); bg.inputs["Strength"].default_value = sky
    for o in SUNS: o.data.energy *= sun_
def quarrel():   # nobody remembers who began
    gloom(.8, .75); table(0, -1.3, 2.4, 14); cake(.55, .55, -.02, 1.0); drum((-.5, .75, .04), .26, .05, "#fff6ea", (8, 0, 0)); globe((-.75, 1.0, .12), .13, "#e8a13a"); drum((.0, 1.0, .03), .2, .04, "#e9dcc4")
    player((1.55, .1, 0), 62, "angry", hands=((-.5, .55, 1.15), (.5, .75, 1.05)), lean=(-9, 0)); player((2.75, -.7, 0), 55, "angry", scarf="#3aa0ff", hands=((-.55, .3, 1.5), (.55, .3, 1.5)), lean=(-5, 0)); player((3.5, .4, 0), 50, "sad", scarf="#5fd35a")
    zed("shambler", (-1.55, .1, 0), -62, 1.05, left=(95, 0), right=(60, 10), calm=False, lean=(-9, 0)); zed("runner", (-2.75, -.7, 0), -55, 1.05, left=(0, 140), right=(0, 140), calm=False); zed("shambler", (-3.6, .4, 0), -50, 1.0, left=(20, 0), right=(20, 0), calm=False); return (0, 7.8, 1.7), (0, 0, 1.02), 42
def goodbye():   # one of them waved for a long time
    cr.color_ramp.elements[0].color = (1.0, .48, .22, 1); cr.color_ramp.elements[1].color = (.22, .12, .38, 1)
    for o in SUNS: o.data.energy *= .55; o.data.color = (1, .62, .42)
    player((1.0, 2.2, 0), 168, "sad", hands=((-.55, .1, .8), (.55, .1, 1.62)))
    for x, y, k, s in ((-1.0, -3.4, "shambler", 1.0), (-2.2, -4.6, "runner", 1.0), (-.1, -5.4, "shambler", 1.0), (-3.6, -5.6, "bloater", .85), (-1.4, -7.2, "heavy", .8), (.9, -7.6, "shambler", 1.0)): zed(k, (x, y, 0), 180 + x * 3, s, left=(12, 0), right=(12, 0), **Z)
    zed("shambler", (2.4, -3.8, 0), 20, .7, left=(0, 150), right=(0, 10), **Z); prop("props/signpost", (2.9, .4, 0), 20, 1.0); return (.7, 7.4, 1.9), (.0, -2, 1.2), 40

LAWN = next(n for n in bpy.data.materials["lawn"].node_tree.nodes if n.type == "VALTORGB").color_ramp.elements; GREEN = [tuple(e.color) for e in LAWN]
def lava(x, y, a, b, z=.012):
    bpy.ops.mesh.primitive_circle_add(vertices=22, radius=1, fill_type="NGON", location=(x, y, z)); o = bpy.context.object; o.scale = (a, b, 1)
    for v in o.data.vertices: k = rnd.uniform(.86, 1.14); v.co.x *= k; v.co.y *= k
    q = bpy.data.materials.new("lava"); q.use_nodes = True; c = q.node_tree.nodes["Principled BSDF"]; c.inputs["Base Color"].default_value = (1, .2, .02, 1); c.inputs["Emission Color"].default_value = (1, .20, .015, 1); c.inputs["Emission Strength"].default_value = 1.1; o.data.materials.append(q)
def lamp(loc, e, c, r_=.6): l = bpy.data.lights.new("lamp", "POINT"); l.energy = e; l.color = c; l.shadow_soft_size = r_; o = bpy.data.objects.new("lamp", l); o.location = loc; sc.collection.objects.link(o)
def under():   # everything green goes, the ground burns
    for o in HOME: o.hide_render = not (o.type == "LIGHT" or o == co or (o.type == "MESH" and o.data.materials and o.data.materials[0] and o.data.materials[0].name == "lawn"))
    LAWN[0].color = (.045, .012, .016, 1); LAWN[1].color = (.13, .032, .030, 1); cr.color_ramp.elements[0].color = (.95, .20, .04, 1); cr.color_ramp.elements[1].color = (.10, .008, .03, 1); bg.inputs["Strength"].default_value = .55
    for o in SUNS: o.data.energy *= .38; o.data.color = (1, .50, .34)
def gate():   # where they went
    under(); prop("dread/dread_gate", (0, -8.5, 0), 0, .55); lamp((0, -6.0, 2.4), 900, (1, .22, .06), 1.5); lava(-4.6, -3.0, 1.7, 1.0); lava(4.8, -1.6, 1.5, .8); lava(3.2, 1.6, .7, .35)
    for x, y, k, s_ in ((-1.3, .2, "shambler", 1.0), (.2, -1.0, "runner", 1.0), (1.6, -.2, "shambler", 1.0), (-.6, -3.0, "shambler", 1.0), (1.0, -3.6, "bloater", .85), (-1.9, -3.6, "heavy", .75)): zed(k, (x, y, 0), 180 + x * 5, s_, left=(12, 0), right=(12, 0), **Z)
    zed("shambler", (-2.9, .9, 0), -18, .7, left=(0, 20), right=(0, 20), **Z); prop("props/spire_a", (-6.8, -5, 0), 20, .8); prop("props/spire_b", (6.9, -5.5, 0), 10, .8); prop("props/tree_dead_a", (4.6, -4.2, 0), 0, 1.1); return (.3, 8.6, 2.3), (0, -2, 1.75), 32
def hell():   # and one of them kept a picture
    under(); happy; boss("colossus", (3.2, -12.5, -.6), 14, .22, {"ArmL": (0, 20, 0), "ArmR": (0, -20, 0)}); lava(-3.6, -4.6, 3.2, 1.3); lava(4.6, -3.8, 2.0, .8); lava(-3.4, 1.7, .8, .35)
    for a in range(5): stick((math.cos(a * 1.26) * .42, .55 + math.sin(a * 1.26) * .42, .05), (0, .55, .42), .07, "#4a2c1c")
    for x, z, q in ((0, .42, .24), (-.12, .3, .17), (.13, .28, .17), (.02, .7, .14)): bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=q, depth=q * 2.6, location=(x, .55, z + q * .7)); o = bpy.context.object; m_ = bpy.data.materials.new("fire"); m_.use_nodes = True; c = m_.node_tree.nodes["Principled BSDF"]; c.inputs["Emission Color"].default_value = (1, .42, .05, 1); c.inputs["Emission Strength"].default_value = 1.3; o.data.materials.append(m_)
    lamp((0, .9, 1.0), 130, (1, .55, .2), .3); lamp((-3.6, -4.2, 1.2), 260, (1, .25, .05), 1.2)
    zed("runner", (1.75, .1, 0), 32, 1.0, left=(70, 10), right=(20, 0), **Z); stick((1.0, 1.0, .85), (.25, .72, .95), .03, "#7a4d28"); globe((.2, .7, .97), .1, "#fff6ea"); zed("bloater", (.35, -1.7, 0), 0, .8, left=(0, 30), right=(0, 30), **Z)
    zed("shambler", (-1.7, .1, 0), -20, 1.0, left=(62, 0), right=(62, 0), **Z)   # holds up the first picture of all
    M_ = Matrix.Translation((-1.62, 1.0, .60)) @ Matrix.Rotation(R(-20), 4, "Z") @ Matrix.Rotation(R(-10), 4, "X")
    f_ = block((0, 0, 0), (.98, .05, .76), "#e8b04a"); f_.matrix_world = M_ @ Matrix.Diagonal((.98, .05, .76, 1)); bpy.ops.mesh.primitive_plane_add(size=1); q = bpy.context.object; q.matrix_world = M_ @ Matrix.Translation((0, .03, 0)) @ Matrix.Rotation(R(180), 4, "Z") @ Matrix.Rotation(R(90), 4, "X") @ Matrix.Diagonal((.86, .645, 1, 1))
    t_ = bpy.data.materials.new("old"); t_.use_nodes = True; nt_ = t_.node_tree; i_ = nt_.nodes.new("ShaderNodeTexImage"); i_.image = bpy.data.images.load(f"{OUT}/friends.png"); nt_.links.new(i_.outputs["Color"], nt_.nodes["Principled BSDF"].inputs["Base Color"]); nt_.links.new(i_.outputs["Color"], nt_.nodes["Principled BSDF"].inputs["Emission Color"]); nt_.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = .35; q.data.materials.append(t_)
    prop("props/spire_a", (-6.5, -9, 0), 20, 1.0); prop("props/tree_dead_a", (-4.6, -2.8, 0), 0, 1.1); prop("props/tombstone", (3.7, -1.6, 0), -12, 1.1); return (0, 7.6, 1.9), (0, 0, 1.25), 42

sc.render.engine = "CYCLES"; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "None"
p = bpy.context.preferences.addons["cycles"].preferences; p.compute_device_type = "OPTIX"; p.get_devices()
for d in p.devices: d.use = d.type == "OPTIX"
sc.cycles.device = "GPU"; cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co; HOME.add(co); LIT = [(o, o.data.energy, tuple(o.data.color)) for o in SUNS]
HIDDEN = {o for o in HOME if o.hide_render}; prop_hall = [o for o in HOME if o.type == "EMPTY" and abs(o.location.x + 13.0) < .01]
for f in (friends, ball, building, dinner, ride, quarrel, goodbye, gate, hell):
    if WANT != "all" and f.__name__ not in WANT.split(","): continue
    for g_ in prop_hall:
        for o in g_.children_recursive: o.hide_render = f is building
    eye, at, lens = f(); co.location = eye; co.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler(); cam.lens = lens
    sc.render.resolution_x, sc.render.resolution_y = int(1024 * SCALE), int(768 * SCALE); sc.render.filepath = f"{OUT}/{f.__name__}.png"; bpy.ops.render.render(write_still=True); print("PHOTO", f.__name__)
    for o in [o for o in bpy.data.objects if o not in HOME]: bpy.data.objects.remove(o)
    for o, e, c in LIT: o.data.energy = e; o.data.color = c
    for e, c in zip(cr.color_ramp.elements, SKY): e.color = c
    bg.inputs["Strength"].default_value = .72
    for e, c in zip(LAWN, GREEN): e.color = c
    for o in HOME: o.hide_render = o in HIDDEN
