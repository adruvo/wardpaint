class_name CreatureDef
extends Resource
## One creature type (docs/gdd.md, "Creatures"). The brain kind picks the reusable states.

enum BrainKind { WALKER, PACK_HUNTER }
enum SizeClass { LIGHT, MEDIUM, HEAVY, BOSS }

@export var id: StringName = &""
@export var name_key: String = ""
@export var brain: BrainKind = BrainKind.WALKER
@export var size_class: SizeClass = SizeClass.LIGHT
@export var health: float = 50.0
@export var walk_speed: float = 3.5
@export var run_speed: float = 3.5
@export var turn_speed_degrees: float = 360.0
@export var radius: float = 0.4
@export var height: float = 1.8
## Height of the centre that aiming and aim assist use.
@export var core_height: float = 1.0
## The weak point (the head): centre from the feet (x right, y up, z ahead) and its radius;
## hits inside take the weapon's weak point multiplier. Radius 0: none.
@export var weak_point_offset: Vector3 = Vector3.ZERO
@export var weak_point_radius: float = 0.0
@export var sight_range: float = 40.0
@export var view_cone_degrees: float = 140.0
@export var hearing_range: float = 30.0
## Seconds a creature remembers a player it lost sight of.
@export var memory_seconds: float = 8.0
@export var attacks: Array[AttackDef] = []
## One hit of at least this much damage staggers.
@export var stagger_threshold: float = 30.0
@export var stagger_seconds: float = 0.8
@export var hit_react_seconds: float = 0.25
## Scales knockback of weapons (light creatures 1, heavy ones less).
@export var knockback_scale: float = 1.0
## Burn duration multiplier inside a sun ward (the bubák burns twice as long).
@export var burn_multiplier: float = 1.0
## Walks round live floor wards when a way round is not much longer (gdd ward rule 4);
## flyers and climbers, which floor wards do not touch, leave it off.
@export var fears_wards: bool = true
## A burning creature of this kind flees instead of pressing on.
@export var flees_when_burning: bool = false
## Pack hunters: orbit radius and the seconds they circle before asking to lunge.
@export var circle_radius: float = 10.0
@export var circle_speed: float = 7.0
@export var circle_min_seconds: float = 1.5
@export var circle_max_seconds: float = 3.0
## Pack hunters flee when fewer than this many of the pack live.
@export var flee_below: int = 2
## What hits on it look and sound like (straw bursts, fur tufts).
@export var matter: Matter.Kind = Matter.Kind.STRAW
@export var scene: String = ""
@export var sound_prefix: StringName = &""


func first_attack() -> AttackDef:
	return attacks[0] if not attacks.is_empty() else null
