extends SceneTree
# Plays the prime beat through the real mixer (dummy driver, nothing reaches the speakers) and reads
# the output meters. Usage: --audio-driver Dummy --script res://tests/prime_audio_probe.gd
var game: Control

func _initialize() -> void:
	call_deferred("run")

func measure(what: String, stream: AudioStream) -> void:
	var audio = game.audio
	var top := -200.0
	audio.prime_strike(2, PackedVector2Array())
	var v: AudioStreamPlayer = audio.last_voice
	if stream != null:
		v.stream = stream
		v.play()
	for i in range(40):
		await process_frame
		top = maxf(top, AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index("Master"), 0))
	print("PROBE %s bus=%s vol=%.1f pitch=%.2f len=%.2f playing=%s master_peak=%.1f" % [what, v.bus, v.volume_db, v.pitch_scale, v.stream.get_length(), v.playing, top])
	v.stop()
	for i in range(30):
		await process_frame

func run() -> void:
	game = preload("res://scenes/main.tscn").instantiate()
	game.store.enabled = false
	root.add_child(game)
	await process_frame
	game.saved = {}
	game.start_game()
	game.audio.enabled = true
	for i in range(20):
		await process_frame
	print("PROBE effects=%s enabled=%s master_mute=%s" % [game.audio.effects_level, game.audio.enabled, AudioServer.is_bus_mute(0)])
	await measure("new", null)
	await measure("old", AudioStreamOggVorbis.load_from_file("G:/audio_library/old_sfx/prime_beat_0.ogg"))
	quit(0)
