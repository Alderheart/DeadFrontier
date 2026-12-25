class_name VitalBars
extends Control
## All four resources are best when full. Thirst measures remaining hydration.
const BARS := {
	"health": { "icon": preload("res://ui/field/health.svg"), "color": Color("e0a696") },
	"energy": { "icon": preload("res://ui/field/energy.svg"), "color": Color("c2cdbc") },
	"thirst": { "icon": preload("res://ui/field/thirst.svg"), "color": Color("a3c3cd") },
	"hunger": { "icon": preload("res://ui/field/hunger.svg"), "color": Color("d8c39b") },
}
const CELL := Vector2(48, 18)
const GAP := 3.0
const ALERT := Color("ff856e")
const FIELD_FONT := preload("res://ui/field/label.tres")

var player: Player
var _columns := 4


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	_columns = 2 if player and player.touch_mode else 4
	size = Vector2(_columns, BARS.size() / _columns) * (CELL + Vector2.ONE * GAP) - Vector2.ONE * GAP
	if _columns == 2:
		position = SettingsMenu.BUTTON_AT + Vector2(SettingsMenu.BUTTON_SIZE + 4, 3)
	else:
		position = Vector2(roundf((get_viewport_rect().size.x - size.x) / 2.0), Minimap.CORNER.y)
	queue_redraw()


func cell(id: String) -> Rect2:
	var index := BARS.keys().find(id)
	return Rect2(Vector2(index % _columns, index / _columns) * (CELL + Vector2.ONE * GAP), CELL)


func filled(id: String) -> float:
	return clampf(player.get(id) / player.get("max_" + id), 0.0, 1.0) if player else 0.0


static func tint_for(id: String, subject: Player) -> Color:
	var low: bool = float(subject.get(id)) <= 0.2 * subject.get("max_" + id)
	return ALERT if low or (id == "energy" and subject.is_tired()) else BARS[id].color


func _draw() -> void:
	if not player:
		return
	for id: String in BARS:
		var at := cell(id)
		var tint := tint_for(id, player)
		var fill := at
		fill.size.x = roundf(CELL.x * filled(id))
		draw_rect(at, Color("18201e52"))
		draw_rect(fill, Color(tint.darkened(0.37), 0.88))
		draw_rect(at.grow(-0.5), Color("161b19ad"), false)
		draw_rect(Rect2(fill.position + Vector2(0, CELL.y - 2), Vector2(fill.size.x, 2)), tint)
		var icon := Rect2(at.position + Vector2(3, 2), Vector2(13, 13))
		draw_texture_rect(BARS[id].icon, icon, false)
		var number := str(ceili(player.get(id)))
		var baseline := at.position + Vector2(16, 13)
		draw_string_outline(FIELD_FONT, baseline, number, HORIZONTAL_ALIGNMENT_CENTER, 30, 13, 3, Color("111410a0"))
		draw_string(FIELD_FONT, baseline, number, HORIZONTAL_ALIGNMENT_CENTER, 30, 13)
