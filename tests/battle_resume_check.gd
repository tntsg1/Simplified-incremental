extends SceneTree
const Combat=preload("res://scripts/combat.gd")
const Store=preload("res://scripts/save_store.gd")
class SlowStore extends Store:
	func write(payload: Dictionary,target: String="") -> bool:
		OS.delay_msec(30)
		return super.write(payload,target)
var failures: int=0
var checks: int=0
func equivalent(a: Variant,b: Variant, path: String="") -> bool:
	if a is Dictionary and a.has("$int"): a=int(a["$int"])
	if b is Dictionary and b.has("$int"): b=int(b["$int"])
	if a is Dictionary and a.has("$float"): a=Marshalls.base64_to_raw(a["$float"]).decode_double(0)
	if b is Dictionary and b.has("$float"): b=Marshalls.base64_to_raw(b["$float"]).decode_double(0)
	if (a is int or a is float) and (b is int or b is float):
		var same: bool=absf(float(a)-float(b))<=1e-9*maxf(1.0,maxf(absf(float(a)),absf(float(b))))
		if not same: print("DIFF ",path," ",a," / ",b)
		return same
	if a is Array and b is Array:
		if a.size()!=b.size(): return false
		for i in range(a.size()):
			if not equivalent(a[i],b[i],path+"/"+str(i)): return false
		return true
	if a is Dictionary and b is Dictionary:
		if a.size()!=b.size(): return false
		for key in a:
			if not b.has(key) or not equivalent(a[key],b[key],path+"/"+str(key)): return false
		return true
	var same: bool=typeof(a)==typeof(b) and a==b
	if not same: print("DIFF ",path," ",a," / ",b)
	return same
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	for scenario in range(30):
		var stage: int=scenario%10
		var a=Combat.new()
		a.start_new(1234+stage)
		a.stage=stage
		a.wave=3
		a.start_wave()
		a.automation=true
		for i in range(stage+1):
			a.owned[i]=true
			a.bodies[i]=(1<<a.BODIES[i].size())-1
		a.levels.damage=10+stage*12
		a.levels.reload=10+stage*4
		if scenario>=20:
			a.levels.crit=20; a.levels.area=20; a.levels.pierce=20; a.levels.targets=20
			a.money=1e30
			var circuit=preload("res://scripts/tech_tree_data.gd")
			for id in circuit.all_chips(): circuit.buy(a,id)
			a.money=0
		for i in range(5): a.spawn_enemy(3)
		a.fire_weapon(stage,a.enemies[0])
		a.ult_charge=1
		a.fire_ultimate()
		for i in range(45 if scenario<10 else 135): a.advance(1.0/60,false)
		var data: Dictionary=JSON.parse_string(JSON.stringify(a.snapshot(),"",true,true))
		var b=Combat.new()
		b.start_new()
		b.spawn_enemy(1)
		b.turret_lanes()
		check(b.restore(data),"restore stage %d"%stage)
		check(not b.lanes_ready and b.lanes_cache.is_empty(),"restore invalidates old target cache stage %d"%stage)
		check(equivalent(a.BattleSnapshot.capture(a),b.BattleSnapshot.capture(b)),"runtime round trip stage %d"%stage)
		check(equivalent(a.snapshot(),b.snapshot()),"initial full round trip stage %d"%stage)
		var traced: bool=false
		for i in range(120):
			a.advance(1.0/60,false)
			b.advance(1.0/60,false)
			if scenario==16 and not traced and not equivalent(a.snapshot(),b.snapshot()):
				print("FIRST_DIVERGENCE tick=",i)
				traced=true
		check(a.kills==b.kills and is_equal_approx(a.money,b.money) and a.rng.state==b.rng.state,"continued outcome stage %d"%stage)
		check(equivalent(a.snapshot(),b.snapshot()),"continued snapshot stage %d"%stage)
	var c=Combat.new()
	c.start_new()
	c.pending_strikes.append({"kind":"arc","from":Vector2.ZERO,"amount":1.0,"weapon":0})
	c.clear_battle()
	check(c.pending_strikes.is_empty(),"fresh battle drops deferred strikes from old battle")
	var legacy: Dictionary=JSON.parse_string(JSON.stringify(c.snapshot()))
	legacy.erase("battle_runtime")
	check(Combat.new().restore(legacy),"old JSON save still loads")
	legacy["battle_runtime"]={"ult":{"$vector":[0]}}
	check(not Combat.new().restore(legacy),"malformed runtime rejected")
	var store=SlowStore.new()
	store.path="user://audit_resume_test.json"
	c.money=10
	store.save_game_async(c,{"sound":true})
	c.money=20
	store.save_game_async(c,{"sound":true})
	c.money=30
	store.save_game_async(c,{"sound":false})
	c.money=999
	store.finish_pending()
	var saved: Dictionary=store.read_game()
	check(float(saved.get("money",-1))==30,"latest queued save survives shutdown")
	check(saved.get("settings",{}).get("sound",true)==false,"latest queued settings survive shutdown")
	c.money=40
	store.save_game_async(c,{})
	c.money=50
	store.save_game_async(c,{})
	while store.task_id>=0 or not store.pending_payload.is_empty():
		store.poll()
		await process_frame
	check(float(store.read_game().money)==50,"frame polling drains newest request")
	var backup: String=FileAccess.get_file_as_string(store.path+".bak")
	var corrupt=FileAccess.open(store.path,FileAccess.WRITE)
	corrupt.store_string("{bad-json"); corrupt.close()
	c.money=60
	check(store.save_game(c,{}),"valid save replaces corrupt primary")
	check(FileAccess.get_file_as_string(store.path+".bak")==backup,"corrupt primary does not destroy readable backup")
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path+suffix))
	store.path="user://missing_audit_folder/save.json"
	check(not store.save_game(c,{}) and not store.last_error.is_empty(),"write failure is reported")
	print("BATTLE_RESUME checks=%d failures=%d"%[checks,failures])
	quit(0 if failures==0 else 1)
