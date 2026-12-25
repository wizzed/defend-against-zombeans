# The scene of scare_scene.py: the night behind, the glass, the light and the cameras.
FOG = (.026, .012, .075)
def night(name, glow=0.0, rough=.7):
    """The game's colors, sinking into violet mist with distance."""
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree; b = n.nodes["Principled BSDF"]; c = n.nodes.new("ShaderNodeVertexColor"); c.layer_name = "Color"; L = n.links.new; hs = n.nodes.new("ShaderNodeHueSaturation"); hs.inputs["Value"].default_value = .22; L(c.outputs["Color"], hs.inputs["Color"]); L(hs.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = rough
    if glow: L(c.outputs["Color"], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = glow
    cd = n.nodes.new("ShaderNodeCameraData"); mr = n.nodes.new("ShaderNodeMapRange"); mr.inputs["From Min"].default_value = 3; mr.inputs["From Max"].default_value = 22; mr.inputs["To Max"].default_value = .25 if glow else .93; L(cd.outputs["View Distance"], mr.inputs["Value"])
    e = n.nodes.new("ShaderNodeEmission"); e.inputs["Color"].default_value = FOG + (1,); mx = n.nodes.new("ShaderNodeMixShader"); L(mr.outputs[0], mx.inputs[0]); L(b.outputs[0], mx.inputs[1]); L(e.outputs[0], mx.inputs[2]); L(mx.outputs[0], n.nodes["Material Output"].inputs[0]); return m
NIGHT = {"M_vcol": night("nv"), "M_glow": night("ng", 2.4), "M_metal": night("nm"), "M_glass": night("ngl")}
def load(path):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f"{ROOT}/assets/meshes/{path}.glb"); new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        if o.type == "MESH":
            for s in o.material_slots: s.material = NIGHT.get((s.material.name if s.material else "M_vcol").split(".")[0], NIGHT["M_vcol"])
    return new
KEEP = {}
def zed(kind, loc, yaw=0, s=1.0, arms=0):
    """One of the horde, with its hunting face. arms: how far they reach forward."""
    if kind not in KEEP:
        import bmesh
        o = next(x for x in load("zombies/" + kind) if x.type == "MESH"); bm = bmesh.new(); bm.from_mesh(o.data); uv = bm.loops.layers.uv.active; pid = lambda f: int(f.loops[0][uv].uv.x * 16)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if pid(f) in (6, 8, 9)], context="FACES"); o.data.materials.append(NIGHT["M_glow"]); lit = len(o.data.materials) - 1
        for f in bm.faces:
            if pid(f) == 5 and 1 - f.loops[0][uv].uv.y > .3: f.material_index = lit  # the eyes shine
        bm.to_mesh(o.data); bm.free(); KEEP[kind] = o.data; bpy.data.objects.remove(o)
    o = bpy.data.objects.new("horde", KEEP[kind]); sc.collection.objects.link(o); o.location = loc; o.rotation_euler = (0, 0, R(yaw)); o.scale = (s, s, s); return o

def crowd(rows):
    """Rows of the horde: (distance, how many, half width, kinds)."""
    for y, n, w, kinds in rows:
        for k in range(n): zed(kinds[k % len(kinds)], (w * (2 * (k + .5) / n - 1) + rnd.uniform(-.25, .25), -y + rnd.uniform(-.5, .5), GROUND + max(0, y - 4) * .17), rnd.uniform(-14, 14), rnd.uniform(.95, 1.15))

# ---- the glass: thin cracks, breath, all just in front of y = 0
def crack(c, size, n=9, seed=3, w=.0055):
    r = random.Random(seed); vs = []; fs = []; arms = []; chips = []
    def line(pts, w0, w1):
        for i, (a, b) in enumerate(zip(pts, pts[1:])):
            f = i / (len(pts) - 1); g = (i + 1) / (len(pts) - 1); d = Vector((b[0] - a[0], b[1] - a[1])); q = Vector((-d.y, d.x)).normalized(); u, v = w0 + (w1 - w0) * f, w0 + (w1 - w0) * g; k = len(vs)
            vs.extend([(a[0] + q.x * u, .006, a[1] + q.y * u), (a[0] - q.x * u, .006, a[1] - q.y * u), (b[0] - q.x * v, .006, b[1] - q.y * v), (b[0] + q.x * v, .006, b[1] + q.y * v)]); fs.append((k, k + 1, k + 2, k + 3))
    for i in range(n):
        a = 2 * math.pi * (i + r.uniform(-.3, .3)) / n; L = size * r.uniform(.55, 1.15); p = [c]; b = a
        for k in range(6): b = a + r.uniform(-.28, .28); p.append((p[-1][0] + math.cos(b) * L / 6, p[-1][1] + math.sin(b) * L / 6))
        arms.append(p); line(p, w, w * .12)
        if r.random() < .6: q = p[3]; e = b + r.choice((-.7, .7)); line([q, (q[0] + math.cos(e) * L * .16, q[1] + math.sin(e) * L * .16), (q[0] + math.cos(e * 1.03) * L * .3, q[1] + math.sin(e * 1.03) * L * .3)], w * .5, w * .1)
    for k in (1, 2, 3):
        for i in range(n):
            if k == 1 and r.random() < .75: chips.append((c, arms[i][1], arms[(i + 1) % n][1]))
            if r.random() < (.85, .35, .0)[k - 1]: line([arms[i][k], arms[(i + 1) % n][k]], w * .42, w * .3)
    m = bpy.data.materials.new("crack"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (.9, .97, 1, 1); b.inputs["Emission Color"].default_value = (.80, .93, 1, 1); b.inputs["Emission Strength"].default_value = 1.7; o = obj("crack", vs, fs, m); o.visible_shadow = False
    m = bpy.data.materials.new("chip"); m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Emission Color"].default_value = (.7, .9, 1, 1); b.inputs["Emission Strength"].default_value = .8; b.inputs["Alpha"].default_value = .34  # splinters in the middle
    o = obj("crack_chips", [(p[0], .005, p[1]) for t in chips for p in t], [(3 * k, 3 * k + 1, 3 * k + 2) for k in range(len(chips))], m); o.visible_shadow = False
def breath(c, r, strength=.5, seed=0.0, tint=(.74, .84, 1.0), y=.003):
    """A soft patch of fog on the glass, r: (sideways, up). y a bit behind the glass: what is pressed on shows clear through it."""
    o = obj("breath", [(c[0] - r[0], y, c[1] - r[1]), (c[0] + r[0], y, c[1] - r[1]), (c[0] + r[0], y, c[1] + r[1]), (c[0] - r[0], y, c[1] + r[1])], [(0, 1, 2, 3)])
    m = bpy.data.materials.new("breath"); m.use_nodes = True; n = m.node_tree; L = n.links.new; g = n.nodes.new("ShaderNodeNewGeometry"); mp = n.nodes.new("ShaderNodeVectorMath"); mp.operation = "SUBTRACT"; mp.inputs[1].default_value = (c[0], y, c[1]); dv = n.nodes.new("ShaderNodeVectorMath"); dv.operation = "DIVIDE"; dv.inputs[1].default_value = (r[0], 1, r[1])
    L(g.outputs["Position"], mp.inputs[0]); L(mp.outputs[0], dv.inputs[0]); ln = n.nodes.new("ShaderNodeVectorMath"); ln.operation = "LENGTH"; L(dv.outputs[0], ln.inputs[0]); t = n.nodes.new("ShaderNodeTexNoise"); t.inputs["Scale"].default_value = 9; t.inputs["Detail"].default_value = 5; of = n.nodes.new("ShaderNodeVectorMath"); of.inputs[1].default_value = (seed, seed, 0); L(g.outputs["Position"], of.inputs[0]); L(of.outputs[0], t.inputs["Vector"])
    ad = n.nodes.new("ShaderNodeMath"); ad.operation = "MULTIPLY_ADD"; ad.inputs[1].default_value = .38; L(t.outputs["Fac"], ad.inputs[0]); L(ln.outputs["Value"], ad.inputs[2]); mr = n.nodes.new("ShaderNodeMapRange"); mr.interpolation_type = "SMOOTHERSTEP"; mr.inputs["From Min"].default_value = 1.10; mr.inputs["From Max"].default_value = .35; mr.inputs["To Max"].default_value = strength; L(ad.outputs[0], mr.inputs["Value"])
    e = n.nodes.new("ShaderNodeEmission"); e.inputs["Color"].default_value = tint + (1,); e.inputs["Strength"].default_value = .8; tr = n.nodes.new("ShaderNodeBsdfTransparent"); mx = n.nodes.new("ShaderNodeMixShader"); L(mr.outputs[0], mx.inputs[0]); L(tr.outputs[0], mx.inputs[1]); L(e.outputs[0], mx.inputs[2]); L(mx.outputs[0], n.nodes["Material Output"].inputs[0]); o.data.materials.append(m); o.visible_shadow = False; return o

# ---- light: a torch from below in front, violet night, two hard rims
def area(loc, at, size, power, color):
    l = bpy.data.lights.new("a", "AREA"); l.energy = power; l.size = size; l.color = color; o = bpy.data.objects.new("a", l); sc.collection.objects.link(o); o.location = loc; o.rotation_euler = (Vector(at) - Vector(loc)).to_track_quat("-Z", "Y").to_euler(); o.visible_camera = False; return o
def light():
    area((.42, .80, -1.02), (0, -.1, .15), .20, 27, (1, .93, .74)); area((-1.2, 2.4, 1.0), (0, 0, 0), .5, 12, (.55, .68, 1))
    area((1.7, -1.1, 1.3), (0, -.2, .1), .7, 270, (.16, .60, 1)); area((-1.7, -1.1, 1.2), (0, -.2, .1), .7, 260, (.95, .14, .75))
    w = bpy.data.worlds.new("w"); w.use_nodes = True; sc.world = w; nt = w.node_tree; bg = nt.nodes["Background"]; tc = nt.nodes.new("ShaderNodeTexCoord"); sp = nt.nodes.new("ShaderNodeSeparateXYZ"); cr = nt.nodes.new("ShaderNodeValToRGB"); L = nt.links.new
    e = cr.color_ramp.elements; e[0].position = .0; e[0].color = (.10, .03, .22, 1); e[1].position = .75; e[1].color = (.006, .006, .035, 1); q = e.new(.28); q.color = (.028, .012, .085, 1)
    L(tc.outputs["Generated"], sp.inputs[0]); L(sp.outputs["Z"], cr.inputs["Fac"]); L(cr.outputs["Color"], bg.inputs["Color"]); bg.inputs["Strength"].default_value = 1.0
    bpy.ops.mesh.primitive_plane_add(size=300, location=(0, 0, GROUND)); g = bpy.context.object; g.data.materials.append(night("lawn")); c = g.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for d in c.data: d.color = (.03, .06, .05, 1)
GROUND = -1.35
"""Poses. M puts the point (0, y, z) of his own space at a place in the world, then leans, turns and rolls him."""
def stand(at, own, lean, turn, roll): return Matrix.Translation(at) @ Matrix.Rotation(R(roll), 4, "Y") @ Matrix.Rotation(R(turn), 4, "Z") @ Matrix.Rotation(R(-lean), 4, "X") @ Matrix.Translation(-Vector(own))
def pose_tall(): pose_glass(((.455, 0, .53), (-.43, 0, .60)), -.34)
def pose_glass(hands=((.62, 0, .13), (-.63, 0, .24)), elbow=-.03):
    zombean(stand((0, .095, 0), (0, .47, 1.17), 15, 5, 8), hands, ((.185, 1.33, .172, (-.12, 1, -.03), .42), (-.185, 1.355, .128, (.07, 1, -.10), .40)), (.0, 1.05, .245, .20, .30),
        tongue=([(.02, .90, -.24), (.045, .89, -.04), (.08, .845, .075), (.115, .77, .06)], (.075, .085, .095, .088)), teeth=((.075, 1.085, .045, .052, 4), (-.06, 1.085, .038, .042, -5), (-.12, .893, .032, .036, 6)), elbow=elbow)
    for k, h in enumerate(hands): breath((h[0], h[2]), (.34, .34), .75, k * 3.1, y=-.016)
    breath((-.44, -.20), (.30, .24), .30, 5, y=-.10); breath((-.27, -.25), (.22, .15), .20, 7)

E0, L0 = (0, 1.25, -.02), (0, 0, -.02)
SHOTS = {  # width, height, pose, eye, look at, lens, how far the picture is moved right and up (share of its width), the crack: middle, size, arms, which, thickness
    "head": (1840, 860, pose_glass, E0, L0, 23.5, .20, -.01, ((.80, .27), .30, 8, 12, .0045)),
    "small": (1848, 696, pose_glass, E0, L0, 20.5, .235, -.005, ((.80, .25), .26, 8, 12, .005)),
    "main": (1848, 1059, pose_glass, E0, L0, 25.5, .155, .035, ((.80, .29), .32, 8, 12, .005)),
    "vert": (1496, 1792, pose_tall, E0, L0, 36.5, .005, .045, ((-.50, .285), .20, 8, 12, .004)),
    "lib": (1200, 1800, pose_tall, E0, L0, 37, .005, .155, ((-.50, .285), .20, 8, 12, .004)),
}
light(); crowd(((4.6, 6, 4.6, ("shambler", "bloater", "shambler", "heavy", "shambler", "bloater")), (6.8, 8, 7.4, ("shambler", "apex", "shambler", "bloater", "heavy", "shambler", "runner")), (9, 13, 9, ("runner", "shambler", "bloater", "apex", "shambler", "heavy")), (12, 17, 12, ("shambler", "apex", "bloater", "shambler", "heavy")), (16, 24, 16, ("shambler", "bloater", "apex", "shambler"))))
sc.render.engine = "CYCLES"; sc.cycles.samples = SAMPLES; sc.cycles.use_denoising = True; sc.cycles.denoiser = "OPTIX"; sc.view_settings.view_transform = "Standard"; sc.view_settings.look = "None"; sc.cycles.sample_clamp_indirect = 6
p = bpy.context.preferences.addons["cycles"].preferences; p.compute_device_type = "OPTIX"; p.get_devices(); print("DEVICES", [(d.name, d.type) for d in p.devices])
for d in p.devices: d.use = d.type == "OPTIX"
sc.cycles.device = "GPU"; sc.render.threads_mode = "FIXED"; sc.render.threads = 6
cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co; cam.dof.use_dof = True; cam.dof.aperture_fstop = 1.5
last = None
for name, (W, H, pose, eye, at, lens, sx, sy, cr) in SHOTS.items():
    if name not in WANT.split(",") and WANT != "all": continue
    if pose is not last:
        for o in [o for o in bpy.data.objects if o in HERO or o.name.startswith(("crack", "breath"))]: bpy.data.objects.remove(o)
        HERO.clear(); pose(); last = pose
    for o in [o for o in bpy.data.objects if o.name.startswith("crack")]: bpy.data.objects.remove(o)
    if cr: crack(*cr)
    co.location = eye; co.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler(); cam.lens = lens; cam.shift_x = -sx; cam.shift_y = -sy; cam.sensor_fit = "HORIZONTAL"; cam.dof.focus_distance = eye[1] + .1
    sc.render.resolution_x, sc.render.resolution_y = int(W * SCALE), int(H * SCALE); sc.render.filepath = f"{OUT}/{name}.png"; bpy.ops.render.render(write_still=True); print("SHOT", name)
