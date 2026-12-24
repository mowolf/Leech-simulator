extends RefCounted
## Two layers of growth: a run (levels, mutations, size) and a bloodline that survives death.
const SAVE_PATH := "user://leech_profile.cfg"
const SAVE_VERSION := 2

## Blood needed to reach each size tier, and the leech scale at that point.
const TIER_BLOOD: Array[float] = [0.0, 70.0, 330.0, 1000.0, 2400.0, 4800.0]
const TIER_SCALE: Array[float] = [0.4, 0.55, 0.75, 1.0, 1.3, 1.6]
const TIER_NAMES: Array[String] = ["SPECK", "NIBBLER", "BLOODSUCKER", "SWAMP TERROR", "JUNGLE MENACE", "APEX LEECH"]

## Permanent upgrades, bought with DNA between runs.
const META := {
	"skin": {"name": "Thick Skin", "text": "+12 max health", "max": 5, "cost": 20},
	"fangs": {"name": "Sharp Fangs", "text": "+10% damage", "max": 5, "cost": 20},
	"grip": {"name": "Elastic Body", "text": "+8% reach and lunge", "max": 5, "cost": 20},
	"digestion": {"name": "Hungry Gut", "text": "+15% feeding speed", "max": 5, "cost": 20},
	"scent": {"name": "Blood Scent", "text": "+20% pickup range", "max": 5, "cost": 15},
	"stealth": {"name": "Quiet Skin", "text": "Hunters notice you later", "max": 5, "cost": 15},
	"wisdom": {"name": "Old Instincts", "text": "+8% experience", "max": 5, "cost": 25},
	"egg": {"name": "Second Helping", "text": "Get spat out once per run", "max": 2, "cost": 150},
}

## Mutations picked on level-up. They last for one run.
const MUTATIONS := {
	"spit": {"name": "Blood Spit", "text": ["Fires blood at the nearest pest", "+1 shot", "Faster, stronger", "+1 shot", "+2 shots, piercing"], "weapon": true},
	"slime": {"name": "Toxic Slime", "text": ["Leave burning slime behind you", "Bigger puddles", "Stronger poison", "Lasts longer", "Huge puddles"], "weapon": true},
	"whip": {"name": "Tail Whip", "text": ["Lash everything around you", "Wider lash", "Faster lash", "Harder lash", "Double damage"], "weapon": true},
	"brood": {"name": "Leechlings", "text": ["2 babies circle and bite", "+1 baby", "Faster babies", "+1 baby", "+2 babies"], "weapon": true},
	"storm": {"name": "Monsoon Bolt", "text": ["Lightning strikes a pest", "+1 bolt", "Bigger blast", "+1 bolt", "+2 bolts"], "weapon": true},
	"muscle": {"name": "Spring Muscle", "text": ["+15% speed and lunge"], "weapon": false},
	"gut": {"name": "Bottomless Gut", "text": ["+25% feeding speed"], "weapon": false},
	"hide": {"name": "Rubber Hide", "text": ["+20 max health and heal 40"], "weapon": false},
	"regrow": {"name": "Regrowth", "text": ["+1 health per second"], "weapon": false},
	"magnet": {"name": "Blood Magnet", "text": ["+35% pickup range"], "weapon": false},
	"camo": {"name": "Leaf Camouflage", "text": ["Hunters strike more slowly"], "weapon": false},
}
const MUTATION_MAX := 5

var persistent := true
# Bloodline (saved).
var xp := 0.0
var level := 1
var dna := 0
var best_time := 0.0
var wins := 0
var music := true
var sound := true
var upgrades := {}
# Run (reset every game).
var run_level := 1
var run_xp := 0.0
var run_blood := 0.0
var kills := 0
var pending := 0
var mutations := {}
var revives := 0
var banked_xp := 0.0
var banked_dna := 0

func _init() -> void:
	for key in META: upgrades[key] = 0

func initialize(allow_persistence: bool = true) -> void:
	persistent = allow_persistence
	if persistent: load_profile()
	start_run()

func load_profile() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) != OK: return
	xp = maxf(0, float(file.get_value("leech", "xp", 0.0)))
	level = maxi(1, int(file.get_value("leech", "level", 1)))
	for key in upgrades:
		upgrades[key] = clampi(int(file.get_value("upgrades", key, 0)), 0, int(META[key].max))
	if int(file.get_value("leech", "version", 1)) < SAVE_VERSION:
		# Version 1 stored unspent evolution points; each becomes one first-rank upgrade of DNA.
		dna = maxi(0, int(file.get_value("leech", "points", 0))) * 20
		xp = maxf(xp, floor_xp(level))
	else:
		dna = maxi(0, int(file.get_value("leech", "dna", 0)))
	best_time = float(file.get_value("leech", "best_time", 0.0))
	wins = int(file.get_value("leech", "wins", 0))
	music = bool(file.get_value("options", "music", true))
	sound = bool(file.get_value("options", "sound", true))

func save_profile() -> void:
	if not persistent: return
	var file := ConfigFile.new()
	file.set_value("leech", "version", SAVE_VERSION)
	file.set_value("leech", "xp", xp)
	file.set_value("leech", "level", level)
	file.set_value("leech", "dna", dna)
	file.set_value("leech", "best_time", best_time)
	file.set_value("leech", "wins", wins)
	file.set_value("options", "music", music)
	file.set_value("options", "sound", sound)
	for key in upgrades: file.set_value("upgrades", key, upgrades[key])
	file.save(SAVE_PATH)

func start_run() -> void:
	run_level = 1
	run_xp = 0
	run_blood = 0
	kills = 0
	pending = 0
	banked_xp = 0
	banked_dna = 0
	revives = int(upgrades.egg)
	mutations = {"spit": 1}

# --- Bloodline ---------------------------------------------------------------
func floor_xp(for_level: int) -> float:
	return 150.0 * (for_level - 1) * for_level

func threshold() -> float:
	return floor_xp(level + 1)

func run_dna(time: float) -> int:
	return int(run_blood * 0.012 + time * 0.15 + kills * 0.04)

## Safe to call repeatedly (backgrounding, death, victory): only new progress is added.
func bank(time: float, bonus: int = 0) -> void:
	var earned := run_dna(time) + bonus
	dna += maxi(0, earned - banked_dna)
	banked_dna = maxi(banked_dna, earned)
	xp += maxf(0, run_blood - banked_xp)
	banked_xp = maxf(banked_xp, run_blood)
	while xp >= threshold(): level += 1
	best_time = maxf(best_time, time)
	save_profile()

func cost(key: String) -> int:
	var rank := int(upgrades[key]) + 1
	return int(META[key].cost) * rank * (rank + 1) / 2

func can_buy(key: String) -> bool:
	return upgrades.has(key) and int(upgrades[key]) < int(META[key].max) and dna >= cost(key)

func purchase(key: String) -> bool:
	if not can_buy(key): return false
	dna -= cost(key)
	upgrades[key] = int(upgrades[key]) + 1
	save_profile()
	return true

# --- Run ---------------------------------------------------------------------
func next_xp() -> float:
	return 10.0 + run_level * 7.0 + pow(run_level, 2.15) * 1.25

func add_blood(amount: float) -> void:
	if amount <= 0 or not is_finite(amount): return
	run_blood += amount
	run_xp += amount * (1.0 + int(upgrades.wisdom) * 0.08)
	while run_xp >= next_xp():
		run_xp -= next_xp()
		run_level += 1
		pending += 1

func tier() -> int:
	var result := 0
	for i in range(TIER_BLOOD.size()):
		if run_blood >= TIER_BLOOD[i]: result = i
	return result

func tier_progress() -> float:
	var t := tier()
	if t >= TIER_BLOOD.size() - 1: return 1.0
	return inverse_lerp(TIER_BLOOD[t], TIER_BLOOD[t + 1], run_blood)

func scale_value() -> float:
	var t := tier()
	if t >= TIER_SCALE.size() - 1: return TIER_SCALE[-1]
	return lerpf(TIER_SCALE[t], TIER_SCALE[t + 1], tier_progress())

func mutation(key: String) -> int:
	return int(mutations.get(key, 0))

func mutation_text(key: String) -> String:
	var lines: Array = MUTATIONS[key].text
	return lines[mini(mutation(key), lines.size() - 1)]

func offer(rng: RandomNumberGenerator) -> Array[String]:
	var pool: Array[String] = []
	for key in MUTATIONS:
		if mutation(key) < MUTATION_MAX: pool.append(key)
	var result: Array[String] = []
	while result.size() < 3 and not pool.is_empty():
		result.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return result

func mutate(key: String) -> void:
	pending = maxi(0, pending - 1)
	if MUTATIONS.has(key): mutations[key] = mini(MUTATION_MAX, mutation(key) + 1)

func max_health() -> float:
	return 80.0 + int(upgrades.skin) * 12.0 + (level - 1) * 2.0 + mutation("hide") * 20.0
func damage_multiplier() -> float:
	return (1.0 + int(upgrades.fangs) * 0.10) * (1.0 + (level - 1) * 0.02)
func grip_multiplier() -> float:
	return (1.0 + int(upgrades.grip) * 0.08) * (1.0 + mutation("muscle") * 0.15)
func feed_multiplier() -> float:
	return (1.0 + int(upgrades.digestion) * 0.15) * (1.0 + mutation("gut") * 0.25)
func pickup_multiplier() -> float:
	return (1.0 + int(upgrades.scent) * 0.2) * (1.0 + mutation("magnet") * 0.35)
func notice_multiplier() -> float:
	return 1.0 / ((1.0 + int(upgrades.stealth) * 0.12) * (1.0 + mutation("camo") * 0.12))
