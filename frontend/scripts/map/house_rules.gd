class_name HouseRules
## The rules houses are laid out by, taken from how real American houses are
## planned. HousePlan reads them; change a number or add a line here to change
## every house. HOUSES.md explains them in plain words.
##
## Sizes are real meters and square meters. The game draws them WorldMap.SCALE
## times bigger.

# --- Which buildings are houses, and how many floors they have ---

## A building of unknown use is taken for a house between these footprints.
## Smaller ones are sheds and garages, bigger ones shops and halls.
const HOUSE_AREA := Vector2(45.0, 330.0)
## With no floor count on the map, a height above these means 2 or 3 floors.
## Heights are measured from the air and run low, so these do too.
const TWO_FLOORS_HEIGHT := 4.2
const THREE_FLOORS_HEIGHT := 9.0
## With no height either, the chance of a second floor, for a small and for a
## big footprint. Small lots build up, and big ones spread out.
const TWO_FLOORS_CHANCE := Vector2(0.7, 0.35)
const BIG_FOOTPRINT := 160.0
const MAX_FLOORS := 3

# --- Rooms ---

## Every kind of room.
## area: [smallest, usual, biggest].
## side: its narrowest side.
## place: 0 wants the street side, 1 the back, 0.5 does not mind.
## from: the rooms it may be entered from, best first.
## small: may share a strip with another room, as a bath and a closet do.
## floor: the floor's colour.
const ROOMS := {
	"hall": { "area": [2.0, 8.0, 40.0], "side": 1.2, "place": 0.5, "floor": Color("8a6547"),
			"from": ["hall", "living", "family", "dining", "kitchen"] },
	"living": { "area": [13.0, 22.0, 42.0], "side": 3.2, "place": 0.0, "floor": Color("7d5a3e"),
			"from": ["hall", "dining", "family", "kitchen"] },
	"kitchen": { "area": [8.0, 14.0, 26.0], "side": 2.5, "place": 1.0, "floor": Color("a39c8c"),
			"from": ["dining", "hall", "living", "family"] },
	"dining": { "area": [9.0, 13.0, 24.0], "side": 2.6, "place": 0.7, "floor": Color("7d5a3e"),
			"from": ["living", "hall", "kitchen", "family"] },
	"family": { "area": [14.0, 22.0, 45.0], "side": 3.2, "place": 0.9, "floor": Color("7a5d48"),
			"from": ["kitchen", "hall", "living", "dining"] },
	"main_bedroom": { "area": [11.0, 17.0, 30.0], "side": 3.0, "place": 0.6, "floor": Color("6f6a78"),
			"from": ["hall", "living", "family", "dining", "kitchen"] },
	"bedroom": { "area": [8.0, 12.5, 22.0], "side": 2.6, "place": 0.5, "floor": Color("66707a"),
			"from": ["hall", "living", "family", "dining", "kitchen"] },
	"bath": { "area": [3.4, 5.5, 11.0], "side": 1.7, "place": 0.6, "small": true, "floor": Color("8fa3a6"),
			"from": ["hall", "living", "kitchen", "family", "dining", "laundry"] },
	"ensuite": { "area": [3.4, 5.5, 11.0], "side": 1.7, "place": 0.6, "small": true, "floor": Color("8fa3a6"),
			"from": ["main_bedroom", "bedroom", "hall"] },
	"closet": { "area": [2.6, 4.0, 9.0], "side": 1.5, "place": 0.5, "small": true, "floor": Color("6f6a78"),
			"from": ["main_bedroom", "bedroom", "hall"] },
	"laundry": { "area": [3.6, 6.0, 12.0], "side": 1.7, "place": 0.9, "small": true, "floor": Color("938d80"),
			"from": ["kitchen", "hall", "family", "dining", "garage"] },
	"office": { "area": [6.5, 10.0, 18.0], "side": 2.4, "place": 0.2, "floor": Color("6b4e37"),
			"from": ["hall", "living", "family", "dining"] },
	"storage": { "area": [3.0, 7.0, 24.0], "side": 1.6, "place": 0.7, "small": true, "floor": Color("75695a"),
			"from": ["hall", "kitchen", "laundry", "garage", "family", "living", "dining", "office"] },
	"garage": { "area": [15.0, 30.0, 52.0], "side": 3.0, "place": 0.2, "floor": Color("77787a"),
			"from": ["laundry", "kitchen", "hall", "family", "dining", "living"] },
	"sunroom": { "area": [5.0, 12.0, 30.0], "side": 1.7, "place": 1.0, "floor": Color("8d7a5c"),
			"from": ["living", "family", "kitchen", "dining", "hall", "main_bedroom"] },
}

## What a floor holds: [room, smallest floor area that gets it]. The first few,
## at 0, are what every such floor must have.
const PROGRAMS := {
	# The only floor of a one-storey house.
	"only": [["living", 0], ["kitchen", 0], ["bath", 0], ["main_bedroom", 0], ["bedroom", 64], ["dining", 82],
			["bedroom", 98], ["laundry", 112], ["ensuite", 125], ["office", 145], ["bedroom", 165], ["family", 185], ["closet", 200]],
	# The ground floor when there are bedrooms upstairs.
	"ground": [["living", 0], ["kitchen", 0], ["dining", 44], ["bath", 58], ["laundry", 74], ["family", 88], ["office", 104], ["storage", 135]],
	"upper": [["main_bedroom", 0], ["bath", 0], ["bedroom", 36], ["bedroom", 56], ["closet", 72], ["ensuite", 84], ["bedroom", 94], ["office", 120], ["bedroom", 145]],
}
## Added one by one when the rooms above would come out too big.
const FILLERS := {
	"only": ["office", "bedroom", "storage", "closet", "sunroom"],
	"ground": ["office", "storage", "laundry", "sunroom", "family"],
	"upper": ["bedroom", "closet", "office", "storage", "bedroom"],
}
## In a one-storey house, these gather on one side and the bedrooms on the other.
const PUBLIC := ["living", "kitchen", "dining", "family", "laundry", "sunroom"]

# --- How rooms join up ---

## Rooms joined by a wide opening, without a door, wherever they touch. These
## also make the loops that give a way out when a zombie blocks one door.
const OPEN_BETWEEN := [["living", "dining"], ["dining", "kitchen"], ["kitchen", "family"], ["living", "family"], ["hall", "living"]]
## Nobody walks through these to reach another room.
const DEAD_ENDS := ["bath", "ensuite", "closet", "garage", "storage"]
## Rooms an outside door may open into, and how wrong it is (0 is fine).
const OUTSIDE_DOOR := { "hall": 0.0, "living": 0.0, "kitchen": 5.0, "family": 3.0, "laundry": 3.0, "dining": 8.0, "sunroom": 0.0, "garage": 0.0 }
const WRONG_OUTSIDE_DOOR := 30.0
const OPENING_WIDTH := 1.9

# --- Halls and stairs ---

const HALL_WIDTH := 1.35
## Stairs run straight along one side of the hall.
const STAIR_WIDTH := 1.1
const STAIR_LENGTH := 3.0
## Room to step off at both ends, and for a door beside each.
const LANDING := 1.4
## A side of the house this wide gets its own hall down the middle, with rooms
## on both sides.
const BRANCH_HALL_FROM := 5.6

# --- The outline ---

## Parts of the outline outside its main block become rooms of their own (a
## garage, a sunroom) from this size. Smaller ones widen the room beside them.
const WING_AREA := 6.0
const WING_SIDE := 1.7
## Main blocks smaller than this stay one open room.
const MIN_BLOCK := Vector2(4.6, 24.0) # side, area
## A garage needs a house at least this big.
const GARAGE_HOUSE_AREA := 95.0

## How many layouts are drawn up for each floor before the best one is kept.
const TRIES := 36
## A layout this close to the rules is kept without trying more, once a few
## have been drawn.
const GOOD_ENOUGH := 14.0
const FEWEST_TRIES := 10
