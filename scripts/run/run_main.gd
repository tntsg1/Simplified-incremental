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
const KIND_NAMES := {"add": "加法", "mult": "乘法", "rule": "改规则", "econ": "经济", "skill": "主动技能", "kill": "击毁时", "grow": "成长", "adj": "相邻", "count": "计数"}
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
var test_mode: bool = false        # tests: no audio, no glass

func _ready() -> void:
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
	new_run()
	layout()

func wire() -> void:
	sim.fight_over.connect(on_fight_over)
	sim.rewound.connect(on_rewound)
	sim.notice.connect(func(text: String):
		# The classic fight's own lines about healing the line or jumping scales do not apply here.
		for skip in ["防线恢复", "防线突破", "尺度跃迁", "余晖"]:
			if text.contains(skip):
				return
		show_notice(text))
	sim.fired.connect(field.on_fire)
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
	# TODO 457: the chips' numbers and counts (run_combat.gd module_feed / module_progress).
	sim.module_feed.connect(on_feed)
	sim.leap_over.connect(func():
		if phase == "leap":
			# The jump's reward first (TODO 461): a planetary gun of the new scale, free.
			pick_cards = run.leap_bodies()
			set_phase("pick" if not pick_cards.is_empty() else "shop"))
	sim.module_progress.connect(func(id: String):
		if is_instance_valid(chips) and phase == "fight":
			chips.progress(id))
	sim.fired.connect(fx.on_fired)
	sim.run_skill.connect(func(id: String):
		on_module(id, "启动", sim.defense_position())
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
	run.start(seed_value)
	if fx != null:
		fx.setup(field, sim, run, get_theme_default_font())
	sim.setup_run(run)
	sim.run_cd.clear()
	pending = {}
	chart_from = -1.0
	set_phase("map")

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
	if is_instance_valid(notice):
		hud.move_child(notice, -1)
	if audio != null:
		audio.muffled = p not in ["fight", "map", "leap", "launch"]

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
		set_phase("result")
		return
	run.fight_won(run.hp >= fight_hp0 - .01, crashed, int(sim.fight_kills))
	# The cash-out first (line by line, the coins counted in), then the supply stop.
	set_phase("result" if run.over else "cashout")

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
	var t1 := big(p, "时间回溯", Vector2(0, 330), VW, 54, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	var t2 := big(p, ("这一场重来 · 还剩 %d 次回溯" % left) if left > 0 else "这一场重来 · 回溯已用完，再输就结束", Vector2(0, 404), VW, 18, GOLD if left > 0 else RED, HORIZONTAL_ALIGNMENT_CENTER)
	for t in [t1, t2]:
		t.modulate.a = 0.0
		var tw: Tween = t.create_tween()
		tw.tween_property(t, "modulate:a", 1.0, .25)
		tw.tween_interval(1.8)
		tw.tween_property(t, "modulate:a", 0.0, .5)
		tw.tween_callback(t.queue_free)
	refresh_status()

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
	return str(ZoneMap.PLACES[clampi(run.round_index, 0, D.ROUNDS - 1)][clampi(i, 0, 9)][0])

func scale_name() -> String:
	return str(D.SCALE_NAMES[clampi(run.round_index, 0, D.ROUNDS - 1)])

# --- frame ---

func _process(delta: float) -> void:
	# Under the open chart the battlefield is covered: stop drawing it.
	field.visible = not (phase in ["map", "pause"] and is_instance_valid(chart) and chart.clock > .4 and chart.leaving < 0.0)
	if phase != "pause":
		accumulator = minf(accumulator + minf(delta, .1), SIM_STEP * MAX_STEPS)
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
	var dim_to: float = 1.0 if phase in ["fight", "leap", "launch"] else .3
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
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				toggle_pause()
			KEY_Q:
				cast_slot(0)
			KEY_E:
				cast_slot(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if phase == "leap":
					sim.skip_leap()
				elif phase == "map" and is_instance_valid(chart) and run.choices().size() == 1:
					chart.choose_slot(0)
				elif phase == "shop":
					leave_shop()
				elif phase == "cashout" and is_instance_valid(cashout):
					cashout.go_on()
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
			KEY_R:
				if phase == "result":
					new_run()
		return
	if phase == "fight" and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# Click a threat: every gun focuses on it (the classic priority target).
		var at: Vector2 = field.to_local(event.position)
		sim.select_target(at)
		get_viewport().set_input_as_handled()

func cast_slot(i: int) -> void:
	var skills: Array = run.skills()
	if phase == "fight" and i < skills.size():
		if not sim.cast_run_skill(str(skills[i])) and audio != null and audio.has_method("ui"):
			audio.ui("ui_deny")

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
	var p := veil(.62)
	p.z_index = 200  # (over everything the stops lift: a hovered card rides at z 10-20)
	layers["pause"] = p
	big(p, "暂停", Vector2(0, 300), VW, 40, INK, HORIZONTAL_ALIGNMENT_CENTER)
	button(p, "继续  [Esc]", Vector2(VW * .5 - 160, 400), Vector2(320, 52), toggle_pause, true)
	button(p, "放弃这局，回到主菜单", Vector2(VW * .5 - 160, 466), Vector2(320, 48), func(): exit_requested.emit())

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
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY  # Chinese has no spaces to break at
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
	big(parent, "核心", Vector2(1210, 26), 80, 13, DIM)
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
	big(parent, "战备点", Vector2(1480, 66), 100, 12, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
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
		rewind_text.text = "回溯 " + lamps
	if is_instance_valid(cash_text):
		cash_text.text = str(run.money if cash_shown < 0 else cash_shown)

func loadout_row(parent: Control, at: Vector2, with_sell := false) -> void:
	# Guns, then modules; hover for what each does.
	var x: float = at.x
	big(parent, "武器 %d/%d" % [run.weapons.size(), D.WEAPON_SLOTS], Vector2(x, at.y - 22), 160, 12, FAINT)
	for i in run.weapons.size():
		var w: Dictionary = run.weapons[i]
		var info: Dictionary = D.WEAPONS[int(w.idx)]
		var chip := chip_button(parent, "%s  Lv%d" % [info.name, int(w.level)], Vector2(x, at.y), "%s · 弱点：%s" % [info.note, info.weak])
		x += chip.size.x + 8
		if with_sell:
			var idx: int = i
			var sell := chip_button(parent, "卖 +%d" % (run.sell_value({"type": "weapon", "idx": int(w.idx)}) + (int(w.level) - 1) * 2), Vector2(chip.position.x, at.y + 40), "卖掉这门炮")
			sell.disabled = run.weapons.size() <= 1
			sell.pressed.connect(func():
				if run.sell_weapon(idx):
					sim.sync_loadout()
					set_phase("shop"))
	x += 26
	big(parent, "模块 %d/%d" % [run.modules.size(), D.MODULE_SLOTS], Vector2(x, at.y - 22), 160, 12, FAINT)
	if run.modules.is_empty():
		big(parent, "（还没有）", Vector2(x, at.y + 6), 120, 13, FAINT)
	for i in run.modules.size():
		var id: String = run.modules[i]
		var m: Dictionary = D.MODULES[id]
		var chip := chip_button(parent, str(m.name), Vector2(x, at.y), "%s · %s" % [KIND_NAMES.get(str(m.kind), ""), m.text])
		if with_sell:
			var mi: int = i
			var sell := chip_button(parent, "卖 +%d" % run.sell_value({"type": "module", "id": id}), Vector2(x, at.y + 40), "卖掉这个模块")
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
	big(parent, "远征 · " + scale_name(), Vector2(40, 20), 600, 34, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	big(parent, "第 %d / %d 个尺度   %s" % [mini(run.round_index + 1, D.ROUNDS), D.ROUNDS, sub], Vector2(42, 70), 900, 14, DIM)

# --- the route: the zone chart (TODO 445) ---

func build_map() -> void:
	var p := layer("map")
	notice_t = 0.0  # the last fight's line has no place over the chart
	status_block(p)
	loadout_row(p, Vector2(42, 850))
	sim.stage = clampi(run.round_index, 0, D.ROUNDS - 1)
	if not is_instance_valid(chart):
		chart = RunMap.new()
		add_child(chart)
		move_child(chart, hud.get_index())  # under the HUD (core, money, loadout), over the field
		chart.setup_run(self, chart_from)
		chart_from = -1.0

func fmt(v: float) -> String:
	return ("%.1f" % v).trim_suffix(".0")

# --- fight HUD ---

func build_fight() -> void:
	var p := layer("fight")
	var boss: bool = sim.mode == "boss"
	var boss_name: String = TranslationServer.translate(str(sim.stage_data().boss_title)).split(" · ")[0]
	fight_title = big(p, ("巨型威胁 · " + boss_name) if boss else zone_name(int(sim.blind.get("zone", 0))), Vector2(40, 20), 700, 30, INK, HORIZONTAL_ALIGNMENT_LEFT, true)
	var rules_text: String = ""
	if boss:
		var names: Array = []
		for r in run.rules():
			names.append(str(D.RULES[r].name))
		rules_text = "规则：" + " · ".join(names)
	fight_sub = big(p, rules_text, Vector2(42, 66), 900, 14, DIM)
	status_block(p)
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
	big(p, "点敌人集火" + ("  ·  Q / E 或点芯片放主动模块" if not skills.is_empty() else ""), Vector2(800, 706), 770, 12, FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
	update_fight_hud()

func update_fight_hud() -> void:
	refresh_status()
	if sim.mode == "wave" and is_instance_valid(fight_sub):
		var nd: Dictionary = run.current()
		var head: String = ("第 %d 关 · %s · " % [int(nd.step) + 1, D.BLINDS[str(nd.kind)].name]) if not nd.is_empty() else ""
		fight_sub.text = head + "剩余 %d" % (int(sim.spawn_left) + sim.living_count())
	if is_instance_valid(boss_bar) and is_instance_valid(boss_fill):
		var b: Dictionary = sim.boss_actor()
		var share: float = clampf(float(b.hp) / maxf(1.0, sim.boss_max_hp()), 0.0, 1.0) if not b.is_empty() else 0.0
		boss_fill.size.x = 600.0 * share
		var guards: int = sim.escorts_alive()
		boss_text.text = "撞击倒计时 %d 秒" % ceili(float(sim.boss_remaining)) + ("  ·  护卫 %d：它现在只受 30%% 伤害" % guards if guards > 0 and "split" in run.rules() else "")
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
			return "修复核心"
	return ""

func card_kind(card: Dictionary) -> String:
	match str(card.type):
		"weapon":
			return "◆ 新武器"
		"upgrade":
			return "◆ 武器升级"
		"module":
			return "▣ 模块 · " + str(KIND_NAMES.get(str(D.MODULES[str(card.id)].kind), ""))
		"repair":
			return "✚ 修复"
	return ""

func card_text(card: Dictionary) -> String:
	match str(card.type):
		"weapon":
			var w: Dictionary = D.WEAPONS[int(card.idx)]
			return "%s\n弱点：%s" % [w.note, w.weak]
		"upgrade":
			return "伤害 ×%s" % str(D.LEVEL_MULT)
		"module":
			return str(D.MODULES[str(card.id)].text)
		"repair":
			return "核心 +%d" % int(D.REPAIR_AMOUNT)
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
	big(p, ("武器槽已满：换掉哪一门？" if weapon else "模块槽已满：换掉哪一个？"), Vector2(0, 180), VW, 30, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	big(p, "换上：" + card_title(card), Vector2(0, 228), VW, 16, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var items: Array = run.weapons if weapon else run.modules
	var n: int = items.size()
	var x0: float = VW * .5 - (n * 300.0 + (n - 1) * 24.0) * .5
	if n > 4:
		x0 = VW * .5 - (n * 260.0 + (n - 1) * 12.0) * .5
	for i in n:
		var slot: int = i
		var shown: Dictionary = {"type": "upgrade", "idx": int(items[i].idx)} if weapon else {"type": "module", "id": items[i]}
		var b := big_card(p, shown, Vector2(x0 + i * (324.0 if n <= 4 else 272.0), 290), "换掉这个", func(): confirm_replace(slot))
		if n > 4:
			b.size = Vector2(260, 300)
		if weapon:
			b.get_child(1).text = "%s  Lv%d" % [D.WEAPONS[int(items[i].idx)].name, int(items[i].level)]
			b.get_child(0).text = "◆ 武器"
			b.get_child(2).text = "%s\n弱点：%s" % [D.WEAPONS[int(items[i].idx)].note, D.WEAPONS[int(items[i].idx)].weak]
	button(p, "算了", Vector2(VW * .5 - 90, 640), Vector2(180, 44), func():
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
	var t := big(p, "尺度跃迁 · %s → %s" % [from_name, scale_name()], Vector2(0, 132), VW, 34, GOLD, HORIZONTAL_ALIGNMENT_CENTER, true)
	var sub := big(p, "敌人强度 ×%s" % fmt(run.round_mult()), Vector2(0, 182), VW, 16, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	big(p, "Enter / 点击 跳过", Vector2(800, 846), 770, 12, FAINT, HORIZONTAL_ALIGNMENT_RIGHT)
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
	dark.color = Color(0, 0, 0, .55)
	dark.size = Vector2(VW, VH)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(dark)
	big(p, "尺度奖励 · 挑一门天体炮", Vector2(0, 170), VW, 32, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	big(p, "免费 · 不占炮位 · 模块对它生效 · 离开本尺度后跟着走", Vector2(0, 222), VW, 15, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	choice_row(p, pick_cards, "拿走", func(card: Dictionary, _k: int): take_body(card))
	button(p, "都不要", Vector2(VW * .5 - 90, 640), Vector2(180, 44), func(): set_phase("shop"))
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
		c.resize(Vector2(w, 144))
		c.position = Vector2(x0 + k * (w + gap), 320)
		c.set_meta("rest_y", 320.0)
		c.still = true
		c.loud = true
		c.born = -(.2 + k * .1) if ui_motion else 1.0
		var card: Dictionary = row[k]
		var idx: int = k
		c.on_click = func(): cb.call(card, idx)
		raised_button(p, verb, Vector2(x0 + k * (w + gap) + w * .5 - 85.0, 486), Vector2(170, 50), func(): cb.call(card, idx))

func raised_button(parent: Control, text: String, at: Vector2, sz: Vector2, cb: Callable) -> Button:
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
		fb.bg_color = Color(.15, .135, .1).lightened(.08 if over else 0.0)
		var fr := Rect2(r.position + Vector2(0, 3.0 - depth), r.size)
		b.draw_style_box(fb, fr)
		b.draw_rect(Rect2(fr.position + Vector2(fr.size.x * .12, 0), Vector2(fr.size.x * .76, 2.5)), Color(GOLD, .85 + .15 * (1.0 if over else 0.0)))
		b.draw_string(font, Vector2(fr.position.x, fr.position.y + fr.size.y * .5 + 7.0), text, HORIZONTAL_ALIGNMENT_CENTER, fr.size.x, 19, GOLD))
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
	big(p, "天体炮位已满 · 换掉哪一个？", Vector2(0, 190), VW, 30, INK, HORIZONTAL_ALIGNMENT_CENTER, true)
	big(p, "换进来的是「%s」" % str(D.BODY_NAMES.get("%d:%d" % [int(card.stage), int(card.slot)], "")), Vector2(0, 242), VW, 15, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var row: Array = []
	for b in run.bodies:
		row.append({"type": "body", "stage": int(b.stage), "slot": int(b.slot), "level": int(b.level)})
	choice_row(p, row, "换掉它", func(_c: Dictionary, k: int):
		run.apply_card(card, k)
		sim.sync_loadout()
		set_phase("shop"))
	button(p, "算了", Vector2(VW * .5 - 90, 640), Vector2(180, 44), func(): set_phase("shop"))

func leave_shop() -> void:
	if phase != "shop":
		return
	if run.round_over():
		# The stop between two scales: the new scale's route opens and its first place (always
		# the same: the route starts with a single place) is fought at once, no chart. The core's
		# engine starts and the jump lands in the fight (zone_warp.gd, as on the classic chart).
		run.open_round()
		sim.run_cd.clear()
		var first: Array = run.choices()
		if first.is_empty() or not run.choose(int(first[0])):
			set_phase("map")
			return
		set_phase("launch")
		launch_into_fight()
		return
	set_phase("map")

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
	var p := veil(.62)
	layers["result"] = p
	var title: String = "远征成功 · 三个尺度全部守住" if run.won else "核心被摧毁"
	big(p, title, Vector2(0, 190), VW, 40, GOLD if run.won else RED, HORIZONTAL_ALIGNMENT_CENTER, true)
	var reached: String = "倒在%s" % scale_name() if not run.won else "城市 → 地球轨道 → 内太阳系"
	big(p, "%s · 打赢 %d 场 · 击毁巨型威胁 %d 次 · 击毁 %d 个目标" % [reached, int(run.stats.fights), int(run.stats.bosses), int(run.stats.kills)], Vector2(0, 256), VW, 16, INK, HORIZONTAL_ALIGNMENT_CENTER)
	var dmg: Array = []
	var total: float = 0.0
	for w in run.stats.damage:
		total += float(run.stats.damage[w])
	for w in run.stats.damage:
		if D.WEAPONS.has(int(w)):
			dmg.append("%s %d%%" % [D.WEAPONS[int(w)].name, roundi(100.0 * float(run.stats.damage[w]) / maxf(1.0, total))])
	big(p, "伤害占比：" + (" · ".join(dmg) if not dmg.is_empty() else "—"), Vector2(0, 290), VW, 14, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	big(p, "最高单发 %s" % Catalog_number(float(run.stats.best_hit)), Vector2(0, 316), VW, 14, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	big(p, "局外点数 +%d（局外成长在下一步开放）" % run.meta_points(), Vector2(0, 350), VW, 15, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	loadout_row(p, Vector2(VW * .5 - 300, 430))
	button(p, "再来一局  [R]", Vector2(VW * .5 - 230, 540), Vector2(220, 52), new_run, true)
	button(p, "回到主菜单", Vector2(VW * .5 + 10, 540), Vector2(220, 52), func(): exit_requested.emit())

func Catalog_number(v: float) -> String:
	return preload("res://scripts/catalog.gd").number(v)

func _exit_tree() -> void:
	if audio != null:
		audio.muffled = false
