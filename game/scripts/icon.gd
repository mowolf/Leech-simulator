extends Control
## Drawn icons: crisp at any size and no font or emoji dependency on device.
var kind := "spit"
var tint := Color.WHITE

func _init(kind_value: String = "spit", side: float = 110.0) -> void:
	kind = kind_value
	custom_minimum_size = Vector2(side, side)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func blob(at: Vector2, radius: float, color: Color) -> void: draw_circle(at, radius, color, true, -1, true)

func drop(at: Vector2, radius: float, color: Color) -> void:
	blob(at, radius, color)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-radius * 0.92, -radius * 0.4), at + Vector2(0, -radius * 2.1), at + Vector2(radius * 0.92, -radius * 0.4)]), color)

func shape(points: Array, color: Color) -> void:
	var packed := PackedVector2Array()
	for p in points: packed.append(Vector2(p[0], p[1]))
	draw_colored_polygon(packed, color)

func heart(at: Vector2, r: float, color: Color) -> void:
	blob(at + Vector2(-r * 0.5, -r * 0.3), r * 0.56, color)
	blob(at + Vector2(r * 0.5, -r * 0.3), r * 0.56, color)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-r, 0), at + Vector2(r, 0), at + Vector2(0, r)]), color)

func _draw() -> void:
	var s := minf(size.x, size.y) / 100.0
	draw_set_transform((size - Vector2.ONE * 100.0 * s) * 0.5, 0, Vector2.ONE * s)
	var red := Color("ff3f5e")
	var pink := Color("ff86b6")
	var gold := Color("ffd05c")
	var green := Color("9be04a")
	var sky := Color("8fe3ff")
	match kind:
		"leech":
			draw_arc(Vector2(50, 66), 34, PI * 1.02, PI * 1.98, 32, tint, 26, true)
			for x in [17, 83]: blob(Vector2(x, 66), 15, tint.lightened(0.25))
			for x in [76, 90]:
				blob(Vector2(x, 52), 8, Color.WHITE)
				blob(Vector2(x + 1, 53), 4, Color("142028"))
		"spit":
			drop(Vector2(34, 66), 20, red)
			drop(Vector2(68, 42), 13, red)
			blob(Vector2(28, 62), 5, Color(1, 1, 1, 0.7))
		"slime":
			blob(Vector2(50, 70), 24, green)
			blob(Vector2(26, 76), 15, green)
			blob(Vector2(76, 76), 14, green)
			blob(Vector2(60, 30), 9, green)
			blob(Vector2(38, 42), 6, green)
			blob(Vector2(43, 62), 5, Color(1, 1, 1, 0.7))
		"whip":
			draw_arc(Vector2(50, 50), 36, -2.6, 1.6, 32, pink, 11, true)
			draw_arc(Vector2(50, 50), 18, -2.0, 1.2, 24, gold, 7, true)
		"brood", "egg":
			for p in [Vector2(50, 24), Vector2(26, 66), Vector2(74, 66)] if kind == "brood" else [Vector2(50, 54)]:
				var r := 17.0 if kind == "brood" else 34.0
				blob(p, r, pink if kind == "brood" else Color("fff0d0"))
				blob(p + Vector2(-r * 0.35, -r * 0.2), r * 0.24, Color("1b1420"))
				blob(p + Vector2(r * 0.35, -r * 0.2), r * 0.24, Color("1b1420"))
				draw_arc(p + Vector2(0, r * 0.1), r * 0.4, 0.4, 2.7, 12, Color("1b1420"), 3, true)
		"storm": shape([[56, 6], [22, 56], [46, 56], [38, 94], [78, 40], [53, 40]], sky)
		"muscle", "grip":
			draw_arc(Vector2(30, 50), 17, 0, TAU, 28, pink, 10, true)
			draw_arc(Vector2(70, 50), 17, 0, TAU, 28, pink, 10, true)
			draw_line(Vector2(44, 50), Vector2(56, 50), gold, 14, true)
			if kind == "muscle":
				shape([[78, 14], [98, 26], [76, 34]], gold)
		"gut", "digestion":
			blob(Vector2(50, 55), 32, red)
			blob(Vector2(50, 60), 22, Color("8f1530"))
			for x in [34, 46, 58]: shape([[x, 40], [x + 9, 40], [x + 4.5, 54]], Color.WHITE)
		"hide", "skin": shape([[50, 8], [86, 22], [80, 62], [50, 92], [20, 62], [14, 22]], Color("6fd0a4") if kind == "hide" else gold)
		"regrow":
			heart(Vector2(50, 52), 36, Color("66e08a"))
			draw_line(Vector2(50, 34), Vector2(50, 66), Color.WHITE, 9)
			draw_line(Vector2(34, 50), Vector2(66, 50), Color.WHITE, 9)
		"magnet", "scent":
			draw_arc(Vector2(50, 44), 27, PI, TAU, 28, red, 17, true)
			for x in [23, 77]:
				draw_line(Vector2(x, 43), Vector2(x, 66), red, 17)
				draw_line(Vector2(x, 66), Vector2(x, 82), Color.WHITE, 17)
			drop(Vector2(50, 76), 7, red)
		"camo", "stealth":
			shape([[50, 6], [80, 34], [82, 62], [50, 94], [18, 62], [20, 34]], green)
			draw_line(Vector2(50, 18), Vector2(50, 92), Color("3f7a22"), 5)
			for y in [38, 56, 74]:
				draw_line(Vector2(50, y), Vector2(69, y - 13), Color("3f7a22"), 4)
				draw_line(Vector2(50, y), Vector2(31, y - 13), Color("3f7a22"), 4)
		"fangs":
			for x in [26, 60]: shape([[x - 6, 14], [x + 20, 14], [x + 7, 82]], Color.WHITE)
			drop(Vector2(33, 90), 6, red)
			drop(Vector2(67, 90), 6, red)
		"wisdom": shape([[50, 6], [62, 38], [96, 38], [69, 58], [79, 92], [50, 72], [21, 92], [31, 58], [4, 38], [38, 38]], gold)
		"heart": heart(Vector2(50, 52), 40, red)
		"dna":
			for i in range(6):
				var y := 10.0 + i * 16
				var x := sin(i * 1.15) * 24
				draw_line(Vector2(50 - x, y), Vector2(50 + x, y), Color(1, 1, 1, 0.5), 4)
				blob(Vector2(50 - x, y), 8, sky)
				blob(Vector2(50 + x, y), 8, pink)
		"pause":
			for x in [34, 66]: draw_line(Vector2(x, 24), Vector2(x, 76), Color.WHITE, 15)
