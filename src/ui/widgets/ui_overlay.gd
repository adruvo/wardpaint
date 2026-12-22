class_name UiOverlay
extends RefCounted
## Opens a modal overlay above a screen: the content below cannot take focus or clicks
## until the overlay closes, then focus returns to where it was.

const META_FOCUS: StringName = &"overlay_restore_focus"
const META_BLOCKED: StringName = &"overlay_blocked"


## blocked is the content to lock, overlay is added to parent (a sibling of blocked).
static func open(blocked: Control, overlay: Control, parent: Node) -> void:
	var viewport: Viewport = blocked.get_viewport()
	var focused: Control = viewport.gui_get_focus_owner() if viewport != null else null
	overlay.set_meta(META_FOCUS, focused)
	overlay.set_meta(META_BLOCKED, blocked)
	blocked.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	parent.add_child(overlay)


static func close(overlay: Control) -> void:
	var blocked: Control = overlay.get_meta(META_BLOCKED, null)
	if is_instance_valid(blocked):
		blocked.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	var focused: Control = overlay.get_meta(META_FOCUS, null)
	overlay.queue_free()
	if is_instance_valid(focused) and focused.is_inside_tree():
		Audio.quiet_ui()
		focused.grab_focus(InputHints.device == InputGlyphs.Device.TOUCH)


## Moves focus without the hover sound, for focus a screen sets by itself.
static func focus(control: Control) -> void:
	Audio.quiet_ui()
	control.grab_focus(InputHints.device == InputGlyphs.Device.TOUCH)
