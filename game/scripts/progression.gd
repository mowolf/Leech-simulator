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

## A rank 5 weapon plus its partner passive offers one final form.
const EVOLUTIONS := {
	"spit": {"name": "Blood Monsoon", "needs": "magnet", "text": "Piercing blood in every direction"},
	"slime": {"name": "Living Swamp", "needs": "regrow", "text": "Vast slime that also heals you"},
	"whip": {"name": "Cyclone Tail", "needs": "muscle", "text": "Endless lashing that drags pests in"},
	"brood": {"name": "Leech Legion", "needs": "hide", "text": "Ten furious babies in two rings"},
	"storm": {"name": "Wrath of the Monsoon", "needs": "camo", "text": "Ten bolts at a time"},
}

## Playable leeches. Each starts with its own weapon; feats unlock them.
const BREEDS := {
	"common": {"name": "Common Leech", "weapon": "spit", "text": "Balanced. Spits blood.", "color": Color("f24d73"), "feat": ""},
	"mud": {"name": "Mud Leech", "weapon": "slime", "text": "+30 health. Leaves toxic slime.", "color": Color("c98a3d"), "feat": "escapes", "health": 30.0},
	"tiger": {"name": "Tiger Leech", "weapon": "whip", "text": "+20% speed. Lashes with its tail.", "color": Color("ff8a1f"), "feat": "combo", "speed": 0.2},
	"brood": {"name": "Brood Mother", "weapon": "brood", "text": "+25% feeding. Never alone.", "color": Color("c46bff"), "feat": "king", "feed": 0.25},
	"storm": {"name": "Storm Leech", "weapon": "storm", "text": "+25% damage. -15 health.", "color": Color("43c7ff"), "feat": "win", "damage": 0.25, "health": -15.0},
}

const FEATS := {
	"frog": {"name": "Revenge", "text": "Drain a bullfrog", "dna": 20},
	"escapes": {"name": "Too Chewy", "text": "Escape 3 mouths in one run", "dna": 25},
	"combo": {"name": "Feeding Frenzy", "text": "Reach a 60 combo", "dna": 30},
	"gold": {"name": "Gold Digger", "text": "Catch 4 golden beetles in one run", "dna": 30},
	"human": {"name": "Tourist Trap", "text": "Drain a human", "dna": 35},
	"king": {"name": "Regicide", "text": "Drain King Croak", "dna": 40},
	"apex": {"name": "Top of the Chain", "text": "Become an Apex Leech", "dna": 40},
	"evolve": {"name": "Final Form", "text": "Evolve a weapon", "dna": 50},
	"mega": {"name": "Rampage", "text": "Devour 40 pests in one Mega", "dna": 40},
	"bigcombo": {"name": "Unstoppable", "text": "Reach a 200 combo", "dna": 75},
	"win": {"name": "Swamp Royalty", "text": "Drain Old Mudjaw", "dna": 100},
	"endless": {"name": "Eternal Hunger", "text": "Survive for 8:00", "dna": 120},
}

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
var feats := {}
var breed := "common"
# Run (reset every game).
var run_level := 1
var run_xp := 0.0
var run_blood := 0.0
var kills := 0
var pending := 0
var mutations := {}
var revives := 0
var bonus_dna := 0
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
	for key in FEATS:
		if bool(file.get_value("feats", key, false)): feats[key] = true
	breed = str(file.get_value("leech", "breed", "common"))
	if not BREEDS.has(breed) or not unlocked(breed): breed = "common"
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
	for key in feats: file.set_value("feats", key, true)
	file.set_value("leech", "breed", breed)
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
	bonus_dna = 0
	mutations = {str(BREEDS[breed].weapon): 1}

# --- Bloodline ---------------------------------------------------------------
func floor_xp(for_level: int) -> float:
	return 150.0 * (for_level - 1) * for_level

func threshold() -> float:
	return floor_xp(level + 1)

func run_dna(time: float) -> int:
	return int(run_blood * 0.008 + time * 0.15 + kills * 0.04) + bonus_dna

## Safe to call repeatedly (backgrounding, death, victory): only new progress is added.
func bank(time: float) -> void:
	var earned := run_dna(time)
	dna += maxi(0, earned - banked_dna)
	banked_dna = maxi(banked_dna, earned)
	xp += maxf(0, run_blood - banked_xp)
	banked_xp = maxf(banked_xp, run_blood)
	while xp >= threshold(): level += 1
	best_time = maxf(best_time, time)
	save_profile()

func unlocked(key: String) -> bool:
	return str(BREEDS[key].feat) == "" or feats.has(BREEDS[key].feat)

## True only the first time a feat is achieved, ever.
func earn(key: String) -> bool:
	if feats.has(key): return false
	feats[key] = true
	dna += int(FEATS[key].dna)
	save_profile()
	return true

func perk(key: String) -> float: return float(BREEDS[breed].get(key, 0.0))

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
	return 10.0 + run_level * 7.0 + pow(run_level, 2.3) * 1.25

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

func evolved(key: String) -> bool: return mutations.has("evo_" + key)

func evolution_ready(key: String) -> bool:
	return EVOLUTIONS.has(key) and mutation(key) >= MUTATION_MAX and mutation(EVOLUTIONS[key].needs) > 0 and not evolved(key)

## Everything a card shows. Evolutions use keys such as "evo_spit".
func card(key: String) -> Dictionary:
	if key.begins_with("evo_"):
		var evolution: Dictionary = EVOLUTIONS[key.trim_prefix("evo_")]
		return {"icon": key.trim_prefix("evo_"), "name": evolution.name, "text": evolution.text, "tag": "EVOLUTION!", "hint": "", "style": "evolution"}
	var hint := ""
	for weapon in EVOLUTIONS:
		var partner: String = EVOLUTIONS[weapon].needs
		if evolved(weapon): continue
		if key == weapon: hint = "Evolves with %s" % MUTATIONS[partner].name
		elif key == partner and mutation(weapon) > 0: hint = "Evolves %s" % MUTATIONS[weapon].name
	return {"icon": key, "name": MUTATIONS[key].name, "text": mutation_text(key), "tag": "NEW!" if mutation(key) == 0 else "RANK %d" % (mutation(key) + 1),
		"hint": hint, "style": "weapon" if MUTATIONS[key].weapon else "passive"}

func mutation_text(key: String) -> String:
	var lines: Array = MUTATIONS[key].text
	return lines[mini(mutation(key), lines.size() - 1)]

func offer(rng: RandomNumberGenerator) -> Array[String]:
	var result: Array[String] = []
	for key in EVOLUTIONS:
		if evolution_ready(key) and result.size() < 3: result.append("evo_" + key)
	# Mutations you already own turn up more often, so builds come together.
	var pool: Array[String] = []
	for key in MUTATIONS:
		if mutation(key) < MUTATION_MAX:
			for i in range(3 if mutation(key) > 0 else 1): pool.append(key)
	while result.size() < 3 and not pool.is_empty():
		var key: String = pool[rng.randi_range(0, pool.size() - 1)]
		result.append(key)
		pool = pool.filter(func(other): return other != key)
	return result

## Treasure upgrades what you own, and always takes a waiting evolution first.
func treasure(rng: RandomNumberGenerator) -> String:
	var pool: Array[String] = []
	for key in EVOLUTIONS:
		if evolution_ready(key): return "evo_" + key
	for key in MUTATIONS:
		if mutation(key) > 0 and mutation(key) < MUTATION_MAX: pool.append(key)
	if pool.is_empty(): pool.assign(offer(rng))
	return "" if pool.is_empty() else pool[rng.randi_range(0, pool.size() - 1)]

func mutate(key: String, from_level: bool = true) -> void:
	if from_level: pending = maxi(0, pending - 1)
	if key.begins_with("evo_"): mutations[key] = 1
	if MUTATIONS.has(key): mutations[key] = mini(MUTATION_MAX, mutation(key) + 1)

func max_health() -> float:
	return 80.0 + int(upgrades.skin) * 12.0 + (level - 1) * 2.0 + mutation("hide") * 20.0 + perk("health")
func damage_multiplier() -> float:
	return (1.0 + int(upgrades.fangs) * 0.10) * (1.0 + (level - 1) * 0.02) * (1.0 + perk("damage"))
func grip_multiplier() -> float:
	return (1.0 + int(upgrades.grip) * 0.08) * (1.0 + mutation("muscle") * 0.15) * (1.0 + perk("speed"))
func feed_multiplier() -> float:
	return (1.0 + int(upgrades.digestion) * 0.15) * (1.0 + mutation("gut") * 0.25) * (1.0 + perk("feed"))
func pickup_multiplier() -> float:
	return (1.0 + int(upgrades.scent) * 0.2) * (1.0 + mutation("magnet") * 0.35)
func notice_multiplier() -> float:
	return 1.0 / ((1.0 + int(upgrades.stealth) * 0.12) * (1.0 + mutation("camo") * 0.12))
