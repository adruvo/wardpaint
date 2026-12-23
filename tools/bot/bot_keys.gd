class_name BotKeys
extends RefCounted
## The bot's hands on the keyboard: move actions pressed with strength toward a world
## direction, and presses sent as input events so the sampler latches them like real keys.

const MOVES: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right"]


## Presses the move actions so a player looking along the yaw walks the world direction.
static func drive(yaw: float, direction: Vector3) -> void:
	var forward: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right: Vector3 = Vector3(cos(yaw), 0.0, -sin(yaw))
	var local: Vector2 = Vector2(direction.dot(right), direction.dot(forward))
	_axis(&"move_right", &"move_left", local.x)
	_axis(&"move_up", &"move_down", local.y)


## A press and a release as input events.
static func tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)


static func release_fire() -> void:
	Input.action_release(&"fire")


static func release_all() -> void:
	for action: StringName in MOVES:
		Input.action_release(action)
	release_fire()


static func _axis(positive: StringName, negative: StringName, value: float) -> void:
	if value > 0.05:
		Input.action_press(positive, clampf(value, 0.0, 1.0))
		Input.action_release(negative)
	elif value < -0.05:
		Input.action_press(negative, clampf(-value, 0.0, 1.0))
		Input.action_release(positive)
	else:
		Input.action_release(positive)
		Input.action_release(negative)
