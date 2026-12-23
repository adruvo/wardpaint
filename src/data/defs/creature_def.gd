class_name CreatureDef
extends Resource
## One creature type (docs/gdd.md, "Creatures"). The brain kind picks the reusable states.

## WALKER approaches and grabs, PACK_HUNTER circles and lunges, FLYER hovers and shoots
## from the air (the bludička), SKIRMISHER keeps its distance and shoots (the striga).
## The values are stored in content files: the specials of later creatures have fixed
## numbers of their own so lists merged from several branches never renumber them.
enum BrainKind { WALKER, PACK_HUNTER, FLYER = 2, SKIRMISHER = 3, MORA = 20, VODNIK = 21 }
enum SizeClass { LIGHT, MEDIUM, HEAVY, BOSS }
## WALK uses the navigation mesh and gravity; FLY moves straight through the air.
enum Movement { WALK, FLY }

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
## Seconds between its idle sounds while it idles or walks (0: none).
@export var idle_sound_seconds: float = 0.0
## Climbs walls and fences instead of walking round them (the mora); floor wards cannot
## touch it while it is on a wall (docs/gdd.md "Wards" rule 2). Climbing speed in m/s.
@export var climbs_walls: bool = false
@export var climb_speed: float = 0.0
## Starts hidden in a keyhole or a crack and comes out when the player is this close
## (0: starts standing in the open).
@export var emerge_distance: float = 0.0
## Hidden outside light (the mora): the view draws a dark distortion until light reveals it.
@export var light_revealed: bool = false
## Soul pots on the belt (the vodník): centres from the feet like the weak point, their
## radius, and the damage multiplier of a hit on a closed pot. A hit opens it and staggers.
@export var pot_offsets: Array[Vector3] = []
@export var pot_radius: float = 0.0
@export var pot_multiplier: float = 1.0
## Seconds a salt splash keeps its water attacks out (0: salt is only damage).
@export var salt_seconds: float = 0.0
@export var movement: Movement = Movement.WALK
## Flyers: the band of heights above the player's feet they hover in.
@export var hover_min: float = 1.0
@export var hover_max: float = 4.0
## Flyers and skirmishers: the band of distances from the player they hold.
@export var keep_min: float = 0.0
@export var keep_max: float = 0.0
## A player closer than this makes the creature drift away (0: never).
@export var shy_distance: float = 0.0
## Skirmishers that use the level's perches (roof ridges, wall tops) leap between them at
## this speed (0: they walk).
@export var leap_speed: float = 0.0
## Creatures within the radius take this share of damage (the bludička's shield glow).
@export var shield_radius: float = 0.0
@export var shield_factor: float = 1.0
## A nail that hits it pins it to a wall behind it within the reach, for the seconds.
@export var pin_reach: float = 0.0
@export var pin_seconds: float = 0.0
## Erases the nearest ward within the reach over the seconds (the striga); after a hit
## breaks it off she waits the cooldown before she tries again.
@export var erase_reach: float = 0.0
@export var erase_seconds: float = 2.0
@export var erase_cooldown: float = 2.0
## Pack leader (the alpha): while he lives the pack does not flee and two may lunge at
## once; he howls the pack back when one strays beyond the distance or falls, at most
## once per cooldown.
@export var leads_pack: bool = false
@export var call_distance: float = 18.0
@export var call_cooldown: float = 8.0
## A light the creature carries (the bludička): energy and range, 0 for none.
@export var light_energy: float = 0.0
@export var light_range: float = 0.0
## Width in metres of the soft halo round that light, so it reads as a light at 30 m in
## fog (0 for none).
@export var halo_size: float = 0.0
## Breath fog at the head in the cold.
@export var breath_fog: bool = false


func first_attack() -> AttackDef:
	return attacks[0] if not attacks.is_empty() else null


func flies() -> bool:
	return movement == Movement.FLY


## The attack with the id, or null (creatures with more than one attack).
func attack_named(attack_id: StringName) -> AttackDef:
	for attack: AttackDef in attacks:
		if attack.id == attack_id:
			return attack
	return null
