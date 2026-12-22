class_name NodeFind
extends RefCounted
## Finds nodes inside imported scenes, whose inner layout the importer decides.


static func animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		var player: AnimationPlayer = node
		return player
	for child: Node in node.get_children():
		var found: AnimationPlayer = animation_player(child)
		if found != null:
			return found
	return null
