extends RefCounted
const SAVE_PATH := "user://leech_profile.cfg"
var xp := 0.0
var level := 1
var points := 0
var run_blood := 0.0
var upgrades := {"grip": 0, "digestion": 0, "stealth": 0}
var persistent := true

func initialize(allow_persistence: bool = true) -> void:
	persistent = allow_persistence
	if not persistent: return
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) != OK: return
	xp = maxf(0,float(file.get_value("leech","xp",0.0)))
	level = maxi(1,int(file.get_value("leech","level",1)))
	points = maxi(0,int(file.get_value("leech","points",0)))
	for key in upgrades: upgrades[key] = clampi(int(file.get_value("upgrades",key,0)),0,5)

func threshold() -> float:
	return 10.0*level*(level+1)

func add_blood(amount: float) -> void:
	if amount <= 0 or not is_finite(amount): return
	run_blood += amount
	xp += amount
	while xp >= threshold():
		level += 1
		points += 1

func scale_value() -> float:
	return 0.4 + minf(run_blood/180.0,1.3)

func grip_multiplier() -> float:
	return 1.0 + int(upgrades.grip)*0.12

func feed_multiplier() -> float:
	return 1.0 + int(upgrades.digestion)*0.2

func notice_multiplier() -> float:
	return 1.0/(1.0+int(upgrades.stealth)*0.35)

func purchase(key: String) -> bool:
	if not upgrades.has(key) or points < 1 or int(upgrades[key]) >= 5: return false
	upgrades[key] = int(upgrades[key])+1
	points -= 1
	save_profile()
	return true

func save_profile() -> void:
	if not persistent: return
	var file := ConfigFile.new()
	file.set_value("leech","xp",xp)
	file.set_value("leech","level",level)
	file.set_value("leech","points",points)
	for key in upgrades: file.set_value("upgrades",key,upgrades[key])
	file.save(SAVE_PATH)
