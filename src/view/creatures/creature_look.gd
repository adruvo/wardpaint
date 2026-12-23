class_name CreatureLook
extends RefCounted
## The looks only some creatures have, added to their CreatureView: the mora's veil that
## light lifts (MoraVeil), the vodník's soul pots and dripping coat (VodnikLook).


static func attach(view: CreatureView, model: Node3D) -> void:
	if view.def.light_revealed:
		var veil: MoraVeil = MoraVeil.new()
		view.add_child(veil)
		veil.setup(view, model)
	if not view.def.pot_offsets.is_empty():
		var look: VodnikLook = VodnikLook.new()
		view.add_child(look)
		look.setup(view, model)
