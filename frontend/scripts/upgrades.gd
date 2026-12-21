class_name Upgrades
## The pool of between-wave upgrades. To add one, add a row and a match case.

const POOL: Array[Dictionary] = [
	{ "id": &"damage", "name": "Hollow points", "text": "+30% damage" },
	{ "id": &"fire_rate", "name": "Hair trigger", "text": "+20% fire rate" },
	{ "id": &"speed", "name": "Running shoes", "text": "+12% move speed" },
	{ "id": &"max_health", "name": "Body armor", "text": "+25 max health, heal 25" },
	{ "id": &"heal", "name": "Med kit", "text": "Heal 60" },
]


static func roll(rng: RandomNumberGenerator, count: int) -> Array[Dictionary]:
	var left := POOL.duplicate()
	var picks: Array[Dictionary] = []
	while picks.size() < count and not left.is_empty():
		picks.append(left.pop_at(rng.randi_range(0, left.size() - 1)))
	return picks


static func apply(id: StringName, player: Player) -> void:
	match id:
		&"damage":
			player.gun.damage *= 1.3
		&"fire_rate":
			player.gun.fire_interval /= 1.2
		&"speed":
			player.speed *= 1.12
		&"max_health":
			player.max_health += 25.0
			player.heal(25.0)
		&"heal":
			player.heal(60.0)
