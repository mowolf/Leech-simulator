extends Node3D
## A hornbill that hunts from above. Its shadow on the ground is the warning.
const Shapes = preload("res://scripts/shapes.gd")
const Brain = preload("res://scripts/bird_brain.gd")
var game
var brain := Brain.new()
var model := Node3D.new()
var wings: Array[Node3D] = []
var shadow := MeshInstance3D.new()
var spot := Vector3.ZERO
var next_visit := 70.0
var size := 1.0
var taps := 6

func setup(world: Node3D) -> void:
	game = world
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/creature.gdshader")
	material.set_shader_parameter("cutaway", 0.0)
	var body := MeshInstance3D.new()
	body.mesh = Shapes.combine([
		["ball", Shapes.at(Vector3.ZERO, Vector3(0.20, 0.18, 0.42)), Color("26303a")],
		["ball", Shapes.at(Vector3(0, -0.04, 0.02), Vector3(0.15, 0.13, 0.32)), Color("f3ead2")],
		["ball", Shapes.at(Vector3(0, 0.08, -0.22), Vector3(0.15, 0.15, 0.16)), Color("26303a")],
		["ball", Shapes.at(Vector3(0, 0.06, -0.36), Vector3(0.06, 0.07, 0.26)), Color("ffb52e")],
		["ball", Shapes.at(Vector3(0, 0.13, -0.31), Vector3(0.05, 0.06, 0.16)), Color("ff7a2e")],
		["box", Shapes.at(Vector3(0, 0, 0.30), Vector3(0.18, 0.02, 0.28)), Color("f3ead2")],
		["ball", Shapes.at(Vector3(0.07, 0.11, -0.25), Vector3.ONE * 0.04), Color("ff3b2e")],
		["ball", Shapes.at(Vector3(-0.07, 0.11, -0.25), Vector3.ONE * 0.04), Color("ff3b2e")]])
	body.material_override = material
	model.add_child(body)
	for side in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		wing.mesh = Shapes.combine([
			["ball", Shapes.at(Vector3(side * 0.26, 0, 0), Vector3(0.55, 0.035, 0.24)), Color("33424f")],
			["ball", Shapes.at(Vector3(side * 0.46, 0, 0.06), Vector3(0.24, 0.03, 0.22)), Color("f3ead2")]])
		wing.material_override = material
		model.add_child(wing)
		wings.append(wing)
	add_child(model)
	model.hide()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.005
	shadow.mesh = disc
	shadow.material_override = Shapes.unshaded(Color(0, 0, 0, 0.32), true)
	shadow.hide()
	add_child(shadow)

func radius() -> float: return 0.24 + game.leech.growth * 0.24

func update(dt: float) -> void:
	var center: Vector3 = game.leech.center()
	if brain.state == Brain.State.AWAY:
		if game.elapsed < next_visit: return
		next_visit = game.elapsed + randf_range(24.0, 34.0)
		size = 0.8 + game.leech.growth
		spot = center
		brain.begin()
		game.audio.play("bird", -9.0)
		game.ui.banner("HORNBILL! DODGE THE SHADOW OR FREEZE", Color("ffb52e"))
	var before := brain.state
	var struck: bool = brain.advance(dt, game.leech.moving)
	if brain.state == Brain.State.STALK: spot = spot.lerp(center, 1.0 - exp(-7.0 * dt))
	if before == Brain.State.STALK and brain.state == Brain.State.LOCK: game.audio.play("bird", -5.0, 1.3)
	var overhead: Vector3 = spot + Vector3(sin(game.elapsed * 2.0) * 0.4, 2.4, -0.6) * (0.6 + game.view_scale * 0.4)
	var dive := 0.0
	if brain.state == Brain.State.STRIKE: dive = clampf(brain.clock / Brain.STRIKE_TIME, 0, 1)
	var goal: Vector3 = overhead.lerp(spot + Vector3.UP * 0.1 * size, dive * dive)
	if brain.state == Brain.State.RETREAT: goal = spot + Vector3(0, 0.4 + brain.clock * 3.0, -brain.clock * 4.0)
	model.global_position = goal
	flap(12.0)
	model.scale = Vector3.ONE * size
	model.rotation = Vector3(-1.0 if brain.state == Brain.State.LOCK or dive > 0 else 0.0, 0, 0)
	model.visible = brain.state != Brain.State.AWAY
	shadow.visible = brain.state == Brain.State.STALK or brain.state == Brain.State.LOCK
	var tight := 1.7 if brain.state == Brain.State.STALK else 1.0
	shadow.global_position = Vector3(spot.x, 0.035, spot.z)
	shadow.scale = Vector3(radius() * tight, 1, radius() * tight)
	var locked := brain.state == Brain.State.LOCK
	(shadow.material_override as StandardMaterial3D).albedo_color = Color(1, 0.1, 0.05, 0.35 + 0.25 * absf(sin(brain.clock * 18.0))) if locked else Color(0, 0, 0, 0.32)
	if struck and game.captor == null and not game.dying and game.invulnerable <= 0:
		if game.swarm.flat_distance(center, spot) < radius(): game.captured(self)

func hunting() -> bool:
	return brain.state == Brain.State.STALK or brain.state == Brain.State.LOCK

func flap(rate: float) -> void:
	for i in range(2): wings[i].rotation.z = sin(game.elapsed * rate) * 0.6 * (1 if i == 0 else -1)

func beak() -> Vector3: return model.to_global(Vector3(0, 0.02, -0.46))
