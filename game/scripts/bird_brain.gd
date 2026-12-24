extends RefCounted
## Bird attack timing. A shadow tracks movement, locks, then strikes. Dodge the lock or freeze early.
enum State { AWAY, STALK, LOCK, STRIKE, RETREAT }
const STALK_TIME := 2.4
const LOCK_TIME := 0.75
const STRIKE_TIME := 0.22
const FREEZE_TIME := 0.9
var state: State = State.AWAY
var clock := 0.0
var still := 0.0

func begin() -> void:
	go(State.STALK)
	still = 0.0

func go(next: State) -> void:
	state = next
	clock = 0.0

## Returns true exactly once, on the tick the beak lands.
func advance(dt: float, moving: bool) -> bool:
	clock += dt
	match state:
		State.STALK:
			still = 0.0 if moving else still + dt
			if still >= FREEZE_TIME: go(State.RETREAT)
			elif clock >= STALK_TIME: go(State.LOCK)
		State.LOCK:
			if clock >= LOCK_TIME: go(State.STRIKE)
		State.STRIKE:
			if clock >= STRIKE_TIME:
				go(State.RETREAT)
				return true
		State.RETREAT:
			if clock >= 2.0: go(State.AWAY)
	return false
