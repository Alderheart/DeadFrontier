class_name ServerPlayer
extends RefCounted
## What the game server knows of a player besides where they are: how they are, what they
## carry and what is in their hand. The server's word counts. See GameServer.
##
## The phone does everything at once, by the same rules, and asks for it here in the same
## order. So the two agree, and nothing needs to be sent back. When something is refused
## the phone gets everything anew, and `version` goes up: what it asked for before it knew
## of that is ignored.

## The phone's clock is not quite this one. It may be this much ahead with a reload, in
## seconds, ...
const EARLY := 0.3
## ... and with getting its energy back.
const ENERGY_AHEAD := 10.0

signal hurt
signal condition_changed
## Everything they carry has to be sent.
signal refused
## They changed what is in the container they have open.
signal container_touched

var condition := Condition.new()
var belongings := Belongings.new()
var supply_use := SupplyUse.new()
## The hotbar slot in hand.
var hand := 0
var version := 0
## Where they were last, or INF.
var at := Vector3.INF
## The admin menu's.
var invincible := false
## Seconds of a bad connection during which nothing will hurt them. See GameServer.
var mercy := GameServer.MOST_MERCY
var _held: Item
var _reload_left := 0.0
## A swing has begun that has not hit yet.
var _swung := false


## Takes over how a phone says its player is, when this server has just begun and knows
## nothing yet. Later, only what happens here counts.
func adopt(rules: Dictionary, told: Dictionary) -> void:
	condition.use(rules, told.get("condition") if told.get("condition") is Dictionary else {})
	belongings.restore(told.get("carries"))
	if told.get("hand") is float:
		hand = clampi(int(told.hand), 0, Belongings.HOTBAR_SLOTS - 1)
	_held = belongings.slots[hand]


## What they carry, for their phone.
func carried() -> Dictionary:
	return { "version": version, "carries": belongings.save(), "reload": _reload_left }


func pass_time(delta: float, sprinting: bool, swinging: bool) -> void:
	condition.pass_time(delta, sprinting, swinging)
	if sprinting:
		supply_use.cancel()
	else:
		supply_use.tick(delta)
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_fill()


## True if they can sprint, or their phone may think so.
func may_sprint() -> bool:
	return condition.body.keeps("sprint") > 0.0 and _has_energy()


func _has_energy() -> bool:
	return not condition.tired or condition.energy >= condition.tired_until - ENERGY_AHEAD


## The phone did something: { "do", "version" } and what goes with it.
func act(told: Dictionary) -> void:
	if not _is_current(told) or not condition.is_alive():
		return
	var from := _place(told.get("from"))
	var version_before := version
	match told.get("do"):
		"move":
			if belongings.move(from, _place(told.get("to")), told.get("turned") is bool and told.turned):
				_look_in_hand()
			else:
				refuse()
		"treat":
			supply_use.cancel()
			if told.get("part") is String and belongings.treat(condition.body, told.part, from):
				_look_in_hand()
			else:
				refuse()
			# Send authoritative health even if the prediction was refused.
			hurt.emit()
		"consume":
			supply_use.cancel()
			if told.get("target") is String and belongings.consume(condition, told.target, from):
				_look_in_hand()
			else:
				refuse()
			condition_changed.emit()
		"start_supply":
			if not told.get("target") is String or not supply_use.begin(belongings, condition, hand, told.target):
				refuse()
				condition_changed.emit()
		"finish_supply":
			if supply_use.complete(belongings, condition, hand, EARLY):
				_look_in_hand()
			else:
				refuse()
			condition_changed.emit()
		"cancel_supply":
			supply_use.cancel()
		"turn":
			if not belongings.turn(from):
				refuse()
		"take":
			if belongings.take(from) != Belongings.NOWHERE:
				_look_in_hand()
			else:
				refuse()
		"hold":
			if told.get("slot") is float:
				var next := clampi(int(told.slot), 0, Belongings.HOTBAR_SLOTS - 1)
				if hand != next:
					supply_use.cancel()
				hand = next
				_look_in_hand()
		"reload":
			_reload()
		"swing":
			var weapon := _held as MeleeWeapon
			if weapon and _has_energy():
				condition.use_energy(weapon.energy_cost())
				_swung = true
		"invincible":
			invincible = told.get("on") is bool and told.on
	if version == version_before and (from.x == Belongings.FOUND or _place(told.get("to")).x == Belongings.FOUND):
		container_touched.emit()


## Gives them a new item of this kind. Its place, or Belongings.NOWHERE.
func give(id: String) -> Vector3i:
	for kind in Item.all():
		if kind.id == id:
			var place := belongings.add(Belongings.new_item(kind))
			if place != Belongings.NOWHERE:
				_look_in_hand()
				refuse()
			return place
	return Belongings.NOWHERE


## Fires the gun in hand once. Null when they cannot have.
func fire(told: Dictionary) -> Gun:
	if not _is_current(told):
		return null
	var gun := _held as Gun
	if gun and _reload_left > 0.0 and _reload_left < EARLY:
		_fill()
	if gun == null or gun.id != str(told.get("gun")) or gun.ammo <= 0 or _reload_left > 0.0:
		refuse()
		return null
	gun.ammo -= 1
	if gun.ammo == 0:
		_reload()
	return gun


## The weapon in hand, once for each swing. Null when they cannot have hit with it.
func land_blow(told: Dictionary) -> MeleeWeapon:
	var weapon := _held as MeleeWeapon
	if not _is_current(told) or not _swung or weapon == null or weapon.id != str(told.get("weapon")):
		return null
	_swung = false
	return weapon


func take_damage(amount: float) -> void:
	if invincible or not condition.is_alive():
		return
	supply_use.cancel()
	condition.body.hurt(condition.body.pick_part(), amount * (1.0 - belongings.protection() / 100.0))
	hurt.emit()


## Sends the phone how things are, and ignores what it did meanwhile.
func refuse() -> void:
	supply_use.cancel()
	version += 1
	refused.emit()


func _is_current(told: Dictionary) -> bool:
	return told.get("version") is float and int(told.version) == version


## As Player.hold(): putting a gun away breaks off its reload.
func _look_in_hand() -> void:
	if belongings.slots[hand] == _held:
		return
	supply_use.cancel()
	_held = belongings.slots[hand]
	_reload_left = 0.0
	_swung = false
	if _held is Gun and _held.ammo == 0:
		_reload()


func _reload() -> void:
	var gun := _held as Gun
	if gun and _reload_left <= 0.0 and gun.ammo < gun.magazine_size:
		_reload_left = gun.reload_time


func _fill() -> void:
	_reload_left = 0.0
	if _held is Gun:
		_held.ammo = _held.magazine_size


static func _place(sent: Variant) -> Vector3i:
	return Belongings.read_place(sent)
