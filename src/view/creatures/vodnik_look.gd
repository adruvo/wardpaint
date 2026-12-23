class_name VodnikLook
extends Node
## The vodník's own look: a soul pot shot open loses its lid (its lid bone shrinks to
## nothing), and his coat drips all the time, except while salt keeps his water out.

const LID_BONE: String = "pot_lid_%d"
## Height of the coat hem the drops fall from, and its radius.
const HEM_HEIGHT: float = 0.35
const HEM_RADIUS: float = 0.55

var _view: CreatureView
var _skeleton: Skeleton3D
var _lids: Array[int] = []
var _drips: GPUParticles3D


func setup(view: CreatureView, model: Node3D) -> void:
	_view = view
	var found: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		push_error("Creature %s has no skeleton for its pots" % view.def.id)
	else:
		_skeleton = found[0]
		for index: int in view.def.pot_offsets.size():
			var bone: int = _skeleton.find_bone(LID_BONE % index)
			if bone < 0:
				push_error("Creature %s has no bone %s" % [view.def.id, LID_BONE % index])
			_lids.append(bone)
	_drips = CreatureBursts.drips(HEM_RADIUS)
	view.add_child(_drips)
	_drips.position = Vector3.UP * HEM_HEIGHT
	_drips.emitting = true


func _process(_delta: float) -> void:
	var state: CreatureState = _view.state
	_drips.emitting = state.doused_left <= 0.0 and _view.dying < 0.0
	if _skeleton == null:
		return
	for index: int in _lids.size():
		if _lids[index] >= 0 and not state.pots_closed[index]:
			_skeleton.set_bone_pose_scale(_lids[index], Vector3.ONE * 0.001)
