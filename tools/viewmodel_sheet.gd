class_name ViewModelSheet
extends RefCounted
## Every weapon in hand, idle and firing, in the proving yard with a bubák standing 9 m
## ahead, so the framing of the view models can be judged on one contact sheet: the centre
## third of the screen must stay clear, the target and the crosshair always visible
## (docs/art-bible.md "View models"). Run by `tools\autoplay.cmd WxH viewmodels`.

const STAND: Vector3 = Vector3(5.0, 0.0, 14.0)
const TARGET_AHEAD: float = 9.0
const FIRE_FRAMES: Array[int] = [1, 2, 4, 8, 16]
const ORDER: Array[StringName] = [
	&"axe", &"revolver", &"shotgun", &"nail_crank", &"sling", &"rifle"
]

var _runner: LevelRunner
var _host: Node


func show_all(runner: LevelRunner, host: Node) -> void:
	_runner = runner
	_host = host
	var player: PlayerState = runner.session.player
	for weapon: StringName in ORDER:
		player.give_weapon(weapon)
	for ammo: StringName in player.ammo_max:
		player.add_ammo(ammo, player.ammo_max[ammo])
	for weapon: StringName in ORDER:
		await _weapon(weapon)
	await _wheel()


## The pad's weapon wheel: Y held, the right stick down to slot 4, Y let go takes it.
func _wheel() -> void:
	_pad_y(true)
	await _frames(30)
	var stick: InputEventJoypadMotion = InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_Y
	stick.axis_value = 1.0
	Input.parse_input_event(stick)
	await _frames(12)
	await _shot("vm_wheel_open")
	if not is_equal_approx(Engine.time_scale, WeaponWheelView.SLOW_TIME):
		_host.call("fail", "the weapon wheel does not slow time on Shepherd")
	_pad_y(false)
	stick.axis_value = 0.0
	Input.parse_input_event(stick)
	await _frames(40)
	await _shot("vm_wheel_taken")
	if _runner.session.weapons.current != &"nail_crank":
		_host.call("fail", "the weapon wheel did not take the nail crank")
	if not is_equal_approx(Engine.time_scale, 1.0):
		_host.call("fail", "time stays slow after the weapon wheel closed")


func _pad_y(pressed: bool) -> void:
	var button: InputEventJoypadButton = InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_Y
	button.pressed = pressed
	Input.parse_input_event(button)


func _weapon(weapon: StringName) -> void:
	_runner.loop.clear_creatures()
	var ground: float = _runner.world.terrain.height_at(STAND.x, STAND.z)
	_runner.player.teleport(Vector3(STAND.x, ground + 0.1, STAND.z))
	_runner.sampler.set_look(0.0, -0.02)
	var target: Vector3 = STAND + Vector3(0.0, 0.0, -TARGET_AHEAD)
	target.y = _runner.world.terrain.height_at(target.x, target.z)
	_runner.loop.spawn(&"bubak", target, Vector3.BACK)
	var session: Session = _runner.session
	session.weapons.select(weapon, session.player)
	await _frames(70)
	await _shot("vm_%s_idle" % weapon)
	Input.action_press(&"fire")
	var frame: int = 0
	for wanted: int in FIRE_FRAMES:
		await _frames(wanted - frame)
		frame = wanted
		await _shot("vm_%s_fire_f%02d" % [weapon, wanted])
	Input.action_release(&"fire")
	await _frames(50)


func _frames(count: int) -> void:
	for frame: int in count:
		await _host.get_tree().physics_frame


func _shot(label: String) -> void:
	await _host.call("shot", label)
