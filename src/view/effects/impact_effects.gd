class_name ImpactEffects
extends Node3D
## Pools of one-shot particle bursts, played where something was hit. A pool reuses its
## oldest system, so a long fight never allocates.

const POOL_SIZE: int = 8
const BIG_POOL_SIZE: int = 4
const BIG: Array[ParticleKit.Kind] = [
	ParticleKit.Kind.STRAW_DEATH,
	ParticleKit.Kind.STRAW_SMOKE,
	ParticleKit.Kind.FUR_DEATH,
	ParticleKit.Kind.MUZZLE_SMOKE,
	ParticleKit.Kind.SALT_BURST,
	ParticleKit.Kind.SALT_CLOUD,
	ParticleKit.Kind.MOTE_DEATH,
	ParticleKit.Kind.ASH_DEATH,
	ParticleKit.Kind.CLOTH_SCRAPS,
	ParticleKit.Kind.HAIR_DEATH,
	ParticleKit.Kind.WATER_DEATH,
]

var _pools: Dictionary[ParticleKit.Kind, Array] = {}
var _next: Dictionary[ParticleKit.Kind, int] = {}


func _ready() -> void:
	for kind: ParticleKit.Kind in ParticleKit.BURSTS:
		var pool: Array = []
		for index: int in BIG_POOL_SIZE if BIG.has(kind) else POOL_SIZE:
			var particles: GPUParticles3D = ParticleKit.make(kind)
			add_child(particles)
			pool.append(particles)
		_pools[kind] = pool
		_next[kind] = 0


## Plays a burst at the point, spraying along the normal.
func play(kind: ParticleKit.Kind, point: Vector3, normal: Vector3) -> void:
	if not _pools.has(kind):
		push_error("No pool for effect %d" % kind)
		return
	var pool: Array = _pools[kind]
	var index: int = _next[kind]
	_next[kind] = (index + 1) % pool.size()
	var particles: GPUParticles3D = pool[index]
	var up: Vector3 = Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	particles.global_transform = Transform3D(Basis.looking_at(-normal, up), point)
	particles.restart()


## Where a death burst sprays: towards the player and up, so at point blank the straw flies
## round the view instead of out of the top of the frame, and at range it opens towards the
## eye instead of edge on.
static func toward_eye(from: Vector3, eye: Vector3) -> Vector3:
	var flat: Vector3 = eye - from
	flat.y = 0.0
	if flat.length() < 0.01:
		return Vector3.UP
	return (flat.normalized() + Vector3.UP * 0.4).normalized()


## The burst that fits a matter (hits on snow, wood, straw, fur, light, ash, hair, water).
static func kind_for(matter: Matter.Kind) -> ParticleKit.Kind:
	match matter:
		Matter.Kind.HAIR:
			return ParticleKit.Kind.HAIR_BURST
		Matter.Kind.WATER:
			return ParticleKit.Kind.WATER_SPLASH
		Matter.Kind.WOOD:
			return ParticleKit.Kind.SPLINTERS
		Matter.Kind.STRAW:
			return ParticleKit.Kind.STRAW_BURST
		Matter.Kind.FUR:
			return ParticleKit.Kind.FUR_TUFT
		Matter.Kind.LIGHT:
			return ParticleKit.Kind.MOTE_BURST
		Matter.Kind.ASH:
			return ParticleKit.Kind.ASH_BURST
	return ParticleKit.Kind.SNOW_PUFF


## The bursts that carry a creature's death, by what it is made of (art bible: straw
## bursts and burns, a wolf falls into smoke and fur, a wisp shatters into motes, a striga
## collapses into ash and cloth, the mora into hair, the vodník into water).
static func death_kinds(matter: Matter.Kind) -> Array[ParticleKit.Kind]:
	match matter:
		Matter.Kind.STRAW:
			return [
				ParticleKit.Kind.STRAW_DEATH, ParticleKit.Kind.STRAW_SMOKE, ParticleKit.Kind.EMBERS
			]
		Matter.Kind.LIGHT:
			return [ParticleKit.Kind.MOTE_DEATH, ParticleKit.Kind.SPARK_BURST]
		Matter.Kind.ASH:
			return [ParticleKit.Kind.ASH_DEATH, ParticleKit.Kind.CLOTH_SCRAPS]
		Matter.Kind.HAIR:
			return [ParticleKit.Kind.HAIR_DEATH, ParticleKit.Kind.HAIR_BURST]
		Matter.Kind.WATER:
			return [ParticleKit.Kind.WATER_DEATH, ParticleKit.Kind.WATER_SPLASH]
	return [ParticleKit.Kind.FUR_DEATH, ParticleKit.Kind.FUR_TUFT]
