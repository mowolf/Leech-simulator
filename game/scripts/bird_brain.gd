extends RefCounted
## Detection deliberately uses player crawling, never camera, rain, or host motion.
enum State { PATROL, WATCHING, DIVING, RETREAT }
var state: State = State.PATROL
var attention := 0.0
var still_time := 0.0
var dive_time := 0.0
var retreat_time := 0.0

func advance(dt: float, moving: bool, in_range: bool) -> bool:
	if state == State.RETREAT:
		retreat_time += dt
		if retreat_time > 4.0:
			state = State.PATROL
			attention = 0.0
			still_time = 0.0
		return false
	if not in_range:
		attention = maxf(0.0, attention - dt * 2.0)
		if state != State.PATROL: retreat()
		return false
	if moving:
		still_time = 0.0
		attention += dt
	else:
		still_time += dt
		attention = maxf(0.0, attention - dt * 2.0)
	if state == State.PATROL and moving:
		state = State.WATCHING
	if (state == State.WATCHING or state == State.DIVING) and still_time >= 0.65:
		retreat()
		return false
	if state == State.WATCHING and attention >= 1.8:
		state = State.DIVING
		dive_time = 0.0
		return false
	if state == State.DIVING:
		dive_time += dt
		# A full warning plus a visible swoop gives the player time to stop.
		return dive_time >= 1.25 and moving
	return false

func retreat() -> void:
	state = State.RETREAT
	retreat_time = 0.0
	attention = 0.0
	dive_time = 0.0
