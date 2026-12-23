"""Renders the app icon from the shipped Shambler. Then: python tools/make_ico.py"""
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from omz import *
reset(); bpy.ops.import_scene.gltf(filepath=os.path.join(MESHES, "zombies", "shambler.glb"))
sc = bpy.context.scene; o = next(x for x in bpy.data.objects if x.type == "MESH")
# Keep the hunting face, drop the calm face and variant gear (part id lives in UV.x).
bm = bmesh.new(); bm.from_mesh(o.data); uv = bm.loops.layers.uv.active
bmesh.ops.delete(bm, geom=[f for f in bm.faces if int(f.loops[0][uv].uv.x * 16) in (6, 8, 9)], context="FACES")
for v in bm.verts:
    p = {int(l[uv].uv.x * 16) for l in v.link_loops}
    if p & {1, 2}:  # Raise the arms.
        s = -1 if 1 in p else 1; q = Vector((0.52 * s, 0, 0.93)); v.co = Matrix.Rotation(math.radians(-100), 3, "X") @ (v.co - q) + q
bm.to_mesh(o.data); bm.free()
for m in bpy.data.materials:
    if m.use_nodes and m.name.startswith("M_"):
        b = next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")
        if not b.inputs["Base Color"].is_linked:
            a = m.node_tree.nodes.new("ShaderNodeVertexColor"); m.node_tree.links.new(a.outputs["Color"], b.inputs["Base Color"])
piv = empty("p"); 
for x in list(bpy.data.objects):
    if x.parent is None and x != piv: x.parent = piv
piv.rotation_euler = (math.radians(-6), math.radians(5), math.radians(180 + 14))
cam = bpy.data.cameras.new("c"); cam.lens = 70; co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co)
co.location = (0, -5.0, 1.05); co.rotation_euler = (math.radians(90), 0, 0); cam.type = "ORTHO"; cam.ortho_scale = 1.62; sc.camera = co
for e, rot, c in ((3.4, (48, 8, 28), (1, .95, .85)), (1.6, (70, 0, -120), (.7, .5, 1))):
    l = bpy.data.lights.new("s", "SUN"); l.energy = e; l.color = c; q = bpy.data.objects.new("s", l); q.rotation_euler = [math.radians(a) for a in rot]; sc.collection.objects.link(q)
w = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[1].default_value = 0.9; w.node_tree.nodes["Background"].inputs[0].default_value = (.6, .6, .7, 1); sc.world = w
sc.render.engine = "BLENDER_EEVEE"; sc.view_settings.view_transform = "Standard"; sc.render.film_transparent = True
sc.render.resolution_x = sc.render.resolution_y = 1024; sc.render.filepath = os.path.join(ROOT, "shots", "icon_raw.png"); bpy.ops.render.render(write_still=True)
