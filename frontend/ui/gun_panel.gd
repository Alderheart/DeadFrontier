class_name GunPanel
extends PanelContainer
## Shows the held gun and its magazine. On a phone, tapping it reloads.

const LOW_AMMO := 0.25

var player: Player

@onready var icon: TextureRect = $Row/Icon
@onready var gun_name: Label = $Row/Info/Name
@onready var ammo: Label = $Row/Info/Ammo
@onready var reload_bar: ColorRect = $Row/Info/Reload
@onready var reload_fill: ColorRect = $Row/Info/Reload/Fill


func _process(_delta: float) -> void:
	if player == null:
		return
	var gun := player.gun
	icon.texture = gun.icon
	# At its own size, so a small gun looks small. Only a long one is made to fit.
	var fits := gun.icon.get_width() <= icon.size.x and gun.icon.get_height() <= icon.size.y
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED if fits else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gun_name.text = gun.name
	ammo.text = "%d / %d" % [player.ammo, gun.magazine_size]
	var low := player.ammo <= gun.magazine_size * LOW_AMMO
	ammo.modulate = Color("ff6b57") if low else Color.WHITE
	# Fade rather than hide, so the panel does not change size.
	reload_bar.modulate.a = 1.0 if player.is_reloading() else 0.0
	reload_fill.anchor_right = player.reload_progress()
