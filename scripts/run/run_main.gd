extends Control
# Expedition (TODO 444, design/肉鸽跑团模式.md): the screen. Opened over the title by main.gd the way
# the industry trial is; its own battlefield, glass and HUD, the title's audio and fonts. The
# classic campaign's save is never read or written here.
signal exit_requested

const D = preload("res://scripts/run/run_data.gd")
const RunState = preload("res://scripts/run/run_state.gd")
const RunCombat = preload("res://scripts/run/run_combat.gd")
const Battlefield = preload("res://scripts/battlefield.gd")
const ZoneMap = preload("res://scripts/zone_map.gd")
const RunMap = preload("res://scripts/run/run_map.gd")
const RunFx = preload("res://scripts/run/run_fx.gd")
const RunChips = preload("res://scripts/run/run_chips.gd")
const RunShop = preload("res://scripts/run/run_shop.gd")
const RunCard = preload("res://scripts/run/run_card.gd")
const RunCashout = preload("res://scripts/run/run_cashout.gd")
const UiFx = preload("res://scripts/ui_fx.gd")
const ZoneWarp = preload("res://scripts/zone_warp.gd")
const RunProfile = preload("res://scripts/run/run_profile.gd")
const ForgeHost = preload("res://scripts/run/run_forge_host.gd")
const RunSave = preload("res://scripts/run/run_save.gd")
const Fleet3D = preload("res://scripts/run/run_fleet_3d.gd")
const RunReceipt = preload("res://scripts/run/run_receipt.gd")
const RunEntry = preload("res://scripts/run/run_entry.gd")

const INK := Color("ededed")
const DIM := Color("9a9a9a")
const FAINT := Color("5e5e5e")
const GOLD := Color("ffc94d")
const RED := Color("ff7f72")
const FILL := Color(.045, .045, .045, .9)
const HOVER := Color(.13, .13, .13, .96)
const SIM_STEP := 1.0 / 60.0
const MAX_STEPS := 8
const VW := 1600.0
const VH := 900.0
# TODO 525: these tables are read in the game's language: each NAME_ZH keeps the Chinese (the key),
# the table of the same name is its translated copy, rebuilt by relocalize() when the language changes.
static var KIND_NAMES = D.localized(KIND_NAMES_ZH)

const KIND_NAMES_ZH := {"add": "加法", "mult": "乘法", "rule": "特殊规则", "econ": "经济", "skill": "主动技能", "kill": "击毁时", "grow": "成长", "adj": "相邻", "count": "计数", "gamble": "赌博", "body": "天体"}
const GLYPH := {"weapon": "◆", "module": "▣", "cash": "✦", "repair": "✚", "elite": "▲"}

var host: Control = null           # main.gd, for audio and fonts (null in tests that build it bare)
var sim = RunCombat.new()
var run = RunState.new()
var field: Node2D
var cockpit: Control
var depth
var audio = null
var cinema = null                  # (cockpit.gd asks)
var menu: String = "run"           # (cockpit.gd and depth_layers.gd ask)
var ui_motion: bool = true
var pointer_frame: Control          # the classic glowing-arrow pointer (TODO 445)
var fx = null                       # run_fx.gd: the guns by level, hit numbers, kill bursts (TODO 447)
var chips = null                    # run_chips.gd: the module chips that jump when they fire
var display_font: Font = null
var hud: Control
var layers: Dictionary = {}        # phase -> Control
var phase: String = "map"
var paused_from: String = ""
var accumulator: float = 0.0
var chart = null                   # run_map.gd: the zone chart as the route (TODO 445)
var chart_from: float = -1.0       # a new scale's chart opens out of the scale just held
var fight_hp0: float = 100.0      # the core as the fight began (a clean fight pays extra)
var pending: Dictionary = {}       # a card waiting for the slot it replaces: {from, index, card}
var notice: Label
var notice_t: float = 0.0
var hp_fill: ColorRect
var hp_text: Label
var cash_text: Label
var fight_title: Label
var fight_sub: Label
var boss_bar: ColorRect
var boss_fill: ColorRect
var boss_text: Label
var skill_buttons: Dictionary = {}
var seed_value: int = 0
var run_fleet: String = "standard"   # TODO 480: the fleet the next run sets out with (the 出征准备 page picks it)
var prep_fleet: String = "standard"  # ... the one picked on the page, not yet set out
var run_rung: int = 0                # TODO 480 (batch 3): the difficulty rung the next run sets out at
var prep_rung: int = 0
var prep_from: String = ""           # where the page was opened from ("entry", or "" at the start)
var hand_text: Label = null
var test_mode: bool = false        # tests: no audio, no glass

func _ready() -> void:
	speed = clampi(int(RunProfile.setting("speed", 1)), 1, 3)   # (what the player last chose)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if host != null:
		theme = host.theme
		display_font = host.get("display_font")
		audio = host.get("audio")
		ui_motion = bool(host.get("ui_motion"))
	var bg := ColorRect.new()
	bg.color = Color("141414")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	field = Battlefield.new()
	field.sim = sim
	# The city's buildings-to-arm (the campaign's celestial bodies) have no part in the expedition.
	# The guns are drawn by run_fx.gd (each by its level), not as the classic turret glyphs.
	field.skip = PackedStringArray(Array(field.skip) + ["body_sockets", "weapons", "banner", "numbers", "ground_label"])
	add_child(field)
	fx = RunFx.new()
	field.add_child(fx)
	preload("res://scripts/run/run_card.gd").field_ref = field  # cards draw guns the classic way
	field.body_scale_mult = 1.25
	if not test_mode:
		depth = preload("res://scripts/depth_layers.gd").new()
		depth.setup(self, bg.get_index() + 1)
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.size = Vector2(VW, VH)
	add_child(hud)
	if not test_mode:
		cockpit = preload("res://scripts/cockpit.gd").new()
		cockpit.name = "RunGlass"
		add_child(cockpit)
		cockpit.setup(self)
		if host != null and host.get("cockpit") != null:
			cockpit.fx = host.cockpit.fx.duplicate()
	if not test_mode:
		build_pointer()
	wire()
	resized.connect(layout)
	# TODO 466: a run kept from last time is offered before anything is written over it.
	save_hold = RunSave.exists()
	new_run()
	layout()
	if save_hold:
		show_entry()
	elif prep_wanted():
		open_prep("")

func wire() -> void:
	sim.fight_over.connect(on_fight_over)
	sim.rewound.connect(on_rewound)
	sim.notice.connect(func(text: String):
		# The classic fight's own lines about healing the line or jumping scales do not apply here.
		for skip in ["防线恢复", "防线突破", "尺度跃迁", "余晖"]:
			if text.contains(skip):
				return
		# (TODO 525: the same lines in the player's language; the wave's number cut out of its line)
		for key in ["挑战完成 · 余晖奖励已结算", "尺度跃迁 · 下一防御阶段：", "防线突破 · 资金、升级和武器全部保留", "第 %d 波已完成 · 防线恢复完毕"]:
			var longest: String = ""
			for part in TranslationServer.translate(key).split("%d"):
				if part.strip_edges().length() > longest.length():
					longest = part.strip_edges()
			if longest != "" and text.contains(longest):
				return
		show_notice(text))
	sim.fired.connect(field.on_fire)
	sim.body_fired.connect(field.on_body_fired)   # (TODO 515: the planetary guns' barrels and their muzzle flash)
	sim.hit.connect(field.on_hit)
	sim.destroyed.connect(field.on_destroyed)
	sim.members_removed.connect(field.on_members_removed)
	sim.pierced.connect(field.on_pierced)
	sim.status_fx.connect(field.on_status_fx)
	sim.weapon_strike.connect(field.on_weapon_strike)
	sim.shell_burst.connect(field.on_shell_burst)
	sim.shot_deflected.connect(field.on_shot_deflected)
	sim.boss_launched.connect(field.on_boss_launched)
	sim.boss_skill.connect(field.on_boss_skill)
	sim.retargeted.connect(field.on_retargeted)
	sim.focused.connect(field.on_focused)
	sim.run_hit.connect(func(at: Vector2, amount: float, mult: float, weapon: int, killed: bool):
		fx.on_hit(at, amount, mult, weapon, killed))
	sim.module_fired.connect(on_module)
	sim.hand_bonus.connect(func(kind: String, at: Vector2):
		fx.on_hand(kind, at)
		if kind == "cash":
			cash_pulse()
		if audio != null and audio.has_method("ui"):
			audio.ui("code_key"))
	# TODO 457: the chips' numbers and counts (run_combat.gd module_feed / module_progress).
	sim.module_feed.connect(on_feed)
	sim.staked_lost.connect(on_staked_lost)   # TODO 517
	sim.retreated.connect(on_retreated)   # TODO 503 / 507: any fight lost with a rewind: back to the stop
	sim.leap_over.connect(func():
		if phase == "leap":
			# The jump's reward first (TODO 461): a planetary gun of the new scale, free.
			pick_cards = run.leap_bodies()
			set_phase("pick" if not pick_cards.is_empty() else "shop"))
	sim.module_progress.connect(func(id: String):
		if is_instance_valid(chips) and phase == "fight":
			chips.progress(id))
	sim.fired.connect(fx.on_fired)
	sim.weapon_strike.connect(fx.on_strike)
	sim.run_skill.connect(func(id: String):
		on_module(id, D.t("启动"), sim.defense_position())
		field.punch = 1.0
		if audio != null:
			audio.sfx("quake_boom" if id == "dash" else "upgrade", -6.0, 1.0, true))
	if audio != null:
		sim.fired.connect(audio.fire)
		sim.hit.connect(audio.impact)
		sim.destroyed.connect(audio.destruction)
		sim.shield_broken.connect(audio.shield_broken)
		sim.boss_skill.connect(audio.boss_skill)
		sim.boss_launched.connect(audio.boss_launched)
		sim.shot_deflected.connect(audio.deflected)
		sim.shell_burst.connect(audio.shell_burst)

# --- the run ---

func new_run() -> void:
	seed_value = int(Time.get_ticks_usec() % 1000000007) if seed_value == 0 else seed_value
	if is_instance_valid(chart):
		chart.queue_free()  # it holds the old run
		chart = null
	run = RunState.new()
	run.start(seed_value, run_fleet, run_rung)
	run.apply_profile(RunProfile.locked_ids(), RunProfile.perks())   # (the carry-over, TODO 463-②)
	last_bank = {}
	if fx != null:
		fx.setup(field, sim, run, get_theme_default_font())
	sim.setup_run(run)
	sim.run_cd.clear()
	pending = {}
	chart_from = -1.0
	set_phase("map")

# --- a run kept between sittings (TODO 466, run_save.gd) ---

var save_hold: bool = false         # a kept run is on offer: nothing is saved over it until it is chosen between

func autosave() -> void:
	# Every stop that is not a fight: the route chart, the planetary gun pick, the supply stop.
	# (TODO 469: a run not yet through its first fight is not kept: the opening chart is no stop to resume)
	if save_hold or run == null or run.over or not phase in RunSave.PLACES or run_untouched():
		return
	RunSave.store(run, phase, pick_cards if phase == "pick" else [])

func resume_run(got: Dictionary) -> void:
	# The kept run, where it was left (the same shelves, the same route: its random state is in it).
	if is_instance_valid(chart):
		chart.queue_free()
		chart = null
	run = RunState.new()
	run.from_save(got.run)
	last_bank = {}
	pick_cards = got.pick
	if fx != null:
		fx.setup(field, sim, run, get_theme_default_font())
	sim.setup_run(run)
	sim.run_cd.clear()
	sim.stage = clampi(int(run.round_index), 0, D.ROUNDS - 1)
	sim.wave = 1
	sim.sync_loadout()
	pending = {}
	chart_from = -1.0
	save_hold = false
	set_phase(str(got.place))

func show_entry() -> void:
	# The way into the expedition when a run was kept: continue it, or begin a new one (which asks
	# once more, since it writes over the kept one).
	var got: Dictionary = RunSave.load_saved()
	if not bool(got.ok):
		# (a file that would not do is gone: the run standing is the player's, and the line says why)
		save_hold = false
		if RunSave.notice != "":
			show_notice(RunSave.notice)
			RunSave.notice = ""
		autosave()
		return
	save_hold = true
	entry_kept = got
	entry_sure = false
	set_phase("entry")

var entry_kept: Dictionary = {}
var entry_sure: bool = false
var entry = null                   # TODO 502: the page's motion (run_entry.gd)

func build_entry() -> void:
	# TODO 502: the kept run's scale behind (its sky pushing in), the card rising, the numbers counting up, the
	# flagship at its side, the buttons in turn; leaving is a jump into white (run_entry.gd moves it all).
	var p := veil(.72)
	layers["entry"] = p
	var sm: Dictionary = RunSave.summary(entry_kept)
	var kept_run: Dictionary = entry_kept.get("run", {})
	sim.stage = clampi(int(kept_run.get("round_index", 0)), 0, D.ROUNDS - 1)   # (the field behind: that scale's sky)
	entry = RunEntry.new()
	p.add_child(entry)
	entry.setup(self, str(kept_run.get("fleet", "standard")), ui_motion)
	var c: Control = entry.card
	var title := big(entry, D.t("远征"), Vector2(0, 150), VW, 46, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	var where: String = {"map": D.t("星图"), "pick": D.t("天体炮奖励"), "shop": D.t("补给站")}.get(str(sm.place), "")
	var at_stop: String = (D.t("%s · 尺度之间") % sm.scale) if bool(sm.between) else (D.t("%s · 第 %d / %d 关") % [sm.scale, int(sm.stop), int(sm.of)])
	var line1 := big(c, D.t("上次进度 · %s · %s") % [at_stop, where], Vector2(0, 28), c.size.x, 18, Color(INK, .8), HORIZONTAL_ALIGNMENT_CENTER)
	var core_now: int = int(sm.core)
	var line2 := big(c, "", Vector2(0, 62), c.size.x, 22, GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	var count_fn: Callable = func(m: int, h: int) -> String: return D.t("✦ %d   ·   核心 %d / %d") % [m, h, core_now]
	var go_on := raised_button(c, D.t("继续远征"), Vector2(c.size.x * .5 - 150, 128), Vector2(300, 60), func():
		entry.leave(func():
			resume_run(entry_kept)
			flash_in()))
	go_on.name = "continue"
	var warn := para(c, D.t("开始新远征将覆盖上次存档"), Vector2(0, 280), c.size.x, 14, Color(RED, .9))
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.visible = entry_sure
	var fresh: Callable = func():
		entry.leave(func():
			RunSave.clear()
			save_hold = false
			entry_kept = {}
			if prep_wanted():
				open_prep("entry")
			else:
				new_run()
			flash_in())
	var again := raised_button(c, D.t("再次点击，开始新远征"), Vector2(c.size.x * .5 - 150, 208), Vector2(300, 54), fresh, true)
	again.name = "new_sure"
	again.visible = entry_sure
	var first := raised_button(c, D.t("新远征"), Vector2(c.size.x * .5 - 150, 208), Vector2(300, 54), func():
		# (asked once more, in place: the card shudders and warms, the words say what it would do)
		entry_sure = true
		warn.visible = true
		again.visible = true
		again.modulate.a = 1.0
		entry.buttons.erase(first_ref[0])
		first_ref[0].visible = false
		entry.buttons.append(again)
		entry.rest[again] = again.position
		entry.alarm()
		if audio != null:
			audio.ui("ui_deny"), true)
	first.name = "new"
	first.visible = not entry_sure
	first_ref[0] = first
	var hint := big(entry, D.t("按 Esc 返回主菜单"), Vector2(0, 846), VW, 12, FAINT, HORIZONTAL_ALIGNMENT_CENTER)
	entry.set_parts(title, [line1, line2], [go_on, again if entry_sure else first], hint, line2, count_fn, int(sm.money), int(sm.hp))

var first_ref: Array = [null]

func flash_in() -> void:
	# The next screen comes out of the white the entry leaves in (TODO 502): over everything, fading.
	if not ui_motion:
		return
	var w := ColorRect.new()
	w.color = Color(1, 1, 1, 1)
	w.position = Vector2(-2000, -2000)
	w.size = Vector2(VW + 4000, VH + 4000)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.z_index = 300
	hud.add_child(w)
	var tw: Tween = w.create_tween()
	tw.tween_property(w, "color:a", 0.0, .5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(w.queue_free)

func set_phase(p: String) -> void:
	phase = p
	if p != "cashout":
		cash_shown = -1
	if p != "map" and p != "pause" and is_instance_valid(chart) and chart.leaving < 0.0:
		chart.queue_free()  # the chart belongs to choosing the next place only
		chart = null
	for key in layers:
		if is_instance_valid(layers[key]):
			layers[key].queue_free()
	layers.clear()
	match p:
		"map":
			build_map()
		"fight":
			build_fight()
		"replace":
			build_replace()
		"shop":
			build_shop()
		"cashout":
			build_cashout()
		"leap":
			build_leap()
		"pick":
			build_pick()
		"result":
			build_result()
		"growth":
			build_growth()
		"forge":
			build_forge()
		"entry":
			build_entry()
		"prep":
			build_prep()
		"codex":
			build_codex()
		"receipt":
			build_receipt()
	if p in RunSave.PLACES:
		autosave()
	elif p == "result":
		RunSave.clear()   # (the run is over, won or lost: nothing left to continue, nothing to claim twice)
	if is_instance_valid(notice):
		hud.move_child(notice, -1)
	if audio != null:
		audio.muffled = p not in ["fight", "map", "leap", "launch", "forge"]

func play_node() -> void:
	# The chosen place's fight, full screen (the chart has just dived into it).
	if run.current().is_empty():
		return
	var b: Dictionary = run.current()
	fight_hp0 = run.hp
	if str(b.kind) == "boss":
		sim.start_boss_fight()
	else:
		sim.start_fight(b)
	field.reset_growth()
	set_phase("fight")
	fx.fight_started()
	if int(run.stats.fights) == 0 and not bool(RunProfile.setting("hand_tip", false)):
		# (TODO 480: the hand's bonus, said once)
		show_notice(D.t("手动标记大型敌人，击毁后可获得额外奖励"))
		RunProfile.set_setting("hand_tip", true)
	# (Which step and kind it is rides under the title, not over the field: update_fight_hud.)

func close_zone_map() -> void:
	# The chart's dive has landed (zone_map.gd calls this on its host): into the fight.
	if is_instance_valid(chart):
		chart.queue_free()
	chart = null
	play_node()

func on_fight_over(won: bool, crashed: bool) -> void:
	sim.priority_id = -1
	if not won:
		run.over = true
		run.won = false
		if bool(run.stats.get("allin_lost", false)) and show_ok():   # (the fight's stake is already spent here)
			# TODO 518: 全押 lost: everything on the table is taken, the core bursts, the screen goes dark
			play_stake_show("allin", {"stake": "all", "pot": int(run.stake_pot), "cards": run.modules.duplicate()}, func(): set_phase("result"))
			return
		set_phase("result")
		return
	var boss: bool = str(run.current().get("kind", "")) == "boss"
	var staked: String = str(run.stake)
	var pot: int = int(run.stake_pot)
	var at_risk: String = str(run.stake_chip)
	var cash0: int = int(run.money)
	run.fight_won(run.hp >= fight_hp0 - .01, crashed, int(sim.fight_kills))
	# TODO 500: the chain receipt (the fight's biggest shot run back through the chips), then the cash-out
	# (line by line, the coins counted in), then the supply stop.
	receipt_shot = sim.best_shot.duplicate(true)
	receipt_full = boss
	receipt_next = "result" if run.over else "cashout"
	var next: String = "receipt" if not receipt_shot.is_empty() else receipt_next
	if staked != "none" and show_ok():
		# TODO 518: the stake pays first (the pot and its multiplier fly home to the counter; the cash-out then
		# leaves its 押注 line out, already paid here)
		run.last_pay["stake_shown"] = true
		var cards: Array = [at_risk] if staked == "big" and at_risk != "" else (run.modules.duplicate() if staked == "all" else [])
		play_stake_show("win", {"stake": staked, "pot": pot, "own": int(run.last_pay.get("own", 0)), "bonus": int(run.last_pay.get("stake_cash", 0)), "chip": at_risk if staked == "big" else "", "drop": str(run.last_pay.get("drop", "")), "cash0": cash0, "cards": cards}, func(): set_phase(next))
		return
	set_phase(next)

func stake_danger() -> float:
	# 0 with the core at 55% or more, 1 at 15% or less (全押 only).
	if str(run.stake) != "all" or phase != "fight":
		return 0.0
	var f: float = float(sim.health) / maxf(1.0, float(run.core_max))
	return clampf((.7 - f) / .55, 0.0, 1.0)

func show_ok() -> bool:
	return not test_mode and is_instance_valid(layers.get("fight"))

func play_stake_show(what: String, data: Dictionary, then: Callable) -> void:
	if is_instance_valid(stake_show):
		stake_show.queue_free()
	stake_show = RunStakeShow.new()
	for ch in layers["fight"].get_children():
		if ch is Control and ch != chips and (ch.get_global_rect().position.y < 240.0 and ch.get_global_rect().position.x < 1150.0 or ch == stake_tag or ch == danger_veil):
			if ui_motion:
				ch.create_tween().tween_property(ch, "modulate:a", 0.0, .25)
			else:
				ch.modulate.a = 0.0
	layers["fight"].add_child(stake_show)
	stake_show.setup(self, what, data, then)

func on_rewound(left: int) -> void:
	# The lost fight runs back (the classic breach rewind: the clock ticking backwards, then the
	# snap), and the same fight begins again. Big words in the middle say what it cost.
	if audio != null and audio.has_method("mech"):
		audio.mech("rewind_ticks", 0.0, 1.0)
		get_tree().create_timer(sim.REWIND_TIME * field.REWIND_SNAP_AT).timeout.connect(func():
			audio.mech("rewind_snap", 2.0, 1.0)
			field.trauma = minf(.6, field.trauma + .25)
			field.punch = maxf(field.punch, .5))
	var p: Control = layers.get("fight")
	if not is_instance_valid(p):
		return
	var t1 := big(p, D.t("时间回溯"), Vector2(0, 330), VW, 54, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	var t2 := big(p, (D.t("重新开始本场战斗 · 剩余 %d 次回溯") % left) if left > 0 else D.t("重新开始本场战斗 · 回溯次数已耗尽，再次失败将结束远征"), Vector2(0, 404), VW, 18, GOLD if left > 0 else RED, HORIZONTAL_ALIGNMENT_CENTER)
	for t in [t1, t2]:
		t.modulate.a = 0.0
		var tw: Tween = t.create_tween()
		tw.tween_property(t, "modulate:a", 1.0, .25)
		tw.tween_interval(1.8)
		tw.tween_property(t, "modulate:a", 0.0, .5)
		tw.tween_callback(t.queue_free)
	refresh_status()

# --- the chain receipt (TODO 500) ---

var receipt_shot: Dictionary = {}
var receipt_full: bool = false
var receipt_next: String = "cashout"
var receipt = null

func build_receipt() -> void:
	var p := layer("receipt")
	receipt = RunReceipt.new()
	p.add_child(receipt)
	receipt.setup(self, receipt_shot, receipt_full, float(speed), ui_motion, func():
		if phase == "receipt":
			set_phase(receipt_next))

# --- the stake (TODO 517): set on the chart before a fight (F / Shift+F or a click on its word); the fight shows it ---

var stakes = null                  # run_stakes.gd on the chart
var stake_tag: Control = null      # the fight's "on the table" by the counter (TODO 519)
var stake_chips_vp: SubViewport = null   # its chips, drawn once into a picture (TODO 520)
var stake_show = null              # run_stake_show.gd: a stake won / lost, played before what comes next (TODO 518)
var danger_veil: Control = null    # 全押 in a fight: the edges close in and the heart quickens as the core falls
var stake_beat_ph: float = 0.0     # the heartbeat's phase (shared by the veil and the ring by the counter)
var stake_beat: float = 0.0
var retreat_go: Callable = Callable()
var retreat_due: bool = false
var rewind_words: Array = []
const RunStakeShow = preload("res://scripts/run/run_stake_show.gd")
const STAKE_ART = preload("res://scripts/run/run_stakes.gd")
var stake_label: Label = null      # the fight's HUD line
var stake_note: Label = null

func choose_stake(id: String) -> void:
	if phase != "map":
		return
	if not run.set_stake_next(id):
		if audio != null:
			audio.ui("ui_deny")
		return
	autosave()

func step_stake(d: int) -> void:
	if phase != "map":
		return
	if not run.step_stake(d):
		if audio != null:
			audio.ui("ui_deny")
		return
	autosave()

func stake_hud(p: Control) -> void:
	# The fight's stake: top left under the speed what it pays and costs; top right by the counter what is on the
	# table (its name, the points or the chip, a few of the same chips) — said once each (TODO 519).
	var st: String = str(run.stake)
	if st == "none":
		return
	stake_label = big(p, stake_tag_text(), Vector2(980, 124), 600, 22, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
	var cur: Dictionary = run.current()
	var prize: bool = run.stake_prize_open(int(cur.get("step", 0)), str(cur.get("kind", "")))
	var win: String = {"small": D.t("胜利：本场战备点 ×1.5"), "big": (D.t("胜利：稀有包 + 本场战备点 ×2") if prize else D.t("胜利：本场战备点 ×2")), "all": (D.t("胜利：最高稀有度芯片三选一 + 本场战备点 ×2.5") if prize else D.t("胜利：本场战备点 ×2.5（无芯片奖励）"))}.get(st, "")
	var lose: String = {"small": D.t("失败：消耗一次回溯，失去一半战备点"), "big": D.t("失败：消耗一次回溯，失去一块芯片"), "all": D.t("失败：远征结束")}.get(st, "")
	stake_note = big(p, win, Vector2(42, 112), 760, 18, Color(GOLD, .95))
	big(p, lose, Vector2(42, 140), 760, 18, Color(RED, .9))
	# TODO 519: what is on the table, by the counter at the top right: a few of the same chips and what they are
	stake_tag = Control.new()
	stake_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stake_tag.size = Vector2(1600, 900)
	p.add_child(stake_tag)
	stake_tag.draw.connect(draw_stake_tag)
	if st == "all":
		# TODO 518: 全押's danger: the screen's edges close in and the heart quickens as the core falls
		danger_veil = Control.new()
		danger_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		danger_veil.size = Vector2(1600, 900)
		danger_veil.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		p.add_child(danger_veil)
		p.move_child(danger_veil, 0)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, .86, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 1)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(.5, .5)
		tex.fill_to = Vector2(1.05, .5)
		tex.width = 512
		tex.height = 512
		var g2 := Gradient.new()
		g2.offsets = PackedFloat32Array([0.0, .968, 1.0])
		g2.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 1)])
		var glow := GradientTexture2D.new()
		glow.gradient = g2
		glow.fill = GradientTexture2D.FILL_RADIAL
		glow.fill_from = Vector2(.5, .5)
		glow.fill_to = Vector2(1.0, .5)
		glow.width = 512
		glow.height = 512
		danger_veil.draw.connect(func():
			var d: float = stake_danger()
			if d <= 0.0:
				return
			var b: float = stake_beat if ui_motion else .15
			# the dark closes in from the edges (it covers the corners, never the middle of the field) and a warm
			# red-gold light at the very edge beats with the heart
			var squeeze: float = 1.0 - .22 * d - .06 * b
			var r := Rect2(Vector2(800, 450) - Vector2(2000, 1300) * .5 * squeeze, Vector2(2000, 1300) * squeeze)
			danger_veil.draw_texture_rect(tex, r, false, Color(1, 1, 1, clampf(.4 * d + .2 * b, 0.0, .6)))
			# the core itself beats: a red-gold ring out of it with every beat
			var cp: Vector2 = Vector2(800, 730)
			var rr: float = 40.0 + 120.0 * clampf(b / .26, 0.0, 1.0)
			var ring := PackedVector2Array()
			for i in 49:
				var a: float = TAU * i / 48.0
				ring.append(cp + Vector2(cos(a), sin(a) * .8) * rr)
			danger_veil.draw_polyline(ring, Color(1, .52, .36, clampf((.15 + 2.6 * b) * d, 0.0, .95)), 4.0, true)
			danger_veil.draw_circle(cp, 30.0, Color(1, .4, .3, clampf((.05 + .9 * b) * d, 0.0, .45)))
			danger_veil.draw_texture_rect(glow, Rect2(Vector2(-6, -6), Vector2(1612, 912)), false, Color(1.0, .6, .36, clampf((.08 + 1.2 * b) * d, 0.0, .6))))

func stake_tag_text() -> String:
	var st: String = str(run.stake)
	var nm: String = str(D.STAKES[st].name) if D.STAKES.has(st) else ""
	match st:
		"small":
			return D.t("%s · 已押注 ✦ %d") % [nm, int(run.stake_pot)]
		"big":
			if str(run.stake_chip) != "":
				return D.t("%s · 已押注芯片「%s」") % [nm, str(D.MODULES[str(run.stake_chip)].name)]
			return D.t("%s · 已押注 ✦ %d") % [nm, int(run.stake_pot)]
		"all":
			return D.t("%s · 全部押注 ✦ %d") % [nm, int(run.stake_pot)]
	return ""

func draw_stake_tag() -> void:
	var st: String = str(run.stake)
	if st == "none" or not is_instance_valid(stake_tag) or not is_instance_valid(stake_label):
		return
	var text: String = stake_tag_text()
	if stake_label.text != text:
		stake_label.text = text
	var f: Font = stake_label.get_theme_font("font")
	var tw: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var t: float = float(Time.get_ticks_msec()) / 1000.0
	var at := Vector2(1580.0 - tw - 52.0, 138.0)
	if st == "all" and ui_motion:
		# 全押: the stake on the table breathes with a double heartbeat (as on the chart)
		var b: float = stake_beat
		var ring := PackedVector2Array()
		for i in 49:
			var a: float = TAU * i / 48.0
			ring.append(at + Vector2(cos(a) * (30.0 + 30.0 * b), sin(a) * (12.0 + 12.0 * b) + 2.0))
		stake_tag.draw_polyline(ring, Color(GOLD.lerp(Color(1, .5, .3), stake_danger()), clampf(.45 + 2.0 * b, 0.0, 1.0)), 2.6, true)
	# (TODO 520: the chips are a picture made once a fight: dozens of shapes drawn every frame cost the frame)
	if not is_instance_valid(stake_chips_vp):
		stake_chips_vp = SubViewport.new()
		stake_chips_vp.size = Vector2i(64, 72)
		stake_chips_vp.transparent_bg = true
		stake_chips_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		var pen := Node2D.new()
		var kind: String = st
		pen.draw.connect(func():
			var n: int = {"small": 3, "big": 3, "all": 6}.get(kind, 0)
			for k in n:
				STAKE_ART.paint_chip(pen, Vector2(32, 56) - Vector2(0, 4.6 * k), 22.0, float(k) * 1.3, 1.0, 2 if kind == "big" else [0, 0, 1, 0, 1, 2][k], .4))
		stake_chips_vp.add_child(pen)
		stake_tag.add_child(stake_chips_vp)
	stake_tag.draw_texture(stake_chips_vp.get_texture(), at - Vector2(32, 56))

func on_staked_lost(kind: String, cost: Dictionary) -> void:
	# TODO 517: what the stake took (the fuller show comes in the next pass): a line over the field.
	var p: Control = layers.get("fight")
	if not is_instance_valid(p) or kind == "run":
		return
	if show_ok():
		# (the rewind's own words go up and smaller: the show's title is the one in the middle)
		for w in rewind_words:
			if is_instance_valid(w):
				w.modulate.a = 0.0
		# TODO 518: the house takes it: the pot swept off and broken, 大注's chip cracked and its place gone dark
		var chip: String = str(cost.get("chip", ""))
		play_stake_show("loss", {"stake": kind, "pot": int(cost.get("cash", 0)), "chip": chip, "cards": [chip] if chip != "" else []}, try_retreat)
		return
	var what: String = ""
	if int(cost.get("cash", 0)) > 0:
		what = D.t("押注失败 · 战备点 -%d") % int(cost.cash)
	elif str(cost.get("chip", "")) != "":
		what = D.t("押注失败 · 失去芯片「%s」") % str(D.MODULES[str(cost.chip)].name)
	if what != "":
		big(p, what, Vector2(0, 412), VW, 18, RED, HORIZONTAL_ALIGNMENT_CENTER)

func on_retreated(_boss: bool, left: int) -> void:
	on_boss_retreated(left)

func on_boss_retreated(left: int) -> void:
	# TODO 503: the colossus won this time: the rewind runs back to the stop before it (not the same fight again).
	# (TODO 507: a place on the route the same way)
	sim.priority_id = -1
	if audio != null and audio.has_method("mech"):
		audio.mech("rewind_ticks", 0.0, 1.0)
	field.trauma = minf(.6, field.trauma + .25)
	var p: Control = layers.get("fight")
	if is_instance_valid(p):
		rewind_words = [big(p, D.t("时间回溯"), Vector2(0, 300), VW, 54, INK, HORIZONTAL_ALIGNMENT_CENTER, true)]
		rewind_words.append(big(p, (D.t("返回补给站调整舰队后再战 · 剩余 %d 次回溯") % left) if left > 0 else D.t("返回补给站调整舰队后再战 · 回溯次数已耗尽，再次失败将结束远征"), Vector2(0, 374), VW, 18, GOLD if left > 0 else RED, HORIZONTAL_ALIGNMENT_CENTER))
	refresh_status()
	var go: Callable = func():
		if phase == "fight":
			set_phase("shop")
	if test_mode:
		go.call()
		return
	# (TODO 518: a lost stake's show plays out before the way back; it may start just after this)
	retreat_go = go
	retreat_due = false
	get_tree().create_timer(1.8 if ui_motion else .05).timeout.connect(func():
		retreat_due = true
		try_retreat())

func try_retreat() -> void:
	if not retreat_due or (is_instance_valid(stake_show) and not stake_show.finished):
		return
	retreat_due = false
	if retreat_go.is_valid():
		retreat_go.call()

func on_module(id: String, text: String, at: Vector2) -> void:
	if fx != null:
		fx.on_module(id, text, at)
	if is_instance_valid(chips) and phase == "fight":
		chips.fire(id, text)

func on_feed(id: String, gun: int, op: String, v: float) -> void:
	# A chip changed a shot's number: the strip adds it up and runs current to the gun.
	if is_instance_valid(chips) and phase == "fight":
		chips.feed(id, gun, op, v)

func zone_name(i: int) -> String:
	return D.pair(ZoneMap.PLACES[clampi(run.round_index, 0, D.ROUNDS - 1)][clampi(i, 0, 9)])   # (TODO 525)

func scale_name() -> String:
	return str(D.SCALE_NAMES[clampi(run.round_index, 0, D.ROUNDS - 1)])

# --- frame ---

func _process(delta: float) -> void:
	# Under the open chart the battlefield is covered: stop drawing it.
	field.visible = not (phase in ["map", "pause"] and is_instance_valid(chart) and chart.clock > .4 and chart.leaving < 0.0)
	if is_instance_valid(stake_tag) and str(run.stake) == "all" and phase == "fight":
		# (TODO 518 / 519: 全押's heartbeat, quicker as the core falls: the ring by the counter, the veil, the sound)
		var d: float = stake_danger()
		var period: float = lerpf(1.0, .35, d)
		var before: float = stake_beat_ph
		stake_beat_ph += delta / period
		var x: float = fmod(stake_beat_ph, 1.0) * 1.175
		stake_beat = .26 * exp(-pow((x - .2) / .065, 2.0)) + .15 * exp(-pow((x - .44) / .07, 2.0))
		if floor(stake_beat_ph) != floor(before) and d > .05 and audio != null and not (str(sim.mode) in ["done", "failed"]):
			audio.sfx("prime_beat", -22.0 + 12.0 * d, .7 + .25 * d, false)
		if ui_motion:
			stake_tag.queue_redraw()
			if is_instance_valid(hp_fill):
				hp_fill.pivot_offset = Vector2(0, 4)
				hp_fill.scale.y = 1.0 + 2.2 * stake_beat * d
		if is_instance_valid(danger_veil):
			danger_veil.queue_redraw()
	if phase != "pause":
		# TODO 478: in a fight the clock may run two or three times as fast (the sim's own time, so the
		# wind-ups, the breaks and the countdown all keep their order); everywhere else it runs as it was.
		var rate: float = float(speed) if phase == "fight" else 1.0
		accumulator = minf(accumulator + minf(delta, .1) * rate, SIM_STEP * MAX_STEPS)
		var steps: int = 0
		while accumulator >= SIM_STEP and steps < MAX_STEPS:
			sim.advance(SIM_STEP)
			accumulator -= SIM_STEP
			steps += 1
	field.clock += delta
	if is_instance_valid(cash_text):
		# The kill coins fly into the 战备点 counter (top right), which jumps as each one lands.
		field.money_anchor = field.to_local(cash_text.global_position + cash_text.size * Vector2(.85, .5))
		for c in field.coins:
			if not c.has("landed") and float(c.age) >= float(c.dur) * .96:
				c["landed"] = true
				cash_pulse()
	field.animate(delta, delta)
	# Off the fight the field steps back, so the cards and menus lead (eased, not cut).
	var dim_to: float = 1.0 if phase in ["fight", "leap", "launch", "forge"] else .3
	# Off the fight the guns stand down from the screen (they are on the cards' loadout row).
	fx.shown = phase in ["fight", "pause"]
	var dim_col := Color(dim_to, dim_to, dim_to)
	field.modulate = field.modulate.lerp(dim_col, 1.0 - exp(-8.0 * delta)) if ui_motion else dim_col

	if phase != "fight":
		field.combo = 0  # the kill streak belongs to the fight
		field.combo_events.clear()
	if is_instance_valid(cockpit):
		field.hover = field.to_local(cockpit.glass_map(get_global_mouse_position()))
	else:
		field.hover = field.to_local(get_global_mouse_position())
	field.render_lead = minf(accumulator, SIM_STEP) if not sim.paused else 0.0
	var seen: Vector2 = cockpit.glass_map(get_global_mouse_position()) if is_instance_valid(cockpit) else get_global_mouse_position()
	var k: float = hud.scale.x
	field.show_reticle = phase == "fight" and seen.y > hud.position.y + 118.0 * k and seen.y < hud.position.y + 800.0 * k and get_viewport().gui_get_hovered_control() == null
	field.queue_redraw()
	# The classic game's own pointer (the glowing arrow, the button frame, the shake rulers)
	# is drawn by build_pointer(); the system one stays hidden like everywhere else in the game.
	var want: int = Input.MOUSE_MODE_HIDDEN if is_instance_valid(pointer_frame) else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != want:
		Input.mouse_mode = want
	if depth != null:
		depth.update(delta)
		# The drifting out-of-focus motes belong to the fight; over menus they read as smudges.
		if depth.get("front") != null:
			depth.front.visible = false  # the out-of-focus motes read as smudges here (TODO 447 review)
	if audio != null:
		audio.update(sim, delta)
	if phase == "fight":
		# The city colossus's fissure answers a held aim (city_boss.gd), as in the campaign.
		var over_ui: Control = get_viewport().gui_get_hovered_control()
		sim.city_aim_point = field.hover
		sim.city_aim_held = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and (over_ui == null or not hud.is_ancestor_of(over_ui))
		update_fight_hud()
	notice_t = maxf(0.0, notice_t - delta)
	if is_instance_valid(notice):
		notice.modulate.a = clampf(notice_t / .4, 0.0, 1.0)


func layout() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	var k: float = minf(w / VW, h / VH)
	hud.scale = Vector2.ONE * k
	hud.position = (Vector2(w, h) - Vector2(VW, VH) * k) * .5
	# The field sits where main.gd puts it, in the same 1600 x 900 frame as the HUD.
	var zoom_v: float = minf((VW - 90.0) / 1100.0, (VH - 265.0) / 620.0)
	var origin_v := Vector2(VW * .5 - 500.0 * zoom_v, 145.0)
	field.scale = Vector2.ONE * zoom_v * k
	field.position = hud.position + origin_v * k
	var zoom: float = zoom_v * k
	var top_left: Vector2 = (Vector2(0, 118.0 * k) - field.position) / zoom
	var bottom_right: Vector2 = (Vector2(w, h - 104.0 * k) - field.position) / zoom
	sim.spawn_rect = Rect2(top_left, bottom_right - top_left).grow(-16)
	var screen: Rect2 = Rect2(-field.position / zoom, Vector2(w, h) / zoom).grow(90)
	if field.grid_rect != null:
		field.grid_rect.position = screen.position
		field.grid_rect.size = screen.size
		field.grid_material.set_shader_parameter("origin", screen.position)

# --- input ---

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and phase == "map" and is_instance_valid(stakes) and stakes.skip():
		return   # (TODO 517: a key finishes the 全押 rite)
	if event is InputEventKey and event.pressed and not event.echo:
		if phase == "entry" and event.keycode != KEY_ESCAPE and is_instance_valid(entry) and not entry.done:
			entry.skip()   # (TODO 502: any key skips the entry's opening)
			return
		match event.keycode:
			KEY_ESCAPE:
				if phase == "entry":
					exit_requested.emit()
				elif phase == "codex":
					set_phase("growth")
				elif phase == "prep":
					if prep_from == "entry" and not entry_kept.is_empty():
						set_phase("entry")
					else:
						exit_requested.emit()
				elif phase == "growth":
					close_growth()
				else:
					toggle_pause()
			KEY_Q:
				cast_slot(0)
			KEY_E:
				if phase == "forge" and forge_host() != null:
					forge_host().forge.hand_it_over()   # (as in the campaign: E runs the current job)
				else:
					cast_slot(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if phase == "fight" and event.keycode == KEY_SPACE:
					release_sling()
				elif phase == "forge" and forge_host() != null:
					forge_host().skip()   # (the jump's own skip key)
				elif phase == "leap":
					sim.skip_leap()
				elif phase == "map" and is_instance_valid(chart) and run.choices().size() == 1:
					chart.choose_slot(0)
				elif phase == "shop":
					leave_shop()
				elif phase == "cashout" and is_instance_valid(cashout):
					cashout.go_on()
				elif phase == "receipt" and is_instance_valid(receipt):
					receipt.skip()
			KEY_R:
				if phase == "shop" and is_instance_valid(layers.get("shop")):
					for c in layers.shop.get_children():
						if c is RunShop:
							c.refresh()
			KEY_1, KEY_KP_1:
				if phase == "map" and is_instance_valid(chart):
					chart.choose_slot(0)
			KEY_2, KEY_KP_2:
				if phase == "map" and is_instance_valid(chart):
					chart.choose_slot(1)
			KEY_3, KEY_KP_3:
				if phase == "map" and is_instance_valid(chart):
					chart.choose_slot(2)
			KEY_TAB:
				if phase == "fight":
					cycle_speed()
			KEY_F:
				# TODO 517: the stake, on the chart (Shift+F lowers it)
				step_stake(-1 if event.shift_pressed else 1)
			KEY_R:
				if phase == "result":
					new_run()
		return
	if phase == "forge" and forge_host() != null:
		# The machine's controls take the hand, as in the campaign (main.gd: press, drag, release).
		var fg = forge_host().forge
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				fg.press(event.position)
			else:
				fg.release()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion:
			fg.drag(event.position)
		return
	if phase == "fight" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# Click a threat: every gun focuses on it (the classic priority target).
		var at: Vector2 = field.to_local(event.position)
		# (the slingshot's circling mass, clicked: thrown at once, as in the campaign)
		if sim.sling_point().distance_to(at) < 28.0 and release_sling():
			get_viewport().set_input_as_handled()
			return
		sim.select_target(at)
		get_viewport().set_input_as_handled()

func release_sling() -> bool:
	# The orbital slingshot (TODO 462) let go early: it flies with the laps it has.
	if sim.release_sling():
		if audio != null and audio.has_method("ui"):
			audio.ui("ui_open")
		return true
	return false

func cast_slot(i: int) -> void:
	var skills: Array = run.skills()
	if phase == "fight" and i < skills.size():
		if not sim.cast_run_skill(str(skills[i])) and audio != null and audio.has_method("ui"):
			audio.ui("ui_deny")

func save_and_leave() -> void:
	# (a stop is kept as it stands now; mid-fight or mid-film the last stop's file stands)
	if paused_from in RunSave.PLACES:
		var keep: String = phase
		phase = paused_from
		autosave()
		phase = keep
	exit_requested.emit()

func toggle_pause() -> void:
	if phase == "pause":
		var back: String = paused_from
		if is_instance_valid(layers.get("pause")):
			layers.pause.queue_free()
		layers.erase("pause")
		phase = back
		sim.paused = false
		return
	if phase in ["result"]:
		return
	paused_from = phase
	phase = "pause"
	sim.paused = true
	preload("res://scripts/feedback/feedback_hub.gd").grab_frame()   # (TODO 491: the feedback's picture is the run, not this menu)
	var p := veil(.62)
	p.z_index = 200  # (over everything the stops lift: a hovered card rides at z 10-20)
	layers["pause"] = p
	big(p, D.t("暂停"), Vector2(0, 300), VW, 40, INK, HORIZONTAL_ALIGNMENT_CENTER)
	button(p, D.t("继续  [Esc]"), Vector2(VW * .5 - 160, 400), Vector2(320, 52), toggle_pause, true)
	# TODO 466: leave with the run kept (the stop it stands at; in a fight, the stop before it).
	var in_fight: bool = paused_from in ["fight", "cashout", "leap", "forge", "launch"]
	button(p, (D.t("退出 · 首场战斗尚未结束，不保存进度") if run_untouched() else D.t("保存并退出") + (D.t("  · 返回本场战斗开始前") if in_fight else "")), Vector2(VW * .5 - 160, 466), Vector2(320, 48), save_and_leave)
	button(p, D.t("放弃本局远征，返回主菜单"), Vector2(VW * .5 - 160, 530), Vector2(320, 48), func():
		RunSave.clear()
		exit_requested.emit())
	preload("res://scripts/feedback/feedback_hub.gd").badge(button(p, D.t("反馈  [F8]"), Vector2(VW * .5 - 160, 594), Vector2(320, 48), func(): preload("res://scripts/feedback/feedback_hub.gd").open_from_menu()))   # (TODO 491: a gold dot while a reply waits)

# --- small builders (no frames: fills only, per the Skyguard UI rule) ---

func style(fill: Color, radius: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func layer(name_key: String) -> Control:
	var c := Control.new()
	c.name = name_key
	c.size = Vector2(VW, VH)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(c)
	layers[name_key] = c
	return c

func veil(alpha: float) -> Control:
	var c := Control.new()
	c.size = Vector2(VW, VH)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(c)
	var r := ColorRect.new()
	r.color = Color(0, 0, 0, alpha)
	r.position = Vector2(-2000, -2000)
	r.size = Vector2(VW + 4000, VH + 4000)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(r)
	return c

func big(parent: Control, text: String, at: Vector2, width: float, font_size: int, color: Color = INK, align := HORIZONTAL_ALIGNMENT_LEFT, display := false) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.position = at
	l.size = Vector2(width, font_size * 1.6)
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if display and display_font != null:
		l.add_theme_font_override("font", display_font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func para(parent: Control, text: String, at: Vector2, width: float, font_size: int, color: Color = DIM) -> Label:
	var l := big(parent, "", at, width, font_size, color)
	# Chinese has no spaces to break at; other languages break by their own rules (TODO 525)
	var loc: String = TranslationServer.get_locale()
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY if loc.begins_with("zh") else TextServer.AUTOWRAP_WORD_SMART   # (Japanese: the line breaker keeps 、。 off a line start)
	l.custom_minimum_size = Vector2(width, 0)
	l.text = text
	l.size = Vector2(width, 10)
	return l

func button(parent: Control, text: String, at: Vector2, sz: Vector2, callback: Callable, primary := false) -> Button:
	var b := Button.new()
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.text = text
	b.position = at
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 17 if primary else 15)
	var ink: Color = Color("0b0b0b") if primary else INK
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, ink)
	b.add_theme_color_override("font_disabled_color", FAINT)
	b.add_theme_stylebox_override("normal", style(Color("ededed") if primary else FILL))
	b.add_theme_stylebox_override("hover", style(Color("ffffff") if primary else HOVER))
	b.add_theme_stylebox_override("pressed", style(Color("b4b4b4") if primary else Color(.2, .2, .2, .96)))
	b.add_theme_stylebox_override("disabled", style(Color(.04, .04, .04, .7)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func():
		if audio != null and audio.has_method("ui"):
			audio.ui("ui_open")
		callback.call())
	parent.add_child(b)
	dress(b)
	return b

# --- the classic game's pointer and button motion (TODO 445) ---

func dress(b: Button) -> void:
	# The pour of light under the pointer, the press spring and the click burst — the same
	# FxLayer every classic button carries.
	b.resized.connect(func(): b.pivot_offset = b.size * .5)
	b.pivot_offset = b.size * .5
	b.set_meta("fx", UiFx.decorate(b, func(): return ui_motion))
	b.button_up.connect(func():
		if ui_motion and b.is_hovered() and not b.disabled:
			burst(b))

func burst(anchor: Control) -> void:
	if not is_instance_valid(anchor) or test_mode:
		return
	var fx := UiFx.ClickBurst.new()
	var rect: Rect2 = cockpit.bent_rect(anchor.get_global_rect()) if is_instance_valid(cockpit) else anchor.get_global_rect()
	var mouse: Vector2 = get_global_mouse_position()
	fx.setup(rect, mouse if rect.has_point(mouse) else rect.get_center(), false, false)
	add_child(fx)

func build_pointer() -> void:
	pointer_frame = UiFx.PointerFrame.new()
	pointer_frame.motion_enabled = func(): return ui_motion
	pointer_frame.style_id = 2
	pointer_frame.target_rect = pointer_rect
	pointer_frame.over_button = func(): return pointer_button() != null
	pointer_frame.normal_style = func():
		var lock: float = smoothstep(0.0, 1.0, field.reticle_lock) if field.show_reticle else 0.0
		return {"spin": field.clock * 1.4 * (1.0 - lock), "lock": lock, "ink": (UiFx.ACCENT if field.lock_priority else UiFx.INK).lerp(UiFx.INK, 1.0 - lock)}
	var finder := UiFx.CursorFinder.new()
	finder.frame = pointer_frame
	finder.unmap = cockpit.glass_unmap if is_instance_valid(cockpit) else func(p: Vector2) -> Vector2: return p
	finder.map = cockpit.glass_map if is_instance_valid(cockpit) else func(p: Vector2) -> Vector2: return p
	finder.active = func(): return phase == "fight"
	finder.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(finder)
	var rulers := UiFx.RulerLayer.new()
	rulers.finder = finder
	rulers.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(rulers)
	if is_instance_valid(cockpit):
		move_child(rulers, cockpit.get_index())  # behind the glass, like the classic HUD
	add_child(pointer_frame)
	field.unified_cursor = true

func pointer_button() -> Button:
	var b: Button = UiFx.hovered_button(get_viewport())
	if b != null and (b.has_meta("fx") or b.has_meta("frame")) and not b.disabled and b.is_visible_in_tree() and is_ancestor_of(b):
		return b
	return null

func pointer_rect(mouse: Vector2) -> Rect2:
	var b: Button = pointer_button()
	if b != null:
		var box: Rect2 = cockpit.bent_rect(b.get_global_rect()) if is_instance_valid(cockpit) else b.get_global_rect()
		return box.grow(7.0)
	var center: Vector2 = mouse
	var radius: float = 13.0
	if field.show_reticle and field.reticle_lock > 0.0 and is_instance_valid(cockpit):
		var lock: float = smoothstep(0.0, 1.0, field.reticle_lock)
		center = mouse.lerp(cockpit.glass_unmap(field.to_global(field.lock_pos)), lock)
		radius = lerpf(radius, (field.lock_radius + 12.0) * field.global_scale.x, lock)
	return Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)

func show_notice(text: String) -> void:
	if not is_instance_valid(notice):
		notice = big(hud, "", Vector2(0, 92), VW, 17, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	notice.text = text
	notice_t = 3.0
	hud.move_child(notice, -1)

# --- shared HUD pieces ---

func status_block(parent: Control) -> void:
	# Core and money, top right.
	big(parent, D.t("核心"), Vector2(1210, 26), 80, 13, DIM)
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, .08)
	back.position = Vector2(1210, 50)
	back.size = Vector2(250, 8)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(back)
	hp_fill = ColorRect.new()
	hp_fill.position = back.position
	hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(hp_fill)
	hp_text = big(parent, "", Vector2(1210, 60), 250, 13, DIM)
	rewind_text = big(parent, "", Vector2(1210, 60), 250, 13, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	cash_text = big(parent, "", Vector2(1480, 22), 100, 30, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
	# (TODO 525: a longer word in another language comes down in size, clear of the stake pile beside it)
	var rs: int = 17
	while rs > 12 and get_theme_default_font().get_string_size(D.t("战备点"), HORIZONTAL_ALIGNMENT_LEFT, -1, rs).x > 58.0:
		rs -= 1
	big(parent, D.t("战备点"), Vector2(1480, 63), 100, rs, Color(INK, .92), HORIZONTAL_ALIGNMENT_RIGHT)
	refresh_status()

var rewind_text: Label = null
var cash_shown: int = -1       # while the cash-out counts in: what the counter shows (-1: the real money)
var cashout = null

func cash_pulse() -> void:
	# A small elastic jump of the counter (one per coin; a stream reads as a shiver).
	if not is_instance_valid(cash_text) or not ui_motion:
		return
	cash_text.pivot_offset = cash_text.size * Vector2(1.0, .5)
	cash_text.scale = Vector2.ONE * minf(1.25, cash_text.scale.x + .08)
	var tw: Tween = cash_text.create_tween()
	tw.tween_property(cash_text, "scale", Vector2.ONE, .3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func refresh_status() -> void:
	var hp: float = sim.health if phase == "fight" else run.hp
	if is_instance_valid(hp_fill):
		hp_fill.size = Vector2(250.0 * clampf(hp / run.core_max, 0.0, 1.0), 8)
		hp_fill.color = RED if hp < 35.0 else INK
		hp_text.text = "%d / %d" % [ceili(hp), int(run.core_max)]
	if is_instance_valid(rewind_text):
		var lamps: String = ""
		for k in D.REWINDS:
			lamps += "◆" if k < int(run.rewinds) else "◇"
		rewind_text.text = D.t("回溯 ") + lamps
	if is_instance_valid(cash_text):
		cash_text.text = str(run.money if cash_shown < 0 else cash_shown)
	if is_instance_valid(stake_tag):
		stake_tag.queue_redraw()

func loadout_row(parent: Control, at: Vector2, with_sell := false) -> void:
	# Guns, then modules; hover for what each does.
	var x: float = at.x
	big(parent, D.t("武器 %d/%d") % [run.weapons.size(), run.weapon_slots()], Vector2(x, at.y - 22), 160, 12, FAINT)
	for i in run.weapons.size():
		var w: Dictionary = run.weapons[i]
		var info: Dictionary = D.WEAPONS[int(w.idx)]
		var chip := chip_button(parent, "%s  Lv%d" % [info.name, int(w.level)], Vector2(x, at.y), D.t("%s · 弱点：%s") % [info.note, info.weak])
		x += chip.size.x + 8
		if with_sell:
			var idx: int = i
			var sell := chip_button(parent, D.t("出售 +%d") % (run.sell_value({"type": "weapon", "idx": int(w.idx)}) + (int(w.level) - 1) * 2), Vector2(chip.position.x, at.y + 40), D.t("出售武器"))
			sell.disabled = run.weapons.size() <= 1
			sell.pressed.connect(func():
				if run.sell_weapon(idx):
					sim.sync_loadout()
					set_phase("shop"))
	x += 26
	big(parent, D.t("模块 %d/%d") % [run.modules.size(), run.module_slots()], Vector2(x, at.y - 22), 160, 12, FAINT)
	if run.modules.is_empty():
		big(parent, D.t("（未安装）"), Vector2(x, at.y + 6), 120, 13, FAINT)
	for i in run.modules.size():
		var id: String = run.modules[i]
		var m: Dictionary = D.MODULES[id]
		var chip := chip_button(parent, str(m.name), Vector2(x, at.y), "%s · %s" % [KIND_NAMES.get(str(m.kind), ""), m.text])
		if with_sell:
			var mi: int = i
			var sell := chip_button(parent, D.t("出售 +%d") % run.sell_value({"type": "module", "id": id}), Vector2(x, at.y + 40), D.t("出售模块"))
			sell.pressed.connect(func():
				if run.sell_module(mi):
					set_phase("shop"))
		x += chip.size.x + 8

func chip_button(parent: Control, text: String, at: Vector2, tip: String) -> Button:
	var b := Button.new()
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.text = text
	b.tooltip_text = tip
	b.position = at
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", FAINT)
	var s := style(Color(1, 1, 1, .06), 8)
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	s.content_margin_left = 12
	s.content_margin_right = 12
	b.add_theme_stylebox_override("normal", s)
	var sh: StyleBoxFlat = s.duplicate()
	sh.bg_color = Color(1, 1, 1, .14)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	b.add_theme_stylebox_override("disabled", s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	parent.add_child(b)
	b.size = b.get_combined_minimum_size()
	dress(b)
	return b

func round_title(parent: Control, sub: String) -> void:
	big(parent, D.t("远征 · ") + scale_name(), Vector2(40, 20), 600, 34, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	big(parent, D.t("第 %d / %d 个尺度   %s") % [mini(run.round_index + 1, D.ROUNDS), D.ROUNDS, sub], Vector2(42, 70), 900, 14, DIM)

# --- the route: the zone chart (TODO 445) ---

func build_map() -> void:
	var p := layer("map")
	notice_t = 0.0  # the last fight's line has no place over the chart
	status_block(p)
	loadout_row(p, Vector2(42, 850))
	stakes = preload("res://scripts/run/run_stakes.gd").new()   # (TODO 517: the stake table)
	p.add_child(stakes)
	stakes.setup(self)
	if run_untouched():
		# Before the first fight of a run: the way into the carry-over (TODO 463-②).
		raised_button(p, D.t("成长  ✦ %d") % int(RunProfile.data.get("points", 0)), Vector2(1384, 128), Vector2(180, 48), open_growth)
	sim.stage = clampi(run.round_index, 0, D.ROUNDS - 1)
	if not is_instance_valid(chart):
		chart = RunMap.new()
		add_child(chart)
		move_child(chart, hud.get_index())  # under the HUD (core, money, loadout), over the field
		chart.setup_run(self, chart_from)
		chart_from = -1.0

var speed: int = 1               # TODO 478: the fight's clock, 1x / 2x / 3x (kept with the profile)
var speed_label: Label = null

func cycle_speed() -> void:
	speed = speed % 3 + 1
	RunProfile.set_setting("speed", speed)
	show_speed()
	if audio != null:
		audio.ui("ui_click")

func show_speed() -> void:
	if is_instance_valid(speed_label):
		speed_label.text = D.t("战斗速度 ×%d   Tab 切换") % speed

func fmt(v: float) -> String:
	return ("%.1f" % v).trim_suffix(".0")

# --- fight HUD ---

func build_fight() -> void:
	var p := layer("fight")
	var boss: bool = sim.mode == "boss"
	var boss_name: String = TranslationServer.translate(str(sim.stage_data().boss_title)).split(" · ")[0]
	fight_title = big(p, (D.t("巨型威胁 · ") + boss_name) if boss else zone_name(int(sim.blind.get("zone", 0))), Vector2(40, 20), 700, 30, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	var rules_text: String = ""
	if boss:
		var names: Array = []
		for r in run.all_rules():
			names.append(str(D.RULES[r].name) + (D.t("（已豁免）") if str(r) == run.waived() else ""))
		rules_text = (D.t("规则：") + " · ".join(names)) if not names.is_empty() else ""
	fight_sub = big(p, rules_text, Vector2(42, 66), 900, 14, DIM)
	speed_label = big(p, "", Vector2(42, 90), 300, 14, GOLD)
	var speed_hit := Button.new()
	speed_hit.flat = true
	speed_hit.focus_mode = Control.FOCUS_NONE
	speed_hit.position = Vector2(36, 86)
	speed_hit.size = Vector2(190, 26)
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		speed_hit.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	speed_hit.pressed.connect(cycle_speed)
	p.add_child(speed_hit)
	show_speed()
	status_block(p)
	hand_text = big(p, "", Vector2(1430, 84), 150, 12, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)   # (TODO 480: the hand's points this fight)
	stake_hud(p)   # (TODO 517)
	boss_bar = null
	if boss:
		var back := ColorRect.new()
		back.color = Color(1, 1, 1, .08)
		back.position = Vector2(500, 100)
		back.size = Vector2(600, 6)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(back)
		boss_bar = back
		boss_fill = ColorRect.new()
		boss_fill.color = RED
		boss_fill.position = back.position
		boss_fill.size = Vector2(600, 6)
		boss_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(boss_fill)
		boss_text = big(p, "", Vector2(500, 108), 600, 12, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	# The modules as chips along the bottom; the guns themselves stand on the field (run_fx.gd).
	chips = RunChips.new()
	p.add_child(chips)
	chips.setup(run, audio, get_theme_default_font(), shop_rim(), self)
	chips.position = Vector2(0, VH - chips.size.y)
	# (Active modules fire from their own chips in the strip: Q / E, or a click on the chip.)
	skill_buttons.clear()
	var skills: Array = run.skills()
	big(p, D.t("点击敌人标记集火目标") + (D.t("  ·  按 Q / E 或点击芯片使用主动模块") if not skills.is_empty() else ""), Vector2(800, 706), 770, 12, FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
	update_fight_hud()

func update_fight_hud() -> void:
	refresh_status()
	if is_instance_valid(hand_text):
		var used: int = int(sim.hand_cash)
		hand_text.text = D.t("集火奖励 %d/%d") % [used, int(D.HAND.cash_max)]
		hand_text.modulate.a = .35 if used >= int(D.HAND.cash_max) else .8
	if sim.mode == "wave" and is_instance_valid(fight_sub):
		var nd: Dictionary = run.current()
		var head: String = (D.t("第 %d 关 · %s · ") % [int(nd.step) + 1, D.BLINDS[str(nd.kind)].name]) if not nd.is_empty() else ""
		fight_sub.text = head + D.t("剩余 %d") % (int(sim.spawn_left) + sim.living_count())
	if is_instance_valid(boss_bar) and is_instance_valid(boss_fill):
		var b: Dictionary = sim.boss_actor()
		var share: float = clampf(float(b.hp) / maxf(1.0, sim.boss_max_hp()), 0.0, 1.0) if not b.is_empty() else 0.0
		boss_fill.size.x = 600.0 * share
		var guards: int = sim.escorts_alive()
		boss_text.text = D.t("撞击倒计时 %d 秒") % ceili(float(sim.boss_remaining)) + (D.t("  ·  护卫 %d 个：Boss 当前仅受到 30%% 伤害") % guards if guards > 0 and "split" in run.rules() else "")
	for id in skill_buttons:
		var b: Button = skill_buttons[id]
		if not is_instance_valid(b):
			continue
		var cd: float = float(sim.run_cd.get(id, 0.0))
		var key: String = "Q" if run.skills().find(id) == 0 else "E"
		b.text = "%s  [%s]" % [D.MODULES[id].name, key] if cd <= 0.0 else "%s  %d" % [D.MODULES[id].name, ceili(cd)]
		b.disabled = cd > 0.0

# --- cards (shop) ---

func card_title(card: Dictionary) -> String:
	match str(card.type):
		"weapon":
			return str(D.WEAPONS[int(card.idx)].name)
		"upgrade":
			var lv: int = run.weapon_level(int(card.idx))
			return "%s  Lv%d → %d" % [D.WEAPONS[int(card.idx)].name, lv, lv + 1]
		"module":
			return str(D.MODULES[str(card.id)].name)
		"repair":
			return D.t("修复核心")
	return ""

func card_kind(card: Dictionary) -> String:
	match str(card.type):
		"weapon":
			return D.t("◆ 新武器")
		"upgrade":
			return D.t("◆ 武器升级")
		"module":
			return D.t("▣ 模块 · ") + str(KIND_NAMES.get(str(D.MODULES[str(card.id)].kind), ""))
		"repair":
			return D.t("✚ 修复")
	return ""

func card_text(card: Dictionary) -> String:
	match str(card.type):
		"weapon":
			var w: Dictionary = D.WEAPONS[int(card.idx)]
			return D.t("%s\n弱点：%s") % [w.note, w.weak]
		"upgrade":
			return D.t("伤害 ×%s") % str(D.LEVEL_MULT)
		"module":
			return str(D.MODULES[str(card.id)].text)
		"repair":
			return D.t("核心 +%d") % int(D.REPAIR_AMOUNT)
	return ""

func big_card(parent: Control, card: Dictionary, at: Vector2, footer: String, callback: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.position = at
	b.size = Vector2(300, 300)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not enabled
	b.add_theme_stylebox_override("normal", style(FILL, 14))
	b.add_theme_stylebox_override("hover", style(HOVER, 14))
	b.add_theme_stylebox_override("pressed", style(Color(.2, .2, .2, .96), 14))
	b.add_theme_stylebox_override("disabled", style(Color(.03, .03, .03, .7), 14))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(callback)
	parent.add_child(b)
	dress(b)
	big(b, card_kind(card), Vector2(22, 20), 260, 13, GOLD if str(card.type) != "repair" else RED)
	big(b, card_title(card), Vector2(22, 46), 260, 24, INK)
	para(b, card_text(card), Vector2(22, 96), 256, 15, DIM)
	big(b, footer, Vector2(22, 256), 256, 13, FAINT)
	return b




func build_replace() -> void:
	var p := veil(.6)
	layers["replace"] = p
	var card: Dictionary = pending.card
	var weapon: bool = str(card.type) == "weapon"
	big(p, (D.t("炮位已满，请选择要替换的武器") if weapon else D.t("模块槽已满，请选择要替换的模块")), Vector2(0, 180), VW, 30, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	big(p, D.t("新装备：") + card_title(card), Vector2(0, 228), VW, 16, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var items: Array = run.weapons if weapon else run.modules
	var n: int = items.size()
	var x0: float = VW * .5 - (n * 300.0 + (n - 1) * 24.0) * .5
	if n > 4:
		x0 = VW * .5 - (n * 260.0 + (n - 1) * 12.0) * .5
	for i in n:
		var slot: int = i
		var shown: Dictionary = {"type": "upgrade", "idx": int(items[i].idx)} if weapon else {"type": "module", "id": items[i]}
		var b := big_card(p, shown, Vector2(x0 + i * (324.0 if n <= 4 else 272.0), 290), D.t("替换"), func(): confirm_replace(slot))
		if n > 4:
			b.size = Vector2(260, 300)
		if weapon:
			b.get_child(1).text = "%s  Lv%d" % [D.WEAPONS[int(items[i].idx)].name, int(items[i].level)]
			b.get_child(0).text = D.t("◆ 武器")
			b.get_child(2).text = D.t("%s\n弱点：%s") % [D.WEAPONS[int(items[i].idx)].note, D.WEAPONS[int(items[i].idx)].weak]
	button(p, D.t("取消"), Vector2(VW * .5 - 90, 640), Vector2(180, 44), func():
		pending = {}
		set_phase("shop"))

func confirm_replace(slot: int) -> void:
	if run.buy(int(pending.get("index", -1)), slot):
		sim.sync_loadout()
	pending = {}
	set_phase("shop")

# --- cash-out, after every fight won ---

func build_cashout() -> void:
	var p := layer("cashout")
	status_block(p)
	cashout = RunCashout.new()
	p.add_child(cashout)
	p.move_child(cashout, 0)
	cashout.setup(self, get_theme_default_font())

# --- shop, after every fight won ---

func build_shop() -> void:
	# The supply stop (run_shop.gd): what you hold along the top, the supply panel rising below.
	var p := layer("shop")
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, .55)
	shade.position = Vector2(-2000, -2000)
	shade.size = Vector2(VW + 4000, VH + 4000)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	p.add_child(shade)
	status_block(p)
	var shop = RunShop.new()
	p.add_child(shop)
	shop.setup(self, get_theme_default_font(), shop_rim())

func shop_rim() -> Color:
	# Cards are black and white (gold only for money): their art is lit by a neutral light,
	# not the district's colour (user 12-05).
	return Color(.8, .8, .78)

func shop_buy(slot: int) -> void:
	if phase != "shop" or slot < 0 or slot >= run.shop.size():
		return
	var s: Dictionary = run.shop[slot]
	if bool(s.sold) or s.card.is_empty() or run.money < run.price_now(s.card):
		return
	if run.needs_slot(s.card):
		pending = {"from": "shop", "index": slot, "card": s.card}
		set_phase("replace")
		return
	if run.buy(slot):
		sim.sync_loadout()
		set_phase("shop")

func after_cashout() -> void:
	# The cash-out collected. After a scale's colossus, the classic scale jump plays first (TODO 459);
	# then the supply stop between the two scales.
	if run.round_over() and not run.over:
		set_phase("leap")
	else:
		set_phase("shop")

func build_leap() -> void:
	# The classic jump between scales (battlefield.gd, mode "transition"), the camera pulling back
	# from the old scale into the next. Enter / Space / a click skips it.
	var p := layer("leap")
	var from_name: String = str(D.SCALE_NAMES[clampi(run.round_index - 1, 0, D.ROUNDS - 1)])
	var t := big(p, D.t("尺度跃迁 · %s → %s") % [from_name, scale_name()], Vector2(0, 132), VW, 34, GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	var sub := big(p, D.t("敌人强度 ×%s") % D.num_text(run.round_mult()), Vector2(0, 182), VW, 16, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	big(p, D.t("按 Enter 或点击跳过"), Vector2(800, 846), 770, 12, FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
	for l in [t, sub]:
		l.modulate.a = 0.0
		var tw: Tween = l.create_tween()
		tw.tween_interval(.6)
		tw.tween_property(l, "modulate:a", 1.0, .5)
	var skip := Button.new()
	skip.flat = true
	skip.focus_mode = Control.FOCUS_NONE
	skip.position = Vector2.ZERO
	skip.size = Vector2(VW, VH)
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		skip.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	skip.pressed.connect(sim.skip_leap)
	p.add_child(skip)
	sim.start_leap()
	if audio != null:
		audio.sfx("upgrade", -6.0, .55, true)

var pick_cards: Array = []

func build_pick() -> void:
	# Three of the new scale's bodies (all three of Earth's orbits, three of the five inner
	# planets): one is the run's, free, in a planetary socket of its own (no gun slot).
	var p := layer("pick")
	var dark := ColorRect.new()   # (the field behind steps back: the choice leads)
	dark.color = Color(0, 0, 0, .68)
	dark.size = Vector2(VW, VH)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(dark)
	big(p, D.t("尺度奖励 · 选择一门天体炮"), Vector2(0, 170), VW, 32, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	big(p, D.t("免费获得，不占普通炮位，模块效果对其生效，跃迁后保留"), Vector2(0, 222), VW, 15, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	choice_row(p, pick_cards, D.t("领取"), func(card: Dictionary, _k: int): take_body(card))
	button(p, D.t("放弃奖励"), Vector2(VW * .5 - 90, 640), Vector2(180, 44), func(): set_phase("shop"))
	if audio != null:
		get_tree().create_timer(.2).timeout.connect(func(): audio.sfx("bonus_appear", -14.0, randf_range(.62, .7), false))

func choice_row(p: Control, row: Array, verb: String, cb: Callable) -> void:
	# Cards side by side on one line, still, a quiet button under each (no picked-up state).
	var w: float = 330.0
	var gap: float = 40.0
	var x0: float = VW * .5 - (row.size() * w + (row.size() - 1) * gap) * .5
	for k in row.size():
		var c = RunCard.new()
		p.add_child(c)
		c.setup(row[k], get_theme_default_font(), shop_rim(), true)
		c.resize(Vector2(w, 130))
		c.position = Vector2(x0 + k * (w + gap), 320)
		c.set_meta("rest_y", 320.0)
		c.still = true
		c.loud = true
		c.born = -(.2 + k * .1) if ui_motion else 1.0
		var card: Dictionary = row[k]
		var idx: int = k
		c.on_click = func(): cb.call(card, idx)
		raised_button(p, verb, Vector2(x0 + k * (w + gap) + w * .5 - 85.0, 472), Vector2(170, 50), func(): cb.call(card, idx))

func raised_button(parent: Control, text: String, at: Vector2, sz: Vector2, cb: Callable, dim := false) -> Button:
	# The supply stop's main button (run_shop.gd action): a dark raised block on its shadow, gold
	# words, a gold line along its top; it sinks into the shadow when pressed. No frame.
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = at
	b.size = sz
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var font: Font = get_theme_default_font()
	b.draw.connect(func():
		var over: bool = b.is_hovered()
		var depth: float = 0.0 if b.button_pressed else 3.0
		var r := Rect2(Vector2(0, 5), b.size - Vector2(0, 10))
		var sh := StyleBoxFlat.new()
		sh.set_corner_radius_all(10)
		sh.bg_color = Color(0, 0, 0, .6)
		b.draw_style_box(sh, Rect2(r.position + Vector2(0, 3), r.size))
		var fb := StyleBoxFlat.new()
		fb.set_corner_radius_all(10)
		fb.bg_color = Color(.15, .135, .1).lightened(.08 if over and not dim else 0.0).darkened(.35 if dim else 0.0)
		var fr := Rect2(r.position + Vector2(0, 3.0 - depth), r.size)
		b.draw_style_box(fb, fr)
		b.draw_rect(Rect2(fr.position + Vector2(fr.size.x * .12, 0), Vector2(fr.size.x * .76, 2.5)), Color(GOLD, (.85 + .15 * (1.0 if over else 0.0)) * (.35 if dim else 1.0)))
		b.draw_string(font, Vector2(fr.position.x, fr.position.y + fr.size.y * .5 + 7.0), text, HORIZONTAL_ALIGNMENT_CENTER, fr.size.x, 19, Color(GOLD, .62 if dim else 1.0)))
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	b.button_down.connect(b.queue_redraw)
	b.button_up.connect(b.queue_redraw)
	b.pressed.connect(func():
		if audio != null:
			audio.ui("ui_click")
		cb.call())
	parent.add_child(b)
	return b

func take_body(card: Dictionary) -> void:
	if not run.needs_slot(card):
		run.apply_card(card)
		sim.sync_loadout()
		if audio != null:
			audio.sfx("upgrade", -8.0, 1.0, false)
		set_phase("shop")
		return
	# Both sockets taken: which one goes? (the same layer, emptied)
	var p: Control = layers.get("pick")
	if not is_instance_valid(p):
		p = layer("pick")
	for c in p.get_children():
		c.queue_free()
	var dark := ColorRect.new()   # (as the free pick: the field behind steps back)
	dark.color = Color(0, 0, 0, .68)
	dark.size = Vector2(VW, VH)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(dark)
	big(p, D.t("天体炮位已满，请选择要替换的天体炮"), Vector2(0, 190), VW, 30, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	big(p, D.t("新天体炮：「%s」") % str(D.BODY_NAMES.get("%d:%d" % [int(card.stage), int(card.slot)], "")), Vector2(0, 242), VW, 15, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var row: Array = []
	for b in run.bodies:
		row.append({"type": "body", "stage": int(b.stage), "slot": int(b.slot), "level": int(b.level)})
	choice_row(p, row, D.t("替换"), func(_c: Dictionary, k: int):
		run.apply_card(card, k)
		sim.sync_loadout()
		set_phase("shop"))
	button(p, D.t("取消"), Vector2(VW * .5 - 90, 640), Vector2(180, 44), func(): set_phase("shop"))

func leave_shop() -> void:
	if phase != "shop":
		return
	if run.round_over():
		# The stop between two scales: first the core's engine is started by hand (TODO 465: the
		# campaign's core_forge.gd), then on.
		set_phase("forge")
		return
	set_phase("map")

func build_forge() -> void:
	# The campaign's engine-start machine, hosted for the expedition (run_forge_host.gd), over the
	# battlefield and under the HUD. The work is the campaign's for the scale just left.
	var host = ForgeHost.new()
	add_child(host)
	move_child(host, hud.get_index())
	layers["forge"] = host
	host.setup(self, clampi(run.round_index - 1, 0, D.ROUNDS - 1), after_forge)

func forge_host():
	return layers.get("forge") if is_instance_valid(layers.get("forge")) else null

func after_forge() -> void:
	# The engine runs: the new scale's route opens and its first place (always the same: the route
	# starts with a single place) is fought at once, no chart; the jump lands in the fight
	# (zone_warp.gd, as on the classic chart).
	if phase != "forge":
		return
	run.open_round()
	sim.run_cd.clear()
	var first: Array = run.choices()
	if first.is_empty() or not run.choose(int(first[0])):
		set_phase("map")
		return
	set_phase("launch")
	launch_into_fight()

func launch_into_fight() -> void:
	if audio == null or not ui_motion:
		play_node()
		return
	audio.mech("launch_go", 2.0, 1.0)
	var warp: Control = ZoneWarp.new()
	add_child(warp)
	warp.setup(self, func():
		if phase == "launch":
			play_node()
			show_notice("%s · %s" % [scale_name(), zone_name(int(run.current().get("zone", 0)))]))

func field_core_screen() -> Vector2:
	# Where the defense core is on screen (zone_warp.gd draws round it).
	return get_global_transform().affine_inverse() * (field.get_global_transform() * sim.defense_position())

# --- the end ---

func build_result() -> void:
	var p := veil(.82)
	layers["result"] = p
	var title: String = (D.t("远征成功 · 已守住全部 %d 个尺度") % D.ROUNDS) if run.won else D.t("核心被摧毁")
	big(p, title, Vector2(0, 190), VW, 40, GOLD if run.won else RED, HORIZONTAL_ALIGNMENT_CENTER, true)
	var reached: String = D.t("远征终止于%s") % scale_name() if not run.won else "%s → … → %s" % [str(D.SCALE_NAMES[0]), str(D.SCALE_NAMES[D.ROUNDS - 1])]
	big(p, D.t("%s · 赢得 %d 场战斗 · 击毁巨型威胁 %d 次 · 击毁 %d 个目标") % [reached, int(run.stats.fights), int(run.stats.bosses), int(run.stats.kills)], Vector2(0, 256), VW, 18, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var dmg: Array = []
	var total: float = 0.0
	for w in run.stats.damage:
		total += float(run.stats.damage[w])
	for w in run.stats.damage:
		if D.WEAPONS.has(int(w)):
			dmg.append("%s %d%%" % [D.WEAPONS[int(w)].name, roundi(100.0 * float(run.stats.damage[w]) / maxf(1.0, total))])
	big(p, D.t("伤害占比：") + (" · ".join(dmg) if not dmg.is_empty() else "—"), Vector2(0, 290), VW, 15, Color(INK, .72), HORIZONTAL_ALIGNMENT_CENTER)
	big(p, D.t("最高单发伤害 %s") % Catalog_number(float(run.stats.best_hit)), Vector2(0, 316), VW, 15, Color(INK, .72), HORIZONTAL_ALIGNMENT_CENTER)
	# The carry-over (TODO 463-②): the points this run earned (counted in, as the cash-out counts),
	# and each card it opened, arriving in gold.
	var fresh_bank: bool = last_bank.is_empty()
	if fresh_bank:
		last_bank = RunProfile.bank(run)
	var gained: int = int(last_bank.get("points", 0))
	var held_pts: int = int(RunProfile.data.get("points", 0))
	var pts: Label = big(p, "", Vector2(0, 352), VW, 20, GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	var show_pts := func(v: float): pts.text = D.t("成长点 +%d   ·   共 ✦ %d") % [int(v), held_pts - gained + int(v)]
	if fresh_bank and ui_motion and gained > 0:
		show_pts.call(0.0)
		var tw := create_tween()
		tw.tween_interval(.35)
		tw.tween_method(func(v: float):
			if int(v) != int(pts.get_meta("shown", -1)):
				pts.set_meta("shown", int(v))
				if audio != null and int(v) % 3 == 0:
					audio.ui("code_key")
			show_pts.call(v), 0.0, float(gained), .9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	else:
		show_pts.call(float(gained))
	var opened: Array = last_bank.get("unlocks", [])
	if not opened.is_empty():
		big(p, D.t("新解锁"), Vector2(0, 394), VW, 14, Color(GOLD, .8), HORIZONTAL_ALIGNMENT_CENTER)
		var cw: float = 176.0
		var x0: float = VW * .5 - (opened.size() * cw + (opened.size() - 1) * 14.0) * .5
		for k in opened.size():
			var c = RunCard.new()
			p.add_child(c)
			c.setup(RunProfile.card_of(str(opened[k])), get_theme_default_font(), shop_rim(), false)
			c.position = Vector2(x0 + k * (cw + 14.0), 434)
			c.held = true
			c.still = true
			var delay: float = 1.35 + k * .32
			c.born = -delay if (fresh_bank and ui_motion) else 1.0
			if fresh_bank and ui_motion:
				get_tree().create_timer(delay + .45).timeout.connect(func():
					if is_instance_valid(c):
						c.juice("", GOLD, .45)
						c.spray(28, GOLD, 150.0)
						if audio != null:
							audio.sfx("upgrade", -8.0, 1.0 + .06 * k, false))
	var y0: float = 520.0 if not opened.is_empty() else 430.0
	loadout_row(p, Vector2(VW * .5 - 300, y0))
	var news: Array = []
	var new_fleets: Array = last_bank.get("fleets", [])
	if not new_fleets.is_empty():
		news.append(D.t("已解锁舰队：") + D.t("、").join(PackedStringArray(new_fleets.map(func(f): return str(D.FLEETS[f].name)))))
	if int(last_bank.get("rung", -1)) > 0:
		news.append(D.t("已解锁%s") % str(D.RUNGS[int(last_bank.rung)].name))
	if not Array(last_bank.get("gold", [])).is_empty():
		news.append(D.t("图鉴新增点亮 %d 件") % Array(last_bank.gold).size())
	if not news.is_empty():
		big(p, "   ·   ".join(PackedStringArray(news)), Vector2(0, y0 + 62), VW, 15, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	# (points enough for a perk: the way to spend them leads; otherwise another run does)
	var cheapest: int = 99999
	for pd in RunProfile.PERKS:
		var pc: int = RunProfile.price(str(pd.id))
		if pc >= 0:
			cheapest = mini(cheapest, pc)
	var spend: bool = held_pts >= cheapest
	raised_button(p, D.t("再来一局   R"), Vector2(VW * .5 - 350, y0 + 110), Vector2(220, 50), new_run, spend)
	var gb: Button = raised_button(p, D.t("成长   ✦ %d") % held_pts, Vector2(VW * .5 - 110, y0 + 110), Vector2(220, 50), open_growth, not spend)
	if spend:
		var glow := TextureRect.new()
		glow.texture = preload("res://assets/glow.svg")
		glow.stretch_mode = TextureRect.STRETCH_SCALE
		glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glow.position = gb.position - Vector2(40, 30)
		glow.size = gb.size + Vector2(80, 60)
		glow.modulate = Color(GOLD, .4)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(glow)
		p.move_child(glow, gb.get_index())
	raised_button(p, D.t("回到主菜单"), Vector2(VW * .5 + 130, y0 + 110), Vector2(220, 50), func(): exit_requested.emit(), true)

# --- 图鉴 (TODO 480, design section 5): the best rung each piece was worn to the end at ---

var codex_fleet: String = ""   # "" = all fleets

func build_codex() -> void:
	# Three columns (guns 8, chips 44, planetary guns 33). Each entry: four small arcs, lit up to the best rung
	# it was worn to the end at; rung 4 closes the ring in solid gold (the gold mark). Never: grey. Locked: 锁.
	var p := veil(.96)
	layers["codex"] = p
	RunProfile.ensure()
	big(p, D.t("图鉴"), Vector2(64, 40), 400, 34, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	var intro: String = D.t("图鉴记录使用该装备通关远征的最高难度。至少在一个完整尺度内始终装备该物品，并在远征通关时仍保留装备。")
	para(p, intro, Vector2(64, 92), 900, 14, DIM)
	# (TODO 525: a two-line intro in another language moves the rest down a line)
	var dy: float = 22.0 if get_theme_default_font().get_string_size(intro, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > 890.0 else 0.0
	# the fleet filter
	var fx0: float = 64.0
	for fid in [""] + D.FLEET_ORDER:
		var fb := Button.new()
		fb.flat = true
		fb.focus_mode = Control.FOCUS_NONE
		fb.text = D.t("全部") if fid == "" else str(D.FLEETS[fid].name)
		fb.position = Vector2(fx0, 124 + dy)
		# (TODO 525: as wide as its name, at least the old 118)
		var fw: float = maxf(118.0, get_theme_default_font().get_string_size(fb.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 20.0)
		fb.size = Vector2(fw, 32)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			fb.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		fb.add_theme_font_size_override("font_size", 15)
		fb.add_theme_color_override("font_color", GOLD if fid == codex_fleet else Color(INK, .7))
		fb.add_theme_color_override("font_hover_color", GOLD)
		var f2: String = fid
		fb.pressed.connect(func():
			codex_fleet = f2
			set_phase("codex"))
		p.add_child(fb)
		fx0 += fw + 8.0
	var cols: Array = [
		[D.t("主炮"), "g", D.WEAPON_POOL.map(func(i): return str(i)), 64.0, 1, 250.0],
		[D.t("芯片"), "m", D.MODULE_POOL.map(func(i): return str(i)), 340.0, 4, 190.0],
		[D.t("天体炮"), "b", codex_bodies(), 1130.0, 3, 140.0]]
	var total: int = 0
	var lit: int = 0
	for col in cols:
		big(p, "%s %d" % [str(col[0]), Array(col[2]).size()], Vector2(float(col[3]), 172 + dy), 300, 15, Color(INK, .7))
		var ids: Array = col[2]
		for k in ids.size():
			var id: String = str(ids[k])
			var at := Vector2(float(col[3]) + (k % int(col[4])) * float(col[5]), 206.0 + dy + int(k / int(col[4])) * 50.0)
			var g: int = RunProfile.gold_of(str(col[1]), id, codex_fleet)
			total += 1
			lit += 1 if g >= 0 else 0
			codex_entry(p, at, codex_name(str(col[1]), id), g, codex_locked(str(col[1]), id), float(col[5]) - 34.0)
	big(p, D.t("已点亮 %d / %d") % [lit, total], Vector2(1240, 40), 300, 20, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
	raised_button(p, D.t("返回   Esc"), Vector2(VW * .5 - 100, 806), Vector2(200, 50), func(): set_phase("growth"))

func codex_bodies() -> Array:
	var out: Array = []
	for s in range(1, D.BODY_PICK.size()):
		for k in D.BODY_PICK[s]:
			out.append("%d:%d" % [s, int(k)])
	return out

func codex_name(cat: String, id: String) -> String:
	match cat:
		"g":
			return str(D.WEAPONS[int(id)].name)
		"m":
			return str(D.MODULES[id].name)
	return str(D.BODY_NAMES.get(id, id))

func codex_locked(cat: String, id: String) -> bool:
	match cat:
		"g":
			return RunProfile.is_locked("w" + id)
		"m":
			return RunProfile.is_locked("m_" + id)
	return RunProfile.is_locked("b" + id)

func codex_entry(p: Control, at: Vector2, title: String, g: int, shut: bool, room: float = 150.0) -> void:
	var e := Control.new()
	e.position = at
	e.size = Vector2(180, 44)
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e.draw.connect(func():
		var c := Vector2(14, 20)
		if g >= 4:
			e.draw_circle(c, 11.0, Color(GOLD, .22))
			e.draw_arc(c, 10.0, 0, TAU, 32, GOLD, 3.0, true)   # (the gold mark: the ring closed)
		else:
			for q in 4:
				var a0: float = -PI * .5 + q * PI * .5 + .14
				var on: bool = q < g
				e.draw_arc(c, 10.0, a0, a0 + PI * .5 - .28, 10, GOLD if on else Color(INK, .22), 2.4 if on else 1.4, true)
			if g == 0:
				e.draw_circle(c, 2.6, Color(GOLD, .9))   # (cleared at rung 0)
		)
	p.add_child(e)
	var col: Color = Color(INK, .25) if shut else (Color(INK, .9) if g >= 0 else Color(INK, .45))
	# (TODO 525: a longer name in another language comes down in size to its column, then trims)
	var said: String = (D.t("未解锁 · ") if shut else "") + title
	var efs: int = 13
	while efs > 10 and get_theme_default_font().get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, efs).x > room:
		efs -= 1
	var el: Label = big(e, said, Vector2(30, 10), room, efs, col)
	el.clip_text = true
	el.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

# --- 出征准备 (TODO 480, design 3.6): the fleet the run sets out with ---

func prep_wanted() -> bool:
	# Only when there is something to choose: a profile with the standard fleet alone and no rung open goes straight out.
	return RunProfile.fleets_open().size() > 1 or RunProfile.rung_open() > 0

func open_prep(from: String) -> void:
	prep_from = from
	var last: String = str(RunProfile.data.get("last", {}).get("fleet", "standard"))
	prep_fleet = last if last in RunProfile.fleets_open() else "standard"
	prep_rung = clampi(int(RunProfile.data.get("last", {}).get("rung", 0)), 0, RunProfile.rung_open())
	set_phase("prep")

func depart() -> void:
	run_fleet = prep_fleet
	run_rung = prep_rung
	RunProfile.set_last(run_fleet, run_rung)
	if audio != null and audio.has_method("ui"):
		audio.ui("ui_open")
	new_run()

func build_prep() -> void:
	# Five fleets across, no frames: a white line drawing, the name, its one line; a locked one grey with
	# what opens it. The one picked has a gold line under it. Then 出发.
	var p := veil(.96)
	layers["prep"] = p
	big(p, D.t("出征准备"), Vector2(64, 40), 400, 34, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	big(p, D.t("选择舰队与难度"), Vector2(64, 92), 600, 15, DIM)
	var open: Array = RunProfile.fleets_open()
	var ids: Array = D.FLEET_ORDER
	var cw: float = 262.0
	var gap: float = 26.0
	var x0: float = VW * .5 - (ids.size() * cw + (ids.size() - 1) * gap) * .5
	var deck = Fleet3D.Deck.new() if Fleet3D.live_ok() else null   # (TODO 492: the ships in 3D; headless, the line icons)
	for k in ids.size():
		var id: String = str(ids[k])
		var is_open: bool = id in open
		var c := Button.new()
		c.flat = true
		c.focus_mode = Control.FOCUS_NONE
		c.position = Vector2(x0 + k * (cw + gap), 200)
		c.size = Vector2(cw, 380)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			c.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		c.disabled = not is_open
		p.add_child(c)
		var fid: String = id
		c.pressed.connect(func():
			prep_fleet = fid
			if audio != null and audio.has_method("ui"):
				audio.ui("code_key")
			set_phase("prep"))
		var picked: bool = id == prep_fleet
		var ink: Color = INK if is_open else Color(INK, .3)
		if deck != null:
			deck.add(id, c, is_open, picked)
		c.draw.connect(func():
			var hov: bool = c.is_hovered() and is_open
			fleet_icon(c, fid, Vector2(cw * .5, 92), Color(ink, (1.0 if picked or hov else .8) * ink.a), deck)
			if picked:
				c.draw_line(Vector2(cw * .5 - 70, 360), Vector2(cw * .5 + 70, 360), GOLD, 2.0, true)
			elif hov:
				c.draw_line(Vector2(cw * .5 - 40, 360), Vector2(cw * .5 + 40, 360), Color(GOLD, .35), 1.0, true))
		c.mouse_entered.connect(c.queue_redraw)
		c.mouse_exited.connect(c.queue_redraw)
		big(c, str(D.FLEETS[id].name), Vector2(0, 176), cw, 24, (GOLD if picked else ink), HORIZONTAL_ALIGNMENT_CENTER, true)
		var line: String = str(D.FLEET_TEXT[id].text) if is_open else D.t("解锁：") + str(D.FLEET_TEXT[id].cond)
		var l: Label = para(c, line, Vector2(6, 226), cw - 12, 14, Color(INK, .72) if is_open else Color(INK, .4))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if deck != null:
		p.add_child(deck)
	prep_rungs(p)
	raised_button(p, D.t("出发"), Vector2(VW - 64 - 240, 790), Vector2(240, 58), depart)
	big(p, D.t("按 Esc 返回"), Vector2(64, 812), 300, 12, FAINT)

func prep_rungs(p: Control) -> void:
	# The difficulty row (design section 4): the rungs open so far, the one picked underlined in gold, and what it
	# adds up to below (each rung on top of the ones before it). A rung not open yet: grey, with what opens it.
	var open_to: int = RunProfile.rung_open()
	var bw: float = 150.0
	var gap: float = 18.0
	var x0: float = VW * .5 - (D.RUNGS.size() * bw + (D.RUNGS.size() - 1) * gap) * .5
	for k in D.RUNGS.size():
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(x0 + k * (bw + gap), 606)
		b.size = Vector2(bw, 40)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.disabled = k > open_to
		b.text = str(D.RUNGS[k].name)
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_color_override("font_color", GOLD if k == prep_rung else INK)
		b.add_theme_color_override("font_disabled_color", Color(INK, .28))
		b.add_theme_color_override("font_hover_color", GOLD)
		var rk: int = k
		b.pressed.connect(func():
			prep_rung = rk
			if audio != null and audio.has_method("ui"):
				audio.ui("code_key")
			set_phase("prep"))
		if k == prep_rung:
			b.draw.connect(func(): b.draw_line(Vector2(bw * .5 - 40, 38), Vector2(bw * .5 + 40, 38), GOLD, 2.0, true))
		p.add_child(b)
	var y: float = 662.0
	if prep_rung == 0:
		big(p, D.t("没有额外限制"), Vector2(0, y), VW, 14, Color(INK, .6), HORIZONTAL_ALIGNMENT_CENTER)
	for k in range(1, prep_rung + 1):
		big(p, str(D.RUNGS[k].text), Vector2(0, y), VW, 14, Color(INK, .72), HORIZONTAL_ALIGNMENT_CENTER)
		y += 22.0
	if open_to < D.RUNGS.size() - 1:
		big(p, D.t("通关%s后解锁%s") % [str(D.RUNGS[open_to].name), str(D.RUNGS[open_to + 1].name)], Vector2(0, 760), VW, 12, Color(INK, .4), HORIZONTAL_ALIGNMENT_CENTER)

func fleet_icon(c: CanvasItem, id: String, at: Vector2, col: Color, deck = null) -> void:
	# The fleet's flagship in 3D (TODO 492, run_fleet_3d.gd); headless, a small white line drawing.
	if deck != null:
		deck.draw_card(c, id, Vector2(at.x, 86))
		return
	var w: float = 1.6
	match id:
		"standard":
			# three gun places, one gun standing
			for i in 3:
				var x: float = at.x + (i - 1) * 40.0
				c.draw_line(Vector2(x - 14, at.y + 26), Vector2(x + 14, at.y + 26), col, w, true)
			c.draw_arc(at + Vector2(-40, 14), 11.0, PI, TAU, 16, col, w, true)
			c.draw_line(at + Vector2(-40, 14), at + Vector2(-26, -12), col, w, true)
		"slim":
			# one gun, a row of chip slots under it
			c.draw_arc(at + Vector2(0, -6), 13.0, PI, TAU, 16, col, w, true)
			c.draw_line(at + Vector2(0, -6), at + Vector2(14, -32), col, w, true)
			for i in 7:
				var x2: float = at.x + (i - 3) * 19.0
				c.draw_rect(Rect2(Vector2(x2 - 7, at.y + 16), Vector2(14, 14)), col, false, 1.2)
		"market":
			# a crate, opened, with two refresh arrows
			c.draw_rect(Rect2(at + Vector2(-26, -4), Vector2(52, 34)), col, false, w)
			c.draw_line(at + Vector2(-26, -4), at + Vector2(-12, -22), col, w, true)
			c.draw_line(at + Vector2(26, -4), at + Vector2(12, -22), col, w, true)
			c.draw_arc(at + Vector2(0, -36), 12.0, -PI * .9, PI * .4, 16, col, w, true)
		"celestial":
			# a planet with its ring
			c.draw_arc(at, 20.0, 0, TAU, 32, col, w, true)
			c.draw_arc(at, 34.0, -.25, PI + .25, 28, Color(col, col.a * .8), 1.2, true)
		"snowball":
			# a ball, rings growing out of it
			c.draw_arc(at, 12.0, 0, TAU, 24, col, w, true)
			c.draw_arc(at, 22.0, -PI * .8, PI * .3, 24, Color(col, col.a * .7), 1.2, true)
			c.draw_arc(at, 32.0, -PI * .6, PI * .1, 24, Color(col, col.a * .45), 1.0, true)

# --- the carry-over (TODO 463-②, run_profile.gd): perks to buy, and the cards still locked ---

var last_bank: Dictionary = {}      # what this run's end banked: {"points", "unlocks"} ({} before)
var growth_from: String = "map"
var growth_bought: bool = false

func run_untouched() -> bool:
	# A run not yet fought (its perks can still be laid in by starting it again).
	return run.round_index == 0 and int(run.stats.fights) == 0 and int(run.step) == 0 and not run.over

func open_growth() -> void:
	if phase == "growth":
		return
	growth_from = phase
	growth_bought = false
	set_phase("growth")

func close_growth() -> void:
	if phase != "growth":
		return
	if growth_from == "map" and growth_bought and run_untouched():
		new_run()   # (the same seed: the run starts again with the perks just bought)
		return
	set_phase(growth_from)

func build_growth() -> void:
	# Like the supply stop: chip cards on the dark, no frames, black and white with gold for points.
	# Above, the perks (bought with points); below, the cards still locked (dim, with the one line
	# that opens each) and the ones already open (lit).
	var p := veil(.96)
	layers["growth"] = p
	RunProfile.ensure()
	var font: Font = get_theme_default_font()
	big(p, D.t("成长"), Vector2(64, 40), 400, 34, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	para(p, D.t("每局结束后，根据远征进度获得成长点。永久加成幅度较小且设有上限；达到卡牌解锁条件后，卡牌从下一局起会出现在补给站。"), Vector2(64, 92), 900, 14, DIM)
	big(p, "✦ %d" % int(RunProfile.data.get("points", 0)), Vector2(1240, 34), 300, 34, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, true)
	big(p, D.t("成长点"), Vector2(1240, 82), 300, 13, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	raised_button(p, D.t("图鉴"), Vector2(1380, 108), Vector2(160, 40), func(): set_phase("codex"), true)   # (TODO 480: the gold marks)
	# Perks.
	big(p, D.t("永久加成"), Vector2(64, 150), 300, 15, Color(INK, .7))
	var n: int = RunProfile.PERKS.size()
	var pw: float = 260.0
	var gap: float = 22.0
	var px0: float = VW * .5 - (n * pw + (n - 1) * gap) * .5
	for k in n:
		var pd: Dictionary = RunProfile.PERKS[k]
		var id: String = str(pd.id)
		var lv: int = RunProfile.perk(id)
		var c = RunCard.new()
		p.add_child(c)
		c.setup({"type": "perk", "id": id, "level": lv}, font, shop_rim(), true)
		c.resize(Vector2(pw, 124))
		c.position = Vector2(px0 + k * (pw + gap), 186)
		c.set_meta("rest_y", 186.0)
		c.still = true
		c.born = -(.1 + k * .06) if ui_motion and not growth_bought else 1.0
		var cost: int = RunProfile.price(id)
		c.dim = cost >= 0 and int(RunProfile.data.points) < cost
		# (its levels: gold pips under the card, as the guns' levels are shown)
		var pips := Control.new()
		pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.position = Vector2(px0 + k * (pw + gap), 318)
		pips.size = Vector2(pw, 16)
		var lvl_n: int = int(pd.max)
		pips.draw.connect(func():
			for j in lvl_n:
				var at := Vector2(pw * .5 + (j - (lvl_n - 1) * .5) * 22.0, 8.0)
				if j < lv:
					pips.draw_circle(at, 6.5, Color(GOLD, .18))
					pips.draw_circle(at, 5.2, GOLD)
				else:
					pips.draw_arc(at, 4.8, 0.0, TAU, 18, Color(INK, .5), 1.4, true))
		p.add_child(pips)
		if cost < 0:
			big(p, D.t("已满"), Vector2(px0 + k * (pw + gap), 344), pw, 16, Color(GOLD, .7), HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var pid: String = id
			raised_button(p, D.t("购买   ✦ %d") % cost, Vector2(px0 + k * (pw + gap) + pw * .5 - 85.0, 338), Vector2(170, 46), func(): buy_perk(pid, c), c.dim)
	# The cards still locked, and the ones open.
	var locks: Array = RunProfile.LOCKS
	var open_n: int = locks.size() - RunProfile.locked_ids().size()
	big(p, D.t("解锁图鉴"), Vector2(64, 420), 300, 15, Color(INK, .7))
	big(p, "%d / %d" % [open_n, locks.size()], Vector2(160, 420), 200, 15, GOLD)
	var cw: float = 176.0
	var cg: float = 14.0
	var per_row: int = 8
	var cx0: float = VW * .5 - (per_row * cw + (per_row - 1) * cg) * .5
	for k in locks.size():
		var id2: String = str(locks[k].id)
		var shut: bool = RunProfile.is_locked(id2)
		var at := Vector2(cx0 + (k % per_row) * (cw + cg), 458 + int(k / per_row) * 158)
		var c2 = RunCard.new()
		p.add_child(c2)
		c2.setup(RunProfile.card_of(id2), font, shop_rim(), false)
		c2.position = at
		c2.held = not shut   # (open: lit as a card held; still locked: a shadow of the card)
		c2.still = true
		c2.dim = shut
		c2.shade = .64 if shut else 1.0
		c2.popup_side = 1 if (k % per_row) < per_row / 2 else -1   # (its story beside it, never over the perks)
		c2.born = -(.25 + k * .025) if ui_motion and not growth_bought else 1.0
		var line: Label = para(p, str(locks[k].cond), at + Vector2(4, 70), cw - 8, 13, Color(INK, .74) if shut else Color(GOLD, .9))
		line.add_theme_constant_override("line_spacing", 2)
		if not shut:
			big(p, D.t("已解锁"), at + Vector2(4, 118), cw - 8, 12, Color(GOLD, .55))
	raised_button(p, D.t("返回   Esc"), Vector2(VW * .5 - 100, 806), Vector2(200, 50), close_growth)

func buy_perk(id: String, c) -> void:
	if not RunProfile.buy(id):
		if audio != null:
			audio.ui("ui_deny")
		if is_instance_valid(c):
			c.juice("", RED, .2)
		return
	growth_bought = true
	if audio != null:
		audio.sfx("upgrade", -8.0, 1.0, false)
	set_phase("growth")

func Catalog_number(v: float) -> String:
	return D.num_text(v)

func _exit_tree() -> void:
	if audio != null:
		audio.muffled = false

static func relocalize() -> void:
	# TODO 525: the tables above in the language now set.
	KIND_NAMES = D.localized(KIND_NAMES_ZH)
