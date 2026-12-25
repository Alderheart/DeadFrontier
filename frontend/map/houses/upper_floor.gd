class_name UpperFloor
extends MapChunk
## One floor of a tall building, past the HouseRules.OWN_FLOORS that its chunk builds:
## rooms, windows, colliders, furniture and the zombies' navmesh. Town makes one for each
## floor next to somebody and frees it when they leave, so a tower costs a phone no more
## than a low building. While there is none, MapChunk draws the outside of the floor.
##
## It is built a bit each frame like any chunk, by the same jobs.

var building := -1
var level := 0
var _furniture: MeshInstance3D


## Gets ready to build it. Call work() until it returns true. `nav_map` is that of its floor
## number.
func begin(world: WorldMap, id: int, at_level: int, materials: Dictionary, nav_map: RID) -> void:
	building = id
	level = at_level
	chunk = world.owners[id]
	name = "Floor%d_%d" % [id, level]
	_jobs = [_add_rooms.bind(world), _finish_buildings.bind(materials), _add_floor_navigation.bind(world, id, level, nav_map),
			draw_furniture.bind(world, materials.furniture), _add_rugs.bind(world, materials.rugs)]


## Its rooms come from the plan, which is there, as its chunk is. Only the furniture is new.
func work(world: WorldMap, until: int) -> bool:
	if not world.furnish_above(building, level, until):
		return false
	while not _jobs.is_empty():
		_jobs.pop_front().call()
		if Time.get_ticks_usec() >= until:
			break
	return _jobs.is_empty()


func _add_rooms(world: WorldMap) -> void:
	_stand_on(world, building, true)
	var plan := world.plan_of(building)
	var place_seed := world._place_seed(building)
	_jobs.push_front(_add_furniture.bind(world, building, level))
	_jobs.push_front(_add_walls.bind(world, building, level, 0))
	_jobs.push_front(_add_windows.bind(world, building, level))
	_jobs.push_front(WallTrim.draw_floor.bind(world, building, level, _walls))
	_jobs.push_front(_add_ceilings_on.bind(world, building, level))
	_add_floors(plan, building, level, place_seed, RoomFloors.direction_of(world.buildings[building]))
	var flight := plan.flight_from(level)
	if not flight.is_empty():
		_rail_body = _add_body("Rails", WATER_LAYER)
		_add_stairs(plan, flight, building, RoomFloors.color_of(RoomFloors.Kind.BOARDS, place_seed))


func _add_rugs(world: WorldMap, material: Material) -> void:
	var rugs := _add_mesh("Rugs", world.furniture_of(building, level).rugs_of(level), material, false)
	if rugs:
		rugs.position.y = world.ground.floor_of(building)


## Draws its furniture, also anew once something in it has been searched.
func draw_furniture(world: WorldMap, material: Material) -> void:
	var mesh := world.furniture_of(building, level).mesh_of(level, world.searched, world.run_seed)
	if _furniture:
		_furniture.mesh = mesh
		return
	_furniture = _add_mesh("Furniture", mesh, material, false)
	if _furniture:
		_furniture.position.y = world.ground.floor_of(building)
