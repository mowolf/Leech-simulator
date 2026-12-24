extends Control
## All menus and HUD. Laid out in a 720-unit-high canvas: body text is 28+, touch targets 88+.
const Icon = preload("res://scripts/icon.gd")
const INK := Color("0d1f1b")
const CREAM := Color("fff4d9")
const GOLD := Color("ffd05c")
const PINK := Color("ff5f96")
var game
var hud := Control.new()
var overlay := Control.new()
var title_font: FontVariation
var hp_bar: ProgressBar
var hp_text: Label
var xp_bar: ProgressBar
var level_text: Label
var clock_text: Label
var tier_text: Label
var tier_bar: ProgressBar
var boss_bar: ProgressBar
var boss_name: Label
var boss_box: VBoxContainer
var toast_label: Label
var toast_time := 0.0
var banner_label: Label
var banner_time := 0.0
var struggle_box: VBoxContainer
var struggle_bar: ProgressBar
var struggle_label: Label
var hints: Array[Label] = []
var pads: Array[Panel] = []
var pause_button: Button
var vignette := ShaderMaterial.new()
var hit_flash := 0.0
var combo_label: Label
var combo_bar: ProgressBar
var feat_label: Label
var feat_time := 0.0
var numbers := preload("res://scripts/numbers.gd").new()
var safe := Vector4(28, 16, 28, 18)
var opened_at := 0
var screen := ""

func setup(world: Node3D) -> void:
	game = world
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	title_font = FontVariation.new()
	title_font.base_font = ThemeDB.fallback_font
	title_font.variation_embolden = 1.1
	theme = build_theme()
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	vignette.shader = load("res://shaders/vignette.gdshader")
	shade.material = vignette
	add_child(shade)
	for layer in [hud, overlay]:
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(layer)
	build_hud()
	get_viewport().size_changed.connect(fit_safe_area)
	fit_safe_area()

# --- Building blocks ---------------------------------------------------------
func box(color: Color, radius: int = 22, border: Color = Color.TRANSPARENT, width: int = 0, margin: float = 0.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.border_color = border
	style.set_border_width_all(width)
	style.set_content_margin_all(margin)
	style.anti_aliasing = true
	return style

func build_theme() -> Theme:
	var result := Theme.new()
	result.default_font_size = 30
	result.set_color("font_color", "Label", CREAM)
	result.set_color("font_outline_color", "Label", Color(0.02, 0.07, 0.06, 0.9))
	result.set_constant("outline_size", "Label", 8)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: result.set_color(state, "Button", CREAM)
	result.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.4))
	result.set_stylebox("normal", "Button", box(Color("24503f"), 22, Color("5fa27c"), 3, 16))
	result.set_stylebox("hover", "Button", box(Color("2b5f4b"), 22, Color("7fc49b"), 3, 16))
	result.set_stylebox("pressed", "Button", box(Color("183a2e"), 22, GOLD, 4, 16))
	result.set_stylebox("disabled", "Button", box(Color("1a2b26"), 22, Color("33483f"), 2, 16))
	result.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	return result

func text(value: String, font_size: int = 30, color: Color = CREAM, heavy: bool = false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if heavy: label.add_theme_font_override("font", title_font)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label

func button(value: String, action: Callable, height: float = 96, font_size: int = 36, primary: bool = false) -> Button:
	var result := Button.new()
	result.text = value
	result.custom_minimum_size = Vector2(0, height)
	result.size_flags_horizontal = SIZE_EXPAND_FILL
	result.focus_mode = FOCUS_NONE
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_font_override("font", title_font)
	if primary:
		result.add_theme_stylebox_override("normal", box(PINK, 28, Color("ffc2d8"), 4, 16))
		result.add_theme_stylebox_override("hover", box(Color("ff76a5"), 28, Color("ffc2d8"), 4, 16))
		result.add_theme_stylebox_override("pressed", box(Color("d13f73"), 28, Color.WHITE, 4, 16))
	# A thumb still mashing from play must not pick something by accident.
	result.pressed.connect(func():
		if Time.get_ticks_msec() - opened_at < 350 and not game.testing: return
		game.audio.play("latch", -8.0)
		action.call())
	return result

func bar(color: Color, height: float) -> ProgressBar:
	var result := ProgressBar.new()
	result.show_percentage = false
	result.custom_minimum_size.y = height
	result.step = 0.0
	result.mouse_filter = MOUSE_FILTER_IGNORE
	result.add_theme_stylebox_override("background", box(Color(0.02, 0.07, 0.06, 0.8), int(height / 2), Color(1, 1, 1, 0.25), 2))
	result.add_theme_stylebox_override("fill", box(color, int(height / 2)))
	return result

func row(gap: int = 18) -> HBoxContainer:
	var result := HBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	result.mouse_filter = MOUSE_FILTER_IGNORE
	return result

func column(gap: int = 16) -> VBoxContainer:
	var result := VBoxContainer.new()
	result.add_theme_constant_override("separation", gap)
	result.mouse_filter = MOUSE_FILTER_IGNORE
	return result

func place(control: Control, left: float, top: float, right: float, bottom: float, a: Rect2) -> void:
	control.anchor_left = a.position.x
	control.anchor_top = a.position.y
	control.anchor_right = a.end.x
	control.anchor_bottom = a.end.y
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom

## Keeps everything clear of the notch, Dynamic Island and home indicator.
func fit_safe_area() -> void:
	var window := Vector2(DisplayServer.window_get_size())
	if window.x > 0 and DisplayServer.get_name() == "iOS":
		var rect := Rect2(DisplayServer.get_display_safe_area())
		var ratio := get_viewport_rect().size / window
		safe = Vector4(maxf(28, rect.position.x * ratio.x), maxf(16, rect.position.y * ratio.y),
			maxf(28, (window.x - rect.end.x) * ratio.x), maxf(18, (window.y - rect.end.y) * ratio.y))
	for layer in [hud, overlay]: place(layer, safe.x, safe.y, -safe.z, -safe.w, Rect2(0, 0, 1, 1))

# --- HUD ---------------------------------------------------------------------
func build_hud() -> void:
	for side in range(2):
		var pad := Panel.new()
		pad.mouse_filter = MOUSE_FILTER_IGNORE
		pad.add_theme_stylebox_override("panel", box(Color(1, 1, 1, 0.03), 34, Color(1, 1, 1, 0.12), 2))
		place(pad, 0 if side == 0 else 10, 0, -10 if side == 0 else 0, 0, Rect2(side * 0.5, 0.52, 0.5, 0.48))
		hud.add_child(pad)
		pads.append(pad)
		var hint := text("TAIL THUMB\nHold and drag to slither" if side == 0 else "HEAD THUMB\nFlick to LUNGE and bite", 32, CREAM, true)
		place(hint, 0, 0, 0, 0, Rect2(side * 0.5, 0.72, 0.5, 0.2))
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hud.add_child(hint)
		hints.append(hint)
	xp_bar = bar(Color("5fd0ff"), 24)
	place(xp_bar, 0, 0, 0, 24, Rect2(0, 0, 1, 0))
	hud.add_child(xp_bar)
	var left := column(6)
	place(left, 0, 34, 370, 170, Rect2(0, 0, 0, 0))
	hud.add_child(left)
	hp_bar = bar(Color("ff4664"), 42)
	left.add_child(hp_bar)
	hp_text = text("", 28, Color.WHITE, true)
	hp_text.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_bar.add_child(hp_text)
	tier_text = text("", 26, GOLD, true)
	tier_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	left.add_child(tier_text)
	tier_bar = bar(GOLD, 16)
	left.add_child(tier_bar)
	clock_text = text("0:00", 52, CREAM, true)
	place(clock_text, -150, 26, 150, 92, Rect2(0.5, 0, 0, 0))
	hud.add_child(clock_text)
	level_text = text("LV 1", 38, Color("9be4ff"), true)
	level_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	place(level_text, -330, 42, -118, 96, Rect2(1, 0, 0, 0))
	hud.add_child(level_text)
	pause_button = Button.new()
	pause_button.focus_mode = FOCUS_NONE
	pause_button.add_theme_stylebox_override("normal", box(Color(0.05, 0.15, 0.12, 0.65), 24, Color(1, 1, 1, 0.3), 2))
	place(pause_button, -100, 34, 0, 134, Rect2(1, 0, 0, 0))
	var icon := Icon.new("pause", 60)
	icon.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	pause_button.add_child(icon)
	pause_button.pressed.connect(func(): game.pause_menu())
	hud.add_child(pause_button)
	boss_box = column(2)
	place(boss_box, -300, 96, 300, 160, Rect2(0.5, 0, 0, 0))
	boss_name = text("", 28, Color("ff8a6b"), true)
	boss_box.add_child(boss_name)
	boss_bar = bar(Color("ff6a2e"), 24)
	boss_box.add_child(boss_bar)
	boss_box.hide()
	hud.add_child(boss_box)
	banner_label = text("", 42, GOLD, true)
	banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	place(banner_label, 0, 0, 0, 0, Rect2(0.08, 0.24, 0.84, 0.16))
	banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud.add_child(banner_label)
	toast_label = text("", 32, CREAM, true)
	place(toast_label, 0, 0, 0, 0, Rect2(0.05, 0.42, 0.9, 0.08))
	hud.add_child(toast_label)
	struggle_box = column(10)
	place(struggle_box, 0, 0, 0, 0, Rect2(0.2, 0.5, 0.6, 0.3))
	struggle_label = text("TAP! TAP! TAP!", 76, Color("ffef7a"), true)
	struggle_box.add_child(struggle_label)
	struggle_bar = bar(Color("ffef7a"), 36)
	struggle_box.add_child(struggle_bar)
	struggle_box.hide()
	hud.add_child(struggle_box)
	combo_label = text("", 56, Color("ff9ad0"), true)
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	place(combo_label, -420, 142, 0, 212, Rect2(1, 0, 0, 0))
	hud.add_child(combo_label)
	combo_bar = bar(Color("ff9ad0"), 14)
	place(combo_bar, -220, 214, 0, 228, Rect2(1, 0, 0, 0))
	hud.add_child(combo_bar)
	feat_label = text("", 32, Color("ffd84d"), true)
	place(feat_label, 0, 0, 0, 0, Rect2(0.1, 0.86, 0.8, 0.13))
	feat_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hud.add_child(feat_label)
	numbers.setup(game, title_font)
	add_child(numbers)
	move_child(numbers, 1)
	hud.hide()

func number(where: Vector3, amount: float, big: bool) -> void: numbers.add(where, amount, big)

func announce_feat(message: String) -> void:
	feat_label.text = message
	feat_time = 3.5

func toast(message: String) -> void:
	toast_label.text = message
	toast_time = 1.3

func banner(message: String, color: Color = GOLD) -> void:
	banner_label.text = message
	banner_label.add_theme_color_override("font_color", color)
	banner_time = 2.4

func update_hud(dt: float) -> void:
	var progress = game.progress
	xp_bar.max_value = progress.next_xp()
	xp_bar.value = progress.run_xp
	hp_bar.max_value = progress.max_health()
	hp_bar.value = game.health
	hp_text.text = "%d / %d" % [ceilf(game.health), progress.max_health()]
	level_text.text = "LV %d" % progress.run_level
	clock_text.text = clock(game.elapsed)
	tier_text.text = str(progress.TIER_NAMES[progress.tier()])
	tier_bar.max_value = 1.0
	tier_bar.value = progress.tier_progress()
	toast_time -= dt
	toast_label.modulate.a = clampf(toast_time * 3.0, 0, 1)
	banner_time -= dt
	banner_label.modulate.a = clampf(banner_time * 2.5, 0, 1)
	var fade := clampf(9.0 - game.elapsed, 0, 1)
	for i in range(2):
		hints[i].modulate.a = fade
		var active: bool = game.leech.fingers.values().any(func(finger): return finger.side == i)
		pads[i].modulate.a = move_toward(pads[i].modulate.a, 1.0 if active else maxf(fade, 0.35), dt * 6.0)
	feat_time -= dt
	feat_label.modulate.a = clampf(feat_time * 2.0, 0, 1)
	combo_label.visible = game.combo >= 5
	combo_bar.visible = combo_label.visible
	if combo_label.visible:
		combo_label.text = "%d COMBO" % game.combo
		combo_bar.max_value = game.combo_window()
		combo_bar.value = game.combo_time
	if game.mega > 0:
		tier_text.text = "MEGA LEECH!"
		tier_bar.value = game.mega / 7.0
	boss_box.visible = game.director.boss != null and game.director.boss.meal < game.director.boss.capacity
	if boss_box.visible:
		boss_name.text = game.director.boss.spec.name
		boss_bar.max_value = game.director.boss.capacity
		boss_bar.value = boss_bar.max_value - game.director.boss.meal
	struggle_box.visible = game.captor != null and not game.dying
	if struggle_box.visible:
		struggle_bar.max_value = game.struggle_needed
		struggle_bar.value = game.struggle
		struggle_label.pivot_offset = struggle_label.size * 0.5
		struggle_label.scale = Vector2.ONE * (1.0 + 0.09 * sin(Time.get_ticks_msec() * 0.03))
	hit_flash = move_toward(hit_flash, 0.0, dt * 2.6)
	vignette.set_shader_parameter("hit", hit_flash)
	vignette.set_shader_parameter("danger", 1.0 if game.captor != null else (0.5 if game.health < progress.max_health() * 0.3 else 0.0))

func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]

# --- Screens -----------------------------------------------------------------
func close() -> void:
	screen = ""
	hud.visible = game.running
	for child in overlay.get_children():
		overlay.remove_child(child)
		child.queue_free()

func open(name_value: String, dim: float = 0.62) -> Control:
	close()
	screen = name_value
	opened_at = Time.get_ticks_msec()
	hud.hide()
	var back := ColorRect.new()
	back.color = Color(0.01, 0.05, 0.04, dim)
	back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Bleed under the safe-area insets.
	place(back, -200, -200, 200, 200, Rect2(0, 0, 1, 1))
	overlay.add_child(back)
	var holder := MarginContainer.new()
	holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	overlay.add_child(holder)
	return holder

func spacer(grow_ratio: float = 1.0) -> Control:
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	gap.size_flags_stretch_ratio = grow_ratio
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	return gap

func dna_chip(prefix: String = "") -> HBoxContainer:
	var chip := row(8)
	chip.alignment = BoxContainer.ALIGNMENT_CENTER
	chip.add_child(Icon.new("dna", 48))
	chip.add_child(text("%s%d DNA" % [prefix, game.progress.dna], 34, Color("9be4ff"), true))
	return chip

func toggle(label_value: String, key: String) -> Button:
	var result: Button
	var state := func() -> String: return "%s: %s" % [label_value, "ON" if game.progress.get(key) else "OFF"]
	result = button(state.call(), func():
		game.progress.set(key, not game.progress.get(key))
		game.progress.save_profile()
		result.text = state.call(), 88, 30)
	return result

func show_title() -> void:
	var stack := column(16)
	open("title", 0.42).add_child(stack)
	stack.add_child(spacer(0.6))
	var name_label := text("LEECH, PLEASE.", 104, PINK, true)
	name_label.add_theme_constant_override("outline_size", 22)
	stack.add_child(name_label)
	stack.add_child(text("Eat small. Grow big. Don't get swallowed.", 34))
	stack.add_child(spacer())
	var play := row(20)
	stack.add_child(play)
	var start := button("PLAY", func(): game.start_run(), 150, 72, true)
	play.add_child(start)
	var extras := row(20)
	stack.add_child(extras)
	extras.add_child(button("LEECHES", func(): show_breeds(), 96, 38))
	extras.add_child(button("EVOLVE", func(): show_shop(show_title), 96, 38))
	extras.add_child(button("FEATS %d/%d" % [game.progress.feats.size(), game.progress.FEATS.size()], func(): show_feats(), 96, 38))
	var options := row(20)
	options.add_child(toggle("MUSIC", "music"))
	options.add_child(toggle("SOUND", "sound"))
	stack.add_child(options)
	stack.add_child(bloodline())

func bloodline() -> HBoxContainer:
	var progress = game.progress
	var line := row(26)
	line.add_child(text("BLOODLINE LV %d" % progress.level, 32, GOLD, true))
	var meter := bar(GOLD, 26)
	meter.size_flags_horizontal = SIZE_EXPAND_FILL
	meter.size_flags_vertical = SIZE_SHRINK_CENTER
	meter.min_value = progress.floor_xp(progress.level)
	meter.max_value = progress.threshold()
	meter.value = progress.xp
	line.add_child(meter)
	line.add_child(dna_chip())
	return line

func show_pause() -> void:
	var stack := column(20)
	open("pause", 0.75).add_child(stack)
	stack.add_child(spacer())
	stack.add_child(text("PAUSED", 80, CREAM, true))
	stack.add_child(button("RESUME", func(): game.resume(), 130, 58, true))
	var options := row(20)
	options.add_child(toggle("MUSIC", "music"))
	options.add_child(toggle("SOUND", "sound"))
	stack.add_child(options)
	stack.add_child(button("END RUN AND COLLECT DNA", func(): game.finish(false, "You slunk back into the mud."), 96, 34))
	stack.add_child(spacer())

func show_mutations(options: Array[String]) -> void:
	var stack := column(16)
	open("mutations", 0.72).add_child(stack)
	stack.add_child(text("LEVEL %d — MUTATE!" % (game.progress.run_level - game.progress.pending + 1), 56, GOLD, true))
	var cards := row(20)
	cards.size_flags_vertical = SIZE_EXPAND_FILL
	stack.add_child(cards)
	for key in options:
		var card := button("", func(): game.choose_mutation(key), 440)
		card.size_flags_vertical = SIZE_EXPAND_FILL
		fill_card(card, game.progress.card(key))
		cards.add_child(card)

func fill_card(card: Control, data: Dictionary) -> void:
	var edge: Color = {"weapon": PINK, "passive": Color("6fd0a4"), "evolution": GOLD}[data.style]
	var evolution: bool = data.style == "evolution"
	card.add_theme_stylebox_override("panel" if card is Panel else "normal", box(Color("4a3a10") if evolution else Color("15332a"), 30, edge, 8 if evolution else 5, 16))
	var inside := column(10)
	inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 22)
	inside.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(inside)
	inside.add_child(Icon.new(data.icon, 140))
	inside.add_child(wrapped(str(data.name).to_upper(), 38, GOLD if evolution else CREAM, true))
	inside.add_child(wrapped(data.text, 30, Color("cfe8d6")))
	inside.add_child(text(data.tag, 32, GOLD if data.tag != "" and not str(data.tag).begins_with("RANK") else edge, true))
	if data.hint != "": inside.add_child(wrapped(data.hint, 26, GOLD))

func show_treasure(cards_data: Array) -> void:
	var stack := column(16)
	open("treasure", 0.72).add_child(stack)
	stack.add_child(text("TREASURE!" if cards_data.size() < 3 else "JACKPOT!", 64, GOLD, true))
	var cards := row(20)
	cards.size_flags_vertical = SIZE_EXPAND_FILL
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(cards)
	for i in range(cards_data.size()):
		var card := Panel.new()
		card.custom_minimum_size = Vector2(400, 380)
		card.size_flags_vertical = SIZE_EXPAND_FILL
		card.mouse_filter = MOUSE_FILTER_IGNORE
		fill_card(card, cards_data[i])
		cards.add_child(card)
		card.modulate.a = 0
		var pop := create_tween()
		pop.tween_interval(0.12 + i * 0.3)
		pop.tween_callback(func(): game.audio.play("levelup", -8.0, 1.0 + i * 0.2))
		pop.tween_property(card, "modulate:a", 1.0, 0.15)
	stack.add_child(button("DELICIOUS!", func(): game.resume(), 120, 52, true))

func back_header(title: String) -> VBoxContainer:
	var stack := column(16)
	open(title.to_lower(), 0.88).add_child(stack)
	var head := row(20)
	stack.add_child(head)
	var leave := button("BACK", show_title, 88, 34)
	leave.size_flags_horizontal = SIZE_FILL
	leave.custom_minimum_size.x = 200
	head.add_child(leave)
	var heading := text(title, 46, CREAM, true)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(heading)
	head.add_child(dna_chip())
	return stack

func show_breeds() -> void:
	var stack := back_header("LEECHES")
	var cards := row(16)
	cards.size_flags_vertical = SIZE_EXPAND_FILL
	stack.add_child(cards)
	for key in game.progress.BREEDS:
		var data: Dictionary = game.progress.BREEDS[key]
		var open_now: bool = game.progress.unlocked(key)
		var chosen: bool = game.progress.breed == key
		var card := button("", func():
			game.progress.breed = key
			game.progress.save_profile()
			game.leech.recolor()
			show_breeds(), 440)
		card.disabled = not open_now
		card.size_flags_vertical = SIZE_EXPAND_FILL
		if open_now: card.add_theme_stylebox_override("normal", box(Color("15332a"), 26, GOLD if chosen else data.color, 8 if chosen else 4, 12))
		cards.add_child(card)
		var inside := column(12)
		inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 14)
		inside.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(inside)
		var portrait := Icon.new("leech", 150)
		portrait.tint = data.color if open_now else Color("3a4a44")
		inside.add_child(portrait)
		inside.add_child(wrapped(str(data.name).to_upper(), 32, CREAM, true))
		inside.add_child(wrapped(data.text if open_now else "Unlock: %s" % game.progress.FEATS[data.feat].text, 27, Color("cfe8d6")))
		inside.add_child(text("PLAYING" if chosen else ("TAP TO PLAY" if open_now else "LOCKED"), 27, GOLD if chosen else Color("9fc7ae"), true))

func show_feats() -> void:
	var stack := back_header("FEATS")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	stack.add_child(grid)
	for key in game.progress.FEATS:
		var data: Dictionary = game.progress.FEATS[key]
		var done: bool = game.progress.feats.has(key)
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		tile.size_flags_vertical = SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel", box(Color("4a3a10") if done else Color("15332a"), 20, GOLD if done else Color("3d6b56"), 3, 10))
		grid.add_child(tile)
		var inside := column(2)
		inside.alignment = BoxContainer.ALIGNMENT_CENTER
		tile.add_child(inside)
		inside.add_child(text(str(data.name).to_upper(), 30, GOLD if done else CREAM, true))
		inside.add_child(wrapped(data.text, 26, Color("cfe8d6")))
		var prize := "DONE" if done else "%d DNA" % data.dna
		for breed in game.progress.BREEDS:
			if game.progress.BREEDS[breed].feat == key and not done: prize += " + %s" % game.progress.BREEDS[breed].name
		inside.add_child(text(prize, 26, Color("9be4ff"), true))

func wrapped(value: String, font_size: int, color: Color, heavy: bool = false) -> Label:
	var label := text(value, font_size, color, heavy)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func show_shop(back: Callable) -> void:
	var stack := column(16)
	open("shop", 0.88).add_child(stack)
	var head := row(20)
	stack.add_child(head)
	var leave := button("BACK", back, 88, 34)
	leave.size_flags_horizontal = SIZE_FILL
	leave.custom_minimum_size.x = 200
	head.add_child(leave)
	var heading := text("PERMANENT EVOLUTION", 46, CREAM, true)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(heading)
	head.add_child(dna_chip())
	# Eight big tiles fit without scrolling, so nothing competes with a swipe.
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	stack.add_child(grid)
	for key in game.progress.META:
		var data: Dictionary = game.progress.META[key]
		var rank := int(game.progress.upgrades[key])
		var full := rank >= int(data.max)
		var affordable: bool = game.progress.can_buy(key)
		var tile := button("", func():
			if game.progress.purchase(key):
				game.audio.play("levelup", -8.0)
				show_shop(back), 250)
		tile.size_flags_vertical = SIZE_EXPAND_FILL
		tile.disabled = not affordable
		if affordable: tile.add_theme_stylebox_override("normal", box(Color("1d4436"), 24, GOLD, 4, 12))
		grid.add_child(tile)
		var inside := column(4)
		inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 12)
		inside.alignment = BoxContainer.ALIGNMENT_CENTER
		tile.add_child(inside)
		inside.add_child(Icon.new(key, 70))
		inside.add_child(text(str(data.name).to_upper(), 28, CREAM, true))
		inside.add_child(wrapped(str(data.text), 26, Color("cfe8d6")))
		var line := row(16)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_child(text("%d/%d" % [rank, data.max], 28, Color("9fc7ae"), true))
		line.add_child(text("MAX" if full else "%d DNA" % game.progress.cost(key), 30, GOLD if affordable or full else Color("a8908a"), true))
		inside.add_child(line)

func show_results(victory: bool, reason: String, gained: int, levels: int) -> void:
	var stack := column(16)
	open("results", 0.8).add_child(stack)
	stack.add_child(spacer(0.5))
	stack.add_child(text("APEX LEECH!" if victory else "DEVOURED", 88, GOLD if victory else PINK, true))
	stack.add_child(wrapped(reason, 34, CREAM))
	var stats := row(16)
	stack.add_child(stats)
	for pair in [["TIME", clock(game.elapsed)], ["LEVEL", str(game.progress.run_level)], ["KILLS", str(game.progress.kills)], ["BEST COMBO", str(game.best_combo)], ["SIZE", str(game.progress.TIER_NAMES[game.progress.tier()])]]:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", box(Color("15332a"), 20, Color("3d6b56"), 2, 12))
		var cell := column(0)
		cell.add_child(text(pair[0], 26, Color("9fc7ae"), true))
		cell.add_child(text(pair[1], 44 if pair[1].length() < 8 else 28, CREAM, true))
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		panel.add_child(cell)
		stats.add_child(panel)
	stack.add_child(text("+%d DNA carried to your next leech%s" % [gained, "   •   BLOODLINE LEVEL UP!" if levels > 0 else ""], 34, Color("9be4ff"), true))
	stack.add_child(spacer(0.5))
	var actions := row(20)
	stack.add_child(actions)
	if victory:
		var stay := button("KEEP FEASTING", func(): game.keep_feasting(), 140, 52, true)
		stay.size_flags_stretch_ratio = 1.6
		actions.add_child(stay)
	var again := button("PLAY AGAIN", func(): game.restart(), 140, 50 if victory else 58, not victory)
	again.size_flags_stretch_ratio = 1.6
	actions.add_child(again)
	actions.add_child(button("EVOLVE", func(): show_shop(func(): show_results(victory, reason, gained, levels)), 140, 50))
	stack.add_child(bloodline())
