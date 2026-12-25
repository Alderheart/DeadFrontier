class_name Searching
extends Node
## Lets the player search the container they look at: furniture, or the trunk of a car. Its
## button is one of ActionButtons, and what is inside shows in the Inventory.
##
## In a game with a server that decides what is found (ServerLoot). A player on their own
## has Containers here. Either way things move by Player and Belongings.

## How far to the side of where the player looks a container may be, in radians.
const ASIDE := deg_to_rad(40.0)
## What the button is called in ActionButtons.
const SEARCH := "search"
## Someone pushed this much further than they can reach has let go of it.
const LET_GO := 0.5
## Looking around for containers this often is enough, in physics steps.
const EVERY := 6

var player: Player
var town: Town
var hud: Hud
var vehicles: Vehicles
var interactions: InteractionMenu
## The connection to the game server, or null.
var link: GameLink
## What the player can search now, or empty.
var nearest := {}
## What they have open, or empty.
var opened := {}

var _containers: Containers
## What the server was asked for and has not answered yet, and how often it was asked.
var _asked := {}
var _count := 0
var _wait := 0


func begin(run_seed: int) -> void:
	_containers = Containers.new(run_seed)
	hud.actions.used.connect(func(what: String) -> void:
		if what == SEARCH and can_search():
			search(nearest))
	hud.inventory.opened_changed.connect(func(open: bool) -> void:
		if not open:
			_shut())
	hud.inventory.container_changed.connect(_on_changed)


## From now on the game server decides what is found.
func play_online(through: GameLink) -> void:
	link = through
	link.found.connect(_on_found)
	link.searched.connect(_show_searched)
	link.welcomed.connect(_give_up)
	_show_searched(link.searched_before)


## The game server is gone for good. What was emptied stays empty.
func go_alone() -> void:
	_give_up()
	link = null
	for key: String in town.world.searched:
		if town.world.searched[key]:
			_containers.opened[key] = Gear.new()


func can_search() -> bool:
	return not nearest.is_empty() and opened.is_empty() and _is_free()


func search(container: Dictionary) -> void:
	if link:
		_count += 1
		_asked = container
		link.search({ "kind": container.kind, "at": Wire.list(container.at), "count": _count })
	else:
		_open(container, _containers.open(container))


func _is_free() -> bool:
	return player.health > 0.0 and not player.busy and not player.seated and not interactions.is_open()


func _open(container: Dictionary, room: Gear) -> void:
	opened = container
	player.belongings.found = room
	hud.inventory.open()
	if not hud.inventory.is_open():
		_shut()
		return
	_on_changed()


func _shut() -> void:
	_asked = {}
	if opened.is_empty():
		return
	opened = {}
	player.belongings.found = null
	if link:
		link.search({})


## The connection was lost, and the server has forgotten that it was open.
func _give_up() -> void:
	_asked = {}
	if not opened.is_empty():
		hud.inventory.close()


## The server says what is in it: the first time, or because a friend took something.
func _on_found(told: Dictionary) -> void:
	if int(told.count) != _count or (_asked.is_empty() and opened.is_empty()):
		return
	if told.has("refused"):
		_asked = {}
		return
	var container := opened if _asked.is_empty() else _asked
	var room := LootRules.empty(container.kind)
	Belongings.restore_contents(room, told.holds)
	if _asked.is_empty():
		player.belongings.found = room
		hud.inventory.refresh()
		return
	_asked = {}
	if _is_free():
		_open(container, room)
	else:
		link.search({})


## With a server, that tells everyone how it looks, this player too.
func _on_changed() -> void:
	if link == null and not opened.is_empty():
		Containers.show_searched(opened, _containers.is_empty(opened.key), town, vehicles.all)


func _show_searched(all: Array) -> void:
	for told: Dictionary in all:
		var at := Wire.place(told.at)
		Containers.show_searched({ "key": told.key, "at": at, "level": int(told.level) }, told.empty, town, vehicles.all)


func _physics_process(_delta: float) -> void:
	if not opened.is_empty():
		if player.seated or player.health <= 0.0 or Containers.has_moved(opened) or not Containers.within_reach(player.global_position, opened, town, LET_GO):
			hud.inventory.close()
		return
	_wait -= 1
	if _wait <= 0:
		_wait = EVERY
		nearest = _looked_at() if _is_free() else {}


## The container nearest to the middle of the view, or simply the nearest one for someone who
## sees the player from above.
func _looked_at() -> Dictionary:
	var best := {}
	var least := INF
	var way := Basis.from_euler(Vector3(player.look.y, player.look.x, 0.0)) * Vector3.FORWARD
	var eyes := player.global_position + Vector3.UP * Player.eyes_over(player.lift, player.lowered)
	for container in Containers.around(player.global_position, town, vehicles.all):
		var to: Vector3 = container.at - eyes
		var off := Vector2(to.x, to.z).length()
		if player.first_person:
			if absf(Vector2(way.x, way.z).angle_to(Vector2(to.x, to.z))) > ASIDE:
				continue
			off = way.angle_to(to)
		if off < least:
			least = off
			best = container
	return best
