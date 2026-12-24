# The scene of buddies.py: who stands where. Left in the picture is +X, because the camera looks along -Y.
def stick(a, b, r=.028, color="#2b2430"):
    a, b = Vector(a), Vector(b); d = b - a; bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d.length, vertices=16, location=(a + b) / 2); o = bpy.context.object
    o.rotation_mode = "QUATERNION"; o.rotation_quaternion = d.to_track_quat("Z", "Y"); m = bpy.data.materials.new("stick"); m.use_nodes = True; m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = [(int(color[i:i + 2], 16) / 255) ** 2.2 for i in (1, 3, 5)] + [1]; m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .4
    o.data.materials.append(m); return o

def happy(who, size, lift=.0):
    """Swaps a boss's angry eyes for two that laugh: ^ ^"""
    e = part([o for o in bpy.data.objects if o.name.split(".")[0] == "Eyes" and _top(o) == who], "Eyes"); vs = [v.co.copy() for v in e.data.vertices]
    for sg in (-1, 1):
        q = [v for v in vs if v.x * sg > 0]; lo = Vector([min(v[k] for v in q) for k in range(3)]); hi = Vector([max(v[k] for v in q) for k in range(3)]); c = (lo + hi) / 2; w = max((hi.x - lo.x) * .5, .01) * size
        cu = bpy.data.curves.new("smile", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = w * .24; cu.bevel_resolution = 4; cu.use_fill_caps = True; sp = cu.splines.new("POLY"); sp.points.add(12)
        for k in range(13): t = k / 12 * 2 - 1; sp.points[k].co = (c.x + t * w, hi.y + w * .10 - abs(c.x + t * w) * .12, c.z + lift + w * (.55 - 1.0 * abs(t) ** 1.7), 1)
        o = bpy.data.objects.new("smile", cu); sc.collection.objects.link(o); o.parent = e.parent; o.location = e.location; o.rotation_euler = e.rotation_euler; cu.materials.append(YELLOW)
    bpy.data.objects.remove(e)
def _top(o):
    while o.parent: o = o.parent
    return o
YELLOW = bpy.data.materials.new("yellow"); YELLOW.use_nodes = True; YELLOW.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (1, .72, .05, 1); YELLOW.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1, .66, .04, 1); YELLOW.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.1

# ---- front: players and little ones, arm in arm
HAND = (-.60, .80, 1.10)
player((.0, .15, 0), 0, "excited", hands=((.62, .2, 1.05), HAND))
zed("shambler", (1.25, -.1, 0), 6, 1.0, left=(0, 105), right=(0, 95), calm=False)
player((2.45, -.05, 0), 8, "happy", scarf="#3aa0ff", hands=((-.60, .1, 1.12), (.55, .2, 1.5)))
zed("runner", (3.65, .1, 0), 14, 1.0, left=(0, 150), right=(0, 95))
zed("shambler", (-1.3, -.1, 0), -6, 1.0, left=(0, 95), right=(0, 150), calm=False)
player((-2.5, -.05, 0), -8, "winking", scarf="#5fd35a", hands=((-.55, .2, 1.5), (.60, .1, 1.12)))
zed("runner", (-3.7, .1, 0), -14, 1.0, left=(0, 95), right=(0, 150), calm=False)
player((4.85, -.3, 0), 18, "smug", scarf="#c77bff", hands=((-.6, .1, 1.1), (.45, .35, .8)))
zed("shambler", (-4.85, -.2, 0), -18, 1.0, left=(0, 95), right=(0, 130), calm=False)
group(load("characters/soldier_rifle"), (6.3, -1.0, 0), 22, 1.0); zed("shambler", (7.5, -1.6, 0), 24, 1.0, left=(0, 140), right=(0, 95), calm=False)
group(load("characters/soldier_breacher"), (-6.2, -1.0, 0), -22, 1.0); zed("runner", (-7.4, -1.5, 0), -24, 1.0, left=(0, 95), right=(0, 140), calm=False)
for g in [o for o in bpy.data.objects if o.name.startswith("Face_") and _top(o).location.y == -1.0]:
    if g.name.split(".")[0] != ("Face_happy" if _top(g).location.x > 0 else "Face_excited"): bpy.data.objects.remove(g)
# ---- second row
zed("bloater", (-2.3, -2.0, 0), -6, .92, left=(0, 80), right=(0, 120), calm=False)
zed("bloater", (4.9, -2.4, 0), 10, .9, left=(0, 130), right=(0, 80), calm=False)
zed("heavy", (2.2, -2.4, 0), 4, .84, left=(0, 70), right=(0, 70), calm=False)
zed("apex", (-5.0, -2.3, 0), -14, .86, left=(0, 70), right=(0, 120), calm=False)
# ---- the bosses, everybody else on top of them
happy(boss("hulk", (-4.0, -5.2, 0), -10, .66, {"ArmL": (0, 60, 0), "ArmR": (0, -104, 0)}), 1.25)
boss("broodmother", (4.6, -5.2, 0), 10, .66, {"ArmL": (0, 60, 0), "ArmR": (0, -60, 0)})
boss("dreadnought", (8.6, -8.0, 0), 18, .56, {"ArmL": (0, 120, 0), "ArmR": (0, -30, 0)})
happy(boss("colossus", (.3, -10.5, 0), 0, .29, {"ArmL": (0, 62, 0), "ArmR": (0, -62, 0)}), 1.2)
player((2.55, -9.9, 6.75), 10, "surprised", scarf="#ffc542", hands=((-.55, .2, 1.45), (.55, .2, 1.45)))
zed("shambler", (-2.05, -9.9, 6.75), -10, 1.0, left=(0, 150), right=(0, 150), calm=False)

CAST = [o for o in bpy.data.objects if o.name.startswith("grp")]; DUO = [g for g in CAST if g.location.y > -.2 and -1.5 < g.location.x < .1]; HIGH = [(g, g.location.z) for g in CAST if g.location.y < -9]

# ---- the place
bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0)); g = bpy.context.object; m = bpy.data.materials.new("lawn"); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]
n = nt.nodes.new("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 60; r = nt.nodes.new("ShaderNodeValToRGB"); r.color_ramp.elements[0].color = (.07, .25, .03, 1); r.color_ramp.elements[1].color = (.15, .40, .05, 1)
r.color_ramp.elements[0].position = .4; r.color_ramp.elements[1].position = .6; nt.links.new(n.outputs["Fac"], r.inputs["Fac"]); nt.links.new(r.outputs["Color"], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = 1; g.data.materials.append(m)
prop("buildings/town_hall_l3", (-13.0, -17, 0), -14, 1.15)
for x, y, k, s in ((-22, -16, "tree_round_a", 1.5), (-26, -13, "pine_a", 1.4), (-9, -24, "pine_b", 1.5), (15, -17, "tree_round_a", 1.5), (20, -15, "tree_round_b", 1.5), (22, -22, "pine_a", 1.8), (8, -24, "pine_c", 1.6), (-24, -20, "pine_c", 1.8), (27, -17, "tree_round_a", 1.6), (-29, -16, "tree_round_b", 1.7), (33, -20, "pine_b", 1.8), (-34, -22, "pine_a", 1.9)): prop("props/" + k, (x, y, 0), rnd.uniform(0, 360), s)
for x, y, z, s in ((-22, -70, 26, 1.0), (18, -80, 34, 1.2), (48, -70, 22, 1.0), (-55, -75, 30, 1.2), (2, -90, 44, 1.0)): prop("props/cloud_" + rnd.choice("ab"), (x, y, z), rnd.uniform(-30, 30), s)
for x, y, s in ((-95, -120, .5), (-62, -135, .6), (-30, -140, .5), (28, -140, .55), (62, -135, .6), (96, -118, .5)): prop("props/cliff_" + rnd.choice("abc"), (x, y, -4), 180 + rnd.uniform(-20, 20), s)
for x, y, r_, h in ((-46, -70, 34, 9), (-8, -92, 44, 8), (36, -76, 38, 10), (78, -90, 40, 12), (-88, -88, 40, 13)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, location=(x, y, -1)); o = bpy.context.object; o.scale = (r_, r_ * .6, h); bpy.ops.object.shade_smooth(); o.data.materials.append(m)
tuft = load("props/grass_tuft"); src = next(o for o in tuft if o.type == "MESH")
flowers = [next(o for o in load("props/" + k) if o.type == "MESH") for k in ("flower_a", "flower_b")]
for k in range(1500):
    x, y = rnd.uniform(-14, 14), rnd.uniform(-9, 4.2)
    if k % 14 == 0 and y < .6 and abs(x) < 6: continue
    f = rnd.choice(flowers) if k % 14 == 0 else src; o = bpy.data.objects.new("t", f.data); sc.collection.objects.link(o); o.location = (x, y, 0); z = rnd.uniform(.55, 1.0); o.scale = (z, z, z * .8); o.rotation_euler = (0, 0, rnd.uniform(0, 6.3))
for o in [src] + flowers: o.hide_render = True

# ---- light
def sun(e, rot, c, a): l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.color = c; l.angle = R(a); o = bpy.data.objects.new("s", l); o.rotation_euler = [R(q) for q in rot]; sc.collection.objects.link(o)
sun(4.6, (-46, 0, -38), (1, .90, .72), 2.5); sun(3.2, (58, 0, 32), (1, .80, .55), 6)
w = bpy.data.worlds.new("w"); w.use_nodes = True; sc.world = w; nt = w.node_tree; bg = nt.nodes["Background"]; tc = nt.nodes.new("ShaderNodeTexCoord"); sp = nt.nodes.new("ShaderNodeSeparateXYZ"); cr = nt.nodes.new("ShaderNodeValToRGB")
cr.color_ramp.elements[0].color = (.62, .86, 1, 1); cr.color_ramp.elements[1].color = (.07, .33, .86, 1); cr.color_ramp.elements[1].position = .55
nt.links.new(tc.outputs["Generated"], sp.inputs[0]); nt.links.new(sp.outputs["Z"], cr.inputs["Fac"]); nt.links.new(cr.outputs["Color"], bg.inputs["Color"]); bg.inputs["Strength"].default_value = .72

# ---- the camera on its stick
SHOTS = {  # width, height, eye, look at, lens, who stays (None: all), how far the Colossus crouches
    "main": (1232, 706, (.7, 13.2, 3.4), (0, 0, 1.75), 29, None, 2.9),
    "head": (920, 430, (.7, 13.2, 3.2), (0, 0, 2.05), 27, None, 3.6),
    "vert": (748, 896, (.4, 12.6, 3.4), (-.05, 0, 2.55), 33, None, 0),
    "lib": (600, 900, (.4, 12.6, 3.6), (-.05, 0, 2.55), 38, None, 0),
    "hero": (1920, 620, (.6, 14.5, 2.4), (0, 0, 2.75), 27, None, 2.9),
    "key": (1920, 1080, (.7, 11.0, 2.0), (0, 0, 3.0), 30, None, 0),
    "small": (924, 348, (.5, 6.6, 1.5), (1.55, 0, .98), 30, "duo", 0),
}
sc.render.engine = "CYCLES"; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True; sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "None"
p = bpy.context.preferences.addons["cycles"].preferences; p.compute_device_type = "OPTIX"; p.get_devices()
for d in p.devices: d.use = d.type == "OPTIX"
sc.cycles.device = "GPU"
cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
rod = None
for name, (W, H, eye, at, lens, who, low) in SHOTS.items():
    if WANT != "all" and name not in WANT.split(","): continue
    co.location = eye; co.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler(); cam.lens = lens; cam.sensor_fit = "HORIZONTAL"
    if rod: bpy.data.objects.remove(rod); rod = None
    for g, z in HIGH: g.location.z = z - low
    for g in CAST:
        for o in [g] + list(g.children_recursive): o.hide_render = who == "duo" and g not in DUO
    if who is None: rod = stick((HAND[0], HAND[1] + .15, HAND[2]), Vector(eye) + Vector((-1.35, -2.2, -1.25)))
    sc.render.resolution_x, sc.render.resolution_y = int(W * SCALE), int(H * SCALE); sc.render.filepath = f"{OUT}/{name}.png"; bpy.ops.render.render(write_still=True); print("SHOT", name)
