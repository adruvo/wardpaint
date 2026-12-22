class_name InputGlyphs
extends RefCounted
## Text glyphs for input hints, chosen by the device the player used last.
## Replace the text with icon textures per game if wanted; the lookup stays the same.

enum Device { KEYBOARD, GAMEPAD, TOUCH }

const MOUSE_NAMES: Dictionary[MouseButton, String] = {
	MOUSE_BUTTON_LEFT: "LMB",
	MOUSE_BUTTON_RIGHT: "RMB",
	MOUSE_BUTTON_MIDDLE: "MMB",
	MOUSE_BUTTON_WHEEL_UP: "Wheel Up",
	MOUSE_BUTTON_WHEEL_DOWN: "Wheel Down",
	MOUSE_BUTTON_XBUTTON1: "Mouse 4",
	MOUSE_BUTTON_XBUTTON2: "Mouse 5",
}
const STICK_DEADZONE: float = 0.5
const PHONE_KEYS: Array[Key] = [KEY_BACK, KEY_MENU, KEY_VOLUMEDOWN, KEY_VOLUMEUP, KEY_VOLUMEMUTE]
const PAD_BUTTONS: Dictionary[int, String] = {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "LS",
	JOY_BUTTON_RIGHT_STICK: "RS",
	JOY_BUTTON_DPAD_UP: "D-Up",
	JOY_BUTTON_DPAD_DOWN: "D-Down",
	JOY_BUTTON_DPAD_LEFT: "D-Left",
	JOY_BUTTON_DPAD_RIGHT: "D-Right",
}


## Device an event belongs to, or -1 when the event should not switch hints (mouse motion,
## stick noise, the mouse click Godot makes from a touch).
static func device_for_event(event: InputEvent) -> int:
	if event is InputEventKey:
		# Phones send their own buttons as keys; that does not mean a keyboard is there.
		var key: InputEventKey = event
		return -1 if key.keycode in PHONE_KEYS else Device.KEYBOARD
	if event is InputEventJoypadButton:
		return Device.GAMEPAD
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		return Device.GAMEPAD if absf(motion.axis_value) >= STICK_DEADZONE else -1
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		return Device.TOUCH
	if event is InputEventMouseButton:
		return -1 if event.device == InputEvent.DEVICE_ID_EMULATION else Device.KEYBOARD
	return -1


## Short label for one event, for example "Space", "A" or "LS Left".
static func event_text(event: InputEvent) -> String:
	if event is InputEventKey:
		var key: InputEventKey = event
		var code: Key = key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
		return OS.get_keycode_string(code)
	if event is InputEventJoypadButton:
		var button: InputEventJoypadButton = event
		var fallback: String = "Btn %d" % button.button_index
		return PAD_BUTTONS.get(button.button_index, fallback)
	if event is InputEventJoypadMotion:
		var motion: InputEventJoypadMotion = event
		var stick: String = "LS" if motion.axis <= JOY_AXIS_LEFT_Y else "RS"
		if motion.axis == JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		if motion.axis == JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
		var horizontal: bool = motion.axis == JOY_AXIS_LEFT_X or motion.axis == JOY_AXIS_RIGHT_X
		if horizontal:
			return stick + (" Left" if motion.axis_value < 0.0 else " Right")
		return stick + (" Up" if motion.axis_value < 0.0 else " Down")
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event
		return MOUSE_NAMES.get(mouse.button_index, "Mouse %d" % mouse.button_index)
	return ""


## Glyph of the first binding of an action that matches the device. Empty for touch or
## when nothing is bound.
static func action_text(action: StringName, device: int) -> String:
	if device == Device.TOUCH or not InputMap.has_action(action):
		return ""
	for event: InputEvent in InputMap.action_get_events(action):
		var is_pad: bool = event is InputEventJoypadButton or event is InputEventJoypadMotion
		if device == Device.GAMEPAD and is_pad:
			return event_text(event)
		var is_desk: bool = event is InputEventKey or event is InputEventMouseButton
		if device == Device.KEYBOARD and is_desk:
			return event_text(event)
	return ""
