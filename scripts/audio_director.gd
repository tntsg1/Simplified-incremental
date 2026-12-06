extends Node

# Designed effects (tools/sfx_design.py): key -> number of variants.
const BodyArsenal = preload("res://scripts/body_arsenal.gd")
const SFX: Dictionary = preload("res://assets/audio/sfx/sfx_manifest.json").data
# Per-role mix levels (dB on top of the files' own loudness targets).
const LEVEL := {"ult": -5.0, "ult_event": -9.0, "boss": -5.0, "flow": -5.0, "body": -12.0, "fire": -9.0, "fire_side": -15.0, "turret": -17.0, "hit": -13.0, "kill": -10.0, "kill_big": -6.0, "coin": -11.0, "ui": -6.0, "reward": -6.0}
# The held machine loops, set so their peaks match a turret shot, and like every effect they follow
# the effects slider (loop_db). The engine stands forward only inside the core, with the battle stopped.
const GEAR_LEVEL := -13.0
const BURN_LEVEL := -16.0  # Core Siege at full overload: a low burn under everything
const SPIN_LEVEL := -13.0  # cut to the gear loop's loudness: a free flywheel runs in its place
const JET_LEVEL := -6.0
const RAPID_LEVEL := -10.0  # under the guns, not over them
const OVERCLOCK_SEMIS := 1.5  # how much higher the guns sound at double rate
const TAIL_UNDER := 7.0  # the overclock sizzle sits this far under its shot
const MUSIC_FADE := 1.2  # seconds of an ordinary crossfade
const JUMP_IN := 2.5  # the jump's music rising out of the quiet the forge left
const JUMP_OUT := 3.0  # and the new chapter's coming up through its tail
const ENGINE_BATTLE := -15.0
const ENGINE_FORGE := -1.0
# Pentatonic steps for sounds that climb (Fourier notes, prime beats).
const PENTA: Array[int]=[0,2,4,7,9]
# How many copies of one sound may ring at once.
const CAP := {"turret": 2, "coin": 3, "ui_click": 2}
# Local music trial: keep the original title theme, use the selected recordings
# for chapter ambience, boss combat, enrage and the scale transition.
const TRACKS: Array[String]=["music/ch01_city","music/solar_wind","music/solar_wind","music/dockside","music/dockside","music/dockside","music/glass","music/glass","music/dockside","music/glass"]
var voices: Array[AudioStreamPlayer]=[]
var priority_voices: Array[AudioStreamPlayer]=[]
var priority_cursor: int=0
var voice_cursor: int=0
var music: Array[AudioStreamPlayer]=[]
var tension: AudioStreamPlayer
var current_track: int=-1
var current_music_key: String=""
# A score that overrides the chapter music (the ending): track key and where it starts.
var forced_music: String=""
var forced_from: float=0.0
var forced_level: float=-11.0
var active_music: int=1
var music_gains: Array[float]=[0.0,0.0]
var music_resume: Dictionary={}
var streams: Dictionary={}
var fire_limits: Array[float]=[0,0,0,0,0,0,0,0,0,0]
var hit_limits: Array[float]=[0,0,0,0,0,0,0,0,0,0]
var hit_limit: float=0
var event_limits: Dictionary={}
var material_limit: float=0
var destruction_limit: float=0
var big_limit: float=0
var turret_limit: float=0
var coin_limit: float=0
var coin_streak: int=0
var coin_quiet: float=0
var ult_stream: int=0
# Recent-sound pressure: the busier the field, the further each new sound sits back.
var pressure: float=0
var last_variant: Dictionary={}
# How many times each designed sound actually started (diagnostics and tests).
var played: Dictionary={}
var last_voice: AudioStreamPlayer
var sim_ref: RefCounted
# While an ultimate plays it owns the mix: everything else steps back.
var ult_duck: float=0.0
var ult_voice: AudioStreamPlayer
var focus_weapon: int=0
var enabled: bool=true
var stage_index: int=0
var last_mode: String=""
var alarm_second: int=-1
var stage_now: int=0
var random:=RandomNumberGenerator.new()
var music_level: float=.55
var menu_music: String=""  # a screen's own music, over whatever the fight would play
var music_fade: float=MUSIC_FADE  # seconds the crossfade under way takes
var music_bed: float=1.0  # how far the forge has drawn the fight's music down
var music_bed_goal: float=1.0
var music_bed_rate: float=2.0
var gear_player: AudioStreamPlayer
var spin_player: AudioStreamPlayer
var jet_player: AudioStreamPlayer
var rapid_player: AudioStreamPlayer
var engine_player: AudioStreamPlayer
var gear_level: float=0.0
var burn_player: AudioStreamPlayer
var burn_level: float=0.0
var spin_level: float=0.0
var jet_level: float=0.0
var rapid_level: float=0.0
var fire_tempo: float=1.0  # how much faster than usual every gun is running
var boost_seen: float=1.0  # the overclock last heard: a rise sounds the switch, a fall the power-down
var tail_limit: float=0
var effects_level: float=.65
# Space in the mix (default_bus_layout.tres): field sounds sit left or right where they happen
# (five panned lanes into "Skyguard SFX"); the lead (interface, ultimates) stays centred and clear.
const PAN_BUSES: Array[String]=["SFX L2","SFX L1","SFX C","SFX R1","SFX R2"]
var pan_of: Callable  # field point -> 0..1 across the screen (main.gd)
# Behind a menu the battle sounds as if through the glass: low-passed, music a little less.
var muffled: bool=false
var muffle: float=0.0
var siege_muffle: float=0.0  # Core Siege: the music held closed, opening as the overload climbs
# An ultimate's wind-up hushes the field and the music; its impact brings everything back at once.
var hush: float=0.0
var ult_landed: bool=true
var cinematic_cut: bool=false

func _exit_tree() -> void:
	for player in voices+priority_voices+music:
		player.stop()
		player.stream=null
	if is_instance_valid(tension):
		tension.stop()
		tension.stream=null
	streams.clear()

func _ready() -> void:
	random.seed=7823
	for bus in ["Skyguard Mix","Skyguard Music","Skyguard SFX"]:
		if AudioServer.get_bus_index(bus)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
			AudioServer.set_bus_send(AudioServer.bus_count-1,"Master" if bus=="Skyguard Mix" else "Skyguard Mix")
	# The buses live in default_bus_layout.tres: the web build's sample playback only
	# mirrors buses that exist at startup (runtime-added ones played nothing in browsers).
	# Web ignores bus effects, so the missing limiter is offset by a little master headroom.
	if OS.has_feature("web"):
		AudioServer.set_bus_volume_db(0,-3.0)
	var master: int=AudioServer.get_bus_index("Skyguard Mix")
	# Gain follows the quiet calibrated source clips; the limiter stays last.
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Skyguard Music"),5)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Skyguard SFX"),0)
	if AudioServer.get_bus_effect_count(master)==0:
		var limiter:=AudioEffectLimiter.new()
		limiter.threshold_db=-8
		limiter.ceiling_db=-5
		AudioServer.add_bus_effect(master,limiter)
	for i in range(32):
		var player:=AudioStreamPlayer.new()
		player.bus="Skyguard SFX"
		add_child(player)
		voices.append(player)
	for i in range(8):
		var player:=AudioStreamPlayer.new()
		player.bus="Skyguard SFX"
		add_child(player)
		priority_voices.append(player)
	for i in range(2):
		var player:=AudioStreamPlayer.new()
		player.bus="Skyguard Music"
		player.volume_db=-60
		add_child(player)
		music.append(player)
	tension=AudioStreamPlayer.new()
	tension.bus="Skyguard Music"
	tension.stream=get_stream("boss_pulse")
	tension.stream.loop=true
	tension.volume_db=-50
	add_child(tension)
	# Every button anywhere in the game clicks (no hover sound, by request).
	get_tree().node_added.connect(hook_button)

func hook_button(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(func(): sfx("ui_click",LEVEL.ui))

func get_stream(key: String) -> AudioStream:
	if not streams.has(key):
		streams[key]=load("res://assets/audio/"+key+".ogg")
	return streams[key]

func prepare_stage(index: int) -> void:
	if index in range(TRACKS.size()):
		get_stream(TRACKS[index])

func set_enabled(value: bool) -> void:
	enabled=value
	for bus in ["Skyguard Music","Skyguard SFX"]:
		var level: float=music_level if bus=="Skyguard Music" else effects_level
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus),not value or level<=0)

func play(key: String, volume: float=-10, pitch: float=1.0, vary: bool=false, important: bool=false) -> void:
	# Progression cues now come from the designed set; the old procedural alarm,
	# victory and failure stingers stay silent until their replacements land.
	match key:
		"purchase":sfx("purchase",LEVEL.reward,1.0,true)
		"milestone":sfx("milestone",LEVEL.reward,1.0,true)
		"wave_clear":sfx("wave_clear",LEVEL.reward,1.0,true)

func sfx(key: String, volume: float=0.0, pitch: float=1.0, important: bool=false, pan: float=-1.0) -> void:
	if not enabled or effects_level<=0 or not SFX.has(key):
		return
	var same: int=0
	for player in voices:
		if player.playing and player.get_meta("key","")==key:same+=1
	if same>=int(CAP.get(key,3)) and not important:
		return
	var count: int=int(SFX[key])
	var pick: int=random.randi()%count
	if count>1 and pick==int(last_variant.get(key,-1)):
		pick=(pick+1)%count
	if key=="foil_flatten":
		pick=(int(last_variant.get(key,-1))+1)%count
	last_variant[key]=pick
	var voice: AudioStreamPlayer
	if important:
		voice=priority_voices[priority_cursor]
		priority_cursor=(priority_cursor+1)%priority_voices.size()
	else:
		voice=voices[voice_cursor]
		voice_cursor=(voice_cursor+1)%voices.size()
	# Dense fights duck each new sound a little, never the important ones.
	# Coins duck with a crowded fight like everything else, but not under an ultimate:
	# the loot stream that follows it is the payoff.
	var duck: float=0.0 if important else -minf(9.0,3.0*log(1.0+pressure/3.0)/log(2.0))+(0.0 if key=="coin" else ult_duck)
	pressure+=1.0
	voice.stop()
	voice.bus=lane(key,pan)
	voice.stream=get_stream("sfx/"+key+"_"+str(pick))
	voice.volume_db=volume+duck+linear_to_db(maxf(.01,effects_level))
	voice.pitch_scale=pitch*(1.0 if key=="coin" else random.randf_range(.97,1.03))
	voice.set_meta("key",key)
	voice.play()
	played[key]=int(played.get(key,0))+1
	last_voice=voice

func lane(key: String, pan: float) -> String:
	# Upgrades and purchases sound inside the Defense Circuit and the star chart, where the
	# field's bus is muffled: they take the clear lead so their bright click is heard.
	if key.begins_with("ult_") or key.begins_with("ui_") or key.begins_with("upgrade") or key=="purchase":
		return "Skyguard Lead"
	# Money counted outside a fight (the expedition's pay-out, the stop) must ring bright, not through
	# the field's closed-down bus.
	if muffled and key.begins_with("coin"):
		return "Skyguard Lead"
	# An ultimate's own beats land while the field is hushed for it, and the hush must not take them.
	if key.begins_with("prime_") or key.begins_with("drop_") or key=="fourier_note" or key=="foil_flatten" or key=="launch_go":
		return "Skyguard Lead"
	if pan<0.0:
		return "SFX C"
	return PAN_BUSES[clampi(int(pan*5.0),0,4)]

func pan_at(point: Vector2) -> float:
	return clampf(float(pan_of.call(point)),0.0,1.0) if pan_of.is_valid() else -1.0

func fire(index: int, _point: Vector2, _end: Vector2, _critical: bool) -> void:
	if index<0 or index>=fire_limits.size() or fire_limits[index]>0:
		return
	var focus: bool=index==focus_weapon
	# The pulsar lighthouse fires in fours: its beat must survive the limiter.
	fire_limits[index]=((.075 if index==6 else .11) if focus else .34)/fire_tempo
	sfx("w%d_fire" %index,LEVEL.fire if focus else LEVEL.fire_side,hot_pitch(),false,pan_at(_point))
	if fire_tempo>1.01 and tail_limit<=0:
		# Overclocked: a short electric sizzle just after the shot, the gun running hot.
		tail_limit=.09
		var level: float=(LEVEL.fire if focus else LEVEL.fire_side)-TAIL_UNDER
		var pan: float=pan_at(_point)
		get_tree().create_timer(.035).timeout.connect(func(): sfx("overclock_tail",level,1.0,false,pan))

func overclock_edges(sim: RefCounted) -> void:
	# Every gun sped up (core lever, flywheel): a switch thrown as a boost comes on, power falling
	# away as one runs out. Read from the boosts themselves, so pausing or a menu is no edge.
	if sim.paused:
		return
	var now: float=float(sim.LateGame.fire_rate(sim))
	if not sim.mode in ["wave","boss"] or bool(sim.get("siege")):
		# Between waves, or in Core Siege (its own overload burn): follow along silently.
		boost_seen=now
		return
	if now>boost_seen+.2:
		sfx("overclock_on",LEVEL.reward,1.0,true)
	elif now<boost_seen-.2:
		sfx("overclock_off",LEVEL.reward-2.0,1.0,true)
	boost_seen=now

func hot_pitch() -> float:
	# Overclocked (core lever, flywheel) the guns run hot: a touch higher, up to 1.5 semitones at double rate.
	return pow(2.0, OVERCLOCK_SEMIS * clampf(fire_tempo - 1.0, 0.0, 1.0) / 12.0)

func turret(_slot: int, _origin: Vector2, _end: Vector2, _critical: bool) -> void:
	if turret_limit>0:
		return
	turret_limit=.12/fire_tempo
	sfx("turret",LEVEL.turret,hot_pitch())

func impact(_point: Vector2, index: int, _amount: float, critical: bool, boss: bool, kind: String) -> void:
	if hit_limit>0 or ult_duck<-6.0:
		return
	var key: String
	var source: String=str(sim_ref.landing_source) if sim_ref!=null else "main"
	if source=="main" and index>=0 and index<hit_limits.size():
		if hit_limits[index]>0:
			return
		hit_limits[index]=.08
		key="w%d_hit" %index
	else:
		# Turret and body rounds land as plain material knocks, kept sparse.
		if material_limit>0:
			return
		material_limit=.14
		var mat: String=str(sim_ref.event_mat) if sim_ref!=null else ("metal" if kind.contains("ship") else "rock")
		key={"metal":"hit_ship","energy":"hit_energy","exotic":"hit_exotic"}.get(mat,"hit_rock")
	hit_limit=.035
	sfx(key,LEVEL.hit+(2.0 if critical or boss else 0.0),.94 if critical else 1.0,false,pan_at(_point))

func destruction(_point: Vector2, _index: int, members: int, boss: bool, kind: String) -> void:
	if boss:
		sfx("boss_death",LEVEL.boss,1.0,true)
	elif ult_duck<-6.0:
		# Kills inside an ultimate are carried by the ultimate's own sound.
		return
	elif kind.contains("elite") or kind=="heavy" or members>=20:
		if big_limit<=0:
			big_limit=.25
			sfx("kill_big",LEVEL.kill_big,1.0,false,pan_at(_point))
	elif ult_duck<-6.0:
		return
	elif destruction_limit<=0:
		destruction_limit=.05
		var mat: String=str(sim_ref.event_mat) if sim_ref!=null else "rock"
		sfx({"metal":"kill_metal","energy":"kill_energy","exotic":"kill_exotic"}.get(mat,"kill"),LEVEL.kill,1.0,false,pan_at(_point))

func coins(count: int, ult_count: int=0) -> void:
	# Loot landing in the wallet. Ordinary coins climb a little in pitch and reset; an ultimate's
	# stream rings up a pentatonic arpeggio over an octave and a half, and lands on a jackpot.
	if count<=0:
		return
	ult_stream+=ult_count
	if coin_limit>0:
		return
	coin_limit=.045
	coin_quiet=0.0
	coin_streak+=1
	if ult_count>0:
		sfx("coin",LEVEL.coin,.8*scale_pitch(coin_streak%8))
	else:
		sfx("coin",LEVEL.coin,1.0+minf(.3,coin_streak*.012))

func ultimate(kind: String, _point: Vector2) -> void:
	ult_landed=false
	if kind=="nuke":
		mech("nuke_silo",0.0,1.0)  # the silo doors part as the warhead goes
	if SFX.has("ult_"+kind):
		sfx("ult_"+kind,LEVEL.ult,1.0,true)
		ult_voice=last_voice

func ultimate_impact(kind: String, _point: Vector2) -> void:
	# The blast cuts the launch dead: silence-then-boom, in sync at any game speed.
	# The field and music come back at once with it.
	ult_landed=true
	hush=0.0
	if not SFX.has("ult_"+kind+"_boom"):
		return
	if is_instance_valid(ult_voice) and ult_voice.playing and str(ult_voice.get_meta("key",""))=="ult_"+kind:
		ult_voice.stop()
	sfx("ult_"+kind+"_boom",LEVEL.ult,1.0,true)

func limited(key: String, gap: float) -> bool:
	# True when `key` played less than `gap` seconds ago (per-key rate limit).
	if float(event_limits.get(key,0.0))>0.0:
		return true
	event_limits[key]=gap
	return false

func scale_pitch(step: int) -> float:
	return pow(2.0,(PENTA[step%5]+12*(step/5))/12.0)

func droplet_arrive(_point: Vector2) -> void:
	sfx("drop_arrive",LEVEL.ult,1.0,true)

func droplet_shatter(_point: Vector2, _radius: float, _pieces: int, boss: bool) -> void:
	if boss or not limited("drop_shatter",.035):
		sfx("drop_shatter",LEVEL.ult_event+(3.0 if boss else 0.0),.8 if boss else 1.0,true)

func flattened(_point: Vector2, _radius: float, _sides: int, _heading: float, _members: int) -> void:
	# Fragments fall in a steady climbing figure over the boom, not a scatter of bells on top of it.
	if not limited("foil_flatten",.18):
		sfx("foil_flatten",LEVEL.ult_event-7.0,1.0,true)

func fourier_hit(_point: Vector2, index: int, total: int) -> void:
	# The pen climbs two octaves of a pentatonic scale over the whole tour.
	if limited("fourier_note",.05):
		return
	var step: int=int(10.0*index/maxf(1.0,total))
	sfx("fourier_note",LEVEL.ult_event,scale_pitch(step),true)

func prime_strike(prime: int, _points: PackedVector2Array) -> void:
	var step: int=maxi(0,[2,3,5,7,11,13,17,19,23,29].find(prime))
	sfx("prime_beat",LEVEL.ult_event+(4.0 if step==9 else float(step)*.3),scale_pitch(step)*.5,true)
	if step==9:
		# The tenth prime crowns the run with the full chord.
		sfx("prime_finale",LEVEL.ult,1.0,true)

func boss_skill(event: String, kind: String, _point: Vector2) -> void:
	match event:
		"windup":sfx("boss_windup",LEVEL.boss,.85 if kind.begins_with("tidal_tear") else 1.0,true)
		"fire":
			# Signature moves are voiced from the recorded library until their own takes exist.
			if kind.begins_with("tidal_tear"):
				sfx("body_quake",LEVEL.boss+2.0,.8,true)
				sfx("boss_meteor_rain",LEVEL.boss-3.0,.9,true)
			else:
				sfx("boss_"+kind,LEVEL.boss,1.0,true)
		"broken":
			sfx("boss_broken",LEVEL.boss,1.0,true)
			if kind.begins_with("tidal_tear"): sfx("shield_break",LEVEL.boss,.8,true)
		"phase":
			sfx("boss_enrage",LEVEL.boss+2.0,.85,true)
			sfx("kill_big",LEVEL.boss,.6,true)
		"struck":
			if not limited("boss_struck",.12): sfx("hit_rock",LEVEL.boss,.7)
		"sat_down":
			sfx("kill_big",LEVEL.boss,.8,true)
			sfx("shield_break",LEVEL.boss-2.0,.7,true)
		"enrage":
			if stage_now == 0: sfx("boss_enrage",LEVEL.boss,1.0,true)  # later chapters voice the "phase" event

func late_event(kind: String, _point: Vector2) -> void:
	# Chapters 7-10's hand-skill layer (late_game.gd), voiced from the existing library.
	match kind:
		"overload": sfx("body_quasar", LEVEL.ult_event, 1.15, true)
		"knock": sfx("core_knock", LEVEL.ui, 1.0, true)
		"weak_open": sfx("boss_tick", LEVEL.boss, 1.25, true)
		"weak_hit": sfx("shield_break", LEVEL.boss, 1.2, true)
		"weak_break": sfx("boss_broken", LEVEL.boss + 2.0, 1.0, true)
		"jam":
			if not limited("late_jam", .5):
				sfx("deflect", LEVEL.hit, .7)
		"runner_go":
			if not limited("late_runner", .25):
				sfx("body_rail", LEVEL.body + 3.0, 1.3)
		"spawn_rift": sfx("body_vortex", LEVEL.boss, .7, true)
		"spawn_bastion":
			if not limited("late_bastion", .5):
				sfx("boss_tidal_shield", LEVEL.boss - 4.0, 1.1)
		"rift_closed": sfx("shield_break", LEVEL.hit, .7)

func boss_launched(_point: Vector2, _count: int) -> void:
	if not limited("boss_escort",.4):
		sfx("boss_escort",LEVEL.boss-4.0)

func deflected(_point: Vector2, _heading: Vector2, _turned: float) -> void:
	if not limited("deflect",.15):
		sfx("deflect",LEVEL.hit)

func body_strike(kind: String, _stage: int, _slot: int, _origin: Vector2, _end: Vector2, _points: PackedVector2Array, _critical: bool) -> void:
	if limited("body",.12) or limited("body_"+kind,.3):
		return
	# Every named body weapon has its own voice; a missing one borrows the closest, pitched apart.
	var voice: String = kind if SFX.has("body_"+kind) else str(BodyArsenal.SOUND.get(kind, kind))
	sfx("body_"+voice,LEVEL.body,1.0 if voice == kind else 0.82 + float(absi(hash(kind)) % 37) / 100.0,false,pan_at(_end))

func shell_burst(_point: Vector2, _radius: float, _stage: int, _critical: bool) -> void:
	if not limited("body_shell",.14):
		sfx("body_shell",LEVEL.body,1.0,false,pan_at(_point))

func shield_broken(_point: Vector2, _radius: float) -> void:
	if ult_duck<-6.0:
		return
	if not limited("shield_break",.12):
		sfx("shield_break",LEVEL.kill,1.0,false,pan_at(_point))

func enemy_split(_point: Vector2, _pieces: int) -> void:
	if not limited("enemy_split",.1):
		sfx("enemy_split",LEVEL.kill,1.0,false,pan_at(_point))

func minion_launched(_point: Vector2) -> void:
	if not limited("minion_launch",.25):
		sfx("minion_launch",LEVEL.kill-3.0,1.0,false,pan_at(_point))

func apply_space() -> void:
	# Bus-level space: the hush lowers the field and music; the muffle closes their high end.
	var sfx_bus: int=AudioServer.get_bus_index("Skyguard SFX")
	var music_bus: int=AudioServer.get_bus_index("Skyguard Music")
	if sfx_bus<0 or music_bus<0:
		return
	var h: float=hush*hush*(3.0-2.0*hush)
	AudioServer.set_bus_volume_db(sfx_bus,-26.0*h)
	AudioServer.set_bus_volume_db(music_bus,5.0-22.0*h)
	for pair in [[sfx_bus,700.0],[music_bus,1600.0]]:
		if AudioServer.get_bus_effect_count(int(pair[0]))>0:
			var lp=AudioServer.get_bus_effect(int(pair[0]),0)
			if lp is AudioEffectLowPassFilter:
				# Sweep in log frequency so the close and open both sound even.
				lp.cutoff_hz=exp(lerpf(log(20000.0),log(float(pair[1])),maxf(muffle,siege_muffle) if int(pair[0])==music_bus else muffle))

func ui(key: String) -> void:
	sfx(key,LEVEL.ui,1.0,true)

func gears(amount: float, pitch: float) -> void:
	# The lever's train of gears: a held loop whose level and speed follow the handle.
	if amount <= 0.01 and (gear_player == null or not gear_player.playing):
		return
	if gear_player == null:
		gear_player = AudioStreamPlayer.new()
		gear_player.bus = "Skyguard SFX"
		var loop: AudioStreamOggVorbis = get_stream("sfx/gear_loop_0")
		loop.loop = true
		gear_player.stream = loop
		add_child(gear_player)
	var delta: float = get_process_delta_time()
	gear_level = move_toward(gear_level, amount, delta * (9.0 if amount > gear_level else 5.0))
	gear_player.pitch_scale = pitch
	gear_player.volume_db = loop_db(GEAR_LEVEL) + linear_to_db(maxf(.001, gear_level))
	if gear_level > .01 and not gear_player.playing and enabled and effects_level > 0:
		gear_player.play()
	elif gear_level <= .01 or effects_level <= 0:
		gear_player.stop()

func burn(amount: float) -> void:
	# Core Siege's full overload: a held roar that swells in and dies away with the tier.
	if amount <= 0.01 and (burn_player == null or not burn_player.playing):
		return
	if burn_player == null:
		if not SFX.has("overload_burn"):
			return
		burn_player = AudioStreamPlayer.new()
		burn_player.bus = "Skyguard SFX"
		var loop: AudioStreamOggVorbis = get_stream("sfx/overload_burn_0")
		loop.loop = true
		burn_player.stream = loop
		add_child(burn_player)
	var delta: float = get_process_delta_time()
	burn_level = move_toward(burn_level, amount, delta * (1.5 if amount > burn_level else 2.5))
	burn_player.volume_db = loop_db(BURN_LEVEL) + linear_to_db(maxf(.001, burn_level))
	if burn_level > .01 and not burn_player.playing and enabled and effects_level > 0:
		burn_player.play()
	elif burn_level <= .01 or effects_level <= 0:
		burn_player.stop()

func flywheel(amount: float, pitch: float) -> void:
	# A flywheel running free: it swells and climbs with its speed, and runs down when it is spent.
	if amount <= 0.01 and (spin_player == null or not spin_player.playing):
		return
	if spin_player == null:
		spin_player = AudioStreamPlayer.new()
		spin_player.bus = "Skyguard SFX"
		var loop: AudioStreamOggVorbis = get_stream("sfx/fly_spin_0")
		loop.loop = true
		spin_player.stream = loop
		add_child(spin_player)
	var delta: float = get_process_delta_time()
	spin_level = move_toward(spin_level, amount, delta * (6.0 if amount > spin_level else 2.5))
	spin_player.pitch_scale = pitch
	spin_player.volume_db = loop_db(SPIN_LEVEL) + linear_to_db(maxf(.001, spin_level))
	if spin_level > .01 and not spin_player.playing and enabled and effects_level > 0:
		spin_player.play()
	elif spin_level <= .01 or effects_level <= 0:
		spin_player.stop()

func jet(amount: float) -> void:
	# Steam blowing off: it rises as each chamber opens, and dies quickly when the valve is gone.
	if amount <= 0.01 and (jet_player == null or not jet_player.playing):
		return
	if jet_player == null:
		jet_player = AudioStreamPlayer.new()
		jet_player.bus = "Skyguard Lead"
		var loop: AudioStreamOggVorbis = get_stream("sfx/bleed_jet_0")
		loop.loop = true
		jet_player.stream = loop
		add_child(jet_player)
	var delta: float = get_process_delta_time()
	jet_level = move_toward(jet_level, amount, delta * (9.0 if amount > jet_level else 3.0))
	jet_player.pitch_scale = .9 + .25 * jet_level
	jet_player.volume_db = loop_db(JET_LEVEL) + linear_to_db(maxf(.001, jet_level))
	if jet_level > .01 and not jet_player.playing and enabled and effects_level > 0:
		jet_player.play()
	elif jet_level <= .01 or effects_level <= 0:
		jet_player.stop()

func rapid(amount: float) -> void:
	# The guns at the double: a hammering run of fire under them, for as long as it lasts.
	if amount <= 0.01 and (rapid_player == null or not rapid_player.playing):
		return
	if rapid_player == null:
		rapid_player = AudioStreamPlayer.new()
		rapid_player.bus = "SFX C"
		var loop: AudioStreamOggVorbis = get_stream("sfx/rapid_loop_0")
		loop.loop = true
		rapid_player.stream = loop
		add_child(rapid_player)
	var delta: float = get_process_delta_time()
	rapid_level = move_toward(rapid_level, amount, delta * (8.0 if amount > rapid_level else 2.5))
	rapid_player.pitch_scale = .72 + .18 * rapid_level + .1 * minf(fire_tempo - 1.0, 1.0)
	rapid_player.volume_db = loop_db(RAPID_LEVEL) + linear_to_db(maxf(.001, rapid_level))
	if rapid_level > .01 and not rapid_player.playing and enabled and effects_level > 0:
		rapid_player.play()
	elif rapid_level <= .01 or effects_level <= 0:
		rapid_player.stop()

func loop_db(level: float) -> float:
	return level + linear_to_db(maxf(.01, effects_level))

func engine(amount: float, pitch: float, level: float = ENGINE_FORGE) -> void:
	# The engine in the core: it idles as the jobs wake it and roars once the throttle is home.
	if amount <= .01 and (engine_player == null or not engine_player.playing):
		return
	if engine_player == null:
		engine_player = AudioStreamPlayer.new()
		engine_player.bus = "Skyguard SFX"
		var loop: AudioStreamOggVorbis = get_stream("sfx/engine_loop_0")
		loop.loop = true
		engine_player.stream = loop
		add_child(engine_player)
	engine_player.pitch_scale = pitch
	engine_player.volume_db = loop_db(level) + linear_to_db(maxf(.001, amount))
	if amount > .01 and not engine_player.playing and enabled and effects_level > 0:
		engine_player.play()
	elif amount <= .01 or effects_level <= 0:
		engine_player.stop()

func mech(key: String, volume: float=0.0, pitch: float=1.0) -> void:
	# The core lever's hardware: real recordings, heard over the battle.
	sfx(key,LEVEL.ui+volume,pitch,true)

func music_cue(sim: RefCounted) -> String:
	if menu_music != "":
		return menu_music
	if sim.mode == "title":
		return "bgm_main"
	if sim.mode == "gate":
		return current_music_key
	if sim.mode == "transition":
		return "music/scale_jump"
	if sim.mode == "boss":
		return "music/boss_fury" if sim.enraged else "music/boss_tactical"
	if sim.mode in ["failed", "victory"] and current_music_key != "":
		return current_music_key
	return TRACKS[clampi(sim.stage,0,TRACKS.size()-1)]

func music_bed_to(goal: float, seconds: float) -> void:
	# The sequence inside the core draws the fight's music down under its own machinery.
	music_bed_goal = goal
	music_bed_rate = absf(goal - music_bed) / maxf(seconds, .01)

func update_music(sim: RefCounted, delta: float) -> void:
	current_track = sim.stage
	var key: String = forced_music if forced_music != "" else music_cue(sim)
	if key != current_music_key:
		music_fade = JUMP_IN if key == "music/scale_jump" else (JUMP_OUT if current_music_key == "music/scale_jump" else MUSIC_FADE)
		# What was drawn down stays down: the bed only lets go of the music that replaces it.
		music_gains[active_music] *= music_bed
		music_bed = 1.0
		active_music = 1 - active_music
		var player: AudioStreamPlayer = music[active_music]
		if player.playing:
			music_resume[player.stream.resource_path] = player.get_playback_position()
		player.stop()
		player.stream = get_stream(key)
		player.stream.loop = key != "music/scale_jump"
		music_gains[active_music] = 0.0
		player.volume_db = -80.0
		var resume: float = float(music_resume.get(player.stream.resource_path,0.0)) if key in TRACKS or key == "bgm_main" or key == menu_music else 0.0
		if key == forced_music:
			resume = forced_from
		player.play(resume)
		current_music_key = key
	# Linear-amplitude crossfades avoid a dip through inaudible dB values.
	var level: float = -16.0 + ult_duck * .5
	if sim.paused or sim.mode == "failed":
		level -= 7.0
	if forced_music != "":
		level = forced_level
	if sim.mode != "gate":
		music_bed_goal = 1.0
		music_bed_rate = 2.0
	music_bed = move_toward(music_bed,music_bed_goal,delta * music_bed_rate)
	for i in range(music.size()):
		music_gains[i] = move_toward(music_gains[i],1.0 if i == active_music else 0.0,delta / music_fade)
		var bed: float = music_bed if i == active_music else 1.0
		music[i].volume_db = level + linear_to_db(maxf(.0001,music_gains[i] * bed * music_level))
		if i != active_music and music_gains[i] <= 0.0 and music[i].playing:
			music_resume[music[i].stream.resource_path] = music[i].get_playback_position()
			music[i].stop()

func update(sim: RefCounted, delta: float) -> void:
	stage_now=int(sim.stage)
	if not enabled:return
	if cinematic_cut:
		for player in music:
			player.volume_db = -80.0
		tension.volume_db = -80.0
		return
	for i in range(fire_limits.size()):
		fire_limits[i]=maxf(0,fire_limits[i]-delta)
		hit_limits[i]=maxf(0,hit_limits[i]-delta)
	hit_limit=maxf(0,hit_limit-delta)
	material_limit=maxf(0,material_limit-delta)
	for key in event_limits.keys():
		event_limits[key]=float(event_limits[key])-delta
	destruction_limit=maxf(0,destruction_limit-delta)
	big_limit=maxf(0,big_limit-delta)
	turret_limit=maxf(0,turret_limit-delta)
	tail_limit=maxf(0,tail_limit-delta)
	coin_limit=maxf(0,coin_limit-delta)
	pressure*=pow(.06,delta)
	var ult_on: bool=sim.ult is Dictionary and not sim.ult.is_empty()
	ult_duck=move_toward(ult_duck,-14.0 if ult_on else 0.0,delta*(60.0 if ult_on else 10.0))
	if not ult_on:
		ult_landed=true
	# The wind-up draws the field and the music down towards silence (the lead keeps the launch).
	hush=move_toward(hush,1.0 if ult_on and not ult_landed else 0.0,delta*(.9 if ult_on and not ult_landed else 6.0))
	muffle=move_toward(muffle,1.0 if muffled else 0.0,delta*4.0)
	apply_space()
	fire_tempo=float(sim.LateGame.fire_rate(sim)) if sim.mode in ["wave","boss"] and not sim.paused else 1.0
	overclock_edges(sim)
	coin_quiet+=delta
	if coin_quiet>.3 and ult_stream>=20:
		sfx("coin_jackpot",LEVEL.reward-2.0,1.0,true)
		ult_stream=0
	if coin_quiet>.6:
		coin_streak=0
		ult_stream=0
	stage_index=sim.stage
	sim_ref=sim
	for i in range(sim.LAST_STAGE,-1,-1):
		if sim.owned[i]:
			focus_weapon=i
			break
	update_music(sim,delta)
	# Boss pulse is intentionally silent; retain the chapter's background music.
	var tension_target: float=(-29+linear_to_db(maxf(.001,music_level))) if sim.mode=="boss" and not sim.paused else -60
	tension.volume_db=move_toward(tension.volume_db,tension_target,delta*25)
	if sim.mode!="boss" and tension.volume_db<=-59:tension.stop()
	if sim.mode!=last_mode and not sim.gate_wait:
		match sim.mode:
			"boss":sfx("boss_alarm",LEVEL.boss,1.0,true)
			"intermission":play("wave_clear")
			"transition":sfx("jump",LEVEL.flow,1.0,true)
			"victory":sfx("victory",LEVEL.flow,1.0,true)
			"failed":sfx("failed",LEVEL.flow,1.0,true)
		last_mode=sim.mode
	if sim.mode=="boss" and not sim.paused and sim.boss_remaining<10:
		var second: int=ceili(sim.boss_remaining)
		if second!=alarm_second:
			alarm_second=second
			sfx("boss_tick",LEVEL.boss-6.0,1.0,true)
