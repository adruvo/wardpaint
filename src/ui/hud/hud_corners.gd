class_name HudCorners
extends Control
## The drawn parts of the HUD corners: the carved boards, the sheepskin and the mark of
## the ammunition in hand, the limewash bucket that empties, and the keys as painted icons.

var session: Session
## Minimal HUD: numbers only, no boards, bucket or ammunition mark; the keys stay.
var minimal: bool = false

var _ammo: Dictionary[StringName, AmmoDef] = ContentLibrary.ammo()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if session == null:
		return
	var player: PlayerState = session.player
	for index: int in player.keys.size():
		HudDraw.key(self, Vector2(40 + index * 64, 36), 52.0)
	if minimal:
		return
	var bottom: float = size.y
	HudDraw.frame(self, Rect2(40, bottom - 140, 400, 104))
	HudDraw.sheepskin(
		self,
		Vector2(272, bottom - 88),
		34.0,
		Color("d8d0bf") if player.armour > 0.0 else Color(0.5, 0.5, 0.5, 0.6)
	)
	var right: float = size.x
	HudDraw.frame(self, Rect2(right - 460, bottom - 140, 420, 104))
	var weapon: WeaponDef = session.weapons.current_def()
	if weapon != null and weapon.uses_ammo() and _ammo.has(weapon.ammo_type):
		HudDraw.ammo(self, _ammo[weapon.ammo_type].icon, Vector2(right - 436, bottom - 114), 56.0)
	var share: float = player.limewash / PlayerState.MAX_LIMEWASH
	HudDraw.bucket(self, Rect2(right - 236, bottom - 128, 70, 80), share)
