class_name FlatRules
## The rules blocks of flats are laid out by. FlatPlan reads them, and
## docs/apartments.md explains them in plain words. Sizes are real meters, as in
## HouseRules.
##
## What makes a building look like apartments is that things repeat: one hallway,
## the same few homes over and over along it, each the mirror image of the next,
## and the same floor stacked on itself.

## Smaller buildings than this have one home on each floor, beside the stairs, like
## a two-flat in Chicago. Their rooms follow the rules for one-floor houses.
const ONE_HOME_BELOW := 200.0

## The hallway every home opens onto.
const HALL := 1.8
## A row of homes is at least this deep, and at least HOMES_BOTH_SIDES when there
## is one on each side of the hallway. Thinner buildings have homes on one side only.
const ROW := 3.2
const HOMES_BOTH_SIDES := 4.4
## A part of a building this deep has two hallways, with shared rooms between them:
## homes there would have no windows.
const TWO_HALLS_FROM := 22.6
const OUTER_ROW := 8.0
## Parts of the outline smaller than this only widen the rooms beside them.
const PART_SIDE := 5.0
const PART_AREA := 45.0

## The standard homes, which repeat exactly: [narrowest, usual, widest] along the
## hallway. A building uses one or the other throughout.
const ONE_BEDROOM := [6.5, 7.3, 8.6]
const TWO_BEDROOMS := [9.8, 10.8, 12.6]
## The same in rows too shallow for rooms behind each other.
const SHALLOW := [8.6, 9.4, 11.0]
const DEEP_ROW := 5.6
## How many buildings have two-bedroom homes as their standard.
const FAMILY_CHANCE := 0.35
## What does not divide evenly goes to the homes at the ends of the building,
## which may be this narrow or wide.
const END_HOME := Vector2(6.4, 14.0)
## In very long buildings homes get wider instead of more, to keep the game quick.
const MOST_HOMES := 16

## Inside a home. The entry, bath, closet and kitchen are by the hallway, where
## there are no windows; the living room and bedrooms are at the outside wall.
const ENTRY := 1.35
const BATH := 1.9
const CLOSET := 1.5
const BY_HALL := Vector2(2.4, 3.2)
const BEDROOM := Vector2(2.7, 4.2)
const MAIN_BEDROOM := Vector2(3.0, 4.6)
const TWO_BEDROOMS_FROM := 9.6

## The way in from the front door, and from other doors.
const LOBBY := 2.4
const EXIT := 1.6
## A shorter building has no hallway to its other doors; they are a home's own.
const EXITS_FROM := 24.0
## Shared rooms, on the ground floor and above it.
const SHARED := ["laundry", "storage"]

## Which windows each kind of room gets: the kind, how wide it is, and how much
## wall each one takes. In world units, like all windows.
const WINDOWS := {
	"living": ["wide", 3.0, 6.5],
	"bedroom": ["sash", 1.6, 4.2],
	"main_bedroom": ["sash", 1.6, 4.2],
	"kitchen": ["sash", 1.6, 5.0],
	"family": ["wide", 3.0, 6.5],
	"office": ["sash", 1.6, 4.2],
	"sunroom": ["wide", 3.0, 4.0],
	"dining": ["sash", 1.6, 4.2],
	"hall": ["sash", 1.6, 4.2],
	"bath": ["small", 1.0, 6.0],
	"ensuite": ["small", 1.0, 6.0],
	"laundry": ["small", 1.0, 4.0],
	# The laundry is storage upstairs, and its windows go on up.
	"storage": ["small", 1.0, 4.0],
}
## Kept free beside a window: corners, other rooms' walls and doorways.
const WINDOW_MARGIN := 0.4
