class_name HouseRules
## The rules houses and other buildings are laid out by, taken from how real
## American ones are planned. HousePlan reads them; change a number or add a line
## here to change every building. docs/houses.md explains them in plain words.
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
## Above three floors, each this much more height is another floor.
const MORE_FLOORS_HEIGHT := 3.0
## Not a limit on buildings, only on mistakes in the map: no real one has more.
const MOST_FLOORS := 200
## This many floors of a building are laid out on their own and built with the street around
## it. All floors above repeat the last of them, and are only built around someone who is up
## there (see UpperFloor).
const OWN_FLOORS := 3

# --- Other buildings ---

## The other kinds of building. "rows" fills it with halls and rows of rooms from
## ROWS (or homes, for "flats"). "main" is instead one big room at the street,
## with a row of "back" rooms behind it, and rows of "upper" on the floors above.
const KINDS := {
	"flats": { "rows": "flats" },
	"offices": { "rows": "offices" },
	"school": { "rows": "school" },
	"shop": { "main": "shop", "back": "shop_back", "upper": "flats" },
	"depot": { "main": "stock", "back": "shop_back", "upper": "offices" },
	"church": { "main": "assembly", "back": "church_back", "upper": "offices" },
}
## What the map calls a building -> its kind. Those not listed are shops.
## Homes (by HOUSE_AREA) are houses, and bigger ones flats.
const KIND_OF_USE := {
	"civic": "offices", "medical": "offices", "military": "offices", "education": "school",
	"religious": "church", "industrial": "depot", "agricultural": "depot", "transportation": "depot",
}
## The same for the closer classes, which come first. "" leaves it one open space.
const KIND_OF_CLASS := {
	"office": "offices", "hotel": "flats", "apartments": "flats", "dormitory": "flats",
	"garage": "", "garages": "", "carport": "", "parking": "", "roof": "", "shed": "", "barn": "", "stable": "",
	"greenhouse": "", "silo": "", "stadium": "", "grandstand": "", "hangar": "", "bridge_structure": "", "bunker": "",
}
## The rooms along a hall, over and over. Two in one entry stand one behind the other.
const ROWS := {
	"offices": [["office"], ["office"], ["meeting"], ["half_bath", "storage"], ["office"], ["office", "storage"]],
	"school": [["classroom"], ["classroom"], ["half_bath", "storage"], ["classroom"], ["office"]],
	"shop_back": [["stock"], ["half_bath", "storage"], ["office"], ["stock"]],
	"church_back": [["office"], ["half_bath", "storage"], ["meeting"], ["meeting"]],
}
## A building bigger than HOUSE_AREA whose use nobody knows has flats if it has
## more than one floor, and is a shop otherwise. Its floors are higher than a house's.
const OTHER_TWO_FLOORS_HEIGHT := 6.5
const OTHER_THREE_FLOORS_HEIGHT := 10.0
const OTHER_MORE_FLOORS_HEIGHT := 3.5
## Kinds that are one high room under a high roof, so height alone never means more than
## three floors.
const HIGH_HALLS := ["church", "depot"]
const WIDE_HALL := 1.8
## The shallowest row of rooms, and the deepest side of a building that is one
## row along the main hall instead of having halls of its own.
const ROW_DEPTH := Vector2(2.8, 8.0)
## A hall with a room on each side takes about this much.
const HALL_EVERY := 15.0
const FLAT_AREA := 62.0
## In very big buildings the homes and rooms get bigger instead of more, to keep
## the game quick: at most about this many on a floor.
const MOST_FLATS := 12.0
const MOST_ROOMS := 28.0
## Above bigger shops there are offices instead of flats.
const FLATS_ABOVE_SHOP := 600.0
const SHOP_DEPTH := 4.0
const WING_ROOM := 90.0
## Rooms a home's front door may open into.
const HOME_ENTRY := ["entry", "living"]
const OTHER_TRIES := 5

# --- Rooms ---

## Every kind of room.
## area: [smallest, usual, biggest].
## side: its narrowest side.
## place: 0 wants the street side, 1 the back, 0.5 does not mind.
## from: the rooms it may be entered from, best first.
## small: may share a strip with another room, as a bath and a closet do.
## floor: the floor's colour.
const ROOMS := {
	# Just inside the front door, at the end of the hall. FOYER_DEPTH says how deep.
	"foyer": { "area": [1.8, 4.0, 12.0], "side": 1.2, "place": 0.0, "small": true,
			"from": ["hall", "living", "family", "dining", "kitchen"] },
	"hall": { "area": [2.0, 8.0, 40.0], "side": 1.2, "place": 0.5,
			"from": ["hall", "shop", "assembly", "stock", "living", "family", "dining", "kitchen"] },
	"living": { "area": [13.0, 22.0, 42.0], "side": 3.2, "place": 0.0,
			"from": ["hall", "dining", "family", "kitchen", "foyer", "entry"] },
	"kitchen": { "area": [8.0, 14.0, 26.0], "side": 2.5, "place": 1.0,
			"from": ["dining", "hall", "living", "family", "foyer"] },
	"dining": { "area": [9.0, 13.0, 24.0], "side": 2.6, "place": 0.7,
			"from": ["living", "hall", "kitchen", "family", "foyer"] },
	"family": { "area": [14.0, 22.0, 45.0], "side": 3.2, "place": 0.9,
			"from": ["kitchen", "hall", "living", "dining", "foyer"] },
	"main_bedroom": { "area": [11.0, 17.0, 30.0], "side": 3.0, "place": 0.6,
			"from": ["hall", "living", "family", "dining", "kitchen", "foyer"] },
	"bedroom": { "area": [8.0, 12.5, 22.0], "side": 2.6, "place": 0.5,
			"from": ["hall", "living", "family", "dining", "kitchen", "foyer"] },
	"bath": { "area": [3.4, 5.5, 11.0], "side": 1.7, "place": 0.6, "small": true,
			"from": ["hall", "living", "kitchen", "family", "dining", "laundry", "shop", "assembly", "stock", "foyer", "entry"] },
	# Only a sink and a toilet, where nobody sleeps.
	"half_bath": { "area": [2.6, 3.6, 7.0], "side": 1.6, "place": 0.6, "small": true,
			"from": ["hall", "living", "kitchen", "family", "dining", "laundry", "shop", "assembly", "stock", "foyer"] },
	"ensuite": { "area": [3.4, 5.5, 11.0], "side": 1.7, "place": 0.6, "small": true,
			"from": ["main_bedroom", "bedroom", "hall"] },
	"closet": { "area": [2.6, 4.0, 9.0], "side": 1.5, "place": 0.5, "small": true,
			"from": ["main_bedroom", "bedroom", "hall", "foyer"] },
	"laundry": { "area": [3.6, 6.0, 12.0], "side": 1.7, "place": 0.9, "small": true,
			"from": ["kitchen", "hall", "family", "dining", "garage", "foyer"] },
	"office": { "area": [6.5, 10.0, 18.0], "side": 2.4, "place": 0.2,
			"from": ["hall", "living", "family", "dining", "shop", "assembly", "stock", "foyer"] },
	"storage": { "area": [3.0, 7.0, 24.0], "side": 1.6, "place": 0.7, "small": true,
			"from": ["hall", "kitchen", "laundry", "garage", "family", "living", "dining", "shop", "assembly", "stock", "office", "bath", "half_bath", "foyer"] },
	# Placed by GarageMaker, never by the plan.
	"garage": { "area": [15.0, 30.0, 52.0], "side": 3.0, "place": 0.2,
			"from": ["laundry", "kitchen", "hall", "family", "dining", "living", "sunroom", "storage", "office"] },
	"sunroom": { "area": [5.0, 12.0, 30.0], "side": 1.7, "place": 1.0,
			"from": ["living", "family", "kitchen", "dining", "hall", "main_bedroom"] },
	# Just inside the door of a flat.
	"entry": { "area": [2.0, 3.4, 10.0], "side": 1.2, "place": 0.5, "small": true,
			"from": ["hall"] },
	# Only in other buildings.
	"shop": { "area": [16.0, 90.0, 6000.0], "side": 3.5, "place": 0.0,
			"from": ["hall", "stock"] },
	"stock": { "area": [8.0, 28.0, 6000.0], "side": 2.6, "place": 1.0,
			"from": ["shop", "stock", "hall", "assembly"] },
	"assembly": { "area": [16.0, 90.0, 6000.0], "side": 3.5, "place": 0.0,
			"from": ["hall", "meeting"] },
	"meeting": { "area": [10.0, 26.0, 200.0], "side": 3.0, "place": 0.5,
			"from": ["hall", "shop", "assembly", "stock"] },
	"classroom": { "area": [20.0, 52.0, 300.0], "side": 4.5, "place": 0.5,
			"from": ["hall"] },
}

## What a floor holds: [room, smallest floor area that gets it]. The first few,
## at 0, are what every such floor must have.
const PROGRAMS := {
	# The only floor of a one-storey house.
	"only": [["living", 0], ["kitchen", 0], ["bath", 0], ["main_bedroom", 0], ["bedroom", 64], ["dining", 82],
			["bedroom", 98], ["laundry", 112], ["ensuite", 125], ["half_bath", 135], ["office", 145], ["bedroom", 165], ["family", 185], ["closet", 200]],
	# The ground floor when there are bedrooms upstairs.
	"ground": [["living", 0], ["kitchen", 0], ["half_bath", 40], ["dining", 44], ["laundry", 74], ["family", 88], ["office", 104], ["storage", 135]],
	"upper": [["main_bedroom", 0], ["bath", 0], ["bedroom", 36], ["bedroom", 56], ["closet", 72], ["ensuite", 84], ["bedroom", 94], ["office", 120], ["bedroom", 145]],
	# The floor above that one.
	"top": [["bedroom", 0], ["bath", 30], ["bedroom", 36], ["storage", 50], ["office", 60], ["closet", 72]],
}
## Added one by one when the rooms above would come out too big, as far as LIMITS
## allows.
const FILLERS := {
	"only": ["office", "bedroom", "storage", "closet", "sunroom"],
	"ground": ["office", "storage", "laundry", "sunroom", "family"],
	"upper": ["bedroom", "closet", "office", "storage", "bedroom"],
	"top": ["bedroom", "storage", "closet", "office"],
}
## The most of each kind of room in a whole house, on all its floors together, wings
## included. Only what is left when everything else is there becomes more storage.
const LIMITS := {
	"foyer": 1, "living": 1, "family": 1, "kitchen": 1, "dining": 1, "office": 1, "laundry": 1, "sunroom": 1,
	"main_bedroom": 1, "bedroom": 5, "bath": 2, "half_bath": 1, "ensuite": 1, "closet": 3, "storage": 2,
}
## In a one-storey house, these gather on one side and the bedrooms on the other.
const PUBLIC := ["living", "kitchen", "dining", "family", "laundry", "sunroom"]

# --- How rooms join up ---

## Rooms joined by a wide opening, without a door, wherever they touch. These
## also make the loops that give a way out when a zombie blocks one door.
const OPEN_BETWEEN := [["living", "dining"], ["dining", "kitchen"], ["kitchen", "family"], ["living", "family"], ["hall", "living"], ["foyer", "hall"], ["foyer", "living"],
		["entry", "living"]]
## Nobody walks through these to reach another room.
const DEAD_ENDS := ["bath", "half_bath", "ensuite", "closet", "garage", "storage"]
## Rooms an outside door may open into, and how wrong it is (0 is fine).
const OUTSIDE_DOOR := { "foyer": 0.0, "hall": 0.0, "living": 0.0, "kitchen": 5.0, "family": 3.0, "laundry": 3.0, "dining": 8.0, "sunroom": 0.0, "garage": 0.0,
		"shop": 0.0, "stock": 2.0, "assembly": 0.0 }
const WRONG_OUTSIDE_DOOR := 30.0
const OPENING_WIDTH := 1.5

# --- Halls and stairs ---

const HALL_WIDTH := 1.45
## How deep the foyer is, at least and at most, where the front door opens into the
## hall. With stairs it reaches to their foot.
const FOYER_DEPTH := Vector2(1.6, 2.8)
## How wrong a house without a foyer is.
const NO_FOYER := 10.0
## Stairs run straight along one side of the hall.
const STAIR_WIDTH := 1.1
const STAIR_LENGTH := 3.0
## Room to step off at both ends, and for a door beside each.
const LANDING := 1.4
## The same in houses too small for that.
const TIGHT_STAIR_LENGTH := 2.7
const TIGHT_LANDING := 1.1
## A side of the house this wide gets its own hall down the middle, with rooms
## on both sides.
const BRANCH_HALL_FROM := 5.6

# --- The outline ---

## Parts of the outline outside its main block become rooms of their own (a
## family room, a sunroom) from this size. Smaller ones widen the room beside them.
const WING_AREA := 6.0
const WING_SIDE := 1.7
## Main blocks smaller than this stay one open room.
const MIN_BLOCK := Vector2(4.6, 24.0) # side, area
## Wings bigger than this are cut into more rooms.
const HOUSE_WING_ROOM := 52.0

## How many layouts are drawn up for each floor before the best one is kept.
const TRIES := 36
## A layout this close to the rules is kept without trying more, once a few
## have been drawn.
const GOOD_ENOUGH := 14.0
const FEWEST_TRIES := 10
