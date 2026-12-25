class_name GunPanel
extends PanelContainer
## Shows the held gun and its magazine. On a phone, tapping it reloads.

const FIELD_FONT := preload("res://ui/field/label.tres")

const LOW_AMMO := 0.25

var player: Player

@onready var gun_name: Label = $Row/Name
@onready var ammo: Label = $Row/Ammo
@onready var reload_bar: ColorRect = $Reload
@onready var reload_fill: ColorRect = $Reload/Fill


func _ready() -> void:
	for label: Label in [gun_name, ammo]:
		label.add_theme_font_override("font", FIELD_FONT)


func _process(_delta: float) -> void:
	if player == null:
		return
	visible = player.holding_gun
	var gun := player.gun
	gun_name.text = gun.name
	ammo.text = "%d / %d" % [player.ammo, gun.magazine_size]
	var low := player.ammo <= gun.magazine_size * LOW_AMMO
	ammo.modulate = Color("ff6b57") if low else Color.WHITE
	# Fade rather than hide, so the panel does not change size.
	reload_bar.modulate.a = 1.0 if player.is_reloading() else 0.0
	reload_fill.anchor_right = player.reload_progress()
