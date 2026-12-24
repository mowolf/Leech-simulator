extends Node3D
## Power-ups and treasure lying in the jungle, plus the shared shockwave effect.
const Shapes = preload("res://scripts/shapes.gd")
const KINDS := {
	"mega": {"name": "GOLDEN MUSHROOM", "color": Color("ffd84d"), "weight": 2, "life": 25.0},
	"bomb": {"name": "PUFFBALL BOMB", "color": Color("ff8a4d"), "weight": 3, "life": 25.0},
	"magnet": {"name": "BLOOD MOON", "color": Color("ff5f96"), "weight": 3, "life": 25.0},
	"fruit": {"name": "DRAGONFRUIT", "color": Color("8dff7a"), "weight": 3, "life": 25.0},
	"chest": {"name": "TREASURE", "color": Color("ffd84d"), "weight": 0, "life": 120.0},
}
var game
var items: Array = []  # [kind, node, life]
var waves: Array = []  # [node, life, radius]
var last_mega := -100.0

func setup(world: Node3D) -> void: game = world

func model(kind: String) -> ArrayMesh:
	var p := []
	match kind:
		"mega":
			p = [["tube", Shapes.at(Vector3(0, 0.07, 0), Vector3(0.09, 0.14, 0.09)), Color("fff2cf")],
				["ball", Shapes.at(Vector3(0, 0.16, 0), Vector3(0.28, 0.17, 0.28)), Color("ffc21f")]]
			for i in range(5): p.append(["ball", Shapes.at(Vector3(cos(i * 1.26) * 0.09, 0.21, sin(i * 1.26) * 0.09), Vector3(0.05, 0.03, 0.05)), Color("fffbe0")])
		"bomb":
			p = [["ball", Shapes.at(Vector3(0, 0.12, 0), Vector3(0.24, 0.24, 0.24)), Color("f4e6d8")]]
			for i in range(8): p.append(["ball", Shapes.at(Vector3(cos(i * 0.785) * 0.1, 0.12 + (i % 2) * 0.05, sin(i * 0.785) * 0.1), Vector3.ONE * 0.06), Color("ff5a2e")])
		"magnet":
			p = [["ball", Shapes.at(Vector3(0, 0.15, 0), Vector3.ONE * 0.24), Color("ff2f5e")],
				["ball", Shapes.at(Vector3(0, 0.15, 0), Vector3(0.42, 0.02, 0.42), Vector3(0.4, 0, 0.3)), Color("ffb3c9")]]
		"fruit":
			p = [["ball", Shapes.at(Vector3(0, 0.13, 0), Vector3(0.2, 0.25, 0.2)), Color("ff3f8e")]]
			for i in range(7): p.append(["ball", Shapes.at(Vector3(cos(i * 0.9) * 0.1, 0.07 + i * 0.022, sin(i * 0.9) * 0.1), Vector3(0.04, 0.1, 0.04), Vector3(0, 0, -cos(i * 0.9) * 0.6)), Color("8dff5a")])
		"chest":
			p = [["box", Shapes.at(Vector3(0, 0.08, 0), Vector3(0.32, 0.16, 0.22)), Color("8a4b22")],
				["tube", Shapes.at(Vector3(0, 0.16, 0), Vector3(0.22, 0.32, 0.16), Vector3(0, 0, PI / 2)), Color("a55c2a")],
				["box", Shapes.at(Vector3(0, 0.15, -0.115), Vector3(0.07, 0.09, 0.03)), Color("ffd84d")]]
			for x in [-0.12, 0.12]: p.append(["box", Shapes.at(Vector3(x, 0.13, 0), Vector3(0.035, 0.25, 0.235)), Color("ffd84d")])
	return Shapes.combine(p)

func gift(where: Vector3) -> void:
	var pool: Array[String] = []
	for kind in KINDS:
		if kind == "mega" and (game.elapsed < 45 or game.elapsed - last_mega < 60): continue
		for i in range(int(KINDS[kind].weight)): pool.append(kind)
	var kind: String = pool[randi() % pool.size()]
	if kind == "mega": last_mega = game.elapsed
	drop(kind, where)

func drop(kind: String, where: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = model(kind)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.emission_enabled = true
	material.emission = KINDS[kind].color
	material.emission_energy_multiplier = 0.25
	node.material_override = material
	add_child(node)
	node.global_position = Vector3(where.x, 0, where.z)
	# A pillar of light finds it for you in dense leaves.
	var beam := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.015
	shape.bottom_radius = 0.07
	shape.height = 1.6
	shape.radial_segments = 8
	shape.cap_top = false
	shape.cap_bottom = false
	beam.mesh = shape
	var glow := Shapes.unshaded(Color(KINDS[kind].color, 0.35))
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.material_override = glow
	beam.position.y = 0.9
	node.add_child(beam)
	items.append([kind, node, float(KINDS[kind].life)])

func update(dt: float) -> void:
	var center: Vector3 = game.leech.center()
	for i in range(items.size() - 1, -1, -1):
		var item: Array = items[i]
		var node: Node3D = item[1]
		item[2] -= dt
		node.rotation.y += dt * 1.6
		node.scale = Vector3.ONE * (0.75 + game.leech.growth * 0.55) * (1.0 + sin(game.elapsed * 5.0) * 0.06)
		node.visible = item[2] > 4.0 or fmod(item[2], 0.3) > 0.12
		var gap := Vector2(center.x - node.global_position.x, center.z - node.global_position.z).length()
		if gap < 0.22 + game.leech.growth * 0.3 and center.y < 1.0 and game.captor == null:
			items.remove_at(i)
			node.queue_free()
			collect(item[0], center)
		elif item[2] <= 0:
			items.remove_at(i)
			node.queue_free()
	for i in range(waves.size() - 1, -1, -1):
		var wave: Array = waves[i]
		wave[1] -= dt
		if wave[1] <= 0:
			wave[0].queue_free()
			waves.remove_at(i)
			continue
		var t: float = 1.0 - wave[1] / 0.35
		wave[0].scale = Vector3(1, 0.5, 1) * wave[2] * (0.2 + 0.8 * t)
		wave[0].material_override.albedo_color.a = 0.75 * (1.0 - t)

func collect(kind: String, center: Vector3) -> void:
	game.buzz(40)
	match kind:
		"mega": game.go_mega()
		"bomb":
			var radius: float = game.view_scale * 2.2
			flare(center, radius, Color(1, 0.6, 0.2, 0.8))
			game.swarm.area(center, radius, 80.0 + game.elapsed * 1.5, 3.0)
			game.ui.banner("KABOOM!", KINDS.bomb.color)
			game.audio.play("roar", -4.0, 1.6)
			game.shake = 1.2
		"magnet":
			for item in game.swarm.drops: item[2] = true
			for i in range(18):
				var angle := TAU * i / 18.0
				game.swarm.drop(center + Vector3(cos(angle), 0, sin(angle)) * 0.8, 2.0 + game.elapsed * 0.05)
			game.ui.banner("BLOOD MOON! ALL BLOOD IS YOURS", KINDS.magnet.color)
			game.audio.play("levelup", -5.0, 0.8)
		"fruit":
			game.heal(game.progress.max_health() * 0.5)
			game.ui.banner("DRAGONFRUIT! HEALTH RESTORED", KINDS.fruit.color)
			game.audio.play("levelup", -6.0, 1.2)
		"chest": game.chests += 1

func flare(where: Vector3, radius: float, color: Color) -> void:
	if waves.size() > 10: return
	var node := MeshInstance3D.new()
	node.mesh = game.abilities.ring.mesh
	node.material_override = Shapes.unshaded(color)
	add_child(node)
	node.global_position = Vector3(where.x, 0.08, where.z)
	node.scale = Vector3.ONE * 0.01
	waves.append([node, 0.35, radius])
