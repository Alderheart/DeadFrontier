class_name Condition
extends RefCounted
## What keeps a player going: the health of each part of the body, energy, thirst and
## hunger, and how they run down and come back. The phone and the game server both run
## it. It knows nothing of the screen.

## Each has a value and a maximum by these names, and all are best when full: at 0
## thirst the player is parched.
const VITALS: Array[String] = ["health", "energy", "thirst", "hunger"]

## How far the phone's energy may be from the game server's.
const ENERGY_OFF := 12.0

var body := BodyHealth.new()
var max_energy := 100.0
## Energy per second, used while sprinting and won back otherwise.
var sprint_cost := 25.0
var energy_recovery := 20.0
## Seconds after a sprint or a swing before energy starts coming back.
var recovery_delay := 0.6
## Having run out, the player cannot sprint or swing a weapon again until this much is back.
var tired_until := 25.0
## How much thirst and hunger go down in a minute. For now nothing happens when they
## run out, and nothing fills them. With a backend, backend/vitals.json sets these
## and the four maximums.
var max_thirst := 100.0
var thirst_loss := 4.0
var max_hunger := 100.0
var hunger_loss := 2.5

var energy := 100.0
var thirst := 100.0
var hunger := 100.0
## True from running out of energy until enough is back to sprint again.
var tired := false
var _recovery_wait := 0.0


func is_alive() -> bool:
	return body.total() > 0.0


func can_sprint() -> bool:
	return body.keeps("sprint") > 0.0 and not tired


## Some time passes, spent sprinting, swinging a weapon or neither.
func pass_time(delta: float, sprinting: bool, swinging: bool) -> void:
	thirst = maxf(thirst - thirst_loss * delta / 60.0, 0.0)
	hunger = maxf(hunger - hunger_loss * delta / 60.0, 0.0)
	if sprinting:
		energy = maxf(energy - sprint_cost * delta, 0.0)
		tired = energy == 0.0
		_recovery_wait = recovery_delay
	elif swinging:
		_recovery_wait = recovery_delay
	elif _recovery_wait > 0.0:
		_recovery_wait -= delta
	else:
		energy = minf(energy + energy_recovery * delta, max_energy)
		if energy >= tired_until:
			tired = false


## Takes energy all at once. The last of it can be spent on a swing that costs
## more, and then the player is tired.
func use_energy(amount: float) -> void:
	energy = maxf(energy - amount, 0.0)
	tired = tired or energy == 0.0
	_recovery_wait = recovery_delay


## Takes the backend's maximums and rates, and then the values saved there. Whatever
## is missing stays as it is or starts full, and so does everything after a death.
func use(rules: Dictionary, saved: Dictionary) -> void:
	body.use_rules(rules.get("health", {}))
	body.restore(saved.get("health"))
	# Something else than parts was saved before health had them.
	var alive: bool = saved.get("health") is Dictionary and BodyHealth.VITAL_PARTS.all(func(part: String) -> bool: return saved.health.get(part) is float and saved.health[part] > 0.0)
	for id in VITALS.slice(1):
		var rule: Dictionary = rules.get(id, {})
		set("max_" + id, rule.get("max", get("max_" + id)))
		if rule.has("loss_per_minute"):
			set(id + "_loss", rule.loss_per_minute)
		var most: float = get("max_" + id)
		var value: Variant = saved.get(id)
		set(id, clampf(value, 0.0, most) if alive and (value is float or value is int) else most)
	tired = energy == 0.0


## Takes over what the game server says, which was a moment ago. Energy changes so fast
## that only a real difference counts.
func follow(told: Dictionary) -> void:
	thirst = told.thirst
	hunger = told.hunger
	if absf(told.energy - energy) > ENERGY_OFF:
		energy = told.energy
		tired = told.tired


## The current values, as the backend keeps them.
func values() -> Dictionary:
	var found := {"health": body.left.duplicate()}
	for id in VITALS.slice(1):
		found[id] = get(id)
	return found
