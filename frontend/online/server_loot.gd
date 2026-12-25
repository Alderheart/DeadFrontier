class_name ServerLoot
extends RefCounted
## What everyone in a game finds: the server decides what each container holds, once, when
## it is first opened. Friends who have the same one open see what the others take. See
## GameServer.
##
## Things move between a container and a player as any other, by ServerPlayer.act().

## How much further than usual someone may be who already has it open: a hit can push them
## away, and their phone shuts it a moment later.
const LEEWAY := 1.2
## A phone and the server have a container, or a car that stands, this near to the same place.
const SAME := 0.5

var server: GameServer
var containers := Containers.new(randi() << 32 | randi())
## Key -> what SEARCHED says of it, for those who come later.
var _told := {}


func _init(whose: GameServer) -> void:
	server = whose


## Someone opens a container, or shuts theirs.
func asked(guest: GameServer.Guest, sent: Dictionary) -> void:
	shut(guest)
	if not sent.has("kind") or not sent.get("count") is float:
		return
	guest.search_count = int(sent.count)
	var at := Wire.place(sent.get("at"))
	var container := {}
	if guest.is_alive() and guest.car == null and at.is_finite() and server.has_world:
		var least := SAME
		for one in Containers.around(guest.pose.at, server.town, server.vehicles.cars.values(), GameServer.SLACK):
			if one.kind == sent.kind and one.at.distance_to(at) < least:
				least = one.at.distance_to(at)
				container = one
	if container.is_empty():
		guest.send(Wire.json(Wire.FromServer.FOUND, { "count": guest.search_count, "refused": true }))
		return
	guest.container = container
	guest.me.belongings.found = containers.open(container)
	tell(guest)
	_tell_searched(container)


func shut(guest: GameServer.Guest) -> void:
	guest.container = {}
	if guest.me:
		guest.me.belongings.found = null


## Shuts someone's container if they are not near it any more, or it drove off.
func check_reach(guest: GameServer.Guest) -> void:
	if guest.container.is_empty() or guest.pose == null:
		return
	if guest.car or Containers.has_moved(guest.container) or not Containers.within_reach(guest.pose.at, guest.container, server.town, LEEWAY):
		shut(guest)


## Tells someone what is in the container they have open.
func tell(guest: GameServer.Guest) -> void:
	if not guest.container.is_empty():
		guest.send(Wire.json(Wire.FromServer.FOUND, { "count": guest.search_count, "holds": Belongings.save_contents(guest.me.belongings.found) }))


## Someone changed what is in theirs. Others who have it open get everything anew, so that
## what they did before they knew does not count.
func share(guest: GameServer.Guest) -> void:
	for other in server.guests:
		if other != guest and other.me and other.container.get("key") == guest.container.get("key", ""):
			other.me.refuse()
	if not guest.container.is_empty():
		_tell_searched(guest.container)


## Someone new hears what was opened before.
func introduce(guest: GameServer.Guest) -> void:
	if not _told.is_empty():
		guest.send(Wire.json(Wire.FromServer.SEARCHED, { "all": _told.values() }))


func _tell_searched(container: Dictionary) -> void:
	var is_empty := containers.is_empty(container.key)
	if _told.has(container.key) and _told[container.key].empty == is_empty:
		return
	_told[container.key] = { "key": container.key, "at": Wire.list(container.at), "level": container.get("level", 0), "empty": is_empty }
	server.tell_all(Wire.json(Wire.FromServer.SEARCHED, { "all": [_told[container.key]] }))
