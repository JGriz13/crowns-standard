class_name HeroProps
extends RefCounted
## Finishing touches for things held in the hand. The things themselves come from tools/blender.

## Finish a staff from Blender: make its crystal glow and cast a little light.
static func lit_staff(n: Node3D, crystal: Node3D, color: Color, height: float) -> Node3D:
	n.set_meta("upright", true)
	(crystal.get_child(0) as MeshInstance3D).material_override = HeroKit.glow(color, 1.6)
	n.add_child(crystal)
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 0.3
	l.omni_range = 1.2
	l.position = Vector3(0, height, 0)
	n.add_child(l)
	return n
