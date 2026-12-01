extends SceneTree
# Developer-only fitter. Every trial replays the same saved entry state; it never
# carries failed-attempt cash forward and never grants health, damage or items.
const Combat=preload("res://scripts/combat.gd")
const Buyer=preload("res://tests/campaign_buyer.gd")
var table: Dictionary
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var source: String=args[0] if not args.is_empty() else "res://data/difficulty.json"
	table=JSON.parse_string(FileAccess.get_file_as_string(source))
	Combat.WAVE_HP=table.waves
	Combat.BOSS_HP=table.boss
	var c=Combat.new()
	c.start_new(4262026)
	var entry: Dictionary={}
	var key: String=""
	var ticks: int=0
	var entry_boss: float=1.0
	var trials: int=0
	for tick in range(4000000):
		if c.mode in ["wave","boss"]:
			var now: String="%d:%s"%[c.stage,"B" if c.mode=="boss" else str(c.wave)]
			if now!=key:
				if key!="": print("FIT_PASS ",key," health=",c.health," seconds=",c.elapsed)
				key=now
				entry=JSON.parse_string(JSON.stringify(c.snapshot(),"",true,true))
				entry_boss=float(table.boss[c.stage])
				ticks=0
				trials=0
				var file=FileAccess.open("res://build/difficulty-candidate.json",FileAccess.WRITE)
				file.store_string(JSON.stringify(table," ",true,true))
		if ticks%120==0: Buyer.buy(c)
		c.manual_held=not c.automation
		if not c.automation:
			var target: Dictionary=c.target_for_weapon()
			if not target.is_empty(): c.priority_id=int(target.id)
		if c.ultimate_ready() and (c.mode=="boss" or c.enemies.size()>=8): c.fire_ultimate()
		if c.mode=="failed":
			trials+=1
			if trials>24:
				push_error("Cannot fit "+key)
				quit(1); return
			if entry.mode=="boss": table.boss[c.stage]=float(table.boss[c.stage])*.6
			else: table.waves[c.stage][c.wave-1]=float(table.waves[c.stage][c.wave-1])*.6
			print("FIT_RETRY ",key," trial=",trials)
			if not c.restore(entry): quit(2); return
			if entry.mode=="boss":
				var ratio: float=float(table.boss[c.stage])/entry_boss
				for e in c.enemies:
					if bool(e.boss):
						e.hp=float(e.hp)*ratio
						e.unit_hp=float(e.unit_hp)*ratio
			ticks=0
		if c.mode=="victory":
			table["note"]="Fresh-profile calibration with legal purchases and ultimates; no star-chart bonuses. HP only; income unchanged."
			var file=FileAccess.open("res://build/difficulty-candidate.json",FileAccess.WRITE)
			file.store_string(JSON.stringify(table," ",true,true))
			print("FIT_DONE seconds=",c.elapsed," bosses=",c.stage_bosses)
			quit(); return
		c.advance(1.0/60,false)
		ticks+=1
	push_error("Calibration tick budget exhausted")
	quit(1)
