extends Control
## Floating damage numbers, drawn in one pass rather than as dozens of labels.
const LIFE := 0.55
const LIMIT := 28
var game
var font: Font
var entries: Array = []  # [world position, text, life, big, sideways drift]

func setup(world: Node3D, face: Font) -> void:
	game = world
	font = face
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func add(where: Vector3, amount: float, big: bool) -> void:
	if amount < 1.0 or amount > 90000.0: return
	if entries.size() >= LIMIT: entries.pop_front()
	entries.append([where, str(int(amount)), LIFE, big or amount >= 60, randf_range(-26, 26)])

func _process(dt: float) -> void:
	if entries.is_empty(): return
	if not game.paused:
		for i in range(entries.size() - 1, -1, -1):
			entries[i][2] -= dt
			if entries[i][2] <= 0: entries.remove_at(i)
	queue_redraw()

func _draw() -> void:
	if game == null or game.paused: return
	for entry in entries:
		if game.camera.is_position_behind(entry[0]): continue
		var t: float = 1.0 - entry[2] / LIFE
		var at: Vector2 = game.camera.unproject_position(entry[0]) + Vector2(entry[4] * t, -30 - 60 * t)
		var color := Color("ffd84d") if entry[3] else Color.WHITE
		color.a = minf(1.0, entry[2] * 5.0)
		var side := 40 if entry[3] else 28
		draw_string_outline(font, at, entry[1], HORIZONTAL_ALIGNMENT_CENTER, -1, side, 8, Color(0.1, 0, 0.05, color.a))
		draw_string(font, at, entry[1], HORIZONTAL_ALIGNMENT_CENTER, -1, side, color)
