class_name VitalBars
extends Control
## The player's health, energy, thirst and hunger at the top middle of the screen,
## in the pixel art of the other controls. All four are best when full.

const PIXEL := TouchControls.PIXEL
## In the order they are shown. The icons are made by tools/make_controls.gd.
const BARS := {
	"health": { "icon": preload("res://ui/vital_health.png"), "color": Color("e0483f") },
	"energy": { "icon": preload("res://ui/vital_energy.png"), "color": Color("f0b93c") },
	"thirst": { "icon": preload("res://ui/vital_thirst.png"), "color": Color("4fa8e8") },
	"hunger": { "icon": preload("res://ui/vital_hunger.png"), "color": Color("c47a45") },
}
## One bar with its icon, which covers the bar's left end.
const CELL := Vector2(84, 22)
const ICON := 22.0
const BAR_LEFT := 16.0
const BAR_HEIGHT := 12.0
const GAP := Vector2(10, 4)
const TOP := 14.0
const BACK := Color(0.08, 0.09, 0.1, 0.65)
const OUTLINE := Color("14161a")
## How faint the energy bar is while the player is too tired to sprint.
const TIRED_ALPHA := 0.5

var player: Player

@onready var _gun_panel: Control = $"../GunPanel"


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	# Four in a row on a phone. Screens that are less wide have the gun panel in
	# the way, and get two rows of two.
	var middle := get_viewport_rect().size.x / 2.0
	var columns := BARS.size()
	if middle - _width(columns) / 2.0 < _gun_panel.get_rect().end.x:
		columns = 2
	var rows := ceili(float(BARS.size()) / columns)
	size = Vector2(_width(columns), rows * CELL.y + (rows - 1) * GAP.y)
	position = Vector2(roundf(middle - size.x / 2.0), TOP)
	queue_redraw()


func _width(columns: int) -> float:
	return columns * CELL.x + (columns - 1) * GAP.x


## Where a bar and its icon are, inside this control.
func cell(id: String) -> Rect2:
	var columns := roundi((size.x + GAP.x) / (CELL.x + GAP.x))
	var index := BARS.keys().find(id)
	return Rect2(Vector2(index % columns, index / columns) * (CELL + GAP), CELL)


## How much of a bar is filled, from 0 to 1.
func filled(id: String) -> float:
	return clampf(player.get(id) / player.get("max_" + id), 0.0, 1.0) if player else 0.0


func _draw() -> void:
	if player == null:
		return
	for id: String in BARS:
		var at := cell(id)
		var bar := Rect2(at.position + Vector2(BAR_LEFT, (CELL.y - BAR_HEIGHT) / 2.0), Vector2(CELL.x - BAR_LEFT, BAR_HEIGHT))
		draw_rect(bar, OUTLINE)
		var inside := bar.grow(-PIXEL)
		draw_rect(inside, BACK)
		var color: Color = BARS[id].color
		if id == "energy" and player.is_tired():
			color.a = TIRED_ALPHA
		# In whole pixels of the art. The icon hides the first few, so they do not count,
		# and the last one goes only when nothing at all is left.
		var hidden := ICON - BAR_LEFT - PIXEL
		var fill := inside
		fill.size.x = ceilf((inside.size.x - hidden) * filled(id) / PIXEL) * PIXEL
		if fill.size.x > 0.0:
			fill.size.x += hidden
			draw_rect(fill, color)
			draw_rect(Rect2(fill.position, Vector2(fill.size.x, PIXEL)), color.lightened(0.3))
			draw_rect(Rect2(fill.position + Vector2(0, fill.size.y - PIXEL), Vector2(fill.size.x, PIXEL)), color.darkened(0.25))
		draw_texture_rect(BARS[id].icon, Rect2(at.position, Vector2.ONE * ICON), false)
