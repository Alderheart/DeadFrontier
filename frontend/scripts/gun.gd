class_name Gun
extends Resource
## One kind of gun. To add another, make a new .tres file in guns/.

@export var name := ""
@export var icon: Texture2D
@export var damage := 15.0
@export var fire_interval := 0.22
@export var magazine_size := 12
@export var reload_time := 1.2
## Zombies this close, in meters, hear it fire.
@export var hearing_range := 25.0
## How fast a kill throws the body back, in meters a second. A pistol nudges it
## over; something like a shotgun would want about 12.
@export var knockback := 5.0
