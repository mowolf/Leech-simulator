extends RefCounted
## The food chain. Everything above your tier hunts or shrugs you off; everything below is lunch.
const Shapes = preload("res://scripts/shapes.gd")

## tier: size tier needed to feed. blood: meal size. hunts: swallows leeches below its tier.
const ANIMALS := {
	"snail": {"name": "SNAIL", "tier": 0, "blood": 14.0, "speed": 0.05},
	"gecko": {"name": "GECKO", "tier": 1, "blood": 28.0, "speed": 0.35},
	"rat": {"name": "JUNGLE RAT", "tier": 1, "blood": 38.0, "speed": 0.45},
	"frog": {"name": "BULLFROG", "tier": 2, "blood": 55.0, "speed": 0.55, "hunts": true, "notice": 2.6, "range": 1.15, "windup": 0.8, "strike": 0.16, "width": 0.13, "taps": 5, "hop": true, "tongue": true, "sound": "frog"},
	"turtle": {"name": "TURTLE", "tier": 2, "blood": 75.0, "speed": 0.12},
	"snake": {"name": "PIT VIPER", "tier": 3, "blood": 100.0, "speed": 0.85, "hunts": true, "notice": 3.6, "range": 1.5, "windup": 0.7, "strike": 0.2, "width": 0.18, "taps": 7, "sound": "hiss"},
	"monkey": {"name": "MACAQUE", "tier": 3, "blood": 110.0, "speed": 0.6, "flicks": 0.16},
	"pig": {"name": "WILD PIG", "tier": 3, "blood": 150.0, "speed": 0.4},
	"tourist": {"name": "TOURIST", "tier": 4, "blood": 230.0, "speed": 0.35, "flicks": 0.10},
	"guide": {"name": "JUNGLE GUIDE", "tier": 4, "blood": 280.0, "speed": 0.35, "flicks": 0.13},
	"tiger": {"name": "TIGER", "tier": 5, "blood": 380.0, "speed": 1.15, "hunts": true, "notice": 5.0, "range": 2.2, "windup": 0.75, "strike": 0.25, "width": 0.38, "taps": 8, "sound": "roar"},
	"buffalo": {"name": "WATER BUFFALO", "tier": 5, "blood": 420.0, "speed": 0.3},
	"king": {"name": "KING CROAK", "tier": 0, "blood": 1500.0, "speed": 0.75, "hunts": true, "boss": true, "notice": 99.0, "range": 2.1, "windup": 0.9, "strike": 0.18, "width": 0.24, "taps": 7, "hop": true, "tongue": true, "sound": "frog"},
	"dread": {"name": "STRIPED DREAD", "tier": 0, "blood": 9000.0, "speed": 1.5, "hunts": true, "boss": true, "notice": 99.0, "range": 3.0, "windup": 0.7, "strike": 0.24, "width": 0.5, "taps": 10, "sound": "roar"},
	"croc": {"name": "OLD MUDJAW", "tier": 0, "blood": 6500.0, "speed": 1.05, "hunts": true, "boss": true, "final": true, "notice": 99.0, "range": 2.3, "windup": 0.85, "strike": 0.24, "width": 0.42, "taps": 9, "sound": "roar"},
}
## Unlocked menu per tier, for the "now on the menu" banner.
const MENU: Array[String] = ["SNAILS & BUGS", "GECKOS & RATS", "FROGS & TURTLES", "SNAKES, MONKEYS & PIGS", "TOURISTS & GUIDES", "TIGERS & BUFFALO"]

## Swarm pests: from = second they join the waves.
const PESTS := {
	"worm": {"name": "WORMS", "hp": 1.0, "speed": 0.10, "damage": 0.0, "blood": 3.0, "size": 0.07, "from": 0.0, "weight": 1.2},
	"ant": {"name": "FIRE ANTS", "hp": 5.0, "speed": 0.42, "damage": 4.0, "blood": 1.5, "size": 0.07, "from": 0.0, "weight": 5.0},
	"mosquito": {"name": "MOSQUITOES", "hp": 6.0, "speed": 0.75, "damage": 4.0, "blood": 2.5, "size": 0.08, "from": 40.0, "weight": 3.0, "fly": 0.22},
	"beetle": {"name": "ARMOURED BEETLES", "hp": 26.0, "speed": 0.42, "damage": 8.0, "blood": 6.0, "size": 0.13, "from": 80.0, "weight": 2.6},
	"centipede": {"name": "CENTIPEDES", "hp": 34.0, "speed": 0.95, "damage": 10.0, "blood": 9.0, "size": 0.16, "from": 135.0, "weight": 2.4},
	"spider": {"name": "HUNTSMAN SPIDERS", "hp": 60.0, "speed": 0.8, "damage": 13.0, "blood": 13.0, "size": 0.24, "from": 190.0, "weight": 2.4},
	"bomber": {"name": "BOMB BUGS", "hp": 16.0, "speed": 0.5, "damage": 7.0, "blood": 4.0, "size": 0.14, "from": 100.0, "weight": 1.4, "blast": 0.55},
	"gold": {"name": "GOLDEN BEETLE", "hp": 14.0, "speed": 0.72, "damage": 0.0, "blood": 25.0, "size": 0.13, "from": 0.0, "weight": 0.0, "flees": true},
	"hornet": {"name": "GIANT HORNETS", "hp": 48.0, "speed": 1.45, "damage": 11.0, "blood": 14.0, "size": 0.18, "from": 240.0, "weight": 2.2, "fly": 0.3},
}

static var cache := {}

## Parts: [kind, position, size, colour, options]. Animals face -Z.
static func parts(kind: String) -> Array:
	var p := []
	match kind:
		"snail":
			p.append(["ball", Vector3(0, 0.035, 0), Vector3(0.09, 0.07, 0.26), Color("c9a978")])
			p.append(["ball", Vector3(0, 0.10, 0.03), Vector3(0.10, 0.17, 0.17), Color("a4572f")])
			p.append(["ball", Vector3(0.03, 0.10, 0.03), Vector3(0.07, 0.10, 0.10), Color("e0a055"), {"deco": true}])
			for x in [-0.025, 0.025]:
				p.append(["tube", Vector3(x, 0.09, -0.11), Vector3(0.012, 0.08, 0.012), Color("c9a978"), {"deco": true}])
				p.append(["ball", Vector3(x, 0.135, -0.11), Vector3.ONE * 0.028, Color("1b2326"), {"deco": true}])
		"gecko":
			p.append(["ball", Vector3(0, 0.07, 0), Vector3(0.15, 0.12, 0.36), Color("8fc94a")])
			p.append(["ball", Vector3(0, 0.09, -0.21), Vector3(0.14, 0.10, 0.17), Color("a3d95a")])
			p.append(["ball", Vector3(0, 0.06, 0.32), Vector3(0.06, 0.06, 0.40), Color("77b03d")])
			for z in [-0.09, 0.02, 0.12]: p.append(["ball", Vector3(0, 0.125, z), Vector3(0.05, 0.02, 0.05), Color("e2653a"), {"deco": true}])
			legs(p, 0.10, [-0.11, 0.12], 0.05, Vector3(0.16, 0.03, 0.05), Color("77b03d"))
			eyes(p, 0.13, -0.25, 0.06, 0.05)
		"rat":
			p.append(["ball", Vector3(0, 0.12, 0), Vector3(0.19, 0.18, 0.34), Color("8b6b52")])
			p.append(["ball", Vector3(0, 0.13, -0.20), Vector3(0.13, 0.12, 0.19), Color("9c7b60")])
			p.append(["tube", Vector3(0, 0.09, 0.32), Vector3(0.022, 0.34, 0.022), Color("d99a8c"), {"deco": true, "turn": Vector3(1.4, 0, 0)}])
			p.append(["ball", Vector3(0, 0.12, -0.30), Vector3.ONE * 0.03, Color("e88f8f"), {"deco": true}])
			for x in [-0.06, 0.06]: p.append(["ball", Vector3(x, 0.20, -0.16), Vector3(0.07, 0.08, 0.02), Color("d99a8c"), {"deco": true}])
			legs(p, 0.07, [-0.1, 0.11], 0.04, Vector3(0.05, 0.08, 0.05), Color("6f543f"))
			eyes(p, 0.16, -0.26, 0.045, 0.028)
		"frog":
			p.append(["ball", Vector3(0, 0.15, 0.02), Vector3(0.42, 0.28, 0.46), Color("5f9e34")])
			p.append(["ball", Vector3(0, 0.10, -0.12), Vector3(0.38, 0.14, 0.28), Color("d6d387")])
			p.append(["ball", Vector3(0, 0.17, -0.15), Vector3(0.36, 0.13, 0.26), Color("6fb03c")])
			for x in [-0.2, 0.2]: p.append(["ball", Vector3(x, 0.09, 0.12), Vector3(0.18, 0.15, 0.30), Color("4c8429")])
			for x in [-0.17, 0.17]: p.append(["ball", Vector3(x, 0.03, -0.14), Vector3(0.09, 0.06, 0.16), Color("4c8429")])
			for x in [-0.12, 0.12]: p.append(["ball", Vector3(x, 0.26, -0.12), Vector3.ONE * 0.12, Color("6fb03c")])
			eyes(p, 0.28, -0.155, 0.125, 0.085)
		"turtle":
			p.append(["ball", Vector3(0, 0.17, 0), Vector3(0.52, 0.32, 0.62), Color("5a6b34"), {"tough": "shell"}])
			for spot in [Vector3(0, 0.31, 0), Vector3(-0.14, 0.27, 0.1), Vector3(0.14, 0.27, 0.1), Vector3(-0.13, 0.27, -0.13), Vector3(0.13, 0.27, -0.13)]:
				p.append(["ball", spot, Vector3(0.14, 0.05, 0.15), Color("93a24e"), {"deco": true}])
			p.append(["ball", Vector3(0, 0.14, -0.38), Vector3(0.15, 0.14, 0.24), Color("a9b45f")])
			p.append(["ball", Vector3(0, 0.07, 0), Vector3(0.56, 0.10, 0.60), Color("c9b567")])
			legs(p, 0.25, [-0.2, 0.2], 0.05, Vector3(0.16, 0.10, 0.14), Color("a9b45f"))
			eyes(p, 0.18, -0.46, 0.05, 0.035)
		"snake":
			for i in range(11):
				var u := i / 10.0
				var girth := lerpf(0.15, 0.05, u * u)
				p.append(["ball", Vector3(sin(u * 9.0) * 0.16 * u, girth * 0.5, -0.45 + u * 1.45), Vector3(girth, girth, 0.22), Color("3f9b4b") if i % 2 else Color("d9c33c")])
			p.append(["ball", Vector3(0, 0.12, -0.60), Vector3(0.20, 0.12, 0.26), Color("49ad55")])
			p.append(["box", Vector3(0, 0.10, -0.78), Vector3(0.02, 0.01, 0.12), Color("e0304a"), {"deco": true}])
			eyes(p, 0.17, -0.65, 0.07, 0.045, Color("ffd13b"))
		"monkey":
			p.append(["ball", Vector3(0, 0.36, 0.04), Vector3(0.36, 0.42, 0.42), Color("8c6238")])
			p.append(["ball", Vector3(0, 0.62, -0.10), Vector3(0.32, 0.30, 0.30), Color("8c6238")])
			p.append(["ball", Vector3(0, 0.60, -0.20), Vector3(0.24, 0.22, 0.14), Color("e6b48a")])
			for x in [-0.17, 0.17]: p.append(["ball", Vector3(x, 0.64, -0.08), Vector3(0.05, 0.12, 0.10), Color("e6b48a"), {"deco": true}])
			for x in [-0.20, 0.20]: p.append(["box", Vector3(x, 0.24, -0.14), Vector3(0.09, 0.48, 0.09), Color("7a532e"), {"arm": true}])
			p.append(["tube", Vector3(0, 0.42, 0.38), Vector3(0.04, 0.6, 0.04), Color("7a532e"), {"turn": Vector3(0.8, 0, 0)}])
			legs(p, 0.13, [0.10], 0.10, Vector3(0.12, 0.20, 0.18), Color("7a532e"))
			eyes(p, 0.65, -0.27, 0.06, 0.045)
		"pig":
			p.append(["ball", Vector3(0, 0.42, 0.05), Vector3(0.62, 0.60, 1.0), Color("7a5645")])
			p.append(["ball", Vector3(0, 0.44, -0.48), Vector3(0.42, 0.42, 0.46), Color("8b6552")])
			p.append(["ball", Vector3(0, 0.38, -0.72), Vector3(0.20, 0.18, 0.16), Color("d1917f")])
			for z in range(5): p.append(["box", Vector3(0, 0.72 - absf(z - 1.5) * 0.02, -0.25 + z * 0.14), Vector3(0.05, 0.12, 0.12), Color("3d2a22"), {"deco": true}])
			for x in [-0.12, 0.12]:
				p.append(["box", Vector3(x, 0.36, -0.72), Vector3(0.03, 0.12, 0.03), Color("fff3d6"), {"deco": true}])
				p.append(["ball", Vector3(x * 1.3, 0.64, -0.42), Vector3(0.12, 0.16, 0.05), Color("6b4738"), {"deco": true}])
			legs(p, 0.20, [-0.25, 0.32], 0.14, Vector3(0.13, 0.30, 0.13), Color("4c352b"))
			eyes(p, 0.53, -0.66, 0.12, 0.05)
		"king", "dread":
			# Bosses are oversized, decorated versions of the hunters you already fear.
			var scale := 2.7 if kind == "king" else 1.45
			for part in parts("frog" if kind == "king" else "tiger"):
				var copy: Array = part.duplicate(true)
				copy[1] *= scale
				copy[2] *= scale
				copy[3] = Color("7a4fd0").lerp(part[3], 0.45) if kind == "king" else Color("e8f4ff").lerp(part[3], 0.35)
				p.append(copy)
			var top := Vector3(0, 0.88, -0.32) if kind == "king" else Vector3(0, 1.52, -0.95)
			p.append(["tube", top, Vector3(0.36, 0.12, 0.36), Color("ffce3a"), {"deco": true}])
			for i in range(5): p.append(["ball", top + Vector3(cos(i * TAU / 5) * 0.16, 0.12, sin(i * TAU / 5) * 0.16), Vector3(0.08, 0.18, 0.08), Color("ffe27a"), {"deco": true}])
		"tourist", "guide": human(p, kind == "guide")
		"tiger":
			p.append(["ball", Vector3(0, 0.62, 0.05), Vector3(0.52, 0.52, 1.25), Color("ea8a2c")])
			p.append(["ball", Vector3(0, 0.50, 0.05), Vector3(0.42, 0.40, 1.05), Color("f7e2bd")])
			p.append(["ball", Vector3(0, 0.80, -0.68), Vector3(0.46, 0.42, 0.42), Color("f0953a")])
			p.append(["ball", Vector3(0, 0.72, -0.86), Vector3(0.24, 0.18, 0.18), Color("fff0d6")])
			p.append(["ball", Vector3(0, 0.77, -0.95), Vector3(0.09, 0.05, 0.05), Color("38211f"), {"deco": true}])
			for i in range(6): p.append(["ball", Vector3(0, 0.67, -0.38 + i * 0.17), Vector3(0.54, 0.46, 0.045), Color("2b1c18"), {"deco": true}])
			for x in [-0.16, 0.16]: p.append(["ball", Vector3(x, 1.0, -0.62), Vector3(0.13, 0.14, 0.06), Color("2b1c18"), {"deco": true}])
			p.append(["tube", Vector3(0, 0.72, 0.88), Vector3(0.07, 0.75, 0.07), Color("ea8a2c"), {"turn": Vector3(1.0, 0, 0)}])
			legs(p, 0.18, [-0.38, 0.45], 0.24, Vector3(0.15, 0.48, 0.17), Color("ea8a2c"))
			eyes(p, 0.86, -0.86, 0.11, 0.06, Color("ffe24d"))
		"buffalo":
			p.append(["ball", Vector3(0, 1.0, 0.1), Vector3(1.0, 0.98, 1.7), Color("5b4c47")])
			p.append(["ball", Vector3(0, 1.12, -0.85), Vector3(0.58, 0.62, 0.72), Color("6a5952")])
			p.append(["ball", Vector3(0, 0.98, -1.15), Vector3(0.36, 0.30, 0.30), Color("8f7c72")])
			for x in [-1.0, 1.0]:
				p.append(["tube", Vector3(x * 0.42, 1.42, -0.75), Vector3(0.12, 0.55, 0.12), Color("e0d3ab"), {"tough": "horn", "turn": Vector3(0, 0, -x * 1.1)}])
				p.append(["tube", Vector3(x * 0.68, 1.66, -0.70), Vector3(0.08, 0.34, 0.08), Color("e0d3ab"), {"deco": true, "turn": Vector3(0, 0, x * 0.2)}])
			legs(p, 0.30, [-0.45, 0.62], 0.34, Vector3(0.22, 0.70, 0.22), Color("453a36"))
			eyes(p, 1.24, -1.12, 0.21, 0.07)
		"croc":
			p.append(["ball", Vector3(0, 0.34, 0.2), Vector3(0.95, 0.56, 1.9), Color("4d6b35")])
			p.append(["ball", Vector3(0, 0.22, 0.2), Vector3(0.85, 0.40, 1.7), Color("b9b56a")])
			p.append(["ball", Vector3(0, 0.38, -0.85), Vector3(0.62, 0.40, 0.70), Color("587a3c")])
			p.append(["box", Vector3(0, 0.40, -1.45), Vector3(0.40, 0.15, 0.95), Color("587a3c"), {"jaw": true}])
			p.append(["box", Vector3(0, 0.22, -1.40), Vector3(0.38, 0.11, 0.90), Color("8b9a55")])
			for i in range(7):
				for x in [-0.18, 0.18]: p.append(["box", Vector3(x, 0.30, -1.80 + i * 0.13), Vector3(0.035, 0.09, 0.035), Color("fff6df"), {"deco": true, "turn": Vector3(0, 0.8, 0)}])
			for i in range(5): p.append(["ball", Vector3(0, 0.32 - i * 0.045, 1.15 + i * 0.30), Vector3(0.62 - i * 0.12, 0.36 - i * 0.06, 0.55), Color("4d6b35")])
			for i in range(8):
				for x in [-0.16, 0.16]: p.append(["box", Vector3(x, 0.62 - absf(i - 3) * 0.02, -0.5 + i * 0.24), Vector3(0.09, 0.14, 0.13), Color("36502a"), {"deco": true, "turn": Vector3(0.5, 0, 0)}])
			legs(p, 0.46, [-0.45, 0.80], 0.13, Vector3(0.30, 0.24, 0.26), Color("415c2e"))
			eyes(p, 0.60, -0.98, 0.19, 0.13, Color("ffcc2e"))
	return p

static func legs(p: Array, x: float, zs: Array, y: float, size: Vector3, color: Color) -> void:
	for side in [-1.0, 1.0]:
		for z in zs: p.append(["ball" if size.y <= 0.24 else "tube", Vector3(x * side, y, z), size, color, {"leg": side * (1.0 if zs.find(z) % 2 == 0 else -1.0)}])

static func eyes(p: Array, y: float, z: float, spacing: float, size: float, color: Color = Color("fff7e0")) -> void:
	for x in [-spacing, spacing]:
		p.append(["ball", Vector3(x, y, z), Vector3.ONE * size, color, {"deco": true}])
		p.append(["ball", Vector3(x, y, z - size * 0.36), Vector3.ONE * size * 0.55, Color("101a1c"), {"deco": true}])

static func human(p: Array, guide: bool) -> void:
	var skin := Color("dba57c") if not guide else Color("a9734c")
	for x in [-0.2, 0.2]:
		var step := signf(x)
		p.append(["box", Vector3(x, 0.10, -0.06), Vector3(0.24, 0.20, 0.46), Color("4a3a2c") if guide else Color("e8e4da"), {"tough": "boot"}])
		p.append(["box", Vector3(x, 0.60, 0), Vector3(0.22, 0.86, 0.25), Color("d8d2a0") if guide else skin, {"leg": step, "tough": "leech sock" if guide else ""}])
		if guide: p.append(["box", Vector3(x, 1.02, 0), Vector3(0.26, 0.08, 0.29), Color("6b5a2a"), {"tough": "leech sock"}])
		p.append(["box", Vector3(x, 1.14, 0), Vector3(0.23, 0.18, 0.26), skin])
	p.append(["box", Vector3(0, 1.33, 0), Vector3(0.70, 0.30, 0.42), Color("3f5a4d") if guide else Color("3f6fb0"), {"tough": "shorts"}])
	p.append(["ball", Vector3(0, 1.78, 0), Vector3(0.84, 0.95, 0.58), Color("7a9a55") if guide else Color("ff7a3d"), {"tough": "shirt"}])
	p.append(["ball", Vector3(0, 2.42, 0), Vector3(0.52, 0.60, 0.54), skin])
	for x in [-0.48, 0.48]: p.append(["box", Vector3(x, 1.66, -0.02), Vector3(0.17, 0.80, 0.19), skin, {"arm": true}])
	if guide:
		p.append(["ball", Vector3(0, 2.66, 0), Vector3(1.0, 0.12, 0.95), Color("cdb26a"), {"tough": "hat"}])
		p.append(["ball", Vector3(0, 2.74, 0), Vector3(0.5, 0.32, 0.5), Color("cdb26a"), {"deco": true}])
	else:
		p.append(["ball", Vector3(0, 2.62, 0.05), Vector3(0.56, 0.34, 0.52), Color("7a4a24"), {"deco": true}])
		p.append(["box", Vector3(0, 1.75, -0.32), Vector3(0.22, 0.16, 0.14), Color("20262b"), {"deco": true}])
		p.append(["box", Vector3(0, 1.80, 0.38), Vector3(0.52, 0.62, 0.26), Color("2f8f8a"), {"tough": "backpack"}])
	eyes(p, 2.46, -0.25, 0.12, 0.08)

## Bakes an animal once: one static mesh, separately moving limbs, and collision shapes.
static func model(kind: String) -> Dictionary:
	if cache.has(kind): return cache[kind]
	var body := []
	var limbs := []
	var contacts := []
	var height := 0.0
	for part in parts(kind):
		var options: Dictionary = part[4] if part.size() > 4 else {}
		var turn: Vector3 = options.get("turn", Vector3.ZERO)
		var size: Vector3 = part[2]
		height = maxf(height, part[1].y + size.y * 0.5)
		if options.has("leg") or options.has("arm") or options.has("jaw"):
			# Limbs pivot at their top (the jaw at its back).
			var pivot: Vector3 = part[1] + (Vector3(0, 0, size.z * 0.5) if options.has("jaw") else Vector3(0, size.y * 0.5, 0))
			limbs.append({"mesh": Shapes.combine([[part[0], Shapes.at(part[1] - pivot, size), part[3]]]), "pivot": pivot,
				"leg": float(options.get("leg", 0.0)), "arm": options.has("arm"), "jaw": options.has("jaw")})
		else: body.append([part[0], Shapes.at(part[1], size, turn), part[3]])
		if options.has("deco"): continue
		var shape: Shape3D
		if part[0] == "ball": shape = Shapes.ellipsoid(size)
		else:
			shape = BoxShape3D.new()
			shape.size = size
		var tough := str(options.get("tough", ""))
		contacts.append({"shape": shape, "place": Transform3D(Basis.from_euler(turn), part[1]), "tough": tough})
	cache[kind] = {"mesh": Shapes.combine(body), "limbs": limbs, "contacts": contacts, "height": height}
	return cache[kind]

static func pest_mesh(kind: String) -> ArrayMesh:
	var p := []
	var add := func(shape: String, at: Vector3, size: Vector3, color: String, turn: Vector3 = Vector3.ZERO) -> void: p.append([shape, Shapes.at(at, size, turn), Color(color)])
	# Unit-sized, facing -Z; scaled per species.
	match kind:
		"worm":
			for i in range(5): add.call("ball", Vector3(sin(i * 1.3) * 0.12, 0.13, -0.6 + i * 0.3), Vector3(0.26, 0.26, 0.42), "f29a9a" if i % 2 else "e87d83")
		"ant":
			add.call("ball", Vector3(0, 0.3, 0.45), Vector3(0.5, 0.45, 0.7), "e0401f")
			add.call("ball", Vector3(0, 0.3, 0), Vector3(0.3, 0.3, 0.4), "ff5a2a")
			add.call("ball", Vector3(0, 0.34, -0.42), Vector3(0.45, 0.4, 0.42), "ff6a33")
			for z in [-0.15, 0.05, 0.25]: add.call("box", Vector3(0, 0.15, z), Vector3(1.0, 0.06, 0.06), "8f1f10")
		"mosquito":
			add.call("ball", Vector3(0, 0, 0.2), Vector3(0.22, 0.22, 0.9), "cfd6e0")
			add.call("ball", Vector3(0, 0.03, -0.3), Vector3(0.28, 0.28, 0.28), "8f9bb0")
			add.call("box", Vector3(0, -0.05, -0.65), Vector3(0.04, 0.04, 0.5), "ff5b5b")
			for x in [-1.0, 1.0]: add.call("ball", Vector3(x * 0.45, 0.18, 0), Vector3(0.8, 0.03, 0.3), "f2fbff", Vector3(0, x * 0.3, x * 0.4))
		"bomber":
			add.call("ball", Vector3(0, 0.42, 0.15), Vector3(1.0, 0.85, 1.0), "3a3340")
			add.call("ball", Vector3(0, 0.5, 0.2), Vector3(0.75, 0.75, 0.8), "ff4d2e")
			add.call("ball", Vector3(0, 0.3, -0.42), Vector3(0.45, 0.4, 0.4), "3a3340")
			add.call("box", Vector3(0, 0.98, 0.25), Vector3(0.08, 0.35, 0.08), "ffe27a", Vector3(0.4, 0, 0))
			for z in [-0.2, 0.15, 0.45]: add.call("box", Vector3(0, 0.1, z), Vector3(1.25, 0.08, 0.08), "241f28")
		"gold":
			add.call("ball", Vector3(0, 0.3, 0.1), Vector3(0.9, 0.7, 1.1), "ffc824")
			add.call("ball", Vector3(0, 0.45, 0.1), Vector3(0.5, 0.5, 0.7), "fff0a0")
			add.call("ball", Vector3(0, 0.25, -0.5), Vector3(0.5, 0.4, 0.4), "e09a10")
			for z in [-0.25, 0.1, 0.4]: add.call("box", Vector3(0, 0.1, z), Vector3(1.3, 0.08, 0.08), "a86c08")
		"beetle":
			add.call("ball", Vector3(0, 0.3, 0.1), Vector3(0.9, 0.7, 1.1), "2e5fd1")
			add.call("box", Vector3(0, 0.62, 0.15), Vector3(0.04, 0.08, 0.8), "12306f")
			add.call("ball", Vector3(0, 0.25, -0.5), Vector3(0.5, 0.4, 0.4), "1c3f96")
			add.call("box", Vector3(0, 0.5, -0.75), Vector3(0.1, 0.12, 0.5), "9fc1ff", Vector3(0.5, 0, 0))
			for z in [-0.25, 0.1, 0.4]: add.call("box", Vector3(0, 0.1, z), Vector3(1.3, 0.08, 0.08), "12306f")
		"centipede":
			for i in range(8):
				add.call("ball", Vector3(sin(i * 0.9) * 0.14, 0.2, -0.95 + i * 0.27), Vector3(0.34, 0.26, 0.32), "ff9a2e" if i % 2 else "c4481c")
				add.call("box", Vector3(sin(i * 0.9) * 0.14, 0.08, -0.95 + i * 0.27), Vector3(0.85, 0.05, 0.05), "ffd36b")
		"spider":
			add.call("ball", Vector3(0, 0.38, 0.28), Vector3(0.6, 0.5, 0.7), "7b4fa3")
			add.call("ball", Vector3(0, 0.34, -0.15), Vector3(0.42, 0.34, 0.42), "9a6cc4")
			for x in [-1.0, 1.0]:
				add.call("ball", Vector3(x * 0.1, 0.44, -0.33), Vector3.ONE * 0.1, "ff4040")
				for i in range(4):
					add.call("box", Vector3(x * 0.5, 0.42, -0.35 + i * 0.22), Vector3(0.6, 0.07, 0.07), "51306f", Vector3(0, x * (0.5 - i * 0.33), x * 0.5))
					add.call("box", Vector3(x * 0.9, 0.28, -0.52 + i * 0.35), Vector3(0.07, 0.6, 0.07), "51306f", Vector3(0, 0, x * 0.25))
		"hornet":
			for i in range(4): add.call("ball", Vector3(0, -i * 0.04, 0.12 + i * 0.2), Vector3(0.46 - i * 0.07, 0.44 - i * 0.07, 0.28), "ffc71f" if i % 2 else "2a1a12")
			add.call("ball", Vector3(0, 0.04, -0.25), Vector3(0.42, 0.42, 0.42), "ff8a1f")
			add.call("box", Vector3(0, -0.15, 0.95), Vector3(0.05, 0.05, 0.3), "ffffff")
			for x in [-1.0, 1.0]: add.call("ball", Vector3(x * 0.55, 0.25, 0), Vector3(1.0, 0.03, 0.36), "fff1c9", Vector3(0, x * 0.4, x * 0.4))
	return Shapes.combine(p)
