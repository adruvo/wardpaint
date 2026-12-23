class_name ArenaCreatures
extends RefCounted
## Portraits of the later creatures in the proving yard for the autoplay: each one posed
## where the level lights it, seen from 1.5 m and from 30 m (art-bible.md: readable at both
## in the dark), and the mora once in the barn lamp's light and once out of it, where only
## her veil shows. The rules are paused, so the pose holds while the clips play.

const NEAR: float = 1.5
const FAR: float = 30.0

var _runner: LevelRunner
var _host: Node


func show_all(runner: LevelRunner, host: Node) -> void:
	_runner = runner
	_host = host
	runner.loop.clear_creatures()
	await _frames(5)
	runner.loop.running = false
	var vodnik: CreatureBody = _pose(&"vodnik", Vector3(-2.0, 0.0, 11.0), Vector3.FORWARD)
	await _portrait(vodnik, Vector3.FORWARD, "vodnik")
	_runner.loop.clear_creatures()
	var mora: CreatureBody = _pose(&"mora", Vector3(15.0, 0.0, -1.8), Vector3.BACK)
	await _portrait(mora, Vector3(-0.6, 0.0, 1.0).normalized(), "mora_lamp")
	_runner.loop.clear_creatures()
	var dark: CreatureBody = _pose(&"mora", Vector3(-8.0, 0.0, -2.0), Vector3.BACK)
	await _portrait(dark, Vector3.BACK, "mora_dark")
	_runner.loop.clear_creatures()
	runner.loop.running = true


## A creature standing still at a point, facing a way, out of any keyhole, its idle clip on.
func _pose(kind: StringName, at: Vector3, facing: Vector3) -> CreatureBody:
	var ground: Vector3 = Vector3(at.x, _runner.world.terrain.height_at(at.x, at.z), at.z)
	var state: CreatureState = _runner.loop.spawn(kind, ground, facing)
	state.inside = false
	var body: CreatureBody = _runner.loop.body_of(state.id)
	body.view.visible = true
	body.view.animate(&"idle", 0.0)
	return body


## Shots from NEAR and FAR along a direction from the creature, the eye on its core.
func _portrait(body: CreatureBody, toward: Vector3, label: String) -> void:
	for distance: float in [NEAR, FAR]:
		var core: Vector3 = body.state.core()
		var at: Vector3 = body.global_position + toward * (distance + body.state.def.radius)
		var ground: float = _runner.world.terrain.height_at(at.x, at.z)
		_runner.player.teleport(Vector3(at.x, ground + 0.1, at.z))
		await _frames(2)
		var look: Vector3 = (core - _runner.player.eye()).normalized()
		_runner.sampler.set_look(atan2(-look.x, -look.z), asin(look.y))
		await _frames(45)
		await _host.call("shot", "creature_%s_%dm" % [label, roundi(distance)])


func _frames(count: int) -> void:
	for frame: int in count:
		await _host.get_tree().process_frame
