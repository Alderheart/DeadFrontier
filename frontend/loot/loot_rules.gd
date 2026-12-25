class_name LootRules
## What there is to find, and where. Change a number or add a line here to change it for
## the whole game: nothing else knows of these numbers. They are our own first guess, not
## Mark's. See docs/looting.md.

## One in this many pieces of furniture and trunks can be looted. The others are not
## highlighted and do not open. Mark asked for about 1 in 15.
const ONE_IN := 15

## Every kind of container.
##
## name: what the panel calls it.
## room: how many cells it has, across and down. The panel has room for 5 by 6.
## tries, chance: so many times something may be in it, and how likely it is each time. If
##     that leaves it empty it gets one thing after all, as so few can be looted.
## finds: the ids of items, and how common each is beside the others.
const KINDS := {
	"drawers": { "name": "Drawers", "room": Vector2i(4, 2), "tries": 2, "chance": 0.35,
			"finds": { "pocket_knife": 3, "bandaids": 3, "lock_pick": 2, "bag_of_chips": 1, "hammer": 1 } },
	"cabinet": { "name": "Cabinet", "room": Vector2i(4, 2), "tries": 2, "chance": 0.4,
			"finds": { "canned_beans": 5, "bag_of_chips": 4, "water_bottle": 3 } },
	"pantry": { "name": "Pantry", "room": Vector2i(4, 4), "tries": 5, "chance": 0.6,
			"finds": { "canned_beans": 6, "bag_of_chips": 5, "water_bottle": 4 } },
	"fridge": { "name": "Refrigerator", "room": Vector2i(4, 4), "tries": 3, "chance": 0.5,
			"finds": { "water_bottle": 7, "canned_beans": 2 } },
	"stove": { "name": "Oven", "room": Vector2i(3, 2), "tries": 1, "chance": 0.15,
			"finds": { "canned_beans": 1 } },
	"dishwasher": { "name": "Dishwasher", "room": Vector2i(3, 2), "tries": 1, "chance": 0.15,
			"finds": { "pocket_knife": 1 } },
	"bathroom": { "name": "Bathroom cabinet", "room": Vector2i(4, 2), "tries": 3, "chance": 0.5,
			"finds": { "bandaids": 5, "bandages": 3, "dressing": 1 } },
	"nightstand": { "name": "Nightstand", "room": Vector2i(3, 2), "tries": 2, "chance": 0.35,
			"finds": { "bandaids": 4, "water_bottle": 3, "bag_of_chips": 2, "pocket_knife": 1, "bobcat": 1 } },
	"desk": { "name": "Desk", "room": Vector2i(4, 2), "tries": 2, "chance": 0.35,
			"finds": { "bag_of_chips": 3, "lock_pick": 3, "bandaids": 2, "water_bottle": 2, "pocket_knife": 1 } },
	"files": { "name": "Filing cabinet", "room": Vector2i(4, 3), "tries": 1, "chance": 0.3,
			"finds": { "lock_pick": 4, "bandages": 2, "bobcat": 1 } },
	"register": { "name": "Cash register", "room": Vector2i(3, 2), "tries": 1, "chance": 0.4,
			"finds": { "lock_pick": 3, "bandaids": 2, "bobcat": 2 } },
	"boxes": { "name": "Boxes", "room": Vector2i(5, 4), "tries": 3, "chance": 0.4,
			"finds": { "canned_beans": 4, "water_bottle": 4, "bag_of_chips": 3, "tshirt": 2, "jeans": 2, "bandages": 1, "cargo_pants": 1 } },
	"rack": { "name": "Metal rack", "room": Vector2i(5, 4), "tries": 3, "chance": 0.45,
			"finds": { "hammer": 4, "lock_pick": 3, "water_bottle": 3, "canned_beans": 2, "backpack": 1 } },
	"shelf": { "name": "Shelf", "room": Vector2i(5, 4), "tries": 4, "chance": 0.5,
			"finds": { "canned_beans": 5, "bag_of_chips": 5, "water_bottle": 5, "bandaids": 2, "bandages": 1 } },
	"lockers": { "name": "Lockers", "room": Vector2i(4, 4), "tries": 3, "chance": 0.4,
			"finds": { "water_bottle": 4, "tshirt": 3, "jeans": 3, "bag_of_chips": 3, "cargo_pants": 1, "backpack": 1, "vest": 0.5 } },
	"workbench": { "name": "Workbench", "room": Vector2i(4, 2), "tries": 2, "chance": 0.5,
			"finds": { "hammer": 6, "lock_pick": 5, "pocket_knife": 2, "bandaids": 1 } },
	"vending": { "name": "Vending machine", "room": Vector2i(4, 4), "tries": 5, "chance": 0.5,
			"finds": { "bag_of_chips": 7, "water_bottle": 5 } },
	"crate": { "name": "Crate", "room": Vector2i(5, 4), "tries": 3, "chance": 0.4,
			"finds": { "canned_beans": 4, "water_bottle": 4, "hammer": 2, "bandages": 2, "dressing": 1, "backpack": 1, "vest": 0.5 } },
	"first_aid": { "name": "First-aid cabinet", "room": Vector2i(3, 2), "tries": 3, "chance": 0.6,
			"finds": { "bandages": 5, "bandaids": 5, "dressing": 3 } },
	"dresser": { "name": "Dresser", "room": Vector2i(4, 3), "tries": 3, "chance": 0.45,
			"finds": { "tshirt": 5, "jeans": 4, "cargo_pants": 1, "bandaids": 1, "pocket_knife": 1 } },
	"wardrobe": { "name": "Wardrobe", "room": Vector2i(4, 5), "tries": 4, "chance": 0.45,
			"finds": { "tshirt": 4, "jeans": 4, "cargo_pants": 2, "backpack": 2, "vest": 0.5 } },
	"washer": { "name": "Washing machine", "room": Vector2i(4, 3), "tries": 2, "chance": 0.4,
			"finds": { "tshirt": 5, "jeans": 4, "cargo_pants": 1 } },
	"safe": { "name": "Safe", "room": Vector2i(3, 3), "tries": 3, "chance": 0.5,
			"finds": { "bandages": 3, "dressing": 3, "lock_pick": 3, "bobcat": 1.5, "g19": 0.3 } },
	"trash": { "name": "Trash can", "room": Vector2i(3, 2), "tries": 1, "chance": 0.4,
			"finds": { "bag_of_chips": 4, "water_bottle": 3, "canned_beans": 2, "bandaids": 1 } },
	"trunk": { "name": "Trunk", "room": Vector2i(5, 4), "tries": 3, "chance": 0.45,
			"finds": { "water_bottle": 8, "hammer": 4, "bandages": 4, "bag_of_chips": 3, "lock_pick": 2, "dressing": 2, "jeans": 2, "tshirt": 2, "backpack": 2, "vest": 1, "g19": 0.5, "m1911": 0.5 } },
}

## The pieces of furniture that are a container each, with the drawers, doors and goods that
## stand in the same spot: [kind of container, how high its middle is in the models' units].
const FURNITURE := {
	"CounterCase": ["cabinet", 0.5], "CounterSink": ["cabinet", 0.5], "CounterCorner": ["cabinet", 0.5],
	"WallCabinet": ["cabinet", 1.75], "WallCabinetCorner": ["cabinet", 1.75], "Pantry": ["pantry", 1.1],
	"Fridge": ["fridge", 0.9], "Stove": ["stove", 0.5], "Dishwasher": ["dishwasher", 0.5],
	"SinkCabinet": ["bathroom", 0.5], "Nightstand": ["nightstand", 0.4], "NightstandPlain": ["nightstand", 0.4], "Desk": ["desk", 0.5],
	"FilingCabinet": ["files", 0.7], "Register": ["register", 1.1], "BoxesBig": ["boxes", 0.6], "BoxesSmall": ["boxes", 0.6],
	"RackLong": ["rack", 1.0], "RackShort": ["rack", 1.0], "StoreShelf": ["shelf", 0.9],
	"Lockers": ["lockers", 1.0], "Workbench": ["workbench", 0.8], "VendingMachine": ["vending", 1.0], "Crate": ["crate", 0.5], "FirstAidCabinet": ["first_aid", 1.45],
	"Dresser": ["dresser", 0.5], "Wardrobe": ["wardrobe", 1.0], "Washer": ["washer", 0.5], "WasherDryer": ["washer", 0.5], "Safe": ["safe", 0.4], "TrashCan": ["trash", 0.45],
}
## A counter with this piece in it has only drawers.
const ONLY_DRAWERS := "CounterDrawer1"
## How far searched drawers and doors stand open, the least and the most.
const AJAR := Vector2(0.3, 0.75)


## An empty container of a kind. It is gear that nobody wears, so that Belongings can move
## things in and out of it as with any other.
static func empty(kind: String) -> Gear:
	var made := Gear.new()
	made.name = KINDS[kind].name
	made.pockets = [Rect2i(Vector2i.ZERO, KINDS[kind].room)]
	return made


## A container of a kind with what `rng` puts in it.
static func fill(kind: String, rng: RandomNumberGenerator) -> Gear:
	var made := empty(kind)
	var rule: Dictionary = KINDS[kind]
	var known := {}
	for item in Item.all():
		known[item.id] = item
	for i in int(rule.tries):
		if rng.randf() < rule.chance or (i == rule.tries - 1 and made.contents.is_empty()):
			var id: String = rule.finds.keys()[rng.rand_weighted(PackedFloat32Array(rule.finds.values()))]
			# Without room for it there is simply less.
			made.stow(Belongings.new_item(known[id]))
	return made
