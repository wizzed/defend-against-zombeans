class_name WeaponKit
## The trim a gun wears from Mk III and Mk V on. Parts come from tools/blender/weapon_kits.py and share the gun's
## origin, so this works for the gun in hand, a teammate's and the one on the Armory turntable.

## Bolts on what this level has earned. Returns the ring that spins around the barrel at Mk V, or null.
static func dress(gun: Node3D, id: String, mk: int) -> Node3D:
	var halo: Node3D = null
	for l: int in [3, 5]:
		var path := "weapons/%s_mk%d" % [id, l]
		if mk < l or not ModelLib.has_model(path): continue
		var n := ModelLib.make(path); gun.add_child(n)
		if l == 5: halo = n.find_child("Halo", true, false) as Node3D
	return halo
