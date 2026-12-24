extends Node
## Layered procedural music plus a small voice pool, so rapid kills never cut each other off.
const SOUNDS := ["latch", "bird", "lunge", "chomp", "pickup", "levelup", "hurt", "frog", "hiss", "roar", "tier", "zap", "defeat"]
var game
var streams := {}
var voices: Array[AudioStreamPlayer] = []
var next_voice := 0
var last_played := {}
var music := AudioStreamPlayer.new()
var layers := AudioStreamSynchronized.new()
var rain := AudioStreamPlayer.new()
var slurp := AudioStreamPlayer.new()
var danger := 0.0
var groove := 0.0

func looped(name_value: String) -> AudioStreamWAV:
	var stream := load("res://assets/%s.wav" % name_value) as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(round(stream.get_length() * stream.mix_rate))
	return stream

func setup(world: Node3D) -> void:
	game = world
	for key in SOUNDS: streams[key] = load("res://assets/%s.wav" % key)
	for i in range(8):
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		voices.append(voice)
	layers.stream_count = 3
	for i in range(3):
		layers.set_sync_stream(i, looped(["music_ambient", "music_groove", "music_danger"][i]))
		layers.set_sync_stream_volume(i, -4.0 if i == 0 else -60.0)
	music.stream = layers
	music.volume_db = -9
	rain.stream = looped("rain")
	rain.volume_db = -30
	slurp.stream = load("res://assets/suction.wav")
	slurp.volume_db = -13
	for player in [music, rain, slurp]: add_child(player)

func play(key: String, volume: float = -10.0, pitch: float = 1.0) -> void:
	if game.smoke or not game.progress.sound: return
	var now := Time.get_ticks_msec()
	if now - int(last_played.get(key, -1000)) < 45: return
	last_played[key] = now
	var voice := voices[next_voice]
	next_voice = (next_voice + 1) % voices.size()
	voice.stream = streams[key]
	voice.volume_db = volume
	voice.pitch_scale = pitch * randf_range(0.94, 1.06)
	voice.play()

func keep(player: AudioStreamPlayer, wanted: bool) -> void:
	if wanted and not player.playing: player.play()
	elif not wanted and player.playing: player.stop()

## Music keeps playing under menus; only its rhythm and danger layers follow the action.
func _process(dt: float) -> void:
	if game == null or game.smoke: return
	keep(music, game.progress.music)
	keep(rain, game.progress.sound)
	keep(slurp, game.progress.sound and game.feeding and not game.paused)
	groove = move_toward(groove, 1.0 if game.running else 0.0, dt * 0.8)
	danger = move_toward(danger, game.danger if game.running and not game.paused else 0.0, dt * 0.7)
	layers.set_sync_stream_volume(1, linear_to_db(maxf(groove, 0.001)) - 3.0)
	layers.set_sync_stream_volume(2, linear_to_db(maxf(danger, 0.001)) - 3.0)
	music.volume_db = move_toward(music.volume_db, -16.0 if game.paused and game.running else -9.0, dt * 20.0)
