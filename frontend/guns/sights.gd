class_name Sights
extends RefCounted
## Where the sights of each gun are, so that the player can look down them: the gun is
## then held so that the line over its sights runs down the middle of the screen, which
## is where shots go.
##
## The numbers are in the millimeters that tools/held_models.gd builds the guns in: the
## first goes back from the web of the hand, and the second up. When a gun is built
## differently there, change them here too.

## A millimeter, as large as things are held.
const MM := 0.001 * PlayerModel.HELD_SCALE
## Where a pistol's and a rifle's zero is, from the right wrist, with the hand pointing
## forward.
const PISTOL_AT := Vector3(0.006, 0.034, -0.040)
const RIFLE_AT := Vector3(-0.014, 0.030, -0.070)
## For each model in PlayerModel.WEAPONS: "rear" and "front" are where the line of sight
## passes the two sights, and "away" is how far the rear one is from the eyes, in the size
## of the skeleton. The rifle's rear sight is a leaf without an open notch, so the eye
## looks just over it, at the bead in front.
const PLACES := {
	"bobcat": { "at": PISTOL_AT, "rear": Vector2(-13, 32.2), "front": Vector2(-98, 31.5), "away": 0.36 },
	"g19": { "at": PISTOL_AT, "rear": Vector2(6, 40.8), "front": Vector2(-149, 40.5), "away": 0.36 },
	"m1911": { "at": PISTOL_AT, "rear": Vector2(-21, 55.6), "front": Vector2(-181, 54.5), "away": 0.36 },
	"ruger1022": { "at": RIFLE_AT, "rear": Vector2(-248, 64.0), "front": Vector2(-634, 60.0), "away": 0.5 },
}


## Where the right wrist is then, seen from the eyes.
static func wrist(weapon: String) -> Transform3D:
	var place: Dictionary = PLACES[weapon]
	var rear := Vector3(0, place.rear.y, place.rear.x) * MM
	var front := Vector3(0, place.front.y, place.front.x) * MM
	var turned := Basis(Quaternion((front - rear).normalized(), Vector3.FORWARD))
	# From the zero of the gun to the wrist. The hand hangs at rest, and points forward here.
	var gun := Transform3D(turned, Vector3(0, 0, -place.away) - turned * rear)
	return gun * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), -place.at)
